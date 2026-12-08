# iOS version – setup, testing and App Store notes

Status (Dec 2026): the iOS code is written and the shared Flutter UI is covered by
widget tests. **The Swift code has never been compiled or run**: that needs a Mac with
Xcode, which the project doesn't have yet. Expect a first round of small compile fixes.

## How blocking works on iOS (vs Android)

| | Android | iOS |
|---|---|---|
| API | AccessibilityService (detect app, then cover it) | Apple **Screen Time API**: FamilyControls, ManagedSettings |
| Choosing apps | Our own list of installed apps | **Apple's app picker** (`FamilyActivityPicker`). iOS never tells apps what is installed. We get opaque tokens, so the app shows only a count. You can also pick whole **categories** (e.g. Games) and **websites** (e.g. roblox.com) |
| Blocking | Our overlay + Home, ~150 ms after launch | **iOS shows its own shield**: enforced by the system, no flash, works with our app closed and after a restart |
| Permission | Accessibility service | **Screen Time access** (`.child` authorization): a parent approves with their Apple Account |
| Uninstall / switch-off protection | Strict mode blocks Settings, stores, launcher menu (best effort) | iOS itself stops the child deleting the app or revoking access without the parent |
| Strict mode | Blocks system screens + locks our controls | Only locks our controls (PIN). The system already covers the rest |
| "Blocks recorded" log | Yes | No: iOS doesn't tell apps when the shield appears (would need a ShieldAction extension) |

Mode chosen: **parent controls child** (`AuthorizationCenter.requestAuthorization(for: .child)`).

## Code map

* `ios/Runner/AppBlocker/AppBlockerPlugin.swift`: the `app_blocker/native` channel,
  registered in `AppDelegate.swift`
* `ScreenTimeAuthorization.swift`: `.child` authorization + readable errors
* `AppPickerPresenter.swift`: Apple's picker in a SwiftUI sheet
* `ShieldController.swift`: `ManagedSettingsStore` shield for apps, categories, websites
* `BlockingConfigStore.swift`: persists the selection (Codable) and switches
* `ParentPin.swift`: PIN hash (PBKDF2-SHA256) + lockout, same rules as Android
* `Runner.entitlements`: `com.apple.developer.family-controls`
* Project changes: minimum iOS **16.0**, entitlements wired into Debug/Release/Profile
* Flutter: `lib/core/platform/app_platform.dart` (`isIOS`) drives the few UI differences

## Target devices

The iOS app is for **iPhone and iPad only** (`TARGETED_DEVICE_FAMILY = "1,2"`, iOS
devices only, no Mac Catalyst). "Designed for iPad" on Apple Silicon Macs and on Apple
Vision Pro is switched off in the project (`SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD = NO`,
`SUPPORTS_XR_DESIGNED_FOR_IPHONE_IPAD = NO`). When the app is created in App Store
Connect, also untick Mac and Apple Vision Pro availability under **Pricing and
Availability**. The Mac below is only the build tool Apple requires.

## What you need

1. **A Mac with Xcode** (current version) and Flutter installed on it. Apple doesn't allow
   building iOS apps on Windows. The Screen Time API does not run in the Simulator, so a
   real device is required.
2. **Apple Developer Program** membership (paid, $99/year).
3. **Your iPad** (iPadOS 16+), signed in with a **child's Apple Account** that is in your
   **Family Sharing** group (Settings → Family → Add child). `.child` authorization fails
   on an adult account. The app then shows: "This device must be signed in with a child's
   Apple Account…".
4. A real **bundle ID**: change `com.example.app1BanApp` (Xcode → Runner → Signing &
   Capabilities) to one you own, e.g. `com.yourcompany.appblocker`. `com.example` cannot
   go to the App Store.

## First build on the iPad

1. On the Mac: `flutter pub get`, then open `ios/Runner.xcworkspace` in Xcode.
2. Runner target → **Signing & Capabilities**: choose your team. Check that **Family
   Controls** is listed as a capability. If it isn't, click "+ Capability" → Family
   Controls. Xcode registers the development entitlement automatically.
3. Connect the iPad, trust the Mac, enable Developer Mode on the iPad if asked.
4. `flutter run` (or Run in Xcode). Fix any compile errors (expected; see Status).

## Test checklist (iPad)

1. Permissions → **Request access** → the parent enters their Apple Account password →
   "Approved".
2. Blocked applications → Apple's picker → choose Roblox (and/or the Games category,
   and roblox.com) → Save → "N selected".
3. Enable protection → open Roblox → **iOS shield** appears.
4. Close our app / restart the iPad → open Roblox → still shielded.
5. Strict mode → set PIN → protection switch and picker locked; wrong PIN → error;
   5 wrong → 60 s lockout; right PIN → unlocked.
6. Try to delete App Blocker → expect to need the parent's approval.
7. Settings → Screen Time → try to remove App Blocker's access → expect to need the parent.
8. Deny access when asked (or use an adult account) → the app shows the error message.

## App Store: start this now (it takes weeks)

* Development builds work immediately. **TestFlight and App Store builds** need Apple to
  approve the **Family Controls (Distribution)** entitlement, via Apple's request form.
  Developers report waits from about 3 weeks to over a month, with no status updates
  ([forum](https://developer.apple.com/forums/thread/701874)). Request it as soon as you
  have the developer account and final bundle ID.
* Extensions (custom shield screen, schedules) each need the entitlement too
  ([forum](https://developer.apple.com/forums/tags/family-controls)). This first
  version deliberately uses **no extensions**, to keep the approval simple.
* App Review expects a clear explanation of what the app does with Screen Time data. This
  app keeps everything on the device and sends nothing.

## Known gaps / next steps

* Shield text is Apple's default. A custom "This application is currently blocked"
  screen needs a **ShieldConfiguration extension** (separate target + entitlement).
* No schedules or time limits (would need a **DeviceActivityMonitor extension**).
* PIN stored in UserDefaults (hashed). Move it to the Keychain for production.
* The selection only works on the device it was made on (tokens are per device/user).
