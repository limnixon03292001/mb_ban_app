import 'package:material_ui/material_ui.dart';

import '../core/ui/app_tokens.dart';

/// The "Plain Talk" design as a Material 3 theme, so standard widgets
/// (buttons, switches, the navigation bar, dialogs) already look right.
ThemeData buildAppTheme() {
  const colors = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.plum,
    onPrimary: AppColors.surface,
    primaryContainer: AppColors.lilac,
    onPrimaryContainer: AppColors.plum,
    secondary: AppColors.plum,
    onSecondary: AppColors.surface,
    secondaryContainer: AppColors.lilac,
    onSecondaryContainer: AppColors.plum,
    tertiary: AppColors.mintInk,
    onTertiary: AppColors.surface,
    error: Color(0xFF9B2C1E),
    onError: AppColors.surface,
    errorContainer: Color(0xFFFFE1DC),
    onErrorContainer: Color(0xFF9B2C1E),
    surface: AppColors.surface,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.muted,
    surfaceContainerLowest: AppColors.surface,
    surfaceContainerLow: AppColors.ground,
    surfaceContainer: AppColors.panel,
    surfaceContainerHigh: AppColors.stone,
    surfaceContainerHighest: AppColors.line,
    outline: AppColors.buttonBorder,
    outlineVariant: AppColors.line,
  );

  const buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.button)),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    scaffoldBackgroundColor: AppColors.ground,
    fontFamily: AppText.bodyFont,
    textTheme: TextTheme(
      displaySmall: AppText.display,
      headlineMedium: AppText.headline,
      headlineSmall: AppText.title,
      titleLarge: AppText.title,
      titleMedium: AppText.section,
      titleSmall: AppText.label,
      bodyLarge: AppText.body,
      bodyMedium: AppText.body,
      bodySmall: AppText.small,
      labelLarge: AppText.label,
      labelMedium: AppText.labelSmall,
      labelSmall: AppText.smallStrong,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.ground,
      foregroundColor: AppColors.plum,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: AppText.title,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: buttonShape,
        textStyle: AppText.label,
        backgroundColor: AppColors.plum,
        foregroundColor: AppColors.surface,
        disabledBackgroundColor: AppColors.stone,
        disabledForegroundColor: AppColors.stoneInk,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: buttonShape,
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.plum,
        side: const BorderSide(color: AppColors.buttonBorder, width: 1.5),
        textStyle: AppText.label,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: AppColors.plum,
        textStyle: AppText.label.copyWith(fontSize: 15),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: AppColors.plum),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(AppColors.surface),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.plum
            : AppColors.switchOff,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
      side: const BorderSide(color: AppColors.muted, width: 2),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.lilac,
      checkmarkColor: AppColors.plum,
      side: const BorderSide(color: AppColors.buttonBorder),
      labelStyle: AppText.labelSmall,
      shape: const StadiumBorder(),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: AppColors.lilac,
        selectedForegroundColor: AppColors.plum,
        side: const BorderSide(color: AppColors.buttonBorder),
        textStyle: AppText.labelSmall,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppColors.lilac,
      elevation: 0,
      height: 76,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => AppText.smallStrong
            .weight(
              states.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w600,
            )
            .copyWith(
              color: states.contains(WidgetState.selected)
                  ? AppColors.plum
                  : AppColors.muted,
            ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? AppColors.plum
              : AppColors.muted,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      hintStyle: AppText.body.copyWith(color: AppColors.muted),
      border: _fieldBorder(AppColors.line),
      enabledBorder: _fieldBorder(AppColors.line),
      focusedBorder: _fieldBorder(AppColors.plum),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: AppText.title,
      contentTextStyle: AppText.body.copyWith(color: AppColors.body),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.sheet)),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: AppColors.buttonBorder,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.divider,
      thickness: 1,
      space: 1,
    ),
    listTileTheme: ListTileThemeData(
      titleTextStyle: AppText.label,
      subtitleTextStyle: AppText.small,
      iconColor: AppColors.muted,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.toast,
      contentTextStyle: AppText.body
          .weight(FontWeight.w500)
          .copyWith(fontSize: 15, color: AppColors.surface),
      actionTextColor: AppColors.toastAction,
      behavior: SnackBarBehavior.floating,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.button)),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.plum,
    ),
  );
}

OutlineInputBorder _fieldBorder(Color color) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(AppRadius.button),
  borderSide: BorderSide(color: color),
);
