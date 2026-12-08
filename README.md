# App Blocker (feasibility prototype)

Flutter prototype that blocks selected apps (e.g. Roblox). Android: a native Kotlin
AccessibilityService detects the app and covers it with a "blocked" screen (tested).
Android apps can also be allowed on a schedule and/or with a daily time limit.
iOS: Apple's Screen Time API shields the app (written, not yet compiled: needs a Mac).

* Findings, limitations and device test plan: [docs/feasibility_report.md](docs/feasibility_report.md)
* iOS (Screen Time API, not yet compiled): [docs/ios_setup.md](docs/ios_setup.md)
* Flutter UI: `lib/` (feature-first: `installed_apps`, `app_blocking`, `schedules`, `permissions`)
* Native blocking: `android/app/src/main/kotlin/com/example/app_1_ban_app/`

Run: `flutter run` on an Android device, then follow the in-app Permissions screen.
Logs: `adb logcat -s AppBlockerService BlockOverlay`
