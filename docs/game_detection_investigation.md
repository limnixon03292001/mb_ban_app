# Automatic game detection – technical investigation

Status: investigation only, nothing implemented yet. Researched 2026-12-09 against the
official Android, Google Play and Apple documentation (sources at the end). Items marked
**verify** are not confirmed by documentation and must be measured on real devices.

Detecting a game and blocking a game are separate questions, and each is answered
separately below.

## 1. Summary

| | Android | iOS |
|---|---|---|
| **Detect installed apps** | **Yes.** Already working in this prototype: `<queries>` for MAIN/LAUNCHER intents, no special permission | **No.** No API lists installed apps. Only the parent can pick apps in Apple's picker, and the app receives opaque tokens |
| **Know which apps are games** | **Partly.** `ApplicationInfo.category == CATEGORY_GAME`, but only if the developer declared it. Coverage must be measured (**verify**) | **Only through the picker.** The parent can tick the whole "Games" category. The app never learns which apps are inside it |
| **Recognize *children's* games** | **Yes**, by matching package names against our own curated catalog | **No** programmatic matching. The catalog can only be shown as text hints ("look for Roblox, Minecraft…") |
| **Block selected games** | **Yes.** Already working and tested: accessibility service + overlay. "Soft" enforcement (see feasibility report) | **Yes.** ManagedSettings shield for chosen apps or the whole Games category. Needs Apple's Family Controls entitlement. Code written, not yet compiled |
| **Block games installed later** | Possible (opt-in): check category/catalog when a new app is opened | Yes, if the parent shields the Games category (**verify** that new installs are covered) |

**Recommendation:** a **curated catalog matched on-device by package name, plus
Android's own game category as a fallback** is practical, cheap and Play-compliant on
Android. It needs no new permissions and no server for v1. On iOS, skip
"detection" and instead guide the parent through Apple's picker (with "Games" as a
category option).

## 2. Android feasibility

### 2.1 Listing installed apps (detection, step 1)

* Since Android 11 (API 30), the list of installed apps is **filtered by default** for
  apps targeting API 30+. `getInstalledApplications()`, `queryIntentActivities()` and
  similar calls only return "visible" packages.
* The documented alternative to broad visibility is a **`<queries>` element** in the
  manifest (by package name, intent signature or provider authority).
* This prototype already declares `<queries>` for **`ACTION_MAIN` +
  `CATEGORY_LAUNCHER`** (the intent the home screen uses to build its app list). This
  returns every app that has a launcher icon. Every playable game has one. Tested on the
  Android 17 emulator and on a OnePlus (Android 16): Roblox and all user apps were
  listed.
* Not visible this way: apps with no launcher icon (services, some system components).
  For game detection and blocking these don't matter, because a child can't open them
  from the home screen either.

**Conclusion:** no extra permission is needed to discover games.

### 2.2 `QUERY_ALL_PACKAGES`: technically possible, policy-wise a bad idea

* Technically: adding the permission returns all packages.
* Google Play: the installed-app inventory is treated as *personal and sensitive
  information*. The permission is only allowed when the app's core purpose "requires
  broad visibility into installed apps". Permitted examples are **device search,
  antivirus apps, file managers and browsers**. Parental control is **not** listed. It is
  explicitly invalid "when the required task can be done with a less broad
  app-visibility method". A Permissions Declaration Form is required. Misuse can lead to
  removal or account termination.
* Because the launcher `<queries>` approach already covers every openable game, we
  could not justify `QUERY_ALL_PACKAGES`. **Don't request it.**

### 2.3 Knowing whether an app is a game

* **`ApplicationInfo.category`** (API 26+, Android 8.0+). `CATEGORY_GAME` (value 0) means
  "primarily games". It comes from the app's manifest attribute
  `android:appCategory="game"`. If the manifest doesn't set one, the value "may have been
  provided by the installer" (via `PackageInstaller.SessionParams.setApplicationCategoryHint`).
  Whether the Play Store passes such a hint is **not documented** (**verify**).
