# App Blocker (feasibility prototype)

Android-only Flutter prototype that detects when a selected app (e.g. Roblox) is opened and
covers it with a "blocked" screen, using a native Kotlin AccessibilityService.

* Findings, limitations and device test plan: [docs/feasibility_report.md](docs/feasibility_report.md)
* Flutter UI: `lib/` (feature-first: `installed_apps`, `app_blocking`, `permissions`)
* Native blocking: `android/app/src/main/kotlin/com/example/app_1_ban_app/`

Run: `flutter run` on an Android device, then follow the in-app Permissions screen.
Logs: `adb logcat -s AppBlockerService BlockOverlay`
