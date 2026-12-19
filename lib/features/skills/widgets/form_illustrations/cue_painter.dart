import 'dart:math' as math;
import 'dart:ui';

import 'anatomy.dart';
import 'pose_spec.dart';

/// Repères biomécaniques : alignement pointillé, halo d'articulation clé,
/// flèche de force, erreur fréquente (fantôme + badge). Repère modèle.
class CuePainter {
  CuePainter({required this.skeleton, required this.cue, required this.danger});

  final Skeleton skeleton;
  final Color cue;
  final Color danger;

  void paint(Canvas canvas, List<Cue> cues) {
    // Alignements d'abord, puis halos, flèches, erreurs : hiérarchie nette.
    for (final k in cues.where((k) => k.kind == CueKind.axis)) {
      _axis(canvas, k);
    }
    for (final k in cues.where((k) => k.kind == CueKind.ring)) {
      _ring(canvas, skeleton.at(k.a) + k.shift);
    }
    for (final k in cues.where((k) => k.kind == CueKind.arrow)) {
      _arrow(canvas, k);
    }
    for (final k in cues.where((k) => k.kind == CueKind.error)) {
      _error(canvas, k);
    }
  }

  void _axis(Canvas canvas, Cue k) {
    final a = skeleton.at(k.a), b = skeleton.at(k.b!);
    final d = b - a;
    final len = d.distance;
    if (len < 1) return;
    final u = d / len;
    final s = a - u * 6, e = b + u * 6;
    final paint = Paint()
      ..color = cue.withValues(alpha: 0.95)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.1;
    dashed(canvas, s, e, paint, dash: 3.2, gap: 2.8);
    final dot = Paint()..color = cue;
    canvas.drawCircle(s, 1.3, dot);
    canvas.drawCircle(e, 1.3, dot);
  }

  void _ring(Canvas canvas, Offset c) {
    canvas.drawCircle(c, 7.5, Paint()..color = cue.withValues(alpha: 0.14));
    canvas.drawCircle(
      c,
      7.5,
      Paint()
        ..color = cue
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  void _arrow(Canvas canvas, Cue k) {
    final start = skeleton.at(k.a) + k.shift;
    final rad = k.deg * math.pi / 180;
    final u = Offset(math.cos(rad), math.sin(rad));
    final end = start + u * k.len;
    final head = 4.4;
    final base = end - u * head;
    canvas.drawLine(
      start,
      base,
      Paint()
        ..color = cue
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.7,
    );
    final n = Offset(-u.dy, u.dx);
    canvas.drawPath(
      Path()
        ..moveTo(end.dx, end.dy)
        ..lineTo(base.dx + n.dx * 2.6, base.dy + n.dy * 2.6)
        ..lineTo(base.dx - n.dx * 2.6, base.dy - n.dy * 2.6)
        ..close(),
      Paint()..color = cue,
    );
  }

  void _error(Canvas canvas, Cue k) {
    final p0 = skeleton.at(k.a) + k.shift;
    final p1 = p0 + k.ghost;
    if (k.ghost != Offset.zero) {
      final ghostPaint = Paint()
        ..color = danger.withValues(alpha: 0.95)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.1;
      dashed(canvas, p0, p1, ghostPaint, dash: 1.8, gap: 1.8);
    }
    // Badge ✕, décalé pour ne pas masquer la zone concernée.
    final c = k.ghost == Offset.zero ? p1 : p1 + _away(k.ghost) * 3.2;
    canvas.drawCircle(c, 3.5, Paint()..color = danger.withValues(alpha: 0.16));
    canvas.drawCircle(
      c,
      3.5,
      Paint()
        ..color = danger
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
    final x = Paint()
      ..color = danger
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.0;
    canvas.drawLine(
      c + const Offset(-1.2, -1.2),
      c + const Offset(1.2, 1.2),
      x,
    );
    canvas.drawLine(
      c + const Offset(-1.2, 1.2),
      c + const Offset(1.2, -1.2),
      x,
    );
  }

  Offset _away(Offset g) {
    final l = g.distance;
    return l == 0 ? Offset.zero : g / l;
  }

  static void dashed(
    Canvas canvas,
    Offset a,
    Offset b,
    Paint paint, {
    double dash = 3,
    double gap = 3,
  }) {
    final total = (b - a).distance;
    if (total == 0) return;
    final u = (b - a) / total;
    for (var t = 0.0; t < total; t += dash + gap) {
      canvas.drawLine(a + u * t, a + u * math.min(t + dash, total), paint);
    }
  }
}
