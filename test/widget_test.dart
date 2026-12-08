import 'package:app_1_ban_app/app/app.dart';
import 'package:app_1_ban_app/app/app_dependencies.dart';
import 'package:app_1_ban_app/core/platform/native_bridge.dart';
import 'package:app_1_ban_app/features/schedules/domain/app_rule.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const channel = MethodChannel(NativeBridge.channelName);
  late Map<String, Object?> config;
  late bool accessibilityEnabled;
  String? storedPin;
  late bool screenTimeAuthorized;
  late bool screenLockSettingsOpened;
  late Map<String, Object?> appRules;
  late bool usageAccessGranted;

  setUp(() {
    storedPin = null;
    screenTimeAuthorized = false;
    screenLockSettingsOpened = false;
    appRules = {};
    usageAccessGranted = false;
    config = {
      'protectionEnabled': false,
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
              };
            case 'requestScreenTimeAccess':
              screenTimeAuthorized = true;
              return {'screenTimeAuthorized': true};
            case 'openScreenLockSettings':
              screenLockSettingsOpened = true;
              return null;
            case 'requestPinRecovery':
              config = {
                ...config,
                'pinRecoveryAvailableAtMillis': DateTime.now()
                    .add(const Duration(hours: 24))
                    .millisecondsSinceEpoch,
              };
              return config;
            case 'cancelPinRecovery':
              config = {...config, 'pinRecoveryAvailableAtMillis': 0};
              return config;
            case 'completePinRecovery':
              config = {
                ...config,
                'strictModeEnabled': false,
                'pinRecoveryAvailableAtMillis': 0,
              };
              return config;
            case 'getAppRules':
              return {
                'usageAccessGranted': usageAccessGranted,
                'apps': [
                  for (final pkg in config['blockedPackages'] as List<String>)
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
              };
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

  Future<void> pumpApp(WidgetTester tester) async {
    // A phone-sized screen, so the whole home screen is built.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppBlockerApp(dependencies: AppDependencies.create()),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows persisted config and block statistics', (tester) async {
    await pumpApp(tester);

    expect(find.text('Protection is OFF'), findsOneWidget);
    expect(find.text('1 selected'), findsOneWidget);
    expect(find.text('Blocks recorded: 3'), findsOneWidget);
    expect(
      find.text('Last: com.roblox.client at 2026-12-08 10:30:00'),
      findsOneWidget,
    );
  });

  testWidgets('enabling protection is sent to native code', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Enable protection'));
    await tester.pumpAndSettle();

    expect(config['protectionEnabled'], isTrue);
    expect(find.text('Protection is ACTIVE'), findsOneWidget);
  });

  testWidgets('warns when protection is on but the service is off', (
    tester,
  ) async {
    config = {...config, 'protectionEnabled': true};
    accessibilityEnabled = false;

    await pumpApp(tester);

    expect(find.text('Protection is ON but NOT ACTIVE'), findsOneWidget);
    expect(find.text('Action required'), findsOneWidget);
  });

  group('Strict mode', () {
    Future<void> enterPin(WidgetTester tester, String label, String pin) =>
        tester.enterText(find.widgetWithText(TextField, label), pin);

    testWidgets('requires matching PINs, then locks the controls', (
      tester,
    ) async {
      await pumpApp(tester);

      await tester.tap(find.text('Turn on Strict mode'));
      await tester.pumpAndSettle();
      await enterPin(tester, 'PIN', '1234');
      await enterPin(tester, 'Repeat PIN', '9999');
      await tester.tap(find.text('Turn on'));
      await tester.pump();
      expect(find.text('The PINs do not match.'), findsOneWidget);
      expect(storedPin, isNull);

      await enterPin(tester, 'Repeat PIN', '1234');
      await tester.tap(find.text('Turn on'));
      await tester.pumpAndSettle();

      expect(storedPin, '1234');
      expect(find.text('Strict mode is ON'), findsOneWidget);
      expect(find.text('Locked by Strict mode'), findsOneWidget);

      // The protection switch is disabled: tapping it changes nothing.
      await tester.tap(find.text('Enable protection'));
      await tester.pumpAndSettle();
      expect(config['protectionEnabled'], isTrue);
    });

    testWidgets('shows the native error for a wrong PIN and unlocks with the '
        'right one', (tester) async {
      storedPin = '4321';
      config = {
        ...config,
        'strictModeEnabled': true,
        'protectionEnabled': true,
      };
      await pumpApp(tester);

      await tester.tap(find.text('Unlock with PIN'));
      await tester.pumpAndSettle();
      await enterPin(tester, 'PIN', '0000');
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();
      expect(find.text('Wrong PIN. 4 attempt(s) left.'), findsOneWidget);
      expect(find.text('Strict mode is ON'), findsOneWidget);

      await tester.tap(find.text('Unlock with PIN'));
      await tester.pumpAndSettle();
      await enterPin(tester, 'PIN', '4321');
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();
      expect(find.text('Strict mode is off'), findsOneWidget);
    });

    testWidgets('needs a phone screen lock before it can be turned on', (
      tester,
    ) async {
      config = {...config, 'deviceSecure': false};
      await pumpApp(tester);

      expect(find.text('Turn on Strict mode'), findsNothing);
      await tester.tap(find.text('Set up screen lock'));
      await tester.pumpAndSettle();
      expect(screenLockSettingsOpened, isTrue);
    });
  });

  group('Forgot PIN', () {
    setUp(() {
      config = {
        ...config,
        'strictModeEnabled': true,
        'protectionEnabled': true,
      };
    });

    testWidgets('starts a visible countdown that anyone can cancel', (
      tester,
    ) async {
      await pumpApp(tester);

      await tester.tap(find.text('Forgot PIN?'));
      await tester.pumpAndSettle();
      expect(find.textContaining('24 h later'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(find.text('PIN reset requested. Available in 24 h.'), findsOne);
      expect(find.text('Reset PIN now'), findsNothing);
      expect(find.text('Strict mode is ON'), findsOneWidget);

      await tester.tap(find.text('Cancel reset request'));
      await tester.pumpAndSettle();
      expect(find.text('Forgot PIN?'), findsOneWidget);
    });

    testWidgets('after the wait, resetting turns Strict mode off', (
      tester,
    ) async {
      config = {
        ...config,
        'pinRecoveryAvailableAtMillis': DateTime.now()
            .subtract(const Duration(minutes: 1))
            .millisecondsSinceEpoch,
      };
      await pumpApp(tester);

      await tester.tap(find.text('Reset PIN now'));
      await tester.pumpAndSettle();
      expect(find.text('Strict mode is off'), findsOneWidget);
    });
  });

  group('Schedules & time limits', () {
    Future<void> openSchedules(WidgetTester tester) async {
      await pumpApp(tester);
      await tester.tap(find.text('Schedules & time limits'));
      await tester.pumpAndSettle();
    }

    testWidgets('a parent allows Roblox on weekdays, 1 hour a day', (
      tester,
    ) async {
      await openSchedules(tester);
      expect(find.text('Always blocked'), findsOneWidget);
      // Without Usage access the screen explains what doesn't work.
      expect(find.text('Open Usage access settings'), findsOneWidget);

      await tester.tap(find.text('Roblox'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Allowed at set times'));
      await tester.pumpAndSettle();
      expect(find.text('Allowed every day · max 1 h a day'), findsOneWidget);

      await tester.tap(find.text('Sat'));
      await tester.tap(find.text('Sun'));
      await tester.pumpAndSettle();
      expect(find.text('Allowed Mon–Fri · max 1 h a day'), findsOneWidget);

      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();
      expect(appRules['com.roblox.client'], {
        'allowedDays': [1, 2, 3, 4, 5],
        'startMinute': null,
        'endMinute': null,
        'dailyLimits': {1: 60, 2: 60, 3: 60, 4: 60, 5: 60},
      });
      // Back on the list, with the new rule.
      expect(find.text('Allowed Mon–Fri · max 1 h a day'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('1 app(s) allowed at set times'), findsOneWidget);
    });

    testWidgets('a parent gives more time on weekends', (tester) async {
      await openSchedules(tester);
      await tester.tap(find.text('Roblox'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Allowed at set times'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Same limit every day'));
      await tester.pumpAndSettle();
      // One dropdown per day, each starting from the common 1 h.
      expect(find.text('1 h a day'), findsNWidgets(7));

      for (final day in [6, 7]) {
        await tester.tap(find.byKey(ValueKey('limit-$day')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('3 h a day').last);
        await tester.pumpAndSettle();
      }
      expect(
        find.text('Allowed every day · max 1 h Mon–Fri; 3 h weekends'),
        findsOneWidget,
      );

      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();
      expect(
        (appRules['com.roblox.client'] as Map<Object?, Object?>)['dailyLimits'],
        {1: 60, 2: 60, 3: 60, 4: 60, 5: 60, 6: 180, 7: 180},
      );
    });

    testWidgets('restricting the hours shows them in the summary', (
      tester,
    ) async {
      await openSchedules(tester);
      await tester.tap(find.text('Roblox'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Allowed at set times'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('All day'));
      await tester.pumpAndSettle();
      expect(find.text('15:00'), findsOneWidget);
      expect(find.text('18:00'), findsOneWidget);
      expect(
        find.text('Allowed every day, 15:00–18:00 · max 1 h a day'),
        findsOneWidget,
      );

      // Unselecting every day is not a valid schedule.
      for (final day in AppRule.dayNames) {
        await tester.tap(find.text(day));
      }
      await tester.pumpAndSettle();
      expect(find.text('Pick at least one day.'), findsOneWidget);
      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();
      expect(appRules, isEmpty);
    });

    testWidgets('shows today\'s usage and locks editing in Strict mode', (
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
      await openSchedules(tester);

      expect(find.text('Open Usage access settings'), findsNothing);
      expect(
        find.text(
          'Allowed every day · max 1 h a day\nUsed today: 25 min of 1 h',
        ),
        findsOneWidget,
      );
      expect(find.text('Locked by Strict mode'), findsOneWidget);

      await tester.tap(find.text('Roblox'));
      await tester.pumpAndSettle();
      expect(find.text('Allowed at set times'), findsNothing);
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

    testWidgets('Blocked applications opens Apple\'s picker', (tester) async {
      await onIOS(() async {
        screenTimeAuthorized = true;
        config = {
          ...config,
          'blockedPackages': <String>[],
          'blockedAppCount': 0,
          'blockCount': 0,
        };
        await pumpApp(tester);
        expect(find.text('0 selected'), findsOneWidget);
        // iOS reports no block events, so the block log is hidden.
        expect(find.textContaining('Blocks recorded'), findsNothing);

        await tester.tap(find.text('Blocked applications'));
        await tester.pumpAndSettle();
        expect(find.text('2 selected'), findsOneWidget);
      });
    });

    testWidgets('Permissions screen requests Screen Time access', (
      tester,
    ) async {
      await onIOS(() async {
        await pumpApp(tester);
        await tester.tap(find.text('Permissions'));
        await tester.pumpAndSettle();
        expect(find.text('Screen Time access (required)'), findsOneWidget);
        expect(find.text('Not approved yet'), findsOneWidget);
        expect(find.textContaining('Accessibility'), findsNothing);

        await tester.tap(find.text('Request access'));
        await tester.pumpAndSettle();
        expect(find.text('Approved'), findsOneWidget);
      });
    });
  });
}
