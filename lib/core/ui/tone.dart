import 'package:flutter/painting.dart';

import 'app_tokens.dart';

/// Status colours. Each only ever means one thing, and colour is never the
/// only signal: it always comes with words.
enum Tone {
  /// Protected, done, allowed.
  protected(AppColors.mintInk, AppColors.mint, AppColors.mintDot),

  /// Needs the parent.
  attention(AppColors.amberInk, AppColors.amber, AppColors.amberDot),

  /// Off, paused, not started.
  paused(AppColors.stoneInk, AppColors.stone, AppColors.stoneDot),

  /// Neutral brand emphasis (step numbers, selected items).
  brand(AppColors.plum, AppColors.lilac, AppColors.plum);

  const Tone(this.foreground, this.background, this.dot);

  final Color foreground;
  final Color background;
  final Color dot;
}
