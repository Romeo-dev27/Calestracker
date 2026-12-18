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
    background: Color(0xFF09090B),
    surface: Color(0xFF111114),
    surfaceHigh: Color(0xFF18181B),
    border: Color(0xFF27272A),
    text: Color(0xFFFAFAFA),
    muted: Color(0xFFA1A1AA),
    accent: Color(0xFF10B981),
    accentText: Color(0xFF34D399),
    onAccent: Color(0xFF022C22),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
  );

  static const light = AppPalette(
    isDark: false,
    background: Color(0xFFF4F5F7),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFEEF0F3),
    border: Color(0xFFE2E4E9),
    text: Color(0xFF09090B),
    muted: Color(0xFF55555E),
    accent: Color(0xFF059669),
    accentText: Color(0xFF047857),
    onAccent: Color(0xFFFFFFFF),
    warning: Color(0xFFB45309),
    danger: Color(0xFFDC2626),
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
  static const background = Color(0xFF09090B);
  static const surface = Color(0xFF111114);
  static const surfaceHigh = Color(0xFF18181B);
  static const border = Color(0xFF27272A);
  static const textPrimary = Color(0xFFFAFAFA);
  static const textMuted = Color(0xFFA1A1AA);
  static const accent = Color(0xFF10B981);
  static const warning = Color(0xFFFBBF24);
}

/// Identité d'un Skill : badge (Pull / Push / Core) et couleur.
class SkillStyle {
  const SkillStyle(this.badge, this.color);

  final String badge;
  final Color color;

  static SkillStyle of(String skillId) => switch (skillId) {
    'pull' => const SkillStyle('Pull', Color(0xFF38BDF8)),
    'handstand' => const SkillStyle('Push', Color(0xFFA78BFA)),
    'front-lever' => const SkillStyle('Core', Color(0xFFF59E0B)),
    _ => const SkillStyle('Skill', Color(0xFF10B981)),
  };
}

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
          headlineMedium: GoogleFonts.inter(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
            color: p.text,
          ),
          titleLarge: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: p.text,
          ),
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
