# App Blocker (feasibility prototype)

Flutter prototype that blocks selected apps (e.g. Roblox). Android: a native Kotlin
AccessibilityService detects the app and covers it with a "blocked" screen (tested).
Android apps can also be allowed on a schedule and/or with a daily time limit.
iOS: Apple's Screen Time API shields the app (written, not yet compiled: needs a Mac).

* Findings, limitations and device test plan: [docs/feasibility_report.md](docs/feasibility_report.md)
* iOS (Screen Time API, not yet compiled): [docs/ios_setup.md](docs/ios_setup.md)
* Automatic game detection (investigation): [docs/game_detection_investigation.md](docs/game_detection_investigation.md)
* Flutter UI: `lib/`, feature-first:
  * `onboarding`: first launch, introduction (3 pages) → setup guide → main app.
    `lib/app/start_gate.dart` decides; the "completed" flag is saved natively with the
    rest of the config. Settings › Run setup again reopens the guide.
  * `app_blocking` (Home), `schedules` (Games tab, rules), `settings`, `permissions`
    (incl. the step-by-step permission guide), `installed_apps` (app chooser), `games`
    (game list + detection).
  * Look: the "Plain Talk" design. Tokens and shared widgets in `lib/core/ui/`, the
    Material theme in `lib/app/app_theme.dart`, fonts (Bricolage Grotesque, Figtree;
    OFL) in `assets/fonts/`. The app's display name is in `lib/core/app_name.dart`.
* Native blocking: `android/app/src/main/kotlin/com/example/app_1_ban_app/`

Run: `flutter run` on an Android device; the first launch walks through setup.
Logs: `adb logcat -s AppBlockerService BlockOverlay`
