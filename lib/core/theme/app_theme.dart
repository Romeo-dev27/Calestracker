import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Couleurs du design system, déclinées en clair et en sombre.
///
/// Accès via `context.pal` : toute l'UI lit la palette du thème actif.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.isDark,
    required this.background,
    required this.surface,
    required this.surfaceHigh,
    required this.border,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accentText,
    required this.onAccent,
    required this.warning,
    required this.danger,
  });

  final bool isDark;
  final Color background;
  final Color surface;
  final Color surfaceHigh;
  final Color border;
  final Color text;
  final Color muted;

  /// Accent électrique (anneaux, remplissages).
  final Color accent;

  /// Variante de l'accent lisible comme texte sur la surface.
  final Color accentText;
  final Color onAccent;
  final Color warning;
  final Color danger;

  static const dark = AppPalette(
    isDark: true,
    background: Color(0xFF0C0B0A),
    surface: Color(0xFF151312),
    surfaceHigh: Color(0xFF1F1C19),
    border: Color(0xFF2E2925),
    text: Color(0xFFF6F0E7),
    muted: Color(0xFFA89F93),
    accent: Color(0xFFFF5A2B),
    accentText: Color(0xFFFF7E52),
    onAccent: Color(0xFF1C0A03),
    warning: Color(0xFFFFC247),
    danger: Color(0xFFFF6B6B),
  );

  static const light = AppPalette(
    isDark: false,
    background: Color(0xFFF3EEE5),
    surface: Color(0xFFFBF8F2),
    surfaceHigh: Color(0xFFEAE3D7),
    border: Color(0xFFDCD3C3),
    text: Color(0xFF17130F),
    muted: Color(0xFF675E52),
    accent: Color(0xFFE5430F),
    accentText: Color(0xFFBF3509),
    onAccent: Color(0xFFFFFFFF),
    warning: Color(0xFF9A5B00),
    danger: Color(0xFFC62828),
  );

  Color get accentSoft => accent.withValues(alpha: isDark ? 0.14 : 0.12);

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceHigh: Color.lerp(surfaceHigh, other.surfaceHigh, t)!,
      border: Color.lerp(border, other.border, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentText: Color.lerp(accentText, other.accentText, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
    );
  }
}

extension PaletteContext on BuildContext {
  AppPalette get pal =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.dark;
}

/// Palette fixe (sombre) pour la carte de partage : l'image exportée doit
/// rester identique quel que soit le thème de l'app.
abstract final class AppColors {
  static const background = Color(0xFF0C0B0A);
  static const surface = Color(0xFF151312);
  static const surfaceHigh = Color(0xFF1F1C19);
  static const border = Color(0xFF2E2925);
  static const textPrimary = Color(0xFFF6F0E7);
  static const textMuted = Color(0xFFA89F93);
  static const accent = Color(0xFFFF5A2B);
  static const warning = Color(0xFFFFC247);
}

/// Identité d'un Skill : badge (Pull / Push / Core) et couleur.
class SkillStyle {
  const SkillStyle(this.badge, this.color);

  final String badge;
  final Color color;

  /// Couleurs des figures personnalisées (choisies de façon stable par id).
  static const _custom = [
    Color(0xFF6BB8FF),
    Color(0xFFB79CFF),
    Color(0xFFC5E84B),
    Color(0xFFFF8FB1),
    Color(0xFF4FD1C5),
  ];

  static SkillStyle of(String skillId) => switch (skillId) {
    'pull' => const SkillStyle('Pull', Color(0xFF6BB8FF)),
    'handstand' => const SkillStyle('Push', Color(0xFFB79CFF)),
    'front-lever' => const SkillStyle('Core', Color(0xFFC5E84B)),
    _ => SkillStyle(
      'Skill',
      _custom[skillId.codeUnits.fold<int>(0, (a, b) => a + b) % _custom.length],
    ),
  };
}

/// Style « affiche » : Barlow Condensed, pour titres et gros chiffres.
TextStyle displayStyle(
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w800,
  double letterSpacing = 0.4,
  double height = 1.0,
}) => GoogleFonts.barlowCondensed(
  fontSize: size,
  fontWeight: weight,
  letterSpacing: letterSpacing,
  height: height,
  color: color,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// Chiffres tabulaires : les compteurs ne « sautent » pas pendant un décompte.
const tabular = [FontFeature.tabularFigures()];

abstract final class AppTheme {
  static ThemeData dark() => _build(AppPalette.dark);
  static ThemeData light() => _build(AppPalette.light);

  static ThemeData _build(AppPalette p) {
    final brightness = p.isDark ? Brightness.dark : Brightness.light;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: p.accent,
          brightness: brightness,
        ).copyWith(
          surface: p.surface,
          primary: p.accent,
          onPrimary: p.onAccent,
          secondary: p.accent,
          onSurface: p.text,
          outline: p.border,
          outlineVariant: p.border,
          error: p.danger,
          surfaceContainerHighest: p.surfaceHigh,
        );
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.background,
      splashFactory: InkSparkle.splashFactory,
      extensions: [p],
    );
    final text = GoogleFonts.interTextTheme(base.textTheme)
        .apply(bodyColor: p.text, displayColor: p.text)
        .copyWith(
          headlineMedium: displayStyle(40, color: p.text, letterSpacing: 0.6),
          titleLarge: displayStyle(26, color: p.text),
          titleMedium: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            color: p.text,
          ),
        );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    return base.copyWith(
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: p.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: p.border),
        ),
      ),
      dividerColor: p.border,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: p.onAccent,
          shape: shape,
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.text,
          side: BorderSide(color: p.border),
          shape: shape,
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: p.accentText),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surfaceHigh,
        selectedColor: p.accentSoft,
        side: BorderSide(color: p.border),
        labelStyle: GoogleFonts.inter(
          fontWeight: FontWeight.w600,
          fontSize: 13,
          color: p.text,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        showCheckmark: false,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(shape),
          side: WidgetStatePropertyAll(BorderSide(color: p.border)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? p.accentSoft
                : Colors.transparent,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.accentText : p.muted,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.surfaceHigh,
        contentTextStyle: GoogleFonts.inter(color: p.text),
        shape: shape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.onAccent : p.muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.accent : p.surfaceHigh,
        ),
      ),
    );
  }
}
