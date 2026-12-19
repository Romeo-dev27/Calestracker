import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'anatomy.dart';
import 'cue_painter.dart';
import 'equipment_painter.dart';
import 'pose_spec.dart';

/// Dessine une posture : décor, silhouette anatomique sur deux plans
/// (membres du fond estompés, premier plan net) et repères biomécaniques.
/// Tout est vectoriel, dessiné dans un viewBox normalisé [kBoxW]×[kBoxH]
/// mis à l'échelle sans jamais être déformé (`contain`).
class PosePainter extends CustomPainter {
  PosePainter({
    required this.spec,
    required this.body,
    required this.scene,
    required this.cue,
    required this.danger,
    required this.backdrop,
  });

  final PoseSpec spec;

  /// Silhouette (premier plan).
  final Color body;

  /// Décor (barre, sol, mur).
  final Color scene;

  /// Repères pédagogiques.
  final Color cue;

  /// Erreur fréquente.
  final Color danger;

  /// Couleur réelle du fond de la carte (détourage des membres, plan arrière).
  final Color backdrop;

  /// Transformation viewBox -> canvas : échelle `contain` + centrage.
  static (double scale, Offset offset) fit(Size size) {
    final s = math.min(size.width / kBoxW, size.height / kBoxH);
    return (
      s,
      Offset((size.width - kBoxW * s) / 2, (size.height - kBoxH * s) / 2),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final layout = PoseLayout(spec);
    final sk = layout.skeleton;

    final (fs, fo) = fit(size);
    canvas.save();
    canvas.translate(fo.dx, fo.dy);
    canvas.scale(fs);
    canvas.translate(layout.origin.dx, layout.origin.dy);
    canvas.scale(layout.scale);

    // Étendue visible en repère modèle (le sol déborde sur toute la carte).
    final k = fs * layout.scale;
    final minX = (-fo.dx) / k - layout.origin.dx / layout.scale;
    final maxX = (size.width - fo.dx) / k - layout.origin.dx / layout.scale;

    EquipmentPainter(
      layout: layout,
      scene: scene,
      backdrop: backdrop,
    ).paintBack(canvas, minX: minX, maxX: maxX);

    _paintBody(canvas, layout, sk);
    CuePainter(skeleton: sk, cue: cue, danger: danger).paint(canvas, spec.cues);

    canvas.restore();
  }

  Color get _back => Color.lerp(body, backdrop, 0.58)!;

  /// Membres du premier plan : très légèrement plus doux que le tronc, pour
  /// que bras / jambes se distinguent du buste même alignés.
  Color get _limb => Color.lerp(body, backdrop, 0.13)!;

  void _fill(Canvas canvas, Seg s, Color c) =>
      canvas.drawPath(s.path, Paint()..color = c);

  /// Membre du premier plan : détourage (couleur du fond) puis remplissage.
  /// [skipAround] : zone (épaule / hanche) où le détourage est omis pour que
  /// le membre se fonde dans le tronc.
  void _near(
    Canvas canvas,
    Path path, {
    Offset? skipAround,
    double skipR = 5,
    Color? color,
  }) {
    canvas.save();
    if (skipAround != null) {
      final clip = Path.combine(
        PathOperation.difference,
        Path()..addRect(const Rect.fromLTRB(-400, -400, 400, 400)),
        Path()..addOval(Rect.fromCircle(center: skipAround, radius: skipR)),
      );
      canvas.clipPath(clip);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = backdrop
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 2.6,
    );
    canvas.restore();
    canvas.drawPath(path, Paint()..color = color ?? _limb);
  }

  void _hand(
    Canvas canvas,
    Skeleton sk,
    Offset wrist,
    Color color, {
    required bool near,
  }) {
    if (sk.palmOnFloor) {
      final tip = wrist + sk.palmDir * 5.5;
      final seg = Seg(wrist, kRWrist * sk.k, tip, kRPalm * sk.k);
      if (near) {
        _near(canvas, seg.path);
      } else {
        _fill(canvas, seg, color);
      }
      return;
    }
    if (near) {
      canvas.drawCircle(wrist, kRHand * sk.k + 1.2, Paint()..color = backdrop);
    }
    canvas.drawCircle(wrist, kRHand * sk.k, Paint()..color = color);
  }

  void _paintBody(Canvas canvas, PoseLayout layout, Skeleton sk) {
    final back = _back;

    // ── Arrière-plan : bras et jambe du fond, teinte estompée ──
    _fill(canvas, sk.upperArm2, back);
    _fill(canvas, sk.foreArm2, back);
    _hand(canvas, sk, sk.wrist2, back, near: false);
    _fill(canvas, sk.thigh2, back);
    _fill(canvas, sk.shin2, back);
    _fill(canvas, sk.foot2, back);

    // ── Premier plan ──
    _near(
      canvas,
      limbPath([sk.thigh, sk.shin, sk.foot]),
      skipAround: sk.hip,
      skipR: kRTorsoBottom + 1,
    );

    // Tronc (fond le haut de la cuisse sans détourage).
    _fill(canvas, sk.torso, body);

    // Cou + tête : disque plein net, détouré pour ne jamais se fondre.
    _fill(canvas, sk.neck, body);
    canvas.drawCircle(sk.head, sk.headR + 1.0, Paint()..color = backdrop);
    canvas.drawCircle(sk.head, sk.headR, Paint()..color = body);

    _near(
      canvas,
      limbPath([sk.upperArm, sk.foreArm]),
      skipAround: sk.shoulder,
      skipR: kRTorsoTop + 1,
    );
    _hand(canvas, sk, sk.wrist, _limb, near: true);
  }

  @override
  bool shouldRepaint(PosePainter old) =>
      old.spec != spec ||
      old.body != body ||
      old.scene != scene ||
      old.cue != cue ||
      old.danger != danger ||
      old.backdrop != backdrop;
}
