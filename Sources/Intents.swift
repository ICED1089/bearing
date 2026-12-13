import AppIntents
import Foundation

// Shortcuts and Siri. These run inside the app, so they use the same Store and focus timer as the buttons.

struct StartFocusIntent: AppIntent {
    static let title: LocalizedStringResource = "Start Focus"
    static let description = IntentDescription("Starts a Bearing focus session.")
    static let openAppWhenRun = true   // the timer lives in the app
    @Parameter(title: "What are you working on?") var what: String?
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        Focus.shared.begin(title: what ?? "")
        return .result(dialog: "Focusing\(what.map { " on \($0)" } ?? ""). Distractions are blocked if you turned that on.")
    }
}

struct StopFocusIntent: AppIntent {
    static let title: LocalizedStringResource = "Stop Focus"
    static let description = IntentDescription("Ends the current focus session (after the wait, if strict blocking is on).")
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard Focus.shared.active else { return .result(dialog: "No focus session is running.") }
        Focus.shared.requestStop()
        return .result(dialog: Focus.shared.active ? "Strict blocking is on, so the session ends after the wait." : "Focus session saved.")
    }
}

struct AddTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Add Task"
    static let description = IntentDescription("Adds a task. Dates, times and #projects in the text are understood, like \"call mom tomorrow at 5pm\".")
    @Parameter(title: "Task") var text: String
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        Store.shared.quickAdd(text, as: .task)
        await Sync.push()
        return .result(dialog: "Added \(text).")
    }
}

struct WhatsNextIntent: AppIntent {
    static let title: LocalizedStringResource = "What's Next"
    static let description = IntentDescription("Tells you your next time block and what's due today.")
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let st = Store.shared, now = Date(), tomorrow = Calendar.current.startOfDay(for: now).addingTimeInterval(86400)
        let block = st.data.blocks.filter { $0.end > now }.min { $0.start < $1.start }
        let due = st.data.tasks.filter { !$0.done && ($0.due ?? .distantFuture) < tomorrow }.sorted { $0.priority > $1.priority }
        var s = block.map { $0.start <= now ? "Now: \($0.title), until \($0.end.clock)." : "Next: \($0.title) at \($0.start.clock)." } ?? "Nothing else on your calendar today."
        s += due.isEmpty ? " Nothing due today." : " \(due.count) due today, starting with \(due[0].title)."
        return .result(value: s, dialog: "\(s)")
    }
}

struct BearingShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartFocusIntent(), phrases: ["Start focus in \(.applicationName)", "Focus with \(.applicationName)"], shortTitle: "Start Focus", systemImageName: "timer")
        AppShortcut(intent: StopFocusIntent(), phrases: ["Stop focus in \(.applicationName)"], shortTitle: "Stop Focus", systemImageName: "stop.circle")
        AppShortcut(intent: AddTaskIntent(), phrases: ["Add a task in \(.applicationName)", "Add to \(.applicationName)"], shortTitle: "Add Task", systemImageName: "plus.circle")
        AppShortcut(intent: WhatsNextIntent(), phrases: ["What's next in \(.applicationName)", "What's my plan in \(.applicationName)"], shortTitle: "What's Next", systemImageName: "calendar")
    }
}
