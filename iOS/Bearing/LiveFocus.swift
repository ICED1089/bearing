import ActivityKit
import WidgetKit
import SwiftUI

/// Mirrors the focus timer into a Live Activity. The clock runs on the system side, so it only updates on state changes.
@MainActor enum LiveFocus {
    static func sync() {
        let f = Focus.shared
        guard f.active else { end(); return }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let total = f.phase == .rest ? f.restLength : f.workLength
        let s = FocusAttributes.ContentState(
            title: f.title.isEmpty ? "Focus" : f.title, resting: f.phase == .rest, paused: f.paused,
            started: Date().addingTimeInterval(-f.worked), ends: f.mode == .stopwatch || f.paused ? nil : Date().addingTimeInterval(f.phaseLeft),
            length: max(total, 1), frozen: f.display,
            round: f.mode == .pomodoro ? "Round \(f.cycle) of \(f.prefs.cycles)" : "",
            color: Store.shared.goal(f.goalID).map { goalColor($0.color).hexString } ?? "#2E9E74")
        let content = ActivityContent(state: s, staleDate: nil)
        if let a = Activity<FocusAttributes>.activities.first { Task { await a.update(content) } }
        else { _ = try? Activity.request(attributes: FocusAttributes(), content: content) }
    }
    static func end() { for a in Activity<FocusAttributes>.activities { Task { await a.end(nil, dismissalPolicy: .immediate) } } }
}

