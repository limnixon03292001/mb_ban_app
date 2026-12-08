/// State of the one special permission this approach needs.
class PermissionStatus {
  const PermissionStatus({
    required this.accessibilityServiceEnabled,
    required this.accessibilityServiceRunning,
  });

  static const unknown = PermissionStatus(
    accessibilityServiceEnabled: false,
    accessibilityServiceRunning: false,
  );

  /// The user switched the service on in Settings > Accessibility.
  final bool accessibilityServiceEnabled;

  /// The system has actually bound the service. It can be false while enabled,
  /// e.g. right after a force-stop, until Android rebinds it.
  final bool accessibilityServiceRunning;

  bool get canBlock =>
      accessibilityServiceEnabled && accessibilityServiceRunning;

  factory PermissionStatus.fromMap(Map<String, Object?> map) =>
      PermissionStatus(
        accessibilityServiceEnabled:
            map['accessibilityServiceEnabled'] as bool? ?? false,
        accessibilityServiceRunning:
            map['accessibilityServiceRunning'] as bool? ?? false,
      );
}
