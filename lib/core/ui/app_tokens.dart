import 'package:flutter/painting.dart';

/// "Plain Talk" design system: one plum ink, three status colours, two
/// typefaces. Status colours only ever mean one thing.
abstract final class AppColors {
  // Brand
  static const plum = Color(0xFF3B2266); // headlines, primary buttons
  static const plumPressed = Color(0xFF2A1650);
  static const lilac = Color(0xFFEDE6F8); // selected tab, step numbers
  static const focus = Color(0xFF8C6BD1);

  // Neutrals
  static const ink = Color(0xFF2E2638); // body text
  static const body = Color(0xFF5F5770); // supporting sentences
  static const muted = Color(0xFF6B6377); // helper text, 5:1 on ground
  static const ground = Color(0xFFF7F5FA); // screen background
  static const surface = Color(0xFFFFFFFF); // cards
  static const panel = Color(0xFFF3F0F7); // inset panels
  static const line = Color(0xFFE6E1EC); // borders, dividers
  static const cardBorder = Color(0xFFEEE9F3);
  static const divider = Color(0xFFF0ECF4); // rows inside cards
  static const buttonBorder = Color(0xFFD9D1E6);
  static const track = Color(0xFFE2DCEA); // progress, off switches
  static const switchOff = Color(0xFFCFC8D9);
  static const scrim = Color(0xFF4A4257);

  // Status: mint = protected / done, amber = needs you, stone = off / paused.
  static const mint = Color(0xFFDDF3E8);
  static const mintInk = Color(0xFF13684A);
  static const mintDot = Color(0xFF1E9A6B);
  static const mintTint = Color(0xFFEEF8F3);
  static const amber = Color(0xFFFDEBC8);
  static const amberInk = Color(0xFF6E4300);
  static const amberDot = Color(0xFFE09A00);
  static const stone = Color(0xFFECE8F0);
  static const stoneInk = Color(0xFF5A5266);
  static const stoneDot = Color(0xFF8E869A);

  // Feedback toast
  static const toast = Color(0xFF2E2638);
  static const toastAction = Color(0xFFD9C8FF);
  static const toastIcon = Color(0xFF8FE0BA);
}

/// Spacing scale; [edge] is the screen edge.
abstract final class AppSpace {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 20.0;
  static const edge = 24.0;
  static const xl = 32.0;
}

abstract final class AppRadius {
  static const small = 12.0; // small buttons, icon tiles
  static const button = 16.0;
  static const row = 20.0; // list cards
  static const card = 24.0; // large cards
  static const sheet = 28.0;
}

/// Type: Bricolage Grotesque for headlines only, Figtree for everything you
/// tap or read. Never below 13 px. Both are variable fonts, so the weight is
/// also set on the 'wght' axis.
abstract final class AppText {
  static const headlineFont = 'BricolageGrotesque';
  static const bodyFont = 'Figtree';

  /// Status sentences on Home, screen titles.
  static final display = _headline(32, 36);

  /// Onboarding and setup headlines.
  static final headline = _headline(30, 34.5);

  /// Sheet titles.
  static final title = _headline(26, 30);

  static final section = _body(17, 22, FontWeight.w700);
  static final body = _body(16, 24, FontWeight.w400);

  /// Supporting sentence under a headline.
  static final lead = body.copyWith(color: AppColors.body);

  /// List titles and buttons.
  static final label = _body(16, 22, FontWeight.w600);
  static final labelSmall = _body(14, 20, FontWeight.w600);
  static final small = _body(13, 18, FontWeight.w400, AppColors.muted);
  static final smallStrong = _body(13, 18, FontWeight.w600, AppColors.muted);

  static TextStyle _headline(double size, double lineHeight) => TextStyle(
    fontFamily: headlineFont,
    fontSize: size,
    height: lineHeight / size,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.015 * size,
    fontVariations: [
      const FontVariation('wght', 700),
      FontVariation('opsz', size.clamp(12, 96).toDouble()),
    ],
    color: AppColors.plum,
  );

  static TextStyle _body(
    double size,
    double lineHeight,
    FontWeight weight, [
    Color color = AppColors.ink,
  ]) => TextStyle(
    fontFamily: bodyFont,
    fontSize: size,
    height: lineHeight / size,
    fontWeight: weight,
    fontVariations: [FontVariation('wght', weight.value.toDouble())],
    color: color,
  );
}

extension AppTextStyle on TextStyle {
  /// Changes the weight on both the style and the variable font's axis.
  TextStyle weight(FontWeight weight) => copyWith(
    fontWeight: weight,
    fontVariations: [
      ...?fontVariations?.where((v) => v.axis != 'wght'),
      FontVariation('wght', weight.value.toDouble()),
    ],
  );
}
