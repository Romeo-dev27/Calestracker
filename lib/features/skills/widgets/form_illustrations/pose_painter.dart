import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'pose_spec.dart';

/// Dessine une silhouette de profil + son décor + ses repères de forme.
/// Tout est vectoriel et teinté par la palette active (clair / sombre).
class PosePainter extends CustomPainter {
  PosePainter({
    required this.spec,
    required this.body,
    required this.scene,
    required this.cue,
    required this.fill,
  });

  final PoseSpec spec;

  /// Couleur de la silhouette.
  final Color body;

  /// Couleur du décor (barre, sol, mur).
  final Color scene;

  /// Couleur des repères de forme (accent).
  final Color cue;

  /// Fond de la tête (surface de la carte).
  final Color fill;

  static const double _pad = 14;
  static const double _maxScale = 2.4;

  @override
  void paint(Canvas canvas, Size size) {
    final g = PoseGeometry(spec);
    final pts = g.all;

    // Décor : calculé en coordonnées du modèle.
    final xs = pts.map((o) => o.dx), ys = pts.map((o) => o.dy);
    var minX = xs.reduce(math.min), maxX = xs.reduce(math.max);
    var minY = ys.reduce(math.min), maxY = ys.reduce(math.max);

    final hands = [g.hand, if (spec.arm2OnBar && g.hand2 != null) g.hand2!];
    double? barY, floorY, wallX;
    if (spec.scene.contains(Scene.bar)) {
      barY = hands.map((o) => o.dy).reduce(math.min);
    }
    if (spec.scene.contains(Scene.floor)) {
      floorY = spec.floorJoints
          .map((j) => g.at(j).dy)
          .reduce((a, b) => math.max(a, b));
    }
    if (spec.scene.contains(Scene.wall)) {
      wallX = spec.wallRight ? maxX + 2.5 : minX - 2.5;
    }
    final bx0 = hands.map((o) => o.dx).reduce(math.min) - 12;
    final bx1 = hands.map((o) => o.dx).reduce(math.max) + 12;
    if (barY != null) {
      minX = math.min(minX, bx0);
      maxX = math.max(maxX, bx1);
      minY = math.min(minY, barY - 3);
    }
    if (floorY != null) {
      maxY = math.max(maxY, floorY + 2);
      minX -= 8;
      maxX += 8;
    }
    if (wallX != null) {
      minX = math.min(minX, wallX);
      maxX = math.max(maxX, wallX);
    }
    minX -= kHeadRadius;
    maxX += kHeadRadius;
    minY -= kHeadRadius;
    maxY += kHeadRadius;

    final bw = math.max(maxX - minX, 1), bh = math.max(maxY - minY, 1);
    final scale = math.min(
      math.min((size.width - 2 * _pad) / bw, (size.height - 2 * _pad) / bh),
      _maxScale,
    );
    final origin = Offset(
      (size.width - bw * scale) / 2 - minX * scale,
      (size.height - bh * scale) / 2 - minY * scale,
    );
    Offset p(Offset o) => origin + o * scale;

    final sceneStroke = Paint()
      ..color = scene
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.2;

    // ── Décor ──
    if (floorY != null) {
      canvas.drawLine(
        p(Offset(minX, floorY)),
        p(Offset(maxX, floorY)),
        sceneStroke..strokeWidth = 2.4,
      );
    }
    if (wallX != null) {
      final top = minY;
      final bottom = floorY ?? maxY;
      final wallPaint = Paint()
        ..color = scene.withValues(alpha: 0.12)
        ..style = PaintingStyle.fill;
      final w = spec.wallRight ? 10.0 : -10.0;
      canvas.drawRect(
        Rect.fromPoints(p(Offset(wallX, top)), p(Offset(wallX + w, bottom))),
        wallPaint,
      );
      canvas.drawLine(
        p(Offset(wallX, top)),
        p(Offset(wallX, bottom)),
        sceneStroke..strokeWidth = 2.4,
      );
    }
    if (barY != null) {
      canvas.drawLine(
        p(Offset(bx0, barY)),
        p(Offset(bx1, barY)),
        sceneStroke..strokeWidth = 4.2,
      );
    }

    // ── Silhouette ──
    Paint limb(double w, [double alpha = 1]) => Paint()
      ..color = body.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w;

    void poly(List<Offset> o, Paint paint) {
      final path = Path()..moveTo(p(o.first).dx, p(o.first).dy);
      for (final e in o.skip(1)) {
        path.lineTo(p(e).dx, p(e).dy);
      }
      canvas.drawPath(path, paint);
    }

    if (g.knee2 != null) {
      poly([g.hip, g.knee2!, g.foot2!], limb(4.4, 0.4));
    }
    if (g.elbow2 != null) {
      poly([g.shoulder, g.elbow2!, g.hand2!], limb(4.4, 0.4));
    }
    poly([g.shoulder, g.hip], limb(6.4));
    poly([g.hip, g.knee, g.foot], limb(4.8));
    poly([g.shoulder, g.elbow, g.hand], limb(4.8));

    final c = p(g.head);
    final r = kHeadRadius * scale.clamp(1.0, 2.2);
    canvas.drawCircle(c, r, Paint()..color = fill);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = body
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );

    // ── Repères de forme ──
    final cuePaint = Paint()
      ..color = cue
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.2;
    for (final k in spec.cues) {
      switch (k.kind) {
        case CueKind.ring:
          canvas.drawCircle(p(g.at(k.a)), 9, cuePaint);
        case CueKind.axis:
          final a = g.at(k.a), b = g.at(k.b!);
          final d = b - a;
          final len = d.distance;
          if (len < 1) break;
          final u = d / len;
          _dashed(canvas, p(a - u * 6), p(b + u * 6), cuePaint);
        case CueKind.arrow:
          final start = g.at(k.a) + k.shift;
          final rad = k.deg * math.pi / 180;
          final end = start + Offset(math.cos(rad), math.sin(rad)) * k.len;
          _arrow(canvas, p(start), p(end), cuePaint);
      }
    }
  }

  void _dashed(Canvas canvas, Offset a, Offset b, Paint paint) {
    const dash = 6.0, gap = 5.0;
    final total = (b - a).distance;
    if (total == 0) return;
    final u = (b - a) / total;
    for (var t = 0.0; t < total; t += dash + gap) {
      canvas.drawLine(a + u * t, a + u * math.min(t + dash, total), paint);
    }
  }

  void _arrow(Canvas canvas, Offset a, Offset b, Paint paint) {
    canvas.drawLine(a, b, paint);
    final ang = math.atan2(b.dy - a.dy, b.dx - a.dx);
    for (final s in const [-1, 1]) {
      final t = ang + math.pi + s * 0.5;
      canvas.drawLine(b, b + Offset(math.cos(t), math.sin(t)) * 7, paint);
    }
  }

  @override
  bool shouldRepaint(PosePainter old) =>
      old.spec != spec ||
      old.body != body ||
      old.scene != scene ||
      old.cue != cue ||
      old.fill != fill;
}
