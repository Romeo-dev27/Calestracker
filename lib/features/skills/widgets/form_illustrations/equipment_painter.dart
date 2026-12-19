import 'dart:math' as math;
import 'dart:ui';

import 'anatomy.dart';

/// Matériel et décor : barre (poteaux, relief), sol (bande + ombres de
/// contact), mur (bloc net hachuré). Dessiné en repère modèle.
class EquipmentPainter {
  EquipmentPainter({
    required this.layout,
    required this.scene,
    required this.backdrop,
  });

  final PoseLayout layout;
  final Color scene;
  final Color backdrop;

  Skeleton get sk => layout.skeleton;

  Paint _stroke(double w, [double alpha = 1]) => Paint()
    ..color = scene.withValues(alpha: alpha)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = w;

  /// [minX]/[maxX] : étendue visible du canvas en repère modèle (le sol
  /// s'étire sur toute la largeur de la carte).
  void paintBack(Canvas canvas, {required double minX, required double maxX}) {
    _wall(canvas);
    _floor(canvas, minX, maxX);
    _bar(canvas);
  }

  void _floor(Canvas canvas, double minX, double maxX) {
    final y = layout.floorY;
    if (y == null) return;
    // Bande de sol subtile + trait net.
    canvas.drawRect(
      Rect.fromLTRB(minX, y, maxX, y + 14),
      Paint()..color = scene.withValues(alpha: 0.09),
    );
    canvas.drawLine(Offset(minX, y), Offset(maxX, y), _stroke(1.5, 0.9));

    // Ombres de contact sous les appuis.
    final shadow = Paint()..color = scene.withValues(alpha: 0.28);
    for (final c in sk.contacts(sk.spec.floorJoints)) {
      final pt = c.$1;
      // Appuis réellement posés (pas le jumeau du fond qui flotterait).
      if ((pt.dy + c.$2 - y).abs() > 3.5) continue;
      final w = c.$2 >= kRTorsoBottom - 0.1 ? 13.0 : 8.5;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(pt.dx, y + 1.3), width: w, height: 2.4),
        shadow,
      );
    }
  }

  void _wall(Canvas canvas) {
    final x = layout.wallX;
    if (x == null) return;
    final top = layout.modelContent.top;
    final bottom = layout.floorY ?? layout.modelContent.bottom;
    final w = sk.spec.wallRight ? 9.0 : -9.0;
    final rect = Rect.fromPoints(Offset(x, top), Offset(x + w, bottom));

    canvas.drawRect(rect, Paint()..color = scene.withValues(alpha: 0.13));
    // Hachures diagonales du bloc.
    canvas.save();
    canvas.clipRect(rect);
    final hatch = _stroke(0.7, 0.28);
    for (var yy = top - 10; yy < bottom + 10; yy += 6) {
      canvas.drawLine(Offset(x - 2, yy + 9), Offset(x + w + 2, yy), hatch);
    }
    canvas.restore();
    canvas.drawLine(Offset(x, top), Offset(x, bottom), _stroke(1.7, 0.95));
  }

  void _bar(Canvas canvas) {
    final y = layout.barY;
    if (y == null) return;
    final x0 = layout.barX0, x1 = layout.barX1;

    // Poteaux + platines de fixation.
    final post = _stroke(2.2, 0.5);
    for (final x in [x0 + 2.5, x1 - 2.5]) {
      canvas.drawLine(Offset(x, y), Offset(x, y - 10), post);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, y - 10.8), width: 7, height: 1.7),
          const Radius.circular(0.9),
        ),
        Paint()..color = scene.withValues(alpha: 0.55),
      );
    }

    // Barre : tube + reflet + moletage au niveau des prises.
    canvas.drawLine(Offset(x0, y), Offset(x1, y), _stroke(3.4));
    canvas.drawLine(
      Offset(x0 + 1, y - 0.75),
      Offset(x1 - 1, y - 0.75),
      Paint()
        ..color = backdrop.withValues(alpha: 0.35)
        ..strokeWidth = 0.7
        ..strokeCap = StrokeCap.round,
    );
    final hands = [sk.wrist.dx, if (sk.spec.arm2OnBar) sk.wrist2.dx];
    final k0 = hands.reduce(math.min) - 6, k1 = hands.reduce(math.max) + 6;
    final knurl = Paint()
      ..color = backdrop.withValues(alpha: 0.4)
      ..strokeWidth = 0.55;
    for (var xx = k0; xx <= k1; xx += 1.9) {
      canvas.drawLine(Offset(xx, y - 1.4), Offset(xx, y + 1.4), knurl);
    }
  }
}
