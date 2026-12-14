#if os(macOS)
import SwiftUI
import AppKit
import Observation

/// Only invokes the installed official CLI, with fixed arguments (never a shell).
private enum ArdiaCLI {
    enum Failure: LocalizedError {
        case missing, unavailable, invalidReply
        var errorDescription: String? {
            switch self {
            case .missing: return "Install or enable Command Line in Ardia → Settings → Plugins."
            case .unavailable: return "Ardia did not respond. Open it and check that Command Line is enabled."
            case .invalidReply: return "This version of Ardia returned an unexpected tab list."
            }
        }
    }
    static func executable() throws -> URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let candidates = [home.appendingPathComponent(".local/bin/ardia"),
                          URL(fileURLWithPath: "/opt/homebrew/bin/ardia"),
                          URL(fileURLWithPath: "/usr/local/bin/ardia")]
        guard let path = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0.path) }) else {
            throw Failure.missing
        }
        return path
    }
    static func process(_ arguments: [String], stdout: Pipe) throws -> Process {
        let p = Process()
        p.executableURL = try executable()
        p.arguments = arguments
        p.standardInput = FileHandle.nullDevice
        p.standardOutput = stdout
        p.standardError = FileHandle.nullDevice
        return p
    }
    // Read stdout before waiting, so a large tab list cannot fill the pipe and deadlock.
    // Run away from the UI thread; bound CLI calls to avoid a stuck browser blocking focus.
    static func run(_ arguments: [String]) async throws -> Data {
        try Task.checkCancellation()
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                do {
                    let pipe = Pipe()
                    let p = try process(arguments, stdout: pipe)
                    try p.run()
                    let timeout = DispatchWorkItem { if p.isRunning { p.terminate() } }
                    DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 4, execute: timeout)
                    let data = pipe.fileHandleForReading.readDataToEndOfFile()
                    p.waitUntilExit()
                    timeout.cancel()
                    guard p.terminationStatus == 0 else { throw Failure.unavailable }
                    continuation.resume(returning: data)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
    static func windows() async throws -> [ArdiaWindowSnapshot] {
        let bytes = try await run(["windows", "--json"])
        guard let windows = try? JSONDecoder().decode([ArdiaWindowSnapshot].self, from: bytes) else {
            throw Failure.invalidReply
        }
        return windows
    }
    struct Event: Decodable {
        let event: String
        let data: Payload?
        struct Payload: Decodable { let tabId: String?; let url: String? }
    }
}

@Observable @MainActor final class ArdiaFocus {
    static let shared = ArdiaFocus()
    var enabled = false
    var closeBlankTabs = false
    var selected = Set<String>()
    private(set) var windows: [ArdiaWindowSnapshot] = []
    private(set) var loading = false
    private(set) var status = "Select the Ardia tabs you want to use."
    private(set) var protecting = false

    // Tab IDs are device-local and may change on restart. Never sync or persist browsing data.
    @ObservationIgnored private var sessionSelection = Set<String>()
    @ObservationIgnored private var sessionCloseBlank = false
    @ObservationIgnored private var sessionConfigured = false
    @ObservationIgnored private var workActive = false
    @ObservationIgnored private var epoch = UUID()
    @ObservationIgnored private var reader: Task<Void, Never>?
    @ObservationIgnored private var poll: Task<Void, Never>?
    @ObservationIgnored private var reconcileTask: Task<Void, Never>?
    @ObservationIgnored private var eventProcess: Process?
    @ObservationIgnored private var dirty = false
    @ObservationIgnored private var baseline: Set<String>?
    @ObservationIgnored private var newBlanks = Set<String>()
    @ObservationIgnored private var lastAttempt: String?
    @ObservationIgnored private var lastAttemptAt = Date.distantPast

    var tabCount: Int { Set(windows.flatMap { $0.tabs.map(\.id) }).count }

    func refresh() {
        guard !loading, !Focus.shared.active else { return }
        loading = true
        Task {
            defer { loading = false }
            do {
                let snapshot = try await ArdiaCLI.windows()
                guard !Focus.shared.active else { return }
                windows = snapshot
                let ids = Set(snapshot.flatMap { $0.tabs.map(\.id) })
                selected.formIntersection(ids)
                status = ids.isEmpty ? "No normal Ardia tabs found." : "Choose at least one tab before starting focus."
            } catch {
                guard !Focus.shared.active else { return }
                windows = []; selected = []
                status = error.localizedDescription
            }
        }
    }

