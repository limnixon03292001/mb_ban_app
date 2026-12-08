import 'dart:typed_data';

class InstalledApp {
  const InstalledApp({
    required this.packageName,
    required this.label,
    required this.icon,
    required this.isSystemApp,
  });

  final String packageName;
  final String label;

  /// PNG bytes of the app icon.
  final Uint8List icon;

  /// Preinstalled app (e.g. Chrome, Settings). Still launchable, listed after user apps.
  final bool isSystemApp;

  factory InstalledApp.fromMap(Map<Object?, Object?> map) => InstalledApp(
    packageName: map['packageName'] as String,
    label: map['label'] as String,
    icon: map['icon'] as Uint8List,
    isSystemApp: map['isSystemApp'] as bool? ?? false,
  );
}
