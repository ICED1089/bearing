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


## Build without the Xcode IDE

The macOS app can be built with Apple's Command Line Tools. The optional desktop widget extension is the only part of this script that needs the full Xcode app and XcodeGen.

```bash
xcode-select -p
swift --version
./build.sh --no-widgets --test --open
```

`--no-widgets` skips project generation, `xcodebuild`, the widget extension and its App Group entitlement. It still builds and signs the native Bearing app. Widgets will not be installed in this build. The `--test` option runs Bearing's built-in self-tests; `--open` launches the app after they pass.

The build uses the Mac's existing Apple Silicon Swift compiler and macOS SDK. It writes the app to `~/Applications/Bearing.app` and build products to this repository's `build/` directory. No simulator or Xcode IDE is needed.
