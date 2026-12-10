/// The app's name as shown in the UI. Placeholder until the final name is
/// chosen; change it here only.
const appName = 'Karl Adrian De Rama';

/// The names Android shows in its own settings lists (AndroidManifest.xml and
/// res/values/strings.xml). The setup guides quote these, because that is what
/// a parent has to look for. Keep them in sync with the Android files.
abstract final class AndroidLabels {
  /// The app in lists such as Settings › Usage access.
  static const app = 'App Blocker';

  /// The accessibility service in Settings › Accessibility.
  static const accessibilityService = 'App Blocker protection';
}
