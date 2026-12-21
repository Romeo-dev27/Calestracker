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
    _door(canvas);
    _table(canvas, layout.table, apron: true);
    _table(canvas, layout.bench, apron: false);
    _table(canvas, layout.rails, apron: false);
    _chair(canvas);
    _diamond(canvas);
  }

  Paint _fill(double alpha) => Paint()..color = scene.withValues(alpha: alpha);

  /// Table robuste (ou banc) en coupe : plateau épais avec liseré, tablier
  /// et pieds posés au sol.
  void _table(Canvas canvas, TableGeo? t, {required bool apron}) {
    if (t == null) return;
    final leg = _stroke(2.4, 0.78);
    for (final x in t.legsX) {
      canvas.drawLine(Offset(x, t.slab.bottom), Offset(x, t.floorY), leg);
      // Patin au sol.
      canvas.drawLine(
        Offset(x - 2.6, t.floorY),
        Offset(x + 2.6, t.floorY),
        _stroke(1.4, 0.9),
      );
    }
    if (apron) {
      // Tablier sous le plateau, entre les pieds.
      final y = t.slab.bottom + 3.2;
      canvas.drawLine(
        Offset(t.legsX.first, y),
        Offset(t.legsX.last, y),
        _stroke(1.2, 0.35),
      );
    }
    final r = RRect.fromRectAndRadius(t.slab, const Radius.circular(1.4));
    canvas.drawRRect(r, _fill(0.55));
    canvas.drawRRect(
      r,
      Paint()
        ..color = scene
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    // Reflet du dessus.
    canvas.drawLine(
      Offset(t.slab.left + 2, t.slab.top + 0.9),
      Offset(t.slab.right - 2, t.slab.top + 0.9),
      Paint()
        ..color = backdrop.withValues(alpha: 0.4)
        ..strokeWidth = 0.6
        ..strokeCap = StrokeCap.round,
    );
  }

  /// Chaise de profil : assise, dossier légèrement incliné côté gauche, pieds.
  void _chair(Canvas canvas) {
    final c = layout.chair;
    if (c == null) return;
    final leg = _stroke(2.3, 0.78);
    for (final x in [c.left + 3, c.right - 3]) {
      canvas.drawLine(Offset(x, c.seatY + 3.2), Offset(x, c.floorY), leg);
      canvas.drawLine(
        Offset(x - 2.4, c.floorY),
        Offset(x + 2.4, c.floorY),
        _stroke(1.4, 0.9),
      );
    }
    // Traverse entre les pieds.
    canvas.drawLine(
      Offset(c.left + 3, c.seatY + (c.floorY - c.seatY) * 0.55),
      Offset(c.right - 3, c.seatY + (c.floorY - c.seatY) * 0.55),
      _stroke(1.1, 0.35),
    );
    // Dossier : deux montants inclinés + traverse haute.
    final top = c.seatY - ChairGeo.backH;
    final back = _stroke(2.2, 0.9);
    canvas.drawLine(
      Offset(c.left + 1.2, c.seatY),
      Offset(c.left - 1.6, top),
      back,
    );
    canvas.drawLine(
      Offset(c.left - 1.6, top),
      Offset(c.left + 5.4, top - 0.6),
      _stroke(2.4, 0.9),
    );
    // Assise.
    final seat = RRect.fromLTRBR(
      c.left,
      c.seatY,
      c.right,
      c.seatY + 3.2,
      const Radius.circular(1.4),
    );
    canvas.drawRRect(seat, _fill(0.6));
    canvas.drawRRect(
      seat,
      Paint()
        ..color = scene
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  /// Porte fermée (bloc net à panneaux) et serviette tendue jusqu'à la
  /// poignée.
  void _door(Canvas canvas) {
    final d = layout.door;
    if (d == null) return;
    final r = d.leaf;
    canvas.drawRect(r, _fill(0.13));
    // Deux panneaux en creux.
    final panel = _stroke(0.8, 0.4);
    final inset = r.deflate(2);
    final h = inset.height;
    for (final p in [
      Rect.fromLTWH(inset.left, inset.top + h * 0.06, inset.width, h * 0.34),
      Rect.fromLTWH(inset.left, inset.top + h * 0.5, inset.width, h * 0.44),
    ]) {
      canvas.drawRect(p, panel);
    }
    canvas.drawLine(r.topLeft, r.bottomLeft, _stroke(1.7, 0.95));
    // Poignée (levier) côté pièce.
    final hx = r.left, hy = d.handleY;
    canvas.drawLine(Offset(hx, hy), Offset(hx - 4.2, hy), _stroke(2.0, 0.9));
    canvas.drawCircle(Offset(hx, hy), 1.5, _fill(0.9));
    // Serviette : ruban tendu des mains à la poignée (+ rayures).
    final sk = layout.skeleton;
    final from = Offset(
      (sk.wrist.dx + sk.wrist2.dx) / 2 + 1,
      (sk.wrist.dy + sk.wrist2.dy) / 2,
    );
    final to = Offset(hx - 4.2, hy);
    canvas.drawLine(from, to, _stroke(3.2, 0.95));
    canvas.drawLine(
      from,
      to,
      Paint()
        ..color = backdrop.withValues(alpha: 0.5)
        ..strokeWidth = 0.7,
    );
    final v = to - from;
    final l = v.distance;
    if (l > 1) {
      final n = Offset(-v.dy, v.dx) / l;
      for (var t = 0.18; t < 0.9; t += 0.2) {
        final p = from + v * t;
        canvas.drawLine(
          p + n * 1.6,
          p - n * 1.6,
          Paint()
            ..color = backdrop.withValues(alpha: 0.55)
            ..strokeWidth = 0.6,
        );
      }
    }
  }

  /// Losange des mains (diamond push-ups) tracé sur le sol.
  void _diamond(Canvas canvas) {
    final c = layout.diamond;
    if (c == null) return;
    final path = Path()
      ..moveTo(c.dx - 5, c.dy)
      ..lineTo(c.dx, c.dy - 3.2)
      ..lineTo(c.dx + 5, c.dy)
      ..lineTo(c.dx, c.dy + 3.2)
      ..close();
    canvas.drawPath(path, _fill(0.14));
    canvas.drawPath(
      path,
      Paint()
        ..color = scene.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 1.1,
    );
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
