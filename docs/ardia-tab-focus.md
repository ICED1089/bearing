# Ardia tab focus (macOS)

Bearing can use Ardia's official Command Line plugin to enforce a list of existing tabs during a focus session. No browser extension or extra login is required.

## Use
1. Open Ardia and enable Settings → Plugins → Command Line. Verify that `ardia windows --json` works in Terminal.
2. In Bearing, go to Focus → Ardia tabs. Turn on "Only use selected tabs during focus".
3. Refresh tabs, check the tabs you want, and start the stopwatch, timer or Pomodoro session. The same selection applies when starting focus from other Bearing entry points while the app is open.
4. Optionally enable "Close newly opened blank tabs". This is off by default. Bearing never intentionally closes an existing tab or a new tab that has navigated to a page.
5. Pausing, entering a Pomodoro break, ending focus or quitting Bearing releases this tab lock. Resume reuses the selection, if its tabs are still present.

## Scope and limitations
- The controller uses the native Ardia CLI, not shell interpolation, browser automation with page access, or modifications to Ardia's configuration. It subscribes to browser events and checks every five seconds as a recovery mechanism. Enforcement is reactive: a new tab or forbidden tab can appear briefly before Bearing switches back. Existing tabs remain open and their contents are preserved.
- A selected tab may navigate anywhere. Keep Bearing's existing site blocker enabled if you also need domain restrictions. Private windows are intentionally not visible to the CLI; split panes, Peek, and hidden/inactive browser profiles are not fully covered. This is a personal focus tool, not a security boundary.
- If Ardia disconnects or every selected tab disappears, Bearing shows that the lock is unavailable and allows the timer to continue. It never opens a replacement tab, alters hooks.json, or permanently changes browser settings.
- New blank tabs are closed only when explicitly enabled, after observing a new-tab event, checking that the tab was not in the connection's initial snapshot, and confirming it is still blank and not active. This is best effort; a browser event or navigation can race with a CLI operation.
- The selected tab IDs are held in memory, never written into synced preferences. After restarting Bearing, select tabs again. A user can turn off Ardia program control to release the integration.

## Verification on a Mac
Build with the existing build.sh (requires Xcode and XcodeGen). The existing --selftest exercises the pure tab-selection policy without opening Ardia. On macOS, test a stopwatch and a two-round Pomodoro with at least two allowed tabs and two disallowed tabs. Switch tabs; try Cmd+T; open a link in a new tab; pause/resume; enter and leave a break; close allowed tabs; turn off CLI control; switch to a different Mac app; test two normal windows. Verify that existing tabs are not closed, that no focus is stolen from other apps, that the timer still records time, and that no further corrections happen after the session ends. Check that the original app and website blocker still works independently.



## Build without installing Xcode on your Mac

Swift 6.4 changed SwiftUI's `@State` into a compiler macro. The macro implementation (`SwiftUIMacros`) ships with the full Xcode toolchain, not the standalone Command Line Tools package. A local build using only `/Library/Developer/CommandLineTools` therefore fails with:

```
external macro implementation type 'SwiftUIMacros.StateMacro' could not be found
```

This is a toolchain limitation, not a Bearing source error. The follow-on `self is immutable` messages are cascading errors from the missing macro expansion.

The `--no-widgets` flag skips XcodeGen and the separate widget-extension build, but it does **not** remove the full Xcode requirement for compiling Bearing's SwiftUI app.

To avoid installing Xcode locally, use the GitHub Actions workflow **Build Bearing for Apple Silicon**. It builds on a GitHub-hosted Apple Silicon macOS runner with the full Xcode toolchain, runs Bearing's self-tests, and uploads `Bearing-macOS-arm64.zip` as an artifact. Download the artifact from the workflow run's **Artifacts** section and unzip it on your Mac. The artifact contains the app without the optional desktop widget extension.

The workflow is triggered by pushes to `feature/ardia-tab-focus` and can also be started manually from the repository's Actions tab. The uploaded artifact is retained for 14 days.
