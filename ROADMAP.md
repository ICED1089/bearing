# Roadmap

Ideas that would make Bearing much better to work with, roughly by impact.

1. **Shortcuts on the Mac.** The intents ship with the iOS app. The swiftc Mac build needs `appintentsmetadataprocessor` before Shortcuts can see them.
2. **Distraction time inside Bearing.** The extension sends its per-site time to the Mac app, so stats and the coach can use it.
3. **Windows focus beacon.** The Windows app serves the same `127.0.0.1:47321/focus`, so the extension follows Windows focus sessions too.
4. **Live sync.** Firestore listeners instead of pulling once a minute.
5. **Offline web and Windows app.** Edits are queued while offline.
6. **Global quick add on Windows.** A tray icon and a hotkey for adding tasks.
7. **Calendar on Windows.** Google Calendar through the hosted API.
8. **Weekly review.** A guided Sunday review: what moved, what slipped, and next week's plan.
9. **Smart rescheduling.** Missed blocks move to the next free slot automatically.
10. **Focus Filters.** iOS and macOS Focus modes switch Bearing's task view.
11. **Firefox and Edge extension store listings.** The code already runs on both.
