import 'package:flutter/material.dart';

/// Semantic colors for one brightness. Read them with `context.palette`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color background;
  final Color surface;

  /// Controls and wells that sit on a [surface].
  final Color surfaceHigh;
  final Color outline;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color onAccent;

  /// Quiet accent fill, used behind [accent]-colored content.
  final Color accentSoft;
  final Color success;
  final Color warning;
  final Color danger;

  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceHigh,
    required this.outline,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.success,
    required this.warning,
    required this.danger,
  });

  static const dark = AppPalette(
    background: Color(0xFF0B111C),
    surface: Color(0xFF151D2B),
    surfaceHigh: Color(0xFF202A3B),
    outline: Color(0xFF2A364A),
    textPrimary: Color(0xFFF1F5FB),
    textSecondary: Color(0xFFABB7CA),
    textMuted: Color(0xFF8592A8),
    accent: Color(0xFF5CC4F5),
    onAccent: Color(0xFF04202E),
    accentSoft: Color(0xFF14344A),
    success: Color(0xFF4FD1A0),
    warning: Color(0xFFF5BD4F),
    danger: Color(0xFFFF8A98),
  );

  static const light = AppPalette(
    background: Color(0xFFF3F6FA),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFEAF0F6),
    outline: Color(0xFFDCE4ED),
    textPrimary: Color(0xFF101A2B),
    textSecondary: Color(0xFF45546A),
    textMuted: Color(0xFF5F6E84),
    accent: Color(0xFF0670A8),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFDDF0FA),
    success: Color(0xFF0B7A55),
    warning: Color(0xFF8F5B00),
    danger: Color(0xFFC22B45),
  );

  bool get isDark => background.computeLuminance() < 0.5;

  /// Category colors are user-chosen brights; darken them on light surfaces so
  /// text and icons stay legible.
  Color legible(Color color) {
    if (isDark) return color;
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withLightness(hsl.lightness.clamp(0.0, 0.34))
        .withSaturation(hsl.saturation.clamp(0.0, 0.85))
        .toColor();
  }

  Color get warningSoft =>
      isDark ? tint(warning) : const Color(0xFFFFF0D0);

  Color tint(Color color) => color.withValues(alpha: isDark ? 0.16 : 0.14);

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceHigh: mix(surfaceHigh, other.surfaceHigh),
      outline: mix(outline, other.outline),
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      textMuted: mix(textMuted, other.textMuted),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      accentSoft: mix(accentSoft, other.accentSoft),
      success: mix(success, other.success),
      warning: mix(warning, other.warning),
      danger: mix(danger, other.danger),
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
}

/// Category and tag colors. Stored with custom tags, so keep existing values.
class AppColors {
  AppColors._();

  static const Color catWork = Color(0xFF38BDF8);
  static const Color catStudy = Color(0xFF818CF8);
  static const Color catFinance = Color(0xFFFBBF24);
  static const Color catHealth = Color(0xFF34D399);
  static const Color catEvent = Color(0xFFFB7185);
  static const Color catPersonal = Color(0xFFC084FC);

  static const List<Color> tagPalette = [
    catWork,
    catStudy,
    catEvent,
    catHealth,
    catFinance,
    catPersonal,
  ];
}