    func beginSession() {
        endSession()
        sessionConfigured = enabled
        sessionSelection = selected
        sessionCloseBlank = closeBlankTabs
        if enabled && selected.isEmpty {
            status = "Tab lock is off: no tabs were selected. The timer can still run."
        }
        setWorkActive(true)
    }
    func setWorkActive(_ active: Bool) {
        guard sessionConfigured else { return }
        if !active {
            if workActive {
                stopWork()
                status = "Tab lock paused until the next work period."
            }
            return
        }
        guard !workActive, !sessionSelection.isEmpty else { return }
        workActive = true
        epoch = UUID()
        let token = epoch
        baseline = nil; newBlanks = []; lastAttempt = nil; lastAttemptAt = .distantPast
        status = "Connecting to Ardia…"
        reader = Task { [weak self] in await self?.watch(token) }
        // Reconcile in case events are missed or a new connection starts mid-session.
        poll = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.current(token) else { return }
                self.schedule(token)
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
            }
        }
    }
    func endSession() {
        stopWork()
        sessionConfigured = false; sessionSelection = []; sessionCloseBlank = false
        status = enabled ? "Tab lock released. Your selection is kept until you quit Bearing." : "Select the Ardia tabs you want to use."
    }
    private func stopWork() {
        workActive = false; protecting = false; epoch = UUID(); dirty = false
        reader?.cancel(); reader = nil
        poll?.cancel(); poll = nil
        reconcileTask?.cancel(); reconcileTask = nil
        if let p = eventProcess, p.isRunning { p.terminate() }
        eventProcess = nil; baseline = nil; newBlanks = []
    }
    private func current(_ token: UUID) -> Bool {
        workActive && epoch == token && !Task.isCancelled
    }

    private func watch(_ token: UUID) async {
        while current(token) {
            do {
                let pipe = Pipe()
                let p = try ArdiaCLI.process(["events", "--json", "tab.opened", "tab.closed", "tab.activated",
                    "window.focused", "window.opened", "window.closed", "profile.switched",
                    "app.activated", "app.quitting", "system.wake"], stdout: pipe)
                try p.run()
                eventProcess = p
                baseline = nil; newBlanks = []
                schedule(token)
                for try await line in pipe.fileHandleForReading.bytes.lines {
                    guard current(token) else { break }
                    guard let event = try? JSONDecoder().decode(ArdiaCLI.Event.self, from: Data(line.utf8)) else { continue }
                    if event.event == "tab.opened", sessionCloseBlank, let before = baseline,
                       let id = event.data?.tabId, !before.contains(id), !sessionSelection.contains(id),
                       let url = event.data?.url, ArdiaFocusPolicy.blank(url) {
                        newBlanks.insert(id)
                    }
                    schedule(token)
                }
                if p.isRunning { p.terminate() }
            } catch {
                if current(token), let p = eventProcess, p.isRunning { p.terminate() }
            }
            guard current(token) else { return }
            eventProcess = nil
            baseline = nil; newBlanks = []
            protecting = false
            status = "Ardia event stream disconnected; reconnecting. The timer still runs."
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
        }
    }

    private func schedule(_ token: UUID) {
        guard current(token) else { return }
        dirty = true
        guard reconcileTask == nil else { return }
        reconcileTask = Task { [weak self] in
            guard let self else { return }
            defer { if self.epoch == token { self.reconcileTask = nil } }
            // Collapse bursts of browser events into one fresh snapshot.
            do { try await Task.sleep(for: .milliseconds(80)) } catch { return }
            while self.current(token) && self.dirty {
                self.dirty = false
                await self.reconcile(token)
            }
        }
    }

    private func reconcile(_ token: UUID) async {
        do {
            let snapshot = try await ArdiaCLI.windows()
            guard current(token) else { return }
            windows = snapshot
            let all = snapshot.flatMap(\.tabs)
            let ids = Set(all.map(\.id))
            if baseline == nil { baseline = ids; newBlanks = [] }
            // Never close a tab that was present at the start of this connection/work phase.
            // An event alone is insufficient: confirm the tab still exists and is still blank.
            let blankCandidates = newBlanks
            newBlanks.removeAll()
            let liveAllowed = sessionSelection.intersection(ids)
            guard !liveAllowed.isEmpty else {
                protecting = false
                status = "None of your selected tabs are open. Tab lock is off; your timer still runs."
                return
            }
            // Do not raise Ardia while the user is working in another app.
            // The window correction is triggered again when Ardia becomes frontmost.
            let front = NSWorkspace.shared.frontmostApplication
            let ardiaFront = front?.bundleIdentifier == "dev.ardia.browser"
                || front?.bundleIdentifier == "dev.ardia.app"
                || front?.bundleIdentifier == "dev.ardia"
                || front?.localizedName == "Ardia"
            protecting = true
            status = "Tab lock active: \(liveAllowed.count) selected tab\(liveAllowed.count == 1 ? "" : "s")."
            guard ardiaFront else { return }

            if let target = ArdiaFocusPolicy.target(in: snapshot, allowed: liveAllowed) {
                // Never issue a second correction in a tight loop if the browser refuses it.
                let key = target.attemptedTab ?? target.window
                if lastAttempt == key && Date().timeIntervalSince(lastAttemptAt) < 0.75 { return }
                lastAttempt = key; lastAttemptAt = Date()
                guard current(token) else { return }
                _ = try await ArdiaCLI.run(["tabs", "activate", target.tab])
                guard current(token) else { return }
                if target.needsWindowFocus {
                    let now = NSWorkspace.shared.frontmostApplication
                    guard now?.localizedName == "Ardia" || now?.bundleIdentifier == "dev.ardia" || now?.bundleIdentifier == "dev.ardia.app" else { return }
                    _ = try await ArdiaCLI.run(["call", "windows.focus", "-p", "window=\(target.window)", "--json"])
                }
                guard current(token) else { return }
                Focus.shared.noteDistraction()
                status = "Returned to an allowed tab."
            }
            // Optional: close only fresh empty tabs. Never close an existing tab or a tab
            // whose URL became nonblank while the browser was processing the event.
            if sessionCloseBlank, !blankCandidates.isEmpty, current(token) {
                let fresh = try await ArdiaCLI.windows()
                guard current(token) else { return }
                let freshTabs = fresh.flatMap(\.tabs)
                let close = freshTabs.filter {
                    blankCandidates.contains($0.id) && !(baseline?.contains($0.id) ?? true)
                    && !sessionSelection.contains($0.id) && !$0.active && ArdiaFocusPolicy.blank($0.url)
                }
                for tab in close {
                    guard current(token) else { return }
                    _ = try await ArdiaCLI.run(["tabs", "close", tab.id])
                }
            }
        } catch {
            guard current(token) else { return }
            protecting = false
            status = error.localizedDescription + " Tab lock is temporarily off."
        }
    }
}

