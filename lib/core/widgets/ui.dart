import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Largeur maximale du contenu sur grand écran.
const double kContentMaxWidth = 1240;

/// Seuil mobile / tablette-desktop.
const double kWideBreakpoint = 768;

bool isWide(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= kWideBreakpoint;

/// Page défilante : contenu centré (max 1100 px), marges confortables et
/// espace réservé pour la barre flottante sur mobile.
class PageBody extends StatelessWidget {
  const PageBody({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.children,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final theme = Theme.of(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        wide ? 32 : 16,
        wide ? 32 : 20,
        wide ? 32 : 16,
        wide ? 40 : 120,
      ),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kContentMaxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title.toUpperCase(),
                            style: theme.textTheme.headlineMedium,
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              subtitle!,
                              style: TextStyle(
                                color: context.pal.muted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (trailing != null) trailing!,
                  ],
                ),
                const SizedBox(height: 20),
                ...children,
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Grille « bento » : [items] répartis sur [maxColumns] colonnes sur grand
/// écran (≥ 768 px), une seule colonne sur mobile. Un élément peut occuper
/// toute la largeur via [BentoItem.span].
///
/// Sur 2 colonnes, la grille est une maçonnerie (masonry) : deux colonnes
/// verticales indépendantes, chaque carte rejoignant la colonne la moins
/// haute. Une carte plus haute que sa voisine ne laisse donc aucun vide sous
/// la plus courte.
class BentoItem {
  const BentoItem(this.child, {this.span = 1, this.weight = 1});
  final Widget child;
  final int span;

  /// Hauteur relative estimée de la carte : sert à équilibrer les colonnes
  /// (la hauteur réelle n'est connue qu'après la mise en page).
  final double weight;
}

class Bento extends StatelessWidget {
  const Bento({
    super.key,
    required this.items,
    this.maxColumns = 2,
    this.gap = 16,
  });

  final List<BentoItem> items;
  final int maxColumns;
  final double gap;

  /// Nombre de colonnes pour une largeur disponible donnée.
  int columnsFor(BuildContext context, double width) {
    if (!isWide(context)) return 1;
    if (width >= 900) return maxColumns;
    if (width >= 600) return math.min(2, maxColumns);
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cols = columnsFor(context, c.maxWidth);
        if (cols == 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) SizedBox(height: gap),
                items[i].child,
              ],
            ],
          );
        }
        if (cols > 2) return _grid(c.maxWidth, cols);
        return _masonry();
      },
    );
  }

  /// 3 colonnes et plus : grille en lignes (éléments de largeur variable).
  Widget _grid(double width, int cols) {
    final colW = (width - gap * (cols - 1)) / cols;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [
        for (final it in items)
          SizedBox(
            width:
                colW * math.min(it.span, cols) +
                gap * (math.min(it.span, cols) - 1),
            child: it.child,
          ),
      ],
    );
  }

  Widget _masonry() {
    final blocks = <Widget>[];
    var left = <Widget>[];
    var right = <Widget>[];
    var hl = 0.0;
    var hr = 0.0;

    void flush() {
      if (left.isEmpty && right.isEmpty) return;
      blocks.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _column(left)),
            SizedBox(width: gap),
            Expanded(child: _column(right)),
          ],
        ),
      );
      left = [];
      right = [];
      hl = 0;
      hr = 0;
    }

    for (final it in items) {
      if (it.span >= 2) {
        flush();
        blocks.add(it.child);
        continue;
      }
      if (hl <= hr) {
        left.add(it.child);
        hl += it.weight;
      } else {
        right.add(it.child);
        hr += it.weight;
      }
    }
    flush();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < blocks.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          blocks[i],
        ],
      ],
    );
  }

  Widget _column(List<Widget> cards) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < cards.length; i++) ...[
        if (i > 0) SizedBox(height: gap),
        cards[i],
      ],
    ],
  );
}

