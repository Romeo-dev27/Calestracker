import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Logo : une barre de traction au-dessus d'un « C » ouvert (le tireur).
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return CustomPaint(
      size: Size.square(size),
      painter: _MarkPainter(
        top: p.isDark ? const Color(0xFFFF8A4C) : const Color(0xFFFF6A33),
        bottom: p.isDark ? const Color(0xFFE63E10) : const Color(0xFFD23A0B),
        glyph: const Color(0xFFFFF4EA),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.top, required this.bottom, required this.glyph});

  final Color top;
  final Color bottom;
  final Color glyph;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & s,
      Radius.circular(w * 0.3),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = LinearGradient(
          colors: [top, bottom],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Offset.zero & s),
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.11
      ..color = glyph;
    // Barre de traction.
    canvas.drawLine(
      Offset(w * 0.2, w * 0.26),
      Offset(w * 0.8, w * 0.26),
      stroke,
    );
    // « C » : arc ouvert à droite, sous la barre.
    canvas.drawArc(
      Rect.fromCircle(center: Offset(w * 0.5, w * 0.6), radius: w * 0.2),
      math.pi * 0.28,
      math.pi * 1.44,
      false,
      stroke,
    );
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.top != top || old.bottom != bottom || old.glyph != glyph;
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