/// Native controls on Bearing's existing Focus page; no extension or helper install required.
struct ArdiaFocusCard: View {
    @State private var lock = ArdiaFocus.shared
    @State private var focus = Focus.shared
    var body: some View {
        @Bindable var model = lock
        Card(title: "Ardia tabs") {
            Toggle("Only use selected tabs during focus", isOn: $model.enabled)
                .disabled(focus.active)
                .onChange(of: lock.enabled) { _, enabled in if enabled { lock.refresh() } }
            if lock.enabled {
                HStack {
                    Text("\(lock.selected.count) selected").font(.app(.caption))
                    Spacer()
                    Button(lock.loading ? "Loading…" : "Refresh tabs") { lock.refresh() }
                        .disabled(lock.loading || focus.active)
                }
                if !lock.windows.isEmpty && !focus.active {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 7) {
                            ForEach(lock.windows, id: \.id) { window in
                                ForEach(window.tabs, id: \.id) { tab in
                                    Toggle(isOn: Binding(get: { lock.selected.contains(tab.id) }, set: { value in
                                        if value { lock.selected.insert(tab.id) } else { lock.selected.remove(tab.id) }
                                    })) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(tab.title.isEmpty ? "New tab" : tab.title).lineLimit(1)
                                            Text(URL(string: tab.url)?.host ?? (tab.url.isEmpty ? "Empty tab" : "Internal page"))
                                                .font(.app(.caption)).foregroundStyle(.secondary).lineLimit(1)
                                        }
                                    }
                                    .toggleStyle(.checkbox)
                                }
                            }
                        }.padding(.vertical, 4)
                    }.frame(maxHeight: 210)
                }
                Toggle("Close newly opened blank tabs", isOn: $model.closeBlankTabs)
                    .disabled(focus.active)
                Text(lock.status).font(.app(.caption)).foregroundStyle(lock.protecting ? Color.primary : Color.secondary)
                Text("Keeps your existing tabs. New or unselected tabs are redirected back to an allowed tab when shown. Allowed tabs can still navigate. Private windows and split panes are not covered.")
                    .font(.app(.caption)).foregroundStyle(.secondary)
                if !focus.active && lock.selected.isEmpty {
                    Text("Select at least one tab to enable enforcement; otherwise focus still starts normally.")
                        .font(.app(.caption)).foregroundStyle(.secondary)
                }
            }
        }
    }
}
#endif
