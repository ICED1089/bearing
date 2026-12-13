import WatchConnectivity

/// Sends the widget snapshot to the watch and takes its start/stop taps.
final class WatchLink: NSObject, WCSessionDelegate {
    static let shared = WatchLink()
    func start() { if WCSession.isSupported() { WCSession.default.delegate = self; WCSession.default.activate() } }
    func send(_ s: WidgetSnap) {
        guard WCSession.default.activationState == .activated, WCSession.default.isWatchAppInstalled, let d = try? JSONEncoder().encode(s) else { return }
        try? WCSession.default.updateApplicationContext(["snap": d])
    }
    func session(_ s: WCSession, activationDidCompleteWith st: WCSessionActivationState, error: Error?) {}
    func sessionDidBecomeInactive(_ s: WCSession) {}
    func sessionDidDeactivate(_ s: WCSession) { s.activate() }
    func session(_ s: WCSession, didReceiveMessage m: [String: Any]) {
        Task { @MainActor in
            switch m["cmd"] as? String {
            case "start": Focus.shared.begin(title: "")
            case "stop": Focus.shared.requestStop()
            default: break
            }
        }
    }
}
