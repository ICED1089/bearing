import Foundation

/// The JSON schema returned by "ardia windows --json".
struct ArdiaWindowSnapshot: Decodable, Sendable {
    let id: String
    let focused: Bool
    let tabs: [ArdiaTabSnapshot]
}
struct ArdiaTabSnapshot: Decodable, Sendable {
    let id: String
    let title: String
    let url: String
    let active: Bool
}

/// Pure policy shared by the controller and the offline self-test.
enum ArdiaFocusPolicy {
    struct Target: Equatable, Sendable {
        let tab: String
        let window: String
        let needsWindowFocus: Bool
        let attemptedTab: String?
    }
    static func target(in windows: [ArdiaWindowSnapshot], allowed: Set<String>) -> Target? {
        guard !allowed.isEmpty, let current = windows.first(where: { $0.focused }) else { return nil }
        let active = current.tabs.first(where: { $0.active })
        if let active, allowed.contains(active.id) { return nil }
        if let tab = current.tabs.first(where: { allowed.contains($0.id) }) {
            return Target(tab: tab.id, window: current.id, needsWindowFocus: false, attemptedTab: active?.id)
        }
        for window in windows where window.id != current.id {
            if let tab = window.tabs.first(where: { allowed.contains($0.id) && $0.active })
                ?? window.tabs.first(where: { allowed.contains($0.id) }) {
                return Target(tab: tab.id, window: window.id, needsWindowFocus: true, attemptedTab: active?.id)
            }
        }
        return nil
    }
    static func blank(_ url: String) -> Bool {
        url.isEmpty || url == "about:blank" || url == "ardia://newtab" || url == "chrome://newtab/"
    }
    static let fixture = #"""
    [
      {"id":"w-main","focused":true,"tabs":[
        {"id":"tab-distract","title":"Distraction","url":"https://example.com","active":true},
        {"id":"tab-work","title":"Work","url":"https://work.example","active":false}]},
      {"id":"w-other","focused":false,"tabs":[
        {"id":"tab-other","title":"Other","url":"about:blank","active":true}]}
    ]
    """#
}
