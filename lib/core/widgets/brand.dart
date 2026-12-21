import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Logo officiel : barre de traction fusionnée au « C » athlétique tranché,
/// en crème sur squircle orange. Identique aux icônes web / PWA
/// (tool/generate_icons.py), donc indépendant du thème clair / sombre.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _MarkPainter());
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter();

  /// Géométrie dans un repère 512 × 512.
  static const _box = Rect.fromLTWH(0, 0, 512, 512);
  static final Path _glyph = _buildGlyph();

  static Path _buildGlyph() {
    const center = Offset(255, 299);
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: center, radius: 129))
      ..addOval(Rect.fromCircle(center: center, radius: 65.7));
    final cuts = Path()..addRect(const Rect.fromLTRB(255, 270, 400, 328));
    // Deux tranches à 45° : bandes a <= x + y <= b, à partir de y = top.
    for (final (a, b, top) in const [
      (461.0, 482.0, 0.0),
      (628.0, 649.0, 299.0),
    ]) {
      cuts.addPolygon([
        Offset(a - top, top),
        Offset(b - top, top),
        Offset(b - 512, 512),
        Offset(a - 512, 512),
      ], true);
    }
    return Path.combine(PathOperation.difference, ring, cuts)
      ..addRRect(RRect.fromLTRBR(74, 98, 438, 150, const Radius.circular(26)));
  }

  @override
  void paint(Canvas canvas, Size s) {
    canvas.save();
    canvas.scale(s.width / 512, s.height / 512);
    canvas.drawRRect(
      RRect.fromRectAndRadius(_box, const Radius.circular(128)),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFF97316), Color(0xFFEF4710)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(_box),
    );
    canvas.drawPath(_glyph, Paint()..color = const Color(0xFFFAFAF9));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) => false;
}

/// Logo + nom en capitales condensées.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.fontSize = 24, this.showMark = true});

  final double fontSize;
  final bool showMark;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showMark) ...[
          BrandMark(size: fontSize * 1.45),
          SizedBox(width: fontSize * 0.4),
        ],
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'CALES',
                style: displayStyle(
                  fontSize,
                  color: p.text,
                  letterSpacing: 1.6,
                ),
              ),
              TextSpan(
                text: 'TRACKER',
                style: displayStyle(
                  fontSize,
                  color: p.accent,
                  letterSpacing: 1.6,
                ),
              ),
            ],
          ),
          maxLines: 1,
        ),
      ],
    );
  }
}

/// Fond de l'app : halo braise discret + fines hachures (texture « craie »).
class Backdrop extends StatelessWidget {
  const Backdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _BackdropPainter(p.accent, p.isDark, p.text),
        ),
      ),
    );
  }
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.accent, this.dark, this.ink);

  final Color accent;
  final bool dark;
  final Color ink;

  @override
  void paint(Canvas canvas, Size s) {
    final glow = Paint()
      ..shader =
          RadialGradient(
            colors: [
              accent.withValues(alpha: dark ? 0.16 : 0.13),
              accent.withValues(alpha: 0),
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(s.width * 0.9, -s.height * 0.05),
              radius: s.shortestSide * 0.95,
            ),
          );
    canvas.drawRect(Offset.zero & s, glow);
    final hatch = Paint()
      ..color = ink.withValues(alpha: dark ? 0.022 : 0.03)
      ..strokeWidth = 1;
    for (double x = -s.height; x < s.width; x += 9) {
      canvas.drawLine(Offset(x, s.height), Offset(x + s.height, 0), hatch);
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter old) =>
      old.accent != accent || old.dark != dark || old.ink != ink;
}
