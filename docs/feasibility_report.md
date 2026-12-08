# Android App Blocker – Feasibility Report

Status: prototype implemented and tested on an **Android 17 (API 37) emulator**, Dec 2026.
Supported range: **Android 7.0 (API 24, Flutter's default minSdk) to 17**. Only Android 17
has been tested so far.
It has **not** been tested on a physical device or with Roblox itself (see §5).

## 1. Verdict

**Feasible, with soft enforcement only.** An ordinary Android app *can* detect that a
selected app was opened and cover it with a blocked screen within ~150 ms, and this works
with our UI closed and after a reboot. Without Strict mode, a user can switch it off in a
few taps: disabling the accessibility service, or a single "Force stop" of our app, removes
protection completely. **Strict mode** (§9) closes those on-phone routes (Settings, App
info / Force stop, uninstall dialog) behind a parent PIN. Safe mode, a computer with USB
debugging, or a factory reset still get around it. Making it truly hard to bypass requires
Android's **Device Owner (managed device)** mode, which is a different product setup (§7).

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
| Usage access (user enables in Settings) | Only for **daily time limits** (section 10) | Also lets an app that is open when its allowed time ends be closed. Without it, apps with a limit stay blocked (fails closed) |
| Display over other apps / notifications | No | |
| Manifest permissions | `USE_BIOMETRIC` (normal, PIN recovery), `PACKAGE_USAGE_STATS` (only lists the app under Usage access) | |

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
4. **Can the user disable Accessibility?** Yes, in a few taps (test 10), unless **Strict
   mode** is on (§9). Strict mode blocks the Settings screens, which Play policy allows
   only for parental controls authorised by a guardian. It is still bypassable via safe
   mode or ADB.
5. **Force-stop / uninstall?** Without Strict mode both are possible. Force-stop also
   *disables* the service (test 11), and uninstall works normally. With Strict mode, the
   App info (Force stop) page and the uninstall dialog are blocked on the phone (§9).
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
* **Ordinary app, harder to bypass** (keeps the current architecture): PIN-protected
  Strict mode that blocks Settings and uninstalling (**implemented, §9**). Not yet done:
  notifying the parent when protection stops (needs a backend), and a web filter
  (VPN/DNS) for roblox.com. These raise effort but remain bypassable.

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
9. Strict mode: turn it on (create a PIN), then try Settings, the long-press menu's
   App info and Uninstall, and Settings → Apps → App Blocker → Force stop. All should show
   "Locked by Strict mode". Phone makers customise Settings, so on Samsung/Xiaomi also try
   the Accessibility page and any "App management" screens, and note any that open.

## 9. Strict mode (added after the first prototype)

Strict mode answers "how do existing blockers stop uninstalling?". Popular blockers
(e.g. AppBlock's Strict Mode with "Block device settings" / "Disable uninstalling")
use the same accessibility service to block the system screens a user would use to
remove protection, and unlock with a PIN or similar condition.

**What it does while on**
* Blocks every window of the apps that host Settings, Accessibility settings, our App
  info page (with its Force stop button) and the uninstall dialog. These are resolved
  from intents at runtime (`StrictModeTargets`), so OEM package names are handled. On
  the emulator: `com.android.settings` and `com.google.android.packageinstaller`.
* Also blocks **every app with an icon that can uninstall apps by itself**, meaning it
  holds the system-only `DELETE_PACKAGES` permission (e.g. Play Store "Manage apps",
  OPPO App Market). These never show Android's uninstall dialog. Side effect: the Play
  Store is unavailable while Strict mode is on.
* **Guards the launcher.** Some launchers (found on a OnePlus CPH2699, ColorOS, Android
  16) uninstall apps themselves from the icon's long-press menu. The phone's log showed
  `uninstallSource = com.android.launcher`, and the standard dialog never appeared. The
  launcher can't be blocked because it is the home screen, so the service listens for
  `TYPE_VIEW_LONG_CLICKED` events from launchers. When the long-pressed item's label is
  "App Blocker", it covers the screen and closes the menu (Back + Home) before
  "Uninstall" or "App info" can be tapped. Long-pressing other apps is unaffected.
* Locks our own controls: the protection switch and blocked-apps list are disabled in the
  UI **and rejected natively** (`STRICT_MODE_ACTIVE`).
* Turning it off needs the parent PIN, which is stored as a salted PBKDF2 hash. After 5 wrong
  attempts there is a 60-second lockout.
* It can only be enabled while the accessibility service is running, so it never gives a
  false sense of safety.
* No extra permissions. The service still reads only package names, never screen content.

**Emulator test results (Android 17)**

| Attempt while Strict mode is on | Result |
|---|---|
| Open Settings / Accessibility settings | ✅ Blocked ("Locked by Strict mode") |
| App info for our app (Force stop) via intent **and** via the launcher's long-press "App info" | ✅ Blocked |
| Uninstall dialog (`ACTION_DELETE`, what the Pixel launcher sends) | ✅ Blocked |
| Pixel launcher: long-press our icon / drag it onto "Uninstall" | ✅ Menu closed and drag cancelled at the long-press; app stays installed |
| **OnePlus CPH2699 (Android 16)**, before the launcher guard: long-press → Uninstall | ❌ **Uninstalled** by the launcher itself (found by a user test) |
| **OnePlus CPH2699**, with the launcher guard: long-press our icon | ✅ Menu closed and "Locked by Strict mode" shown (2/2 attempts); app stays installed |
| **OnePlus**: Phone Manager → app uninstall screen, before the fix | ❌ **Uninstalled.** Phone Manager has no uninstall permission itself; the removal was done by a system process (`uninstallSource = com.android.keychain`) |
| **OnePlus**: Phone Manager → app uninstall screen, with the "uninstall screen" rule | ✅ Blocked (`...clear.appuninstall.AppCleanMainActivity`) |
| OnePlus: Play Store / App Market | Both are on the blocked list (`DELETE_PACKAGES` rule). App Market closed about 3 s after opening, which looks like the block, but neither has a confirmed log yet |
| Change protection / blocked list in our app | ✅ Locked in UI and natively |
| Wrong PIN; 5 wrong PINs | ✅ Rejected with attempts left; then 60 s lockout |
| Correct PIN | ✅ Unlocks; Settings opens again; Chrome still blocked |
| Reboot / app update | ✅ Strict mode still active afterwards |
| Launcher long-press **"Pause app"** (Digital Wellbeing) | ⚠️ Not blocked, but harmless: our package is suspended, yet the service **kept blocking** Chrome and Settings. It only stops our UI from opening until "Unpause app" |
| Safe mode | Not tested (power menu not reachable on this image). Documented Android behaviour: third-party apps do not run in safe mode, so protection is off there |

**Still bypassable (cannot be fixed by a normal app)**
* Safe mode, a computer with USB debugging (`adb`), factory reset.
* **Uninstall screens in system "manager/cleaner" apps.** These have no detectable
  permission because a system process does the removal. Strict mode catches them by
  the screen's class name containing "uninstall". This works for OnePlus Phone
  Manager, but a brand that names its screen differently would get through. To do
  this, Strict mode receives window events (package + class name, no content) from all
  apps. Each brand needs its own test pass, and every new route found so far needed a
  new rule. That whack-a-mole is the core limitation of the ordinary-app approach.
* The launcher guard relies on the launcher reporting long-presses to accessibility
  services with the icon's label. Both launchers tested do this, but a launcher that
  doesn't would reopen the gap.
* **Side effect:** the whole Settings app is unavailable while Strict mode is on (Wi-Fi
  details, Bluetooth pairing dialogs, etc.). Quick Settings toggles still work. A
  production version could instead block only our own pages, but that needs
  `canRetrieveWindowContent` (reading screen content) and more Play disclosure.
* **Forgotten PIN:** see "PIN recovery" below.

### PIN recovery (phone screen lock + waiting period)

* Strict mode can only be turned on when the phone has a **screen lock** (PIN, pattern
  or password). Without one, the card shows "Set up screen lock", which opens Android's
  "Choose screen lock" screen. The lock cannot be removed later, because Settings is
  blocked while Strict mode is on.
* **Forgot PIN?** → the phone's screen-lock check (Android 11+: system `BiometricPrompt`
  with **device credential only**, so a child's enrolled fingerprint can't pass;
  Android 7–10: the KeyguardManager confirmation screen) → a **24-hour countdown**
  appears on the Strict mode card. Anyone can cancel it, and the correct parent PIN
  also cancels it.
* After the wait: **Reset PIN now** → screen lock again → Strict mode turns off, and a
  new PIN is set the next time it is turned on.
* **Why the wait:** on a child's phone the child usually knows the screen lock. The
  delay makes it useless as a quick bypass, and a parent sees the pending reset.
  Moving the clock forward is not possible, because date & time live in the blocked
  Settings app.
* While the screen-lock check is open, Strict mode lets exactly that screen through
  (class names like `ConfirmLockPassword`), because on some versions it is part of
  Settings. Everything else in Settings stays blocked.
* The wait is **24 hours in every build**. (The emulator test below ran with a temporary
  2-minute wait in debug builds, which has since been removed.)
* Without a backend the PIN is still unrecoverable if **both** the parent PIN and the
  screen lock are forgotten (then: factory reset).

**Emulator test (Android 17), all passed:** screen-lock check shown as the system
`BiometricPrompt` window and not blocked by Strict mode · countdown started ("Available
in 2 min") · Settings still blocked during the wait (exception closed again) · wrong
screen-lock code + Back: Strict mode stays on, "Authentication canceled" shown · after
the wait, correct screen lock → Strict mode off, pending reset cleared · no screen lock
→ "Set up screen lock" opens `ChooseLockGeneric`. Not yet tested on the OnePlus.

Bug found and fixed during this test: the Home screen's refresh-on-resume cleared error
messages arriving as the app returned from a system prompt. Background refreshes no
longer clear errors.
* Google Play: blocking the uninstall / disable screens is only permitted for parental
  controls authorised by a guardian, with prominent disclosure and consent.

## 10. Schedules and daily time limits (Android)

Each selected app has a rule (Home → **Schedules & time limits** → tap the app):

* **Always blocked** (the default, and the behaviour before this feature), or
* **Allowed at set times**: on chosen days (e.g. only Monday, or weekends), optionally
  only between two times (e.g. 15:00–18:00), and optionally with a **daily time limit**
  (15 min … 4 h, e.g. 1 h a day of Roblox). The limit can be the same every day or
  **different per weekday** (e.g. 1 h on school days, 3 h on weekends). Outside that,
  the app is blocked.
* **5-minute warning:** a banner at the top of the screen ("Roblox closes in 5 min.
  Today's time limit is almost used up." / "Allowed until 18:00.") appears 5 minutes
  before an open app is closed, or straight away if it is opened with less time left.
  It is an accessibility overlay that lets all touches through and hides itself after
  8 seconds. It needs no extra permission. It is not shown at midnight when the next day
  simply continues.

How it works (`schedule/` in the Kotlin code):

* `AppRule` is stored as JSON in the same SharedPreferences as the rest of the config,
  so the service sees changes instantly. Rules of apps that are unselected are dropped.
* `RuleEvaluator` decides "allowed until time X" or "blocked, because …", in local time.
  The blocked screen names the reason: *Not allowed right now* (with the allowed days
  and hours and "Available again tomorrow at 15:00") or *Time's up for today*.
* **Time used today** comes from Android's own usage history (`UsageStatsManager`,
  activity resumed/paused events since local midnight). The system records it even
  while our app is closed and across reboots. It requires **Usage access**.
* **Closing an app that is already open:** when an allowed app opens, the service sets a
  timer for the moment its time can run out (end of the allowed hours, or now + the time
  left today). When it fires, the service asks the usage history which app is in front
  and blocks it if needed. Unlocking the phone triggers the same check, because timers
  can be delayed while the phone sleeps.
* Without Usage access: schedules still work when an app is **opened**, but an app that
  is already open is not closed when its hours end, and apps with a daily limit are
  **blocked** (a limit that can't be measured must not mean "unlimited").
* Strict mode locks editing (viewing today's usage still works). Usage access is
  inside Settings, which Strict mode blocks, so a child can't revoke it.

**Emulator test (Android 17), rules set through the app's UI, all passed:**

* Allowed hours: Chrome allowed "every day, 15:00–16:49" and opened at 16:46. It stayed
  usable, and at **16:49:00.5** the timer closed it while it was open, showing "Not
  allowed right now · Allowed every day, 15:00–16:49. Available again tomorrow at 15:00."
* Daily limit: "every day, max 15 min". The list showed "Used today: 3 min of 1 h"
  (matching the earlier test). Chrome was then used in three sessions with breaks on the
  home screen and in another app. It was closed at **17:03:12** with "Time's up for
  today · The daily limit of 15 min is used up. Available again tomorrow." Breaks were
  not counted (≈13 min of wall-clock time in that period, ≈11.6 min in Chrome).
  Reopening Chrome was blocked immediately.
* Per-day limit + warning: 15 min every day except **30 min on Tuesday** (test day).
  Chrome had already used its 15 min, so it was allowed for 15 more. Opened at 17:59:28;
  the banner "Chrome closes in 5 min. Today's time limit is almost used up." appeared
  at **18:09:27** over the running app, and Chrome was closed at **18:14:27**. A rule
  saved in the older one-limit format loaded as "max 15 min a day".
* Saved rules reload correctly in the editor. Not yet tested: phone reboot, Strict mode
  with rules, "Usage access off", a real phone (OnePlus).

Limitations:

* Changing the phone's clock or time zone moves the schedule. Strict mode prevents it,
  because date & time settings are inside Settings.
* Split screen / picture-in-picture (not tested): time counts while the app is visible
  and active, but when time runs out only the most recently opened app is checked. A
  limited app kept open beside another app is blocked the next time it is opened.
* One time window per day (the same hours on every allowed day).
* Without Usage access the warning only appears when an app is opened with less than
  5 minutes left, not while it is already open.

Planned (not built yet): weekly usage report (the usage history already has the data),
bonus time via the parent PIN, a temporary parent unlock instead of turning Strict mode
off, bedtime for the whole phone, a shared limit for a group of apps.
* iOS: not built. It needs Apple's DeviceActivity framework and a separate app extension
  (a Mac is needed to create it).
