# Android App Blocker – Feasibility Report

Status: prototype implemented and tested on an **Android 17 (API 37) emulator**, Dec 2026.
Supported range: **Android 7.0 (API 24, Flutter's default minSdk) to 17**. Only Android 17
has been tested so far.
It has **not** been tested on a physical device or with Roblox itself (see §5).

## 1. Verdict

**Feasible, with soft enforcement only.** An ordinary Android app *can* detect that a
selected app was opened and cover it with a blocked screen within ~150 ms, and this works
with our UI closed and after a reboot. It **cannot** stop a determined user from turning the
protection off: disabling the accessibility service, or a single "Force stop" of our app,
removes protection completely. Making it hard to bypass requires Android's
**Device Owner (managed device)** mode, which is a different product setup (§7).

## 2. Approach comparison

| Option | Detects foreground app? | Can block? | Works with our UI closed? | Extra cost |
|---|---|---|---|---|
| **AccessibilityService** (chosen) | Yes, event-driven (`TYPE_WINDOW_STATE_CHANGED`) | Yes: `TYPE_ACCESSIBILITY_OVERLAY` window + `GLOBAL_ACTION_HOME` | Yes, the system binds it and rebinds it after reboot | One user-granted permission; "full control" warning; Play policy disclosure |
| UsageStatsManager (`PACKAGE_USAGE_STATS`) | Only by **polling** `queryEvents` (~0.5–1 s) | No; it only observes. Needs an overlay or activity launch, and Android 10+ background-activity-launch rules block launching an activity unless you also hold `SYSTEM_ALERT_WINDOW` | Only with a permanently running foreground service (persistent notification, FGS type rules, battery cost) | Usage access + overlay permission + FGS |
| Overlay alone (`SYSTEM_ALERT_WINDOW`) | No; has no way to know which app is open | Can cover the screen | n/a | Needs one of the above for detection |
| Device Owner (`DevicePolicyManager`) | Not needed | **Yes, system-enforced**: `setPackagesSuspended` stops the app from starting at all | Yes | Device must be provisioned as managed (factory reset / QR or `adb dpm`) |

Why the AccessibilityService approach: it is the only *ordinary-app* option that is both
event-driven (no polling, no foreground service) and able to block without a background
activity launch. The blocked screen is an accessibility overlay, so it needs no
`SYSTEM_ALERT_WINDOW`. According to the
[background-starts guide](https://developer.android.com/guide/components/activities/background-starts),
a system-bound accessibility service no longer grants background-activity-launch rights
to apps targeting Android 14+, so drawing an overlay is the reliable choice. Launching
an Activity would not be.

## 3. How the prototype works

```
Flutter UI ──MethodChannel "app_blocker/native"──▶ AppBlockerChannelHandler (Kotlin)
                                                     ├─ InstalledAppsProvider   (launcher apps + icons)
                                                     ├─ PermissionStatusChecker (a11y enabled / running)
                                                     └─ BlockingConfigStore     (SharedPreferences)
                                                                │ change listener
System ──binds──▶ AppBlockerAccessibilityService ◀──────────────┘
                    on blocked app's window event → BlockOverlay.show() + GLOBAL_ACTION_HOME
```

* **Persistence** is native SharedPreferences, so the service reads it while Flutter is
  not running. Config changes reach the running service instantly via a preference listener.
* **Privacy minimisation**: the service subscribes *only* to window events from blocked
  packages (`serviceInfo.packageNames`), and to no events while protection is off
  (verified: `dumpsys accessibility` shows `eventTypes=` empty when off).
  `canRetrieveWindowContent=false`, so it never reads screen content.
* **Package visibility**: a `<queries>` entry for MAIN/LAUNCHER intents is enough to list
  apps. `QUERY_ALL_PACKAGES` is not used.
* The blocked screen is **native** (not Flutter) because it must appear when the Flutter
  engine is not running.

## 4. Permissions required

| Permission | Needed? | Notes |
|---|---|---|
| Accessibility service (user enables in Settings) | **Yes** | Android shows "Allow … to have full control of your device?" |
| "Allow restricted settings" | Only on Android 13+, and only for sideloaded APKs | An extra setup step, not a requirement for blocking. Needed when the APK is installed from a browser or file manager, not an app store. Not needed for adb or Play installs, and does not exist on Android 12 and older. **Not tested** |
| Usage access / Display over other apps / notifications | No | |
| Manifest permissions | None added | |

## 5. Test results (emulator, Android 17 / API 37, debug build installed via adb)

Stand-in for Roblox: **Chrome** (`com.android.chrome`), because Roblox is not installed on
the emulator. Roblox's package name is `com.roblox.client`; the detection logic is
package-agnostic, but this must be confirmed on a real device.

| # | Scenario | Result | Evidence |
|---|---|---|---|
| 1 | App list loads with names + icons, Chrome selectable, save persists | ✅ Pass | screenshot; "1 selected" after reopen |
| 2 | Enable service through the in-app button → Settings → toggle | ✅ Pass | Service connected log |
| 3 | Enable protection, leave our app, open Chrome from launcher | ✅ **Blocked**: overlay shown, launcher resumed | logcat + `dumpsys` (top = launcher, 1 `ACCESSIBILITY_OVERLAY` window) |
| 4 | Re-open Chrome (existing task, as from Recents) | ✅ Blocked | logcat |
| 5 | Latency | Detected **~145 ms** after launch; Home sent at ~214 ms. The first Chrome frame rendered at ~164 ms, so at most a brief flash | `ActivityTaskManager` vs service timestamps |
| 6 | Our UI **not running** (process hosts only the service) + open Chrome via a web link | ✅ Blocked | `dumpsys activity processes`: no activities |
| 7 | App **update** (reinstall) | ✅ Service rebound automatically, config kept | logcat |
| 8 | **Reboot** | ✅ Service reconnected automatically after boot; Chrome blocked. No BOOT_COMPLETED receiver needed | logcat |
| 9 | Protection switched OFF in our UI | ✅ Chrome opens; service picked up change instantly | logcat |
| 10 | User **disables the accessibility service** | ❌ Protection gone immediately; Chrome opens. UI shows "ON but NOT ACTIVE" | logcat "Service destroyed" |
| 11 | User **force-stops** our app | ❌ Android **removes the service from the enabled list** (`enabled_accessibility_services` = null). Protection stays off until manually re-enabled | `settings get secure …` |
| 12 | "Close" on blocked screen | ✅ Overlay removed, user at home screen | `dumpsys window` |

Not tested: physical device, Roblox, OEM skins (Samsung/Xiaomi/etc.), sideloaded install
(restricted settings), split-screen / picture-in-picture / freeform windows, a release build.

## 6. Answers to the limitation questions

1. **Can an ordinary app reliably prevent another app from opening?** No, it cannot
   prevent the launch itself. It can only react afterwards (~150 ms) and cover it. Within
   that limit it worked in every launch path tested.
2. **Does it keep working in the background / with our app closed?** Yes. The system binds
   the service independently of our UI (tests 6–7).
3. **Device restart?** It keeps working; the system rebinds the service after boot (test 8).
   If the device has a lock-screen PIN, the service starts after the first unlock, because
   the app is not direct-boot aware. Before that point no apps can be used anyway.
4. **Can the user disable Accessibility?** Yes, in a few taps (test 10). A normal app cannot
   prevent this. Some parental-control apps also block the Settings screens, which needs
   `canRetrieveWindowContent` and is allowed by Play policy only for parental controls
   authorised by a guardian. It is still bypassable via safe mode, ADB, or the
   accessibility shortcut.
5. **Force-stop / uninstall?** Both are possible. Force-stop also *disables* the service
   (test 11). Uninstall works normally.
6. **Prevent uninstall with normal permissions?** No. The legacy Device Admin API only
   adds a "deactivate admin first" step, and its policies are largely deprecated.
   `DevicePolicyManager.setUninstallBlocked` requires Device/Profile Owner.
7. **Is Device Owner needed for strong protection?** Yes (see §7).
8. **Other limitations of this approach**
   * Safe mode disables all third-party apps, including this service.
   * Other user / guest profiles on the same device are not protected.
   * **Roblox in a web browser** (roblox.com) is not covered by an app block.
   * Small flash of the blocked app's first frame is possible.
   * OEM battery managers on some brands may kill or disable services. Untested.
   * Android shows a "full control of your device" warning when enabling the service.
   * Google Play: a non-disability app using the AccessibilityService API needs an
     in-app prominent disclosure + affirmative consent and a Play Console declaration
     ([policy](https://support.google.com/googleplay/android-developer/answer/10964491)).
     Must not set `isAccessibilityTool`. Advanced Protection mode
     ([help](https://support.google.com/android/answer/16339980)) restricts
     accessibility services to verified accessibility tools, so it would block this app.

## 7. Making protection hard to bypass

* **Device Owner DPC** (strongest, supported by official APIs): provision the child's
  device as managed (factory reset + QR, or `adb shell dpm set-device-owner` on a device
  with no accounts). Then:
  `setPackagesSuspended` (the app cannot start at all; no overlay race),
  `setUninstallBlocked` (for our app and Roblox),
  user restrictions `DISALLOW_APPS_CONTROL` (no force-stop / clear data),
  `DISALLOW_SAFE_BOOT`, `DISALLOW_ADD_USER`, `DISALLOW_FACTORY_RESET`, optionally
  `DISALLOW_INSTALL_APPS`. Trade-off: setup is a factory reset, which is heavy for consumers.
* **Ordinary app, harder to bypass** (keeps the current architecture): PIN-protect our UI and
  the protection switch; detect "service disabled" and notify the parent; block the
  Settings screens for our service (Play parental-control carve-out only); add a
  web-filter (VPN/DNS) for roblox.com. These raise effort but remain bypassable.

**Recommendation:** the current AccessibilityService design is a viable foundation for a
*self-control / light parental* product and is cleanly separated, so a Device Owner
enforcement backend could later replace `BlockOverlay` without touching the Flutter UI.
For a product that must withstand a motivated child, plan for Device Owner mode.

## 8. Testing on a physical device

1. Enable Developer options → USB debugging; connect the phone; `flutter devices`.
2. Install Roblox from the Play Store and sign in once so it is fully launchable.
3. `flutter run` (or `flutter install`). To test the realistic sideload path instead,
   copy `build/app/outputs/flutter-apk/app-debug.apk` to the phone and install it from
   the Files app; expect the "Restricted setting" dialog (Permissions → step 2).
4. In our app: Permissions → Open Accessibility settings → "App Blocker protection" → on.
5. Blocked applications → search "Roblox" → tick → SAVE → Enable protection.
6. Watch logs in a terminal: `adb logcat -s AppBlockerService BlockOverlay`.
7. Scenarios, recording pass/fail and any flash of Roblox:
   * Home → tap Roblox icon → expect "App blocked" screen and the home screen behind it.
   * Open Roblox from Recents, a notification, and a `roblox.com` link (Roblox app links).
   * Swipe our app away from Recents → open Roblox again.
   * Restart the phone, unlock → open Roblox.
   * Settings → Apps → App Blocker → Force stop → open Roblox (expect: not blocked, and the
     service shows Off in Accessibility settings).
   * Disable the service in Accessibility settings → open Roblox (expect: not blocked;
     our home screen shows "ON but NOT ACTIVE").
   * Leave the phone overnight / with battery saver on → open Roblox (OEM-kill check).
8. "Blocks recorded" on our home screen counts blocks made by the native service.
