import SwiftUI
import WatchConnectivity

// The watch shows today's snapshot from the phone and can start or stop focus there. No sync or network of its own.
@main struct BearingWatch: App {
    @State private var link = PhoneLink.shared
    var body: some Scene { WindowGroup { TodayView(snap: link.snap, send: link.send) } }
}

@Observable final class PhoneLink: NSObject, WCSessionDelegate {
    static let shared = PhoneLink()
    var snap: WidgetSnap = UserDefaults.standard.data(forKey: "snap").flatMap { try? JSONDecoder().decode(WidgetSnap.self, from: $0) } ?? .sample
    override init() { super.init(); if WCSession.isSupported() { WCSession.default.delegate = self; WCSession.default.activate() } }
    func send(_ cmd: String) { WCSession.default.sendMessage(["cmd": cmd], replyHandler: nil) }
    func session(_ s: WCSession, activationDidCompleteWith st: WCSessionActivationState, error: Error?) { take(s.receivedApplicationContext) }
    func session(_ s: WCSession, didReceiveApplicationContext c: [String: Any]) { take(c) }
    private func take(_ c: [String: Any]) {
        guard let d = c["snap"] as? Data, let s = try? JSONDecoder().decode(WidgetSnap.self, from: d) else { return }
        UserDefaults.standard.set(d, forKey: "snap")
        DispatchQueue.main.async { self.snap = s }
    }
}

struct TodayView: View {
    let snap: WidgetSnap
    let send: (String) -> Void
    var body: some View {
        NavigationStack {
            List {
                HStack {
                    Gauge(value: Double(snap.score), in: 0...100) { Text("") } currentValueLabel: { Text("\(snap.score)") }
                        .gaugeStyle(.accessoryCircularCapacity).tint(Color(hexString: "#2E9E74"))
                    VStack(alignment: .leading) {
                        Text("\(Int(snap.focused / 60)) min focused").font(.footnote)
                        Text("\(snap.due) due today").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                if let b = snap.next(at: .now) {
                    VStack(alignment: .leading) {
                        Text(b.start <= .now ? "Now" : b.start.formatted(date: .omitted, time: .shortened)).font(.caption2).foregroundStyle(.secondary)
                        Text(b.title).font(.headline)
                    }.listItemTint(Color(hexString: b.color))
                }
                ForEach(snap.tasks, id: \.self) { Label($0, systemImage: "circle").font(.footnote) }
                Section {
                    Button { send("start") } label: { Label("Start Focus", systemImage: "timer") }
                    Button(role: .destructive) { send("stop") } label: { Label("Stop Focus", systemImage: "stop.circle") }
                }
            }.navigationTitle("Bearing")
        }
    }
}
