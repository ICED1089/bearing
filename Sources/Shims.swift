import SwiftUI
#if os(iOS)
import AudioToolbox
// iOS stand-ins for Mac-only pieces: no floating window, cursors or split views on a phone.
@MainActor enum FloatingTimer { static func show() {}; static func hide() {} }
enum NSCursor { case closedHand, resizeUpDown; func push() {}; static func pop() {} }
struct HSplitView<C: View>: View { @ViewBuilder var content: C; var body: some View { VStack(spacing: 0) { content } } }
struct SettingsLink<L: View>: View { @ViewBuilder var label: L; var body: some View { NavigationLink { SettingsView() } label: { label } } }
#endif

// MARK: - Older macOS and iOS: the newest look where available, plain otherwise.
extension ToolbarItem {
    @ToolbarContentBuilder func noGlass() -> some ToolbarContent {
        if #available(macOS 26, iOS 26, *) { sharedBackgroundVisibility(.hidden) } else { self }
    }
}
#if os(macOS)
extension View {
    @ViewBuilder func bareToolbar() -> some View {
        if #available(macOS 15, *) { toolbar(removing: .title).toolbarBackgroundVisibility(.hidden, for: .windowToolbar) } else { self }
    }
}
#endif

extension View {
    /// Liquid Glass on macOS and iOS 26, a quiet tinted panel before that.
    @ViewBuilder func card(_ r: CGFloat = 12) -> some View {
        if #available(macOS 26, iOS 26, *) { glassEffect(.regular, in: .rect(cornerRadius: r)) }
        else { background(Color.primary.opacity(0.05), in: .rect(cornerRadius: r)) }
    }
}
