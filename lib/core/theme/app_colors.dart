import 'package:flutter/material.dart';

/// The colours of the app, for dark and for light.
///
/// There is a cyan and a red layer that give one plain colour where they lie on
/// top of each other. The app, whose icon is cyan too, uses that everywhere for the
/// same thing: the layers are apart while something is going on, and together
/// when it is done. See `SplitRing` and `SplitButton`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.brightness,
    required this.background,
    required this.raised,
    required this.line,
    required this.text,
    required this.muted,
    required this.cyan,
    required this.red,
    required this.amber,
  });

  static const dark = AppColors(
    brightness: Brightness.dark,
    background: Color(0xFF000000),
    raised: Color(0xFF16191D),
    line: Color(0xFF2B3036),
    text: Color(0xFFFFFFFF),
    muted: Color(0xFFA0A9B2),
    cyan: layerCyan,
    red: Color(0xFFFF5C7C),
    amber: Color(0xFFFFB84D),
  );

  static const light = AppColors(
    brightness: Brightness.light,
    background: Color(0xFFFFFFFF),
    raised: Color(0xFFF1F3F5),
    line: Color(0xFFD9DEE3),
    text: Color(0xFF000000),
    muted: Color(0xFF59636C),
    cyan: Color(0xFF00737A),
    red: Color(0xFFC4123A),
    amber: Color(0xFF8A5600),
  );

  /// The two layers, for shapes. Text uses [cyan] and [red], which can be read
  /// on the background.
  static const layerCyan = Color(0xFF25F4EE);
  static const layerRed = Color(0xFFFE2C55);

  /// Behind white text that reports a problem.
  static const problem = Color(0xFFB3122F);

  final Brightness brightness;
  final Color background;

  /// Things that lie on the background: fields, sheets, groups.
  final Color raised;
  final Color line;

  /// Text, and what the two layers give together.
  final Color text;
  final Color muted;
  final Color cyan;
  final Color red;
  final Color amber;

  /// Makes [text] out of [layerCyan] and [layerRed] where they overlap: light
  /// adds up on black, ink takes away from white.
  BlendMode get layerBlend =>
      brightness == Brightness.dark ? BlendMode.plus : BlendMode.modulate;

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: mix(background, other.background),
      raised: mix(raised, other.raised),
      line: mix(line, other.line),
      text: mix(text, other.text),
      muted: mix(muted, other.muted),
      cyan: mix(cyan, other.cyan),
      red: mix(red, other.red),
      amber: mix(amber, other.amber),
    );
  }
}

extension AppColorsOf on BuildContext {
  AppColors get colors {
    final theme = Theme.of(this);
    return theme.extension<AppColors>() ??
        (theme.brightness == Brightness.dark ? AppColors.dark : AppColors.light);
  }
}
