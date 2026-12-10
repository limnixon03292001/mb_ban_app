import 'package:app_1_ban_app/app/app.dart';
import 'package:app_1_ban_app/app/app_dependencies.dart';
import 'package:app_1_ban_app/core/platform/native_bridge.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

/// A valid 1×1 transparent PNG, used as the app icon in the mock app list.
final transparentPng = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

void main() {
  const channel = MethodChannel(NativeBridge.channelName);
  late Map<String, Object?> config;
  late bool accessibilityEnabled;
  String? storedPin;
  late bool screenTimeAuthorized;
  late Map<String, Object?> appRules;
  late bool usageAccessGranted;
  late bool notificationsAllowed;
  late List<String> openedSettings;
  late Map<Object?, Object?>? trialReminder;
  late FakeSubscriptionService subscriptions;
  late FakeAuthService auth;
  late FakeTrialService trials;

  setUp(() {
    storedPin = null;
    screenTimeAuthorized = false;
    appRules = {};
    usageAccessGranted = false;
    notificationsAllowed = true;
    openedSettings = [];
    trialReminder = null;
    // Most tests are about features, not the paywall: start with Premium.
    subscriptions = FakeSubscriptionService(premium: true);
    auth = FakeAuthService();
    trials = FakeTrialService();
    config = {
      'protectionEnabled': false,
      'onboardingCompleted': true,
      'blockedPackages': <String>['com.roblox.client'],
      'blockCount': 3,
      'lastBlockedPackage': 'com.roblox.client',
      'lastBlockedAtMillis': DateTime(
        2026,
        12,
        8,
        10,
        30,
      ).millisecondsSinceEpoch,
    };
    accessibilityEnabled = true;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'getBlockingConfig':
              return config;
            case 'setProtectionEnabled':
              config = {
                ...config,
                'protectionEnabled': call.arguments['enabled'],
              };
              return config;
            case 'getPermissionStatus':
              // The iOS native side reports Screen Time access instead.
              if (debugDefaultTargetPlatformOverride == TargetPlatform.iOS) {
                return {'screenTimeAuthorized': screenTimeAuthorized};
              }
              return {
                'accessibilityServiceEnabled': accessibilityEnabled,
                'accessibilityServiceRunning': accessibilityEnabled,
                'usageAccessGranted': usageAccessGranted,
                'notificationsAllowed': notificationsAllowed,
              };
            case 'requestScreenTimeAccess':
              screenTimeAuthorized = true;
              return {'screenTimeAuthorized': true};
            case 'getInstalledApps':
              return [
                for (final (pkg, label, game) in [
                  ('com.roblox.client', 'Roblox', false),
                  ('com.example.chess', 'Pocket Chess', true),
                  ('com.example.calculator', 'Calculator', false),
                ])
                  {
                    'packageName': pkg,
                    'label': label,
                    'icon': transparentPng,
                    'isSystemApp': false,
                    'declaresGame': game,
                  },
              ];
            case 'openAccessibilitySettings' ||
                'openUsageAccessSettings' ||
                'openAppDetailsSettings' ||
                'requestNotifications' ||
                'openUrl':
              openedSettings.add(call.method);
              return null;
            case 'setTrialReminder':
              trialReminder = call.arguments as Map<Object?, Object?>;
              return null;
            case 'setTrialEndsAt':
              config = {
                ...config,
                'trialEndsAtMillis': call.arguments['endsAtMillis'],
              };
              return config;
            case 'setPremiumActive':
              config = {...config, 'premiumActive': call.arguments['active']};
              return config;
            case 'setOnboardingCompleted':
              config = {
                ...config,
                'onboardingCompleted': call.arguments['completed'],
              };
              return config;
            case 'allowGameSuggestion':
              config = {
                ...config,
                'allowedGameSuggestions': [
                  ...(config['allowedGameSuggestions'] as List? ?? []),
                  call.arguments['packageName'],
                ],
              };
              return config;
            case 'setBlockedPackages':
              config = {
                ...config,
                'blockedPackages': call.arguments['packages'],
              };
              return config;
            case 'getAppRules':
              return {
                'usageAccessGranted': usageAccessGranted,
                'apps': [
                  for (final pkg
                      in (config['blockedPackages'] as List).cast<String>())
                    {
                      'packageName': pkg,
                      'label': 'Roblox',
                      'icon': null,
                      'isSystemApp': false,
                      'rule': appRules[pkg] ?? {'allowedDays': <int>[]},
                      'usedTodayMillis': usageAccessGranted
                          ? const Duration(minutes: 25).inMilliseconds
                          : null,
                    },
                ],
              };
            case 'setAppRule':
              appRules[call.arguments['packageName'] as String] =
                  call.arguments['rule'];
              config = {...config, 'scheduledAppCount': appRules.length};
              return config;
            case 'pickApps':
              config = {...config, 'blockedAppCount': 2};
              return config;
            case 'enableStrictMode':
              storedPin = call.arguments['pin'] as String;
              config = {
                ...config,
                'strictModeEnabled': true,
                'protectionEnabled': true,
                'pinOwnerEmail': call.arguments['ownerEmail'],
              };
              return config;
            case 'resetParentPin':
              storedPin = call.arguments['pin'] as String;
              return config;
            case 'verifyParentPin':
              if (call.arguments['pin'] != storedPin) {
                throw PlatformException(
                  code: 'WRONG_PIN',
                  message: 'Wrong PIN. 4 attempt(s) left.',
                );
              }
              return config;
            case 'disableStrictMode':
              if (call.arguments['pin'] != storedPin) {
                throw PlatformException(
                  code: 'WRONG_PIN',
                  message: 'Wrong PIN. 4 attempt(s) left.',
                );
              }
              config = {...config, 'strictModeEnabled': false};
              return config;
          }
          throw PlatformException(code: 'UNEXPECTED', message: call.method);
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  /// A tall phone screen: the test font draws every letter as a wide square,
  /// so text wraps much more than on a real phone.
  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppBlockerApp(
        dependencies: AppDependencies.create(
          subscriptions: subscriptions,
          auth: auth,
          trials: trials,
          unlockWithoutKeys: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Taps a destination in the bottom navigation bar.
  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  /// On the Parent account screen: signs in to an existing account.
  Future<void> signInAs(
    WidgetTester tester, [
    String email = 'parent@example.com',
  ]) async {
    if (find.text('I already have an account').evaluate().isNotEmpty) {
      await tapText(tester, 'I already have an account');
    }
    await tester.enterText(find.widgetWithText(TextField, 'Email'), email);
    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      FakeAuthService.password,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
  }

  group('First launch', () {
    setUp(() {
      config = {
        ...config,
        'onboardingCompleted': false,
        'blockedPackages': <String>[],
      };
    });

    testWidgets('introduction, then setup, then Home; remembered', (
      tester,
    ) async {
      usageAccessGranted = true;
      await pumpApp(tester);
      expect(
        find.text('Help your child find a healthy balance with games.'),
        findsOneWidget,
      );

      await tapText(tester, 'Next');
      expect(
        find.text('Block games, or allow them at the right times.'),
        findsOneWidget,
      );
      await tapText(tester, 'Next');
      expect(find.text('Clear limits, set with care.'), findsOneWidget);
      await tapText(tester, 'Set up protection');

      expect(
        find.text('Let’s set up protection on this phone.'),
        findsOneWidget,
      );
      // Permissions are on, so choosing games is the current step.
      expect(find.text('Choose games'), findsOneWidget);

      await tapText(tester, 'I’ll finish this later');
      expect(config['onboardingCompleted'], isTrue);
      // Setup is where blocking starts.
      expect(config['protectionEnabled'], isTrue);
      expect(find.text('No games are blocked yet.'), findsOneWidget);
    });

    testWidgets('Skip goes straight to the setup guide', (tester) async {
      await pumpApp(tester);
      await tapText(tester, 'Skip');
      expect(
        find.text('Let’s set up protection on this phone.'),
        findsOneWidget,
      );
    });

    testWidgets('a permission that is off opens its step-by-step guide', (
      tester,
    ) async {
      accessibilityEnabled = false;
      await pumpApp(tester);
      await tapText(tester, 'Skip');

      expect(find.text('Close a blocked game'), findsOneWidget);
      await tester.tap(find.text('Turn on').first);
      await tester.pumpAndSettle();
      expect(find.text('Let the app close blocked games'), findsOneWidget);
      expect(find.text('App Blocker protection'), findsOneWidget);

      await tapText(tester, 'Open phone settings');
      expect(openedSettings, ['openAccessibilitySettings']);
    });

    testWidgets('setup waits for Usage access after Accessibility', (
      tester,
    ) async {
      // Accessibility is on, Usage access is not.
      await pumpApp(tester);
      await tapText(tester, 'Skip');

      expect(find.text('Count time spent in games'), findsOneWidget);
      expect(find.text('Choose games'), findsNothing);

      // The parent switches it on in Android settings and comes back.
      usageAccessGranted = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text('Choose games'), findsOneWidget);
    });

    testWidgets('asks Android to allow notifications for the warnings', (
      tester,
    ) async {
      usageAccessGranted = true;
      notificationsAllowed = false;
      await pumpApp(tester);
      await tapText(tester, 'Skip');

      expect(find.text('Warn before a game closes'), findsOneWidget);
      expect(find.text('Choose games'), findsNothing);
      // The only permission still off, so its "Turn on" is the only one.
      await tapText(tester, 'Turn on');
      expect(openedSettings, ['requestNotifications']);
      // No step-by-step guide: Android shows its own dialog.
      expect(find.text('Let the app send warnings'), findsNothing);

      // The parent taps "Allow" in Android's dialog.
      notificationsAllowed = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text('Choose games'), findsOneWidget);
    });
  });

  group('Home', () {
    testWidgets('says what is blocked in a sentence', (tester) async {
      config = {...config, 'protectionEnabled': true};
      await pumpApp(tester);

      expect(find.text('Protection is on'), findsOneWidget);
      expect(find.text('Roblox is blocked on this phone.'), findsOneWidget);
      expect(find.text('Manage games'), findsOneWidget);
      expect(find.text('Pause blocking'), findsOneWidget);
      expect(find.text('Blocked games'), findsOneWidget);
      expect(find.text('Phone permissions'), findsOneWidget);
      // Pocket Chess calls itself a game and isn't blocked yet.
      expect(find.text('Game found on this phone'), findsOneWidget);
      expect(find.text('Pocket Chess'), findsOneWidget);
    });

    testWidgets('pausing asks first and can be undone', (tester) async {
      config = {...config, 'protectionEnabled': true};
      await pumpApp(tester);

      await tapText(tester, 'Pause blocking');
      expect(find.text('Pause blocking?'), findsOneWidget);
      await tapText(tester, 'Pause');
      expect(config['protectionEnabled'], isFalse);
      expect(find.text('Blocking is paused.'), findsOneWidget);
      expect(find.text('Games aren’t being blocked right now.'), findsOne);

      await tapText(tester, 'Undo');
      expect(config['protectionEnabled'], isTrue);
    });

    testWidgets('while paused, one button turns blocking back on', (
      tester,
    ) async {
      await pumpApp(tester);

      expect(find.text('Blocking is paused'), findsOneWidget);
      await tapText(tester, 'Turn blocking back on');
      expect(config['protectionEnabled'], isTrue);
      expect(find.text('Blocking is back on.'), findsOneWidget);
    });

    testWidgets('needs attention when the accessibility service is off', (
      tester,
    ) async {
      config = {...config, 'protectionEnabled': true};
      accessibilityEnabled = false;
      await pumpApp(tester);

      expect(find.text('Needs your attention'), findsOneWidget);
      expect(find.text('2 need your attention'), findsOneWidget);
      await tapText(tester, 'Fix it now');
      expect(find.text('Let the app close blocked games'), findsOneWidget);
    });

    testWidgets('a found game can be blocked (with Undo) or allowed', (
      tester,
    ) async {
      config = {...config, 'protectionEnabled': true};
      await pumpApp(tester);

      await tapText(tester, 'Block Pocket Chess');
      expect((config['blockedPackages'] as List).toSet(), {
        'com.roblox.client',
        'com.example.chess',
      });
      expect(find.text('Pocket Chess is now blocked.'), findsOneWidget);
      await tapText(tester, 'Undo');
      expect(config['blockedPackages'], ['com.roblox.client']);

      await tapText(tester, 'Allow it');
      expect(config['allowedGameSuggestions'], ['com.example.chess']);
      expect(find.text('Game found on this phone'), findsNothing);
    });

    testWidgets('the block log is under Settings › About', (tester) async {
      await pumpApp(tester);
      await openTab(tester, 'Settings');

      expect(find.text('Blocks recorded: 3'), findsOneWidget);
      expect(
        find.text('Last: com.roblox.client at 8 Dec 2026, 10:30 AM'),
        findsOneWidget,
      );
    });
  });

  group('Parent PIN (Strict mode)', () {
    Future<void> openParentPin(WidgetTester tester) async {
      await pumpApp(tester);
      await openTab(tester, 'Settings');
      await tapText(tester, 'Parent PIN');
    }

    Future<void> enterPin(WidgetTester tester, String label, String pin) =>
        tester.enterText(find.widgetWithText(TextField, label), pin);

    testWidgets('needs a parent account, then matching PINs, then locks the '
        'controls', (tester) async {
      await openParentPin(tester);

      // The sign-in comes first: a forgotten PIN is reset by email.
      expect(find.text('Turn on Strict mode'), findsNothing);
      await tapText(tester, 'Sign in or create account');
      await signInAs(tester);
      // Password resets go to this email: it mustn't be on the child's phone.
      await tapText(tester, 'Turn on Strict mode');
      expect(find.text('Create a parent PIN'), findsNothing);
      await tapText(
        tester,
        'I checked: parent@example.com isn’t signed in on this phone.',
      );

      await tapText(tester, 'Turn on Strict mode');
      await enterPin(tester, 'PIN', '1234');
      await enterPin(tester, 'Repeat PIN', '9999');
      await tester.tap(find.text('Turn on'));
      await tester.pump();
      expect(find.text('The PINs do not match.'), findsOneWidget);
      expect(storedPin, isNull);

      await enterPin(tester, 'Repeat PIN', '1234');
      await tapText(tester, 'Turn on');
      expect(storedPin, '1234');
      expect(config['pinOwnerEmail'], 'parent@example.com');
      expect(find.text('Strict mode is ON'), findsOneWidget);
      expect(
        find.text('Strict mode is on. Only the parent PIN unlocks it.'),
        findsOneWidget,
      );

      // Back in Settings, pausing is locked.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Locked by Strict mode'), findsOneWidget);
      await tapText(tester, 'Pause blocking');
      expect(find.text('Pause blocking?'), findsNothing);
      expect(
        find.text(
          'Strict mode is on. To change this, unlock it in Settings › '
          'Parent PIN.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows the native error for a wrong PIN and unlocks with the '
        'right one', (tester) async {
      storedPin = '4321';
      config = {
        ...config,
        'strictModeEnabled': true,
        'protectionEnabled': true,
      };
      await openParentPin(tester);

      await tapText(tester, 'Unlock with PIN');
      await enterPin(tester, 'PIN', '0000');
      await tapText(tester, 'Unlock');
      expect(find.text('Wrong PIN. 4 attempt(s) left.'), findsOneWidget);
      expect(find.text('Strict mode is ON'), findsOneWidget);

      // Leaving the screen, the message doesn't follow to Home.
      await tester.pageBack();
      await tester.pumpAndSettle();
      await openTab(tester, 'Home');
      expect(find.textContaining('Wrong PIN'), findsNothing);
      await openTab(tester, 'Settings');
      await tapText(tester, 'Parent PIN');

      await tapText(tester, 'Unlock with PIN');
      await enterPin(tester, 'PIN', '4321');
      await tapText(tester, 'Unlock');
      expect(find.text('Strict mode is off'), findsOneWidget);
      expect(
        find.text(
          'Strict mode is off. Settings and app stores are open again.',
        ),
        findsOneWidget,
      );
    });

    group('the account in Strict mode', () {
      setUp(() {
        storedPin = '4321';
        subscriptions = FakeSubscriptionService();
        subscriptions.premiumAccounts.add(FakeAuthService.user.id);
        config = {
          ...config,
          'strictModeEnabled': true,
          'protectionEnabled': true,
          'pinOwnerEmail': 'parent@example.com',
        };
      });

      Future<void> openPremium(WidgetTester tester) async {
        await auth.signIn('parent@example.com', FakeAuthService.password);
        await pumpApp(tester);
        await openTab(tester, 'Settings');
        await tester.tap(find.text('Premium').first);
        await tester.pumpAndSettle();
      }

      testWidgets('signing out needs the parent PIN', (tester) async {
        await openPremium(tester);

        await tapText(tester, 'Sign out');
        expect(find.text('Enter parent PIN'), findsOneWidget);
        await enterPin(tester, 'PIN', '0000');
        await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
        await tester.pumpAndSettle();
        expect(find.text('Wrong PIN. 4 attempt(s) left.'), findsOneWidget);
        expect(auth.currentUser, isNotNull);

        // Opening the PIN dialog again and going back says nothing new.
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        expect(find.text('Wrong PIN. 4 attempt(s) left.'), findsNothing);
        await tapText(tester, 'Sign out');
        await tapText(tester, 'Cancel');
        expect(find.text('Wrong PIN. 4 attempt(s) left.'), findsNothing);
        // Nor does Home.
        await tester.pageBack();
        await tester.pumpAndSettle();
        await openTab(tester, 'Home');
        expect(find.textContaining('Wrong PIN'), findsNothing);
        await openTab(tester, 'Settings');
        await tester.tap(find.text('Premium').first);
        await tester.pumpAndSettle();

        await tapText(tester, 'Sign out');
        await enterPin(tester, 'PIN', '4321');
        await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
        await tester.pumpAndSettle();
        // Then the usual question, and Strict mode stays on.
        expect(find.text('Sign out?'), findsOneWidget);
        await tester.tap(find.widgetWithText(TextButton, 'Sign out'));
        await tester.pumpAndSettle();
        expect(auth.currentUser, isNull);
        expect(config['strictModeEnabled'], isTrue);
      });

      testWidgets('the account can’t be deleted while Strict mode is on', (
        tester,
      ) async {
        await openPremium(tester);

        await tapText(tester, 'Delete account');
        expect(find.text('Turn off Strict mode first'), findsOneWidget);
        await tapText(tester, 'OK');
        expect(find.text('You still have Premium'), findsNothing);
        expect(auth.deleted, isFalse);
      });
    });

    group('Forgot PIN', () {
      setUp(() {
        storedPin = '4321';
        config = {
          ...config,
          'strictModeEnabled': true,
          'protectionEnabled': true,
          'pinOwnerEmail': 'parent@example.com',
        };
      });

      Future<void> openForgotPin(WidgetTester tester) async {
        await openParentPin(tester);
        await tapText(tester, 'Forgot PIN?');
      }

      Future<void> chooseNewPin(WidgetTester tester, String pin) async {
        await tester.tap(find.widgetWithText(FilledButton, 'Choose a new PIN'));
        await tester.pumpAndSettle();
        await enterPin(tester, 'PIN', pin);
        await enterPin(tester, 'Repeat PIN', pin);
        await tapText(tester, 'Save PIN');
      }

      testWidgets('signing in with the account password allows a new PIN', (
        tester,
      ) async {
        await openForgotPin(tester);
        expect(find.textContaining('p•••t@example.com'), findsWidgets);
        await tapText(tester, 'Sign in');
        await signInAs(tester);

        expect(find.text('Choose a new PIN'), findsNWidgets(2));
        await chooseNewPin(tester, '5678');
        expect(storedPin, '5678');
        expect(find.text('New PIN saved. Strict mode is still on.'), findsOne);
        expect(find.text('Strict mode is ON'), findsOneWidget);
      });

      testWidgets('already signed in: the password is asked again', (
        tester,
      ) async {
        // Signed in earlier on this phone (the session stays).
        await auth.signIn('parent@example.com', FakeAuthService.password);
        await openForgotPin(tester);

        await tester.enterText(
          find.widgetWithText(TextField, 'Password'),
          'not-it',
        );
        await tapText(tester, 'Continue');
        expect(find.text('Wrong email or password.'), findsOneWidget);
        expect(find.text('Choose a new PIN'), findsNothing);

        // Forgot it as well: Firebase emails the account a reset link.
        await tapText(tester, 'Forgot password?');
        await tapText(tester, 'Send link');
        expect(auth.passwordResetsSentTo, ['parent@example.com']);

        await tester.enterText(
          find.widgetWithText(TextField, 'Password'),
          FakeAuthService.password,
        );
        await tapText(tester, 'Continue');
        await chooseNewPin(tester, '5678');
        expect(storedPin, '5678');
      });

      testWidgets('a deleted account: the same email again works', (
        tester,
      ) async {
        config = {...config, 'pinOwnerEmail': 'gone@example.com'};
        await openForgotPin(tester);
        expect(
          find.textContaining('Deleted that account? Tap “Sign in”'),
          findsOneWidget,
        );

        await tapText(tester, 'Sign in');
        await tapText(tester, 'Create a new account');
        await tester.enterText(
          find.widgetWithText(TextField, 'Email'),
          'gone@example.com',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Password'),
          'new-password',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Repeat password'),
          'new-password',
        );
        await tapText(tester, 'Create account');
        // Confirmed in that inbox, so it's the same parent.
        auth.confirm('gone@example.com');
        await tapText(tester, 'I’ve confirmed it');

        await chooseNewPin(tester, '1357');
        expect(storedPin, '1357');
        expect(find.text('Strict mode is ON'), findsOneWidget);
      });

      testWidgets('another account doesn’t unlock it', (tester) async {
        await openForgotPin(tester);
        await tapText(tester, 'Sign in');
        await signInAs(tester, 'kid@example.com');

        expect(find.text('That account didn’t set the PIN.'), findsOneWidget);
        expect(
          find.text(
            'This phone is signed in as k•••d@example.com, which didn’t set '
            'the PIN.',
          ),
          findsOneWidget,
        );
        expect(find.text('Choose a new PIN'), findsNothing);
      });
    });
  });

  group('Parent account', () {
    // Free, so Settings shows "Premium" only once.
    setUp(() => subscriptions = FakeSubscriptionService());

    Future<void> openAccount(WidgetTester tester) async {
      await pumpApp(tester);
      await openTab(tester, 'Settings');
      await tapText(tester, 'Premium');
      await tapText(tester, 'Sign in or create account');
    }

    Future<void> type(WidgetTester tester, String label, String text) =>
        tester.enterText(find.widgetWithText(TextField, label), text);

    testWidgets('a new account counts once its email is confirmed', (
      tester,
    ) async {
      await openAccount(tester);
      await tapText(tester, 'Create a new account');
      expect(
        find.text(
          'Use an email that isn’t signed in on this phone. Password reset '
          'links are sent there, and the password also unlocks a forgotten '
          'parent PIN.',
        ),
        findsOneWidget,
      );

      await type(tester, 'Email', 'mum@example.com');
      await type(tester, 'Password', 'short');
      await type(tester, 'Repeat password', 'short');
      await tapText(tester, 'Create account');
      // Each problem shows under its own field, where the parent is typing.
      expect(
        find.widgetWithText(TextField, 'At least 8 characters, please.'),
        findsOneWidget,
      );

      await type(tester, 'Password', 'long-enough');
      await type(tester, 'Repeat password', 'different!');
      await tapText(tester, 'Create account');
      expect(
        find.widgetWithText(TextField, 'The passwords don’t match.'),
        findsOneWidget,
      );
      // Typing again clears it.
      await type(tester, 'Repeat password', 'long-enoug');
      await tester.pump();
      expect(find.text('The passwords don’t match.'), findsNothing);

      await type(tester, 'Repeat password', 'long-enough');
      await tapText(tester, 'Create account');
      expect(auth.confirmationsSentTo, ['mum@example.com']);
      expect(find.text('Confirm your email'), findsOneWidget);
      expect(find.textContaining('m•••m@example.com'), findsOneWidget);

      // Not opened yet: says so, and the account doesn't count.
      await tapText(tester, 'I’ve confirmed it');
      expect(find.textContaining('Not confirmed yet.'), findsOneWidget);
      await tapText(tester, 'Send the link again');
      expect(auth.confirmationsSentTo, hasLength(2));

      auth.confirm('mum@example.com');
      await tapText(tester, 'I’ve confirmed it');
      expect(
        find.text('Signed in. This account has no Premium yet.'),
        findsOne,
      );
      expect(find.text('mum@example.com'), findsOneWidget);
    });

    testWidgets('an unconfirmed account can be finished later', (tester) async {
      await openAccount(tester);
      await tapText(tester, 'Create a new account');
      await type(tester, 'Email', 'mum@example.com');
      await type(tester, 'Password', 'long-enough');
      await type(tester, 'Repeat password', 'long-enough');
      await tapText(tester, 'Create account');
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Email not confirmed yet. Tap to finish.'), findsOne);
      expect(find.text('Free plan'), findsOneWidget);
      await tapText(tester, 'mum@example.com');
      expect(find.text('Confirm your email'), findsOneWidget);
    });

    testWidgets('an email that already has an account is said under Email', (
      tester,
    ) async {
      await openAccount(tester);
      await tapText(tester, 'Create a new account');
      await type(tester, 'Email', 'parent@example.com');
      await type(tester, 'Password', 'long-enough');
      await type(tester, 'Repeat password', 'long-enough');
      await tapText(tester, 'Create account');

      expect(
        find.widgetWithText(
          TextField,
          'There’s already an account with this email. Sign in instead.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a wrong password says so; forgot password sends a link', (
      tester,
    ) async {
      await openAccount(tester);
      await type(tester, 'Email', 'parent@example.com');
      await type(tester, 'Password', 'not-it');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(TextField, 'Wrong email or password.'),
        findsOneWidget,
      );
      expect(auth.currentUser, isNull);

      // Asks first: Cancel sends nothing.
      await tapText(tester, 'Forgot password?');
      expect(find.text('Reset your password?'), findsOneWidget);
      await tapText(tester, 'Cancel');
      expect(auth.passwordResetsSentTo, isEmpty);
      await tapText(tester, 'Forgot password?');
      await tapText(tester, 'Send link');
      expect(auth.passwordResetsSentTo, ['parent@example.com']);
      expect(
        find.textContaining('we’ve sent it a link to choose a new password'),
        findsOneWidget,
      );
    });

    testWidgets('deleting the account asks for the password', (tester) async {
      await openAccount(tester);
      await signInAs(tester);
      await tapText(tester, 'Delete account');
      await tester.tap(find.widgetWithText(TextButton, 'Delete account'));
      await tester.pumpAndSettle();

      expect(find.text('Type your password'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Password'),
        FakeAuthService.password,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete account'),
        ),
      );
      await tester.pumpAndSettle();
      expect(auth.deleted, isTrue);
      expect(find.text('Your account was deleted.'), findsOneWidget);
    });
  });

  group('Games tab', () {
    Future<void> openGames(WidgetTester tester) async {
      await pumpApp(tester);
      await openTab(tester, 'Games');
    }

    testWidgets('lists blocked and allowed games', (tester) async {
      await openGames(tester);

      expect(find.text('We found 2 games on this phone.'), findsOneWidget);
      expect(find.text('Blocked (1)'), findsOneWidget);
      expect(find.text('Always blocked'), findsOneWidget);
      expect(find.text('Allowed (1)'), findsOneWidget);
      expect(find.text('Pocket Chess'), findsOneWidget);

      // A visible way to allow a blocked game at some times.
      await tapText(tester, 'Set times or a limit');
      expect(find.text('How can it be played?'), findsOneWidget);
    });

    testWidgets('Block and Unblock answer back, with Undo', (tester) async {
      await openGames(tester);

      await tapText(tester, 'Block');
      expect((config['blockedPackages'] as List).toSet(), {
        'com.roblox.client',
        'com.example.chess',
      });
      expect(find.text('Pocket Chess is now blocked.'), findsOneWidget);
      await tapText(tester, 'Undo');
      expect(config['blockedPackages'], ['com.roblox.client']);

      await tapText(tester, 'Unblock');
      expect(config['blockedPackages'], isEmpty);
      expect(find.text('Roblox is allowed again.'), findsOneWidget);
      await tapText(tester, 'Undo');
      expect(config['blockedPackages'], ['com.roblox.client']);
    });

    testWidgets('the toast goes away by itself, even with accessibility on', (
      tester,
    ) async {
      // This app always runs an accessibility service; Flutter then keeps
      // snackbars with an action on screen unless told otherwise.
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await openGames(tester);

      await tapText(tester, 'Block');
      expect(find.text('Pocket Chess is now blocked.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Pocket Chess is now blocked.'), findsNothing);
    });

    testWidgets('the toast can be closed with ✕', (tester) async {
      await openGames(tester);

      await tapText(tester, 'Block');
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.text('Pocket Chess is now blocked.'), findsNothing);
      // Closing doesn't undo anything.
      expect((config['blockedPackages'] as List), hasLength(2));
    });

    testWidgets('a parent allows Roblox on weekdays, 1 hour a day', (
      tester,
    ) async {
      await openGames(tester);
      await tapText(tester, 'Roblox');
      expect(find.text('How can it be played?'), findsOneWidget);

      await tapText(tester, 'Set times and a limit');
      // Starts from after-school hours and 1 h.
      expect(
        find.text(
          'Roblox can be played every day between 3:00 PM and 6:00 PM, '
          'for up to 1 h a day.',
        ),
        findsOneWidget,
      );

      await tapText(tester, 'Mon–Fri');
      await tapText(tester, 'All day');
      expect(
        find.text('Roblox can be played on Mon–Fri, for up to 1 h a day.'),
        findsOneWidget,
      );

      await tapText(tester, 'Save');
      expect(appRules['com.roblox.client'], {
        'allowedDays': [1, 2, 3, 4, 5],
        'startMinute': null,
        'endMinute': null,
        'dailyLimits': {1: 60, 2: 60, 3: 60, 4: 60, 5: 60},
      });
      // Back on the list, with the new rule.
      expect(find.text('Allowed Mon–Fri · max 1 h a day'), findsOneWidget);

      await openTab(tester, 'Home');
      expect(find.text('Allowed at set times'), findsOneWidget);
    });

    testWidgets('a daily time limit only, with more at weekends', (
      tester,
    ) async {
      await openGames(tester);
      await tapText(tester, 'Roblox');
      await tapText(tester, 'A daily time limit');
      // Only the limit is asked for: no days or hours.
      expect(find.text('When can it be played?'), findsNothing);
      expect(
        find.text('Roblox can be played for up to 1 h a day, at any time.'),
        findsOneWidget,
      );

      await tapText(tester, '30 min');
      await tapText(tester, 'A different time on some days');
      // One dropdown per day, each starting from the common 30 min.
      expect(find.text('30 min'), findsNWidgets(7));
      for (final day in [6, 7]) {
        await tester.tap(find.byKey(ValueKey('limit-$day')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('3 h').last);
        await tester.pumpAndSettle();
      }
      expect(
        find.text(
          'Roblox can be played for up to 30 min on Mon–Fri and 3 h on '
          'weekends, at any time.',
        ),
        findsOneWidget,
      );

      await tapText(tester, 'Save');
      expect(appRules['com.roblox.client'], {
        'allowedDays': [1, 2, 3, 4, 5, 6, 7],
        'startMinute': null,
        'endMinute': null,
        'dailyLimits': {1: 30, 2: 30, 3: 30, 4: 30, 5: 30, 6: 180, 7: 180},
      });
    });

    testWidgets('set times only, and what is still missing', (tester) async {
      await openGames(tester);
      await tapText(tester, 'Roblox');
      await tapText(tester, 'Only at set times');

      expect(find.text('3:00 PM'), findsOneWidget);
      expect(find.text('6:00 PM'), findsOneWidget);
      expect(find.text('How long each day?'), findsNothing);
      expect(
        find.text(
          'Roblox can be played every day, between 3:00 PM and 6:00 PM.',
        ),
        findsOneWidget,
      );

      // Every day, all day would mean any time.
      await tapText(tester, 'All day');
      expect(
        find.text('That’s any time. Pick fewer days or set the hours.'),
        findsOneWidget,
      );
      await tapText(tester, 'Weekends');
      expect(find.text('Roblox can be played on weekends.'), findsOneWidget);

      // No day at all is not a valid schedule either.
      await tapText(tester, 'Sat');
      await tapText(tester, 'Sun');
      expect(find.text('Pick at least one day.'), findsOneWidget);
      await tapText(tester, 'Save');
      expect(appRules, isEmpty);
    });

    testWidgets('says when the hours are shorter than the limit', (
      tester,
    ) async {
      await openGames(tester);
      await tapText(tester, 'Roblox');
      await tapText(tester, 'Set times and a limit');
      expect(find.textContaining('never reached'), findsNothing);

      // 4 h inside 3:00 PM–6:00 PM.
      await tapText(tester, '4 h');
      expect(find.textContaining('never reached'), findsOneWidget);
    });

    testWidgets('a limit without Usage access explains what to do', (
      tester,
    ) async {
      appRules = {
        'com.roblox.client': {
          'allowedDays': [1, 2, 3, 4, 5, 6, 7],
          'dailyLimits': {for (var day = 1; day <= 7; day++) day: 60},
        },
      };
      await openGames(tester);
      expect(find.textContaining('Usage access is off'), findsOneWidget);
    });

    testWidgets('shows today\'s usage and locks changes in Strict mode', (
      tester,
    ) async {
      usageAccessGranted = true;
      appRules = {
        'com.roblox.client': {
          'allowedDays': [1, 2, 3, 4, 5, 6, 7],
          'dailyLimits': {for (var day = 1; day <= 7; day++) day: 60},
        },
      };
      config = {
        ...config,
        'strictModeEnabled': true,
        'protectionEnabled': true,
        'scheduledAppCount': 1,
      };
      await openGames(tester);

      expect(find.textContaining('Usage access is off'), findsNothing);
      expect(find.text('Allowed every day · max 1 h a day'), findsOneWidget);
      expect(find.text('Used today: 25 min of 1 h'), findsOneWidget);
      expect(find.text('Strict mode is on'), findsOneWidget);
      expect(
        find.text('Games can’t be changed. Unlock in Settings › Parent PIN.'),
        findsOneWidget,
      );
      expect(find.text('Change times or limit'), findsNothing);

      const toast =
          'Strict mode is on. To change this, unlock it in Settings › '
          'Parent PIN.';
      await tapText(tester, 'Roblox');
      expect(find.text('How can it be played?'), findsNothing);
      // A locked control says why instead of doing nothing.
      expect(find.text(toast), findsOneWidget);
      await tapText(tester, 'Unblock');
      expect(config['blockedPackages'], ['com.roblox.client']);
      expect(find.text(toast), findsOneWidget);
    });
  });

  group('Premium', () {
    setUp(() {
      subscriptions = FakeSubscriptionService();
      config = {
        ...config,
        'protectionEnabled': true,
        // The free limit is already used.
        'blockedPackages': <String>[
          'com.roblox.client',
          'com.example.calculator',
        ],
      };
    });

    testWidgets('a 3rd app opens the paywall; the free trial unlocks it', (
      tester,
    ) async {
      await pumpApp(tester);
      await openTab(tester, 'Games');
      await tapText(tester, 'Block');

      expect(find.text('Block every game that needs it.'), findsOneWidget);
      // The app's own trial: no payment, nothing charged.
      expect(find.text('Try Premium free for 3 days'), findsOneWidget);
      expect(find.text('No payment needed'), findsOneWidget);
      expect(find.text('Nothing is charged when it ends'), findsOneWidget);
      expect(find.text('Start 3-day free trial'), findsOneWidget);
      // The plans are still there, below, without a store trial.
      expect(find.text('Or subscribe now'), findsOneWidget);
      expect(find.text('Save 47%'), findsOneWidget);
      expect(
        find.text(
          r'$24.99 a year. Renews automatically until you cancel in '
          'Google Play.',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('create a parent account first'),
        findsOneWidget,
      );
      // Signed out, "Subscribe yearly" is an outline on the violet: its
      // white text must not sit on the theme's white button background.
      final subscribe = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Subscribe yearly'),
      );
      expect(
        subscribe.style!.backgroundColor!.resolve(<WidgetState>{}),
        Colors.transparent,
      );

      await tapText(tester, 'Start 3-day free trial');
      await signInAs(tester);
      // Signed in first; the trial is recorded for the account; nothing bought.
      expect(auth.currentUser?.email, 'parent@example.com');
      expect(trials.started.keys, ['parent@example.com']);
      expect(subscriptions.purchased, isEmpty);
      // The blocking service ends the trial by itself (also offline).
      expect(config['trialEndsAtMillis'], isA<int>());
      expect(config['premiumActive'], isFalse);
      // A reminder the day before the trial ends.
      expect(trialReminder?['title'], 'Your free trial ends tomorrow');
      expect(trialReminder?['atMillis'], isA<int>());
      // The paywall closed and the game was blocked after all.
      expect(find.text('Block every game that needs it.'), findsNothing);
      expect((config['blockedPackages'] as List), hasLength(3));
    });

    testWidgets('the trial shows its time left, and only once', (tester) async {
      await pumpApp(tester);
      // Home says which plan this is.
      expect(find.text('Free plan'), findsOneWidget);
      await tapText(tester, 'Try it free');
      await tapText(tester, 'Start 3-day free trial');
      await signInAs(tester);

      expect(
        find.textContaining('Free trial · 2 days 23 h left'),
        findsOneWidget,
      );
      expect(find.textContaining('Nothing is charged'), findsWidgets);

      // During the trial, the paywall sells plans (no second trial).
      await tapText(tester, 'Choose a plan');
      expect(find.text('Start 3-day free trial'), findsNothing);
      expect(find.text('Subscribe'), findsOneWidget);
    });

    testWidgets('signing in to an account on its free trial says so', (
      tester,
    ) async {
      trials.started['parent@example.com'] = DateTime.now();
      await pumpApp(tester);
      await openTab(tester, 'Settings');
      await tester.tap(find.text('Premium').first);
      await tester.pumpAndSettle();
      await tapText(tester, 'Sign in or create account');
      await signInAs(tester);

      expect(
        find.text('Signed in. Your Premium is on for this phone.'),
        findsNothing,
      );
      expect(
        find.textContaining('Signed in. Your free trial goes on until'),
        findsOneWidget,
      );
    });

    testWidgets('restoring during the free trial finds no purchase', (
      tester,
    ) async {
      trials.started['parent@example.com'] = DateTime.now();
      await auth.signIn('parent@example.com', FakeAuthService.password);
      await pumpApp(tester);
      await openTab(tester, 'Settings');
      await tester.tap(find.text('Premium').first);
      await tester.pumpAndSettle();

      await tapText(tester, 'Restore purchases');
      // The trial isn't a purchase: it isn't "back on", it simply goes on.
      expect(find.text('Premium is back on.'), findsNothing);
      expect(
        find.textContaining(
          'No purchase found for this account. Your free trial goes on until',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a used trial isn’t offered again', (tester) async {
      trials.started['parent@example.com'] = DateTime.now().subtract(
        const Duration(days: 10),
      );
      await pumpApp(tester);
      await openTab(tester, 'Settings');
      await tapText(tester, 'Premium');
      await tapText(tester, 'Sign in or create account');
      await signInAs(tester);

      // Signed in: the old trial is known, so no "Try it free".
      expect(find.text('Free plan'), findsOneWidget);
      expect(find.text('Try it free'), findsNothing);
      await tapText(tester, 'See plans');
      expect(find.text('Start 3-day free trial'), findsNothing);
    });

    testWidgets('starting the trial needs the internet', (tester) async {
      trials.offline = true;
      await pumpApp(tester);
      await openTab(tester, 'Games');
      await tapText(tester, 'Block');
      await tapText(tester, 'Start 3-day free trial');
      await signInAs(tester);

      expect(
        find.text(
          'Connect to the internet to start your free trial, then try again.',
        ),
        findsOneWidget,
      );
      expect((config['blockedPackages'] as List), hasLength(2));
    });

    testWidgets('“Not now” keeps the free version and blocks nothing', (
      tester,
    ) async {
      await pumpApp(tester);
      await openTab(tester, 'Games');
      await tapText(tester, 'Block');
      await tapText(tester, 'Not now');

      expect(subscriptions.purchased, isEmpty);
      expect((config['blockedPackages'] as List), hasLength(2));
    });

    testWidgets('the monthly plan can be chosen instead', (tester) async {
      await pumpApp(tester);
      await openTab(tester, 'Games');
      await tapText(tester, 'Block');
      await tapText(tester, 'Monthly');

      expect(
        find.text(
          r'$3.99 a month. Renews automatically until you cancel in '
          'Google Play.',
        ),
        findsOneWidget,
      );
      await tapText(tester, 'Subscribe monthly');
      await signInAs(tester);
      expect(subscriptions.purchased, [monthlyPlan]);
      expect(config['premiumActive'], isTrue);
    });

    testWidgets('Premium shows which plan it is', (tester) async {
      subscriptions.premiumAccounts.add(FakeAuthService.user.id);
      subscriptions.paidProductId = 'premium:monthly';
      await auth.signIn('parent@example.com', FakeAuthService.password);
      await pumpApp(tester);

      await openTab(tester, 'Settings');
      expect(find.textContaining('Monthly · Renews on '), findsOneWidget);

      await tester.tap(find.text('Premium').first);
      await tester.pumpAndSettle();
      expect(find.text('Premium · Monthly'), findsOneWidget);
    });

    group('subscribing to an account that already pays', () {
      // The paywall opens signed out; then the parent signs in to
      // an account with a paid plan. Nothing is bought; the message says
      // which plan it has.
      Future<void> subscribeAndSignIn(WidgetTester tester, String plan) async {
        subscriptions.premiumAccounts.add(FakeAuthService.user.id);
        await pumpApp(tester);
        // Signed out, Home offers the trial; the paywall also lists plans.
        await tapText(tester, 'Try it free');
        if (plan == 'monthly') await tapText(tester, 'Monthly');
        await tapText(tester, 'Subscribe $plan');
        await signInAs(tester);
      }

      testWidgets('monthly account, yearly picked: how to switch', (
        tester,
      ) async {
        subscriptions.paidProductId = 'premium:monthly';
        await subscribeAndSignIn(tester, 'yearly');

        expect(subscriptions.purchased, isEmpty);
        expect(
          find.text(
            'Signed in. You already have Premium monthly, so nothing was '
            'bought. To switch to yearly, open Settings › Premium › Manage '
            'subscription.',
          ),
          findsOneWidget,
        );
      });

      testWidgets('monthly account, monthly picked: it’s on', (tester) async {
        subscriptions.paidProductId = 'premium:monthly';
        await subscribeAndSignIn(tester, 'monthly');

        expect(subscriptions.purchased, isEmpty);
        expect(
          find.text(
            'Signed in. You already have Premium monthly, so nothing was '
            'bought. It’s on for this phone.',
          ),
          findsOneWidget,
        );
      });

      testWidgets('yearly account, monthly picked: how to switch', (
        tester,
      ) async {
        subscriptions.paidProductId = 'premium:yearly';
        await subscribeAndSignIn(tester, 'monthly');

        expect(subscriptions.purchased, isEmpty);
        expect(
          find.textContaining(
            'You already have Premium yearly, so nothing was bought. To '
            'switch to monthly',
          ),
          findsOneWidget,
        );
      });

      testWidgets('a plan the app can’t tell: still nothing bought', (
        tester,
      ) async {
        subscriptions.paidProductId = 'premium:p1';
        await subscribeAndSignIn(tester, 'yearly');

        expect(subscriptions.purchased, isEmpty);
        expect(
          find.text(
            'Signed in. You already have Premium, so nothing was bought.',
          ),
          findsOneWidget,
        );
      });
    });

    testWidgets('time rules show “Premium” and open the paywall', (
      tester,
    ) async {
      config = {
        ...config,
        'blockedPackages': <String>['com.roblox.client'],
      };
      await pumpApp(tester);
      await openTab(tester, 'Games');
      await tapText(tester, 'Set times or a limit');

      expect(find.text('Premium'), findsNWidgets(3));
      await tapText(tester, 'A daily time limit');
      expect(find.text('Let games in at the right times.'), findsOneWidget);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      // Still "Always blocked": nothing changed without Premium.
      expect(find.text('Roblox stays closed.'), findsOneWidget);
    });

    testWidgets('when Premium is off, nothing is let through', (tester) async {
      appRules = {
        'com.roblox.client': {
          'allowedDays': [1, 2, 3, 4, 5, 6, 7],
          'dailyLimits': {for (var day = 1; day <= 7; day++) day: 60},
        },
      };
      config = {
        ...config,
        'blockedPackages': <String>[
          'com.roblox.client',
          'com.example.calculator',
          'com.example.chess',
        ],
      };
      await pumpApp(tester);

      expect(find.text('Premium is off'), findsOneWidget);
      expect(
        find.textContaining('Your 3 blocked apps stay blocked.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Set times and limits are paused'),
        findsOneWidget,
      );

      await openTab(tester, 'Games');
      expect(
        find.text('Paused without Premium: always blocked for now'),
        findsOneWidget,
      );
      // Unblocking is always allowed, even over the free limit.
      await tester.tap(find.text('Unblock').first);
      await tester.pumpAndSettle();
      expect((config['blockedPackages'] as List), hasLength(2));
    });

    testWidgets('signing in on another phone brings Premium along', (
      tester,
    ) async {
      subscriptions.premiumAccounts.add(FakeAuthService.user.id);
      await pumpApp(tester);
      await openTab(tester, 'Settings');
      expect(find.text('Free'), findsOneWidget);

      await tapText(tester, 'Premium');
      expect(find.text('Free plan'), findsOneWidget);
      await tapText(tester, 'Sign in or create account');
      await signInAs(tester);

      expect(
        find.text('Signed in. Your Premium is on for this phone.'),
        findsOneWidget,
      );
      expect(find.textContaining('Renews on '), findsOneWidget);
      expect(find.text('parent@example.com'), findsOneWidget);
      expect(config['premiumActive'], isTrue);

      // Signing out: Premium stays with the account, this phone is free.
      await tapText(tester, 'Sign out');
      await tester.tap(find.widgetWithText(TextButton, 'Sign out'));
      await tester.pumpAndSettle();
      expect(find.text('Free plan'), findsOneWidget);
      expect(config['premiumActive'], isFalse);
      // No trial on this phone any more: the reminder is cancelled.
      expect(trialReminder?['atMillis'], isNull);
    });

    testWidgets('deleting an account with Premium points to cancelling first', (
      tester,
    ) async {
      subscriptions.premiumAccounts.add(FakeAuthService.user.id);
      await pumpApp(tester);
      await openTab(tester, 'Settings');
      await tapText(tester, 'Premium');
      await tapText(tester, 'Sign in or create account');
      await signInAs(tester);

      await tapText(tester, 'Delete account');
      expect(find.text('You still have Premium'), findsOneWidget);
      expect(find.textContaining('Renews on '), findsNWidgets(2));
      expect(
        find.textContaining('doesn’t cancel your subscription'),
        findsOneWidget,
      );

      // "Manage subscription" goes to Google Play and keeps the account.
      await tester.tap(
        find.widgetWithText(FilledButton, 'Manage subscription'),
      );
      await tester.pumpAndSettle();
      expect(openedSettings, ['openUrl']);
      expect(auth.deleted, isFalse);

      // Deleting anyway is still possible.
      await tapText(tester, 'Delete account');
      await tapText(tester, 'Delete anyway');
      await tester.enterText(
        find.widgetWithText(TextField, 'Password'),
        FakeAuthService.password,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete account'),
        ),
      );
      await tester.pumpAndSettle();
      expect(auth.deleted, isTrue);
      expect(find.text('Your account was deleted.'), findsOneWidget);
    });

    testWidgets('without sign-in set up, Premium is bought for this phone', (
      tester,
    ) async {
      auth = FakeAuthService(configured: false);
      await pumpApp(tester);
      await openTab(tester, 'Games');
      await tapText(tester, 'Block');

      // No sign-in, so no free trial either: plans only.
      expect(
        find.textContaining('create a parent account first'),
        findsNothing,
      );
      expect(find.text('Start 3-day free trial'), findsNothing);
      await tapText(tester, 'Subscribe');
      expect(auth.currentUser, isNull);
      expect(subscriptions.purchased, [annualPlan]);
      expect(config['premiumActive'], isTrue);
    });

    testWidgets('without RevenueCat keys the app says Premium isn’t ready', (
      tester,
    ) async {
      subscriptions = FakeSubscriptionService(configured: false);
      await pumpApp(tester);
      await openTab(tester, 'Games');
      await tapText(tester, 'Block');

      expect(
        find.text('Premium can’t be bought in this version of the app yet.'),
        findsOneWidget,
      );
      expect((config['blockedPackages'] as List), hasLength(2));
    });
  });

  group('Choose apps to block', () {
    Future<void> openChooser(WidgetTester tester) async {
      await pumpApp(tester);
      await openTab(tester, 'Games');
      await tapText(tester, 'Block another app');
    }

    testWidgets('groups known games, other games and other apps', (
      tester,
    ) async {
      await openChooser(tester);

      expect(find.text('Popular games'), findsOneWidget);
      expect(find.text('Other games'), findsOneWidget);
      expect(find.text('Other apps'), findsOneWidget);
      expect(find.text('Known game'), findsOneWidget);
      expect(find.text('Says it’s a game'), findsOneWidget);
      // Roblox is already blocked; nothing new is picked automatically.
      expect(find.text('1 of 1 blocked'), findsOneWidget);
      expect(find.text('0 selected'), findsOneWidget);
      expect(find.text('Select to block'), findsOneWidget);
    });

    testWidgets('"Select all games" picks games only, blocked on confirm', (
      tester,
    ) async {
      await openChooser(tester);

      await tapText(tester, 'Select all games');
      expect(find.text('1 selected'), findsOneWidget);
      expect(config['blockedPackages'], ['com.roblox.client']);

      await tapText(tester, 'Block 1 game');
      expect((config['blockedPackages'] as List).toSet(), {
        'com.roblox.client',
        'com.example.chess',
      });
      // Back on the Games tab, reloaded.
      expect(find.text('Blocked (2)'), findsOneWidget);
    });

    testWidgets('a picked non-game is marked "Added by you"', (tester) async {
      await openChooser(tester);

      await tapText(tester, 'Calculator');
      expect(find.text('Added by you'), findsOneWidget);
      expect(find.text('Block 1 app'), findsOneWidget);
    });

    testWidgets('typing in search keeps the keyboard open', (tester) async {
      await openChooser(tester);
      await tester.tap(find.byType(TextField));
      await tester.pump();

      // Letter by letter, as on a phone. The intro above the box disappears
      // after the first letter; the box must stay focused with its text.
      for (final text in ['r', 'ro', 'rob']) {
        await tester.enterText(find.byType(TextField), text);
        await tester.pumpAndSettle();
        final field = tester.widget<EditableText>(find.byType(EditableText));
        expect(field.focusNode.hasFocus, isTrue, reason: 'after "$text"');
        expect(field.controller.text, text);
      }
      expect(find.text('Roblox'), findsOneWidget);
    });

    testWidgets('search and filters narrow the list', (tester) async {
      await openChooser(tester);

      await tapText(tester, 'Games 2');
      expect(find.text('Calculator'), findsNothing);
      expect(find.text('Pocket Chess'), findsOneWidget);

      await tester.tap(find.text('All'));
      await tester.enterText(find.byType(TextField), 'calc');
      await tester.pumpAndSettle();
      expect(find.text('Roblox'), findsNothing);
      expect(find.text('Calculator'), findsOneWidget);
    });
  });

  group('iOS', () {
    // Runs [body] as if on iOS. The override must be cleared before the test ends.
    Future<void> onIOS(Future<void> Function() body) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        await body();
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    }

    testWidgets('"Choose games" opens Apple\'s picker', (tester) async {
      await onIOS(() async {
        screenTimeAuthorized = true;
        config = {
          ...config,
          'protectionEnabled': true,
          'blockedPackages': <String>[],
          'blockedAppCount': 0,
          'blockCount': 0,
        };
        await pumpApp(tester);
        expect(find.text('No games are blocked yet.'), findsOneWidget);

        await tapText(tester, 'Choose games');
        expect(find.text('2 games and categories are blocked.'), findsOne);

        // iOS reports no block events, so the block log is hidden.
        await openTab(tester, 'Settings');
        expect(find.textContaining('Blocks recorded'), findsNothing);
      });
    });

    testWidgets('Phone permissions requests Screen Time access', (
      tester,
    ) async {
      await onIOS(() async {
        await pumpApp(tester);
        await openTab(tester, 'Settings');
        await tapText(tester, 'Phone permissions');
        expect(find.text('Screen Time access (required)'), findsOneWidget);
        expect(find.text('Not approved yet'), findsOneWidget);
        expect(find.textContaining('Accessibility'), findsNothing);

        await tapText(tester, 'Request access');
        expect(find.text('Approved'), findsOneWidget);
      });
    });
  });
}
