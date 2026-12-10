/// State of the special permissions each platform needs.
class PermissionStatus {
  const PermissionStatus({
    required this.granted,
    required this.active,
    this.usageAccessGranted = false,
    this.notificationsAllowed = false,
  });

  static const unknown = PermissionStatus(granted: false, active: false);

  /// Android: the accessibility service is switched on in Settings.
  /// iOS: Screen Time access was approved (by a parent, in child mode).
  final bool granted;

  /// Android: the system has actually bound the service. It can be false while
  /// granted, e.g. right after a force-stop. iOS: same as [granted].
  final bool active;

  /// Android: "Usage access", needed only for daily time limits and for closing
  /// an app that is open when its allowed time ends.
  final bool usageAccessGranted;

  /// Android: notifications are allowed, for the "closes in 5 min" warnings.
  final bool notificationsAllowed;

  bool get canBlock => granted && active;

  factory PermissionStatus.fromMap(Map<String, Object?> map) {
    final screenTimeAuthorized = map['screenTimeAuthorized'] as bool?;
    if (screenTimeAuthorized != null) {
      return PermissionStatus(
        granted: screenTimeAuthorized,
        active: screenTimeAuthorized,
      );
    }
    return PermissionStatus(
      granted: map['accessibilityServiceEnabled'] as bool? ?? false,
      active: map['accessibilityServiceRunning'] as bool? ?? false,
      usageAccessGranted: map['usageAccessGranted'] as bool? ?? false,
      notificationsAllowed: map['notificationsAllowed'] as bool? ?? false,
    );
  }
}