/// Carte standard : surface élevée, bordure fine 1 px.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
    this.glow,
    this.hero = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  /// Carte « affiche » : dégradé braise (le héros de l'écran).
  final bool hero;

  /// Couleur de halo discret (élément actif / objectif atteint).
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final radius = BorderRadius.circular(20);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      decoration: BoxDecoration(
        color: p.surface,
        gradient: hero
            ? LinearGradient(
                colors: p.isDark
                    ? const [Color(0xFF2A1810), Color(0xFF151312)]
                    : const [Color(0xFFFFE4D6), Color(0xFFFBF8F2)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : LinearGradient(
                colors: [
                  Color.lerp(p.surface, p.text, p.isDark ? 0.035 : 0)!,
                  p.surface,
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
        borderRadius: radius,
        border: Border.all(
          color: glow != null
              ? glow!.withValues(alpha: 0.5)
              : hero
              ? p.accent.withValues(alpha: 0.35)
              : p.border,
        ),
        boxShadow: [
          if (glow != null && p.isDark)
            BoxShadow(
              color: glow!.withValues(alpha: 0.10),
              blurRadius: 24,
              spreadRadius: -4,
            ),
          if (!p.isDark)
            const BoxShadow(
              color: Color(0x0F101828),
              blurRadius: 12,
              offset: Offset(0, 2),
            ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Petite étiquette arrondie.
class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    // En clair, le texte est assombri pour rester lisible sur fond pâle.
    final fg = context.pal.isDark
        ? color
        : Color.lerp(color, Colors.black, 0.5)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Léger effet d'échelle au toucher.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    required this.onTap,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback onTap;
  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && widget.enabled) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapCancel: () => _set(false),
      onTapUp: (_) => _set(false),
      onTap: widget.enabled ? widget.onTap : null,
      child: AnimatedScale(
        scale: _down ? 0.93 : 1,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Anneau de progression animé (style Apple Fitness) avec halo discret.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    required this.size,
    this.stroke = 14,
    this.color,
    this.child,
    this.glow = true,
  });

  final double value;
  final double size;
  final double stroke;
  final Color? color;
  final Widget? child;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(
            value: v,
            stroke: stroke,
            track: p.surfaceHigh,
            color: color ?? p.accent,
            glow: glow && p.isDark,
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.value,
    required this.stroke,
    required this.track,
    required this.color,
    required this.glow,
  });

  final double value;
  final double stroke;
  final Color track;
  final Color color;
  final bool glow;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2 + 4);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawArc(arcRect, 0, math.pi * 2, false, base);
    if (value <= 0) return;
    final sweep = math.pi * 2 * value;
    final shader = SweepGradient(
      startAngle: 0,
      endAngle: math.pi * 2,
      transform: const GradientRotation(-math.pi / 2),
      colors: [const Color(0xFFFFC247).withValues(alpha: 0.85), color],
    ).createShader(arcRect);
    if (glow) {
      canvas.drawArc(
        arcRect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }
    canvas.drawArc(
      arcRect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = shader,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}

/// Barre de progression fine et animée.
class SlimBar extends StatelessWidget {
  const SlimBar({
    super.key,
    required this.value,
    required this.color,
    this.height = 6,
  });

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: value.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => LinearProgressIndicator(
          value: v,
          minHeight: height,
          backgroundColor: context.pal.surfaceHigh,
          color: color,
        ),
      ),
    );
  }
}

/// Titre de section discret.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10, left: 2),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
        color: context.pal.muted,
      ),
    ),
  );
}

/// Avatar de profil : pastille colorée avec l'initiale.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.initial,
    required this.color,
    this.size = 36,
  });

  final String initial;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [color, Color.lerp(color, Colors.black, 0.35)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Text(
        initial,
        style: displayStyle(
          size * 0.55,
          color: color.computeLuminance() > 0.45
              ? const Color(0xFF17130F)
              : Colors.white,
        ),
      ),
    );
  }
}
