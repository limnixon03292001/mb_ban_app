import 'package:app_1_ban_app/app/app.dart';
import 'package:app_1_ban_app/app/app_dependencies.dart';
import 'package:app_1_ban_app/core/platform/native_bridge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const channel = MethodChannel(NativeBridge.channelName);
  late Map<String, Object?> config;
  late bool accessibilityEnabled;

  setUp(() {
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
              return {
                'accessibilityServiceEnabled': accessibilityEnabled,
                'accessibilityServiceRunning': accessibilityEnabled,
              };
          }
          throw PlatformException(code: 'UNEXPECTED', message: call.method);
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Future<void> pumpApp(WidgetTester tester) async {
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
}