* Legacy: `android:isGame` / `ApplicationInfo.FLAG_IS_GAME`, deprecated since API 26 but
  still set by older games (Android TV's checklist still asks for it). Check both.
* Flutter cannot read this directly. It's ~5 lines in our existing Kotlin
  `InstalledAppsProvider` (add `category` to the map we already return). No plugin
  needed.
* **Reliability:** it's a developer-declared flag, not the Play Store category. Unity
  enables it by default for new projects, so many Unity games will report it. Games
  built with other engines or older toolchains may report `CATEGORY_UNDEFINED` (-1).
  There is no public data on coverage. **Measure it** on the OnePlus with Roblox,
  Minecraft, Brawl Stars, Mobile Legends etc. before relying on it.
* **Measured on the OnePlus (ColorOS, Android 16), 2026-12-09:** 115 launchable apps;
  7 declare themselves a game. 4 are real games (Clash of Clans, Clash Royale, Wild Rift,
  Pocket Chess). **3 are false positives**: a game's companion app (Riot Mobile), an
  astronomy app and a music-instrument app. **Missed:** three casino-style game apps
  installed from the OPPO App Market declare nothing. Roblox and Minecraft were not
  installed, so they are still unverified. **Conclusion:** the flag is a useful hint but
  noisy. Show flagged apps as "Possibly games" for the parent to confirm, and rely on
  the catalog for the important titles.
* If an app has no category, it is simply "not known to be a game". It still appears
  under "Other apps", where the parent can select it manually as today.
* The **Play Store category** (what the store page shows) is **not available** on the
  device. Google offers no public API to look up another developer's app category. The
  Play Developer API only covers your own apps, and scraping the store violates Google's
  terms.
* Also available, if useful: `PackageManager.getInstallSourceInfo()` (API 30+) tells
  whether an app came from Google Play, another store, or a sideload.

### 2.4 Recognizing children's games: our own catalog

* Package names are stable, unique identifiers (they are the `id=` in Play URLs and
  cannot change for a published app). Examples to verify against Play before shipping:
  `com.roblox.client` (Roblox, confirmed on the OnePlus), `com.mojang.minecraftpe`
  (Minecraft), `com.supercell.brawlstars` (Brawl Stars), `com.innersloth.spacemafia`
  (Among Us), `com.kiloo.subwaysurf` (Subway Surfers), `com.mobile.legends` (Mobile
  Legends).
* Catalog entry (shared JSON, one per game):
  `id, name, androidPackages[], iosBundleIds[] (informational), tags (e.g. "popular with kids", "online chat"), minAgeNote, addedAt`.
  Icons don't need to be stored: on Android the real icon comes from the device.
* Matching happens **on the device**. The installed-app list never leaves the phone,
  which keeps us clear of Play's user-data rules and needs no backend.
* Keeping it current:
  1. **v1:** a bundled JSON asset (30–50 games), updated with each app release. Curated
     by hand from public sources (Play top charts in family/kids categories, Common
     Sense Media, parent requests). Review quarterly.
  2. **Later:** the same JSON hosted as a static file (CDN / GitHub Pages / Firebase
     Hosting), versioned, downloaded and cached by the app, with the bundled copy as
     fallback. Still no backend logic, and no user data is sent.
  3. Optional: paid app-intelligence APIs (e.g. AppTweak, Sensor Tower) could feed
     trending games into the curation. Not needed now.
* "Did you mean" for unknown games: Android's `CATEGORY_GAME` catches games that aren't
  in the catalog yet. The parent sees them as "Other games".

### 2.5 Blocking (separate from detection)

Already implemented and tested (see `feasibility_report.md`): an AccessibilityService
detects the game opening and covers it, plus schedules, daily limits, the 5-minute
warning and Strict mode. Detection only changes **which apps the parent is offered**,
not how blocking works. Optional extension: **"Also block games installed later"**.
The service would check `category == GAME` or a catalog match when an unknown app is
opened, and block it until a parent decides. The running service can also listen for
new installs (`ACTION_PACKAGE_ADDED`, registered at runtime) to tell the parent.

Play policy items that apply to **blocking/monitoring**, not to detection:
* AccessibilityService use by a non-accessibility tool needs a Play declaration and
  prominent disclosure. Blocking uninstall/settings is only acceptable for parental
  controls authorized by a guardian (already noted in the feasibility report).
* Google Play's **Stalkerware / `isMonitoringTool`** policy: apps built and marketed for
  parents monitoring children must declare `android:isMonitoringTool="child_monitoring"`
  and meet its requirements (e.g. disclosure in the listing; the policy text also
  mentions a persistent notification and a unique icon). Whether a blocker that never
  sends data off the device counts as a "monitoring" app needs a careful read before
  release (**verify**).

## 3. iOS feasibility

### 3.1 Detection: not possible

* There is **no API to list installed apps**. Screen Time APIs are built so the app
  doesn't learn what is installed or chosen. `FamilyActivityPicker` is "a view in which
  users specify applications, web domains, and categories **without revealing their
  choices to the app**".
* The picker returns a `FamilyActivitySelection` with **opaque tokens**
  (`applicationTokens`, `categoryTokens`, `webDomainTokens`). The app can display
  them (Apple's `Label(token)` view shows the name and icon) but can't read bundle IDs
  or match them against a catalog. This is privacy by design, so it won't be worked
  around.
* Tokens can't be created in code, so we also can't pre-select "Roblox" or the "Games"
  category for the parent. Every selection must come from the picker.
* `DeviceActivityReport` (iOS 16+) can show usage per app or category inside our app.
  It runs in a sandboxed extension that "prevents your extension from making network
  requests or moving sensitive content outside the extension's address space". It can
  **show** a parent which games are used, but our code can't use that information.

### 3.2 Categories: yes, through the picker

* The picker lets the parent tick whole categories (e.g. **Games**).
  `FamilyActivitySelection(includeEntireCategory: true)` includes the apps of selected
  categories.
* Blocking: `ManagedSettingsStore.shield.applicationCategories =
  .specific(categoryTokens)` shields every app in the category. `.all(except:)` shields
  everything except chosen apps (developers report quirks here).
* Apple's category comes from the App Store, so it's more reliable than Android's
  developer flag.
* Whether apps installed **after** the selection are covered by a category shield isn't
  stated in the docs (**verify**; widely expected, since tokens refer to the category).

### 3.3 Blocking on iOS (separate from detection)

* Works via ManagedSettings shields (written in this repo, not yet compiled).
* Requires the **Family Controls entitlement**. The development version is available to
  everyone, but the **distribution** version needs Apple's approval (can take weeks).
  Request it early.
* `.child` authorization: the device must use a child's Apple Account in the parent's
  Family Sharing group. The parent approves, and the child then can't revoke access or
  delete the app. `.individual` (iOS 16+) is self-control and doesn't fit this product.
* Stronger than Android: the system enforces it, the child can't bypass it, and categories
  are available. Weaker: no discovery, no catalog matching, and no custom game list from us.

## 4. Is a curated game database practical?

**Yes, with the right scope.**
* Android: a small curated catalog plus `CATEGORY_GAME` covers the important cases.
  Popular children's games are a short, slowly changing list. The catalog identifies
  them exactly, and the category catches the long tail.
* iOS: the catalog can't be matched, but it is still useful as content ("Popular with
  kids: Roblox, Minecraft…", age notes, risks such as online chat) shown next to the picker.
* Keep it as one platform-neutral JSON file. Don't build a server or admin tool until the
  bundled file becomes a bottleneck.

## 5. Recommended architecture

Builds on the current feature-first structure (`lib/features/...`, one method channel,
`NativeBridge`, repositories, `ChangeNotifier` controllers).

```
lib/features/app_discovery/
  domain/
    discovered_app.dart        id, label, icon, isGame, gameSource (catalog | systemCategory | none), catalogEntry?
    game_catalog_entry.dart    one catalog game (platform-neutral)
    game_matcher.dart          pure Dart: installed apps + catalog → known games / other games / other apps
  data/
    game_catalog_repository.dart   loads assets/game_catalog.json (later: cached remote copy)
    app_discovery_repository.dart  asks native for installed apps (Android); reports "unsupported" on iOS
  presentation/
    discovery_screen.dart       Android: detected games to choose from; iOS: picker guidance
    discovery_controller.dart
assets/game_catalog.json

android/.../apps/InstalledAppsProvider.kt  + "category", "installerPackage" in each app map
ios/...                                    no discovery code; existing AppPickerPresenter (FamilyActivityPicker)
```

* **Shared Dart:** the catalog, the matcher, the UI flow and the "selected games"
  state. The matcher is pure Dart, so it's unit-testable without a device.
* **Android Kotlin:** only raw facts (package, label, icon, category, installer). No
  game logic in Kotlin, so the logic lives in one place. The blocking engine stays as it is.
* **iOS Swift:** the picker + shield as today. Discovery reports "unsupported" and the
  UI shows the guided-picker variant. Same screens, two variants behind `isIOS`.
* Later features (weekly report, remote catalog, bonus time) plug in as new feature
  folders or new repository methods. Nothing here needs restructuring.

## 6. Recommended user experience

Android:
1. Install → permissions (accessibility, usage access): as today.
2. **"We found 4 games on this device"**: sections
   * *Popular games* (catalog matches, with notes such as "online chat"),
   * *Other games* (Android's game category),
   * *Other apps* (collapsed; searchable full list, the current screen).
   Nothing is pre-selected. A **"Select all games"** button is offered, but the
   parent decides.
3. Parent ticks games → each game gets "Always blocked" or a schedule/limit (existing
   rule editor).
4. Protection on (+ optional Strict mode).
5. Optional toggle: **"Also block games installed later"** (asks the parent first).

iOS:
1. Screen Time permission (parent approves).
2. Guidance screen: "Tick **Games** to block all games, including new ones, or pick
   single games. Popular with kids: Roblox, Minecraft, Brawl Stars…", then the
   **FamilyActivityPicker**.
3. Protection on.

## 7. Implementation plan (Android first)

1. **Spike: done 2026-12-09** (native list now reports `declaresGame` and
   `installerPackage`; results in 2.3). Remaining: check Roblox/Minecraft once installed.
   Original plan: add `category` + installer to the native app list.
   Log what Roblox, Minecraft, Brawl Stars, Mobile Legends, Among Us, Subway Surfers
   and a few non-games report on the **OnePlus**. This tells us how much the catalog must
   carry versus the system category.
2. **Catalog v1 + games in the app list: done 2026-12-09.** `assets/game_catalog.json`
   (39 games, to verify against Play before release), `lib/features/games/`, and the
   "Select apps" screen grouped into Popular games / Possibly games / Other apps with
   "N games found" and "Select all games". Checked on the OnePlus.
   Original plan: **Catalog v1, ~1 day:** `assets/game_catalog.json` with 30–50 verified package names.
   `GameCatalogRepository` + `GameMatcher` with unit tests.
3. **Discovery screen, ~1–2 days:** detected games / other games / other apps,
   "Select all games", hand-off to the existing selection and rule editor. Use it in
   onboarding and keep "Blocked applications" for later changes.
4. **Optional, ~1 day:** "Also block games installed later" in the accessibility service
   (+ notify the parent on install).
5. **Before Play release:** review the AccessibilityService declaration and the
   `isMonitoringTool` / Stalkerware policy. Do **not** add `QUERY_ALL_PACKAGES`.
6. **iOS (needs a Mac):** guidance screen + picker + Games-category shield. Request the
   Family Controls distribution entitlement early.
7. **Later:** remote catalog file, weekly usage report (planned).

## Sources

* [ApplicationInfo (category, CATEGORY_GAME, FLAG_IS_GAME)](https://developer.android.com/reference/kotlin/android/content/pm/ApplicationInfo)
* [`<application>` manifest element (appCategory, isGame)](https://developer.android.com/guide/topics/manifest/application-element)
* [Game Mode API (declaring an app as a game)](https://developer.android.com/games/optimize/adpf/gamemode/gamemode-api)
* [Unity: PlayerSettings.Android.appCategory](https://docs.unity3d.com/ScriptReference/PlayerSettings.Android-appCategory.html)
* [Package visibility filtering on Android](https://developer.android.com/training/package-visibility)
* [Declare package visibility needs (`<queries>`)](https://developer.android.com/training/package-visibility/declaring)
* [Play policy: QUERY_ALL_PACKAGES](https://support.google.com/googleplay/android-developer/answer/10158779?hl=en)
* [Play policy: permissions and APIs that access sensitive information](https://support.google.com/googleplay/android-developer/answer/16558241?hl=en)
* [Play policy: use of the isMonitoringTool flag](https://support.google.com/googleplay/android-developer/answer/12955211?hl=en)
* [Play Console: choose a category for your app or game](https://support.google.com/googleplay/android-developer/answer/113475)
* [FamilyActivitySelection](https://developer.apple.com/documentation/familycontrols/familyactivityselection)
* [FamilyActivityPicker](https://developer.apple.com/documentation/familycontrols/familyactivitypicker)
* [ShieldSettings / ActivityCategoryPolicy](https://developer.apple.com/documentation/managedsettings/shieldsettings)
* [AuthorizationCenter](https://developer.apple.com/documentation/familycontrols/authorizationcenter)
* [DeviceActivity / DeviceActivityReport](https://developer.apple.com/documentation/deviceactivity)
* Apple Developer Forums on category shielding (community reports, not documentation):
  [thread 710346](https://developer.apple.com/forums/thread/710346),
  [thread 750988](https://developer.apple.com/forums/thread/750988)
