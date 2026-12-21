import 'dart:math' as math;
import 'dart:ui';

import 'pose_spec.dart';

/// Moteur anatomique partagé par les 24 postures.
///
/// Tout est exprimé dans un repère « modèle » (unités arbitraires, y vers le
/// bas) puis projeté dans un viewBox fixe de [kBoxW] × [kBoxH]. Ce viewBox est
/// ensuite mis à l'échelle de la carte sans jamais être déformé.

/// Dimensions du viewBox normalisé.
const double kBoxW = 200;
const double kBoxH = 140;

/// Marge de sécurité : rien de dessiné (corps + matériel) ne s'en approche.
const double kBoxMargin = 7;

// ── Proportions d'un adulte (unités modèle) ──
const double kTorsoLen = 27; // épaule -> hanche
const double kUpperArm = 16;
const double kForearm = 14.5;
const double kThigh = 25;
const double kShin = 24;
const double kFootLen = 6.5;
const double kHeadRadius = 6.0;
const double kHeadDistDefault = 13.5;

// ── Épaisseurs (rayons) des segments, pour des membres effilés ──
const double kRTorsoTop = 5.6;
const double kRTorsoBottom = 4.7;
const double kRUpperArm = 3.3;
const double kRElbow = 2.7;
const double kRWrist = 2.2;
const double kRThigh = 4.9;
const double kRKnee = 3.5;
const double kRAnkle = 2.5;
const double kRToe = 1.8;
const double kRNeck = 2.8;
const double kRHand = 2.9;
const double kRPalm = 2.2;

/// Rayon de contact avec le sol de chaque articulation.
double contactRadius(Joint j, {required bool palm}) => switch (j) {
  Joint.hand => palm ? kRPalm : kRHand,
  Joint.foot => kRToe,
  Joint.hip => kRTorsoBottom,
  Joint.shoulder => kRTorsoTop,
  Joint.knee => kRKnee,
  Joint.elbow => kRElbow,
  Joint.head => kHeadRadius,
};

Offset dir(double deg, double len) {
  final r = deg * math.pi / 180;
  return Offset(math.cos(r) * len, math.sin(r) * len);
}

/// Union de plusieurs segments en un seul contour (membre complet).
Path limbPath(List<Seg> segs) {
  var out = segs.first.path;
  for (final s in segs.skip(1)) {
    out = Path.combine(PathOperation.union, out, s.path);
  }
  return out;
}

/// Un segment de membre : deux extrémités et leurs rayons.
class Seg {
  const Seg(this.a, this.ra, this.b, this.rb);
  final Offset a;
  final double ra;
  final Offset b;
  final double rb;

  /// Distance du point [p] au bord du segment (négative si à l'intérieur).
  double clearance(Offset p) {
    final ab = b - a;
    final l2 = ab.dx * ab.dx + ab.dy * ab.dy;
    final t = l2 == 0
        ? 0.0
        : (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / l2).clamp(0.0, 1.0);
    final c = a + ab * t;
    return (p - c).distance - (ra + (rb - ra) * t);
  }

  /// Capsule effilée (union de deux disques et du trapèze qui les relie).
  Path get path {
    final path = Path()
      ..addOval(Rect.fromCircle(center: a, radius: ra))
      ..addOval(Rect.fromCircle(center: b, radius: rb));
    final d = b - a;
    final len = d.distance;
    if (len < 0.01) return path;
    final n = Offset(-d.dy, d.dx) / len;
    final quad = Path()
      ..addPolygon([a + n * ra, b + n * rb, b - n * rb, a - n * ra], true);
    return Path.combine(PathOperation.union, path, quad);
  }
}

/// Squelette résolu d'une posture : points + segments anatomiques.
class Skeleton {
  Skeleton(this.spec) {
    shoulder = Offset.zero;
    head = dir(spec.head, spec.headDist);
    hip = dir(spec.torso, kTorsoLen);

    elbow = dir(spec.arm.$1, kUpperArm);
    wrist = elbow + dir(spec.arm.$2, kForearm);
    knee = hip + dir(spec.leg.$1, kThigh);
    ankle = knee + dir(spec.leg.$2, kShin);
    toe = ankle + dir(spec.leg.$2, kFootLen);

    // Membres du fond : explicites, sinon jumeaux légèrement décalés pour
    // donner la profondeur sans recouvrement parfait.
    final a2 = spec.arm2 ?? (spec.arm.$1 + 9, spec.arm.$2 + 9);
    elbow2 = dir(a2.$1, kUpperArm);
    wrist2 = elbow2 + dir(a2.$2, kForearm);
    final l2 = spec.leg2 ?? (spec.leg.$1 + 5, spec.leg.$2 + 5);
    knee2 = hip + dir(l2.$1, kThigh);
    ankle2 = knee2 + dir(l2.$2, kShin);
    toe2 = ankle2 + dir(l2.$2, kFootLen);

    // Figures verticales (hang, handstands) : étroites dans une carte large,
    // donc traits épaissis pour rester lisibles sur téléphone.
    final pts = [head, hip, wrist, ankle, toe, wrist2, ankle2];
    final xs = pts.map((o) => o.dx), ys = pts.map((o) => o.dy);
    final w = xs.reduce(math.max) - xs.reduce(math.min);
    final h = ys.reduce(math.max) - ys.reduce(math.min);
    k = h > 1.5 * w ? 1.25 : 1.0;
  }

  /// Facteur d'épaisseur des membres.
  late final double k;

  double get headR => kHeadRadius * (k > 1 ? 1.1 : 1.0);

  final PoseSpec spec;
  late final Offset shoulder, head, hip, elbow, wrist, knee, ankle, toe;
  late final Offset elbow2, wrist2, knee2, ankle2, toe2;

  /// Les mains sont-elles posées à plat au sol (sinon elles agrippent la barre) ?
  bool get palmOnFloor =>
      spec.scene.contains(Scene.floor) && spec.floorJoints.contains(Joint.hand);

  /// Direction (avant) de la paume posée au sol.
  Offset get palmDir => Offset(spec.facing.toDouble(), 0);

  Offset at(Joint j) => switch (j) {
    Joint.head => head,
    Joint.shoulder => shoulder,
    Joint.elbow => elbow,
    Joint.hand => wrist,
    Joint.hip => hip,
    Joint.knee => knee,
    Joint.foot => ankle,
  };

  /// Le bras du fond est-il posé sur la barre ?
  bool get backArmOnBar => spec.arm2OnBar;

  // ── Segments (premier plan) ──
  Seg get torso => Seg(shoulder, kRTorsoTop * k, hip, kRTorsoBottom * k);
  Seg get neck => Seg(shoulder, kRNeck * k, head, kRNeck * k);
  Seg get upperArm => Seg(shoulder, kRUpperArm * k, elbow, kRElbow * k);
  Seg get foreArm => Seg(elbow, kRElbow * k, wrist, kRWrist * k);
  Seg get thigh => Seg(hip, kRThigh * k, knee, kRKnee * k);
  Seg get shin => Seg(knee, kRKnee * k, ankle, kRAnkle * k);
  Seg get foot => Seg(ankle, kRAnkle * k, toe, kRToe * k);

  // ── Segments (arrière-plan) ──
  Seg get upperArm2 => Seg(shoulder, kRUpperArm * k, elbow2, kRElbow * k);
  Seg get foreArm2 => Seg(elbow2, kRElbow * k, wrist2, kRWrist * k);
  Seg get thigh2 => Seg(hip, kRThigh * k, knee2, kRKnee * k);
  Seg get shin2 => Seg(knee2, kRKnee * k, ankle2, kRAnkle * k);
  Seg get foot2 => Seg(ankle2, kRAnkle * k, toe2, kRToe * k);

  /// Segments des bras (premier plan et fond) : ne doivent pas toucher la tête.
  List<Seg> get armSegs => [upperArm, foreArm, upperArm2, foreArm2];

  /// Points de contact potentiels avec le sol : (point, rayon).
  List<(Offset, double)> contacts(Iterable<Joint> joints) {
    final palm = palmOnFloor;
    final out = <(Offset, double)>[];
    for (final j in joints) {
      final r = contactRadius(j, palm: palm);
      switch (j) {
        case Joint.hand:
          out
            ..add((wrist, r))
            ..add((wrist2, r));
        case Joint.foot:
          out
            ..add((toe, r))
            ..add((toe2, r));
        case Joint.knee:
          out
            ..add((knee, r))
            ..add((knee2, r));
        default:
          out.add((at(j), r));
      }
    }
    return out;
  }

  /// Emprise du corps (cercles englobants des segments, tête incluse).
  Rect get bodyBounds {
    final pts = <(Offset, double)>[
      (shoulder, kRTorsoTop * k),
      (hip, kRTorsoBottom * k),
      (head, headR + 1),
      (elbow, kRElbow * k),
      (wrist, kRHand * k),
      (knee, kRKnee * k),
      (ankle, kRAnkle * k),
      (toe, kRToe * k),
      (elbow2, kRElbow * k),
      (wrist2, kRHand * k),
      (knee2, kRKnee * k),
      (ankle2, kRAnkle * k),
      (toe2, kRToe * k),
    ];
    var r = Rect.fromCircle(center: pts.first.$1, radius: pts.first.$2);
    for (final p in pts.skip(1)) {
      r = r.expandToInclude(Rect.fromCircle(center: p.$1, radius: p.$2));
    }
    if (palmOnFloor) {
      r = r.expandToInclude(
        Rect.fromCircle(center: wrist + palmDir * 5.5, radius: kRPalm * k),
      );
      r = r.expandToInclude(
        Rect.fromCircle(center: wrist2 + palmDir * 5.5, radius: kRPalm * k),
      );
    }
    return r;
  }
}

// ── Mobilier des variantes « matériel de dépannage » (repère modèle) ──

/// Chaise de profil : assise à [seatY], dossier côté gauche (derrière la
/// personne), pieds posés sur le sol [floorY].
class ChairGeo {
  const ChairGeo({
    required this.left,
    required this.right,
    required this.seatY,
    required this.floorY,
  });
  final double left, right, seatY, floorY;

  static const double backH = 22;
  Rect get bounds => Rect.fromLTRB(left - 2.5, seatY - backH, right, floorY);
}

/// Table (ou banc) en coupe : plateau + pieds.
class TableGeo {
  const TableGeo({
    required this.slab,
    required this.legsX,
    required this.floorY,
  });
  final Rect slab;
  final List<double> legsX;
  final double floorY;
  Rect get bounds => Rect.fromLTRB(slab.left, slab.top, slab.right, floorY);
}

/// Porte fermée + poignée (la serviette y est nouée).
class DoorGeo {
  const DoorGeo({required this.leaf, required this.handleY});
  final Rect leaf;
  final double handleY;
}

/// Mise en page d'une posture dans le viewBox : géométrie du décor + échelle.
class PoseLayout {
  PoseLayout._({
    required this.skeleton,
    required this.scale,
    required this.origin,
    required this.content,
    this.barY,
    this.floorY,
    this.wallX,
    this.chair,
    this.table,
    this.bench,
    this.rails,
    this.door,
    this.diamond,
    required this.barX0,
    required this.barX1,
    required this.modelContent,
  });

  factory PoseLayout(PoseSpec spec) {
    final sk = Skeleton(spec);
    var c = sk.bodyBounds;

    // Les repères pédagogiques comptent dans l'emprise : rien ne déborde.
    c = c.expandToInclude(cueBounds(sk, spec.cues));

    double? barY, floorY, wallX;
    var bx0 = 0.0, bx1 = 0.0;

    if (spec.scene.contains(Scene.bar)) {
      final hands = [sk.wrist, if (spec.arm2OnBar) sk.wrist2];
      barY = hands.map((o) => o.dy).reduce(math.min);
      bx0 = hands.map((o) => o.dx).reduce(math.min) - 15;
      bx1 = hands.map((o) => o.dx).reduce(math.max) + 15;
      // Poteaux de la barre.
      c = c.expandToInclude(Rect.fromLTRB(bx0, barY - 12, bx1, barY + 3));
    }
    if (spec.scene.contains(Scene.floor)) {
      floorY = sk
          .contacts(spec.floorJoints)
          .map((e) => e.$1.dy + e.$2)
          .reduce(math.max);
      c = c.expandToInclude(
        Rect.fromLTRB(c.left - 7, c.top, c.right + 7, floorY + 3),
      );
    }
    if (spec.scene.contains(Scene.wall)) {
      // Le mur touche la pointe des pieds (ou la tête si elle dépasse).
      final legX = [
        sk.toe.dx + kRToe,
        sk.ankle.dx + kRAnkle,
        sk.toe2.dx + kRToe,
        sk.ankle2.dx + kRAnkle,
        sk.head.dx + sk.headR,
      ];
      final legXl = [
        sk.toe.dx - kRToe,
        sk.ankle.dx - kRAnkle,
        sk.toe2.dx - kRToe,
        sk.ankle2.dx - kRAnkle,
        sk.head.dx - sk.headR,
      ];
      wallX = spec.wallRight
          ? legX.reduce(math.max) + 1.5
          : legXl.reduce(math.min) - 1.5;
      final w = spec.wallRight ? 9.0 : -9.0;
      c = c.expandToInclude(
        Rect.fromLTRB(
          math.min(wallX, wallX + w),
          c.top - 3,
          math.max(wallX, wallX + w),
          floorY ?? c.bottom,
        ),
      );
    }

    // ── Mobilier des variantes (toujours posé sur le sol) ──
    ChairGeo? chair;
    TableGeo? table, bench, rails;
    DoorGeo? door;
    Offset? diamond;
    final fy = floorY;
    final wx = [sk.wrist.dx, sk.wrist2.dx];
    final wy = [sk.wrist.dy, sk.wrist2.dy];
    final hr = kRHand * sk.k;
    if (fy != null) {
      if (spec.scene.contains(Scene.chairs)) {
        chair = ChairGeo(
          left: wx.reduce(math.min) - 15,
          right: wx.reduce(math.max) + 9,
          seatY: wy.reduce(math.max) + hr - 0.6,
          floorY: fy,
        );
        c = c.expandToInclude(chair.bounds);
      }
      if (spec.scene.contains(Scene.stool)) {
        final tx = [sk.toe.dx, sk.toe2.dx, sk.ankle.dx, sk.ankle2.dx];
        chair = ChairGeo(
          left: tx.reduce(math.min) - 11,
          right: tx.reduce(math.max) + 7,
          seatY: math.max(sk.toe.dy, sk.toe2.dy) + kRToe - 0.4,
          floorY: fy,
        );
        c = c.expandToInclude(chair.bounds);
      }
      if (spec.scene.contains(Scene.table)) {
        final l = wx.reduce(math.min) - 56, r = wx.reduce(math.max) + 3.5;
        final top = wy.reduce(math.min) - 1.8;
        table = TableGeo(
          slab: Rect.fromLTRB(l, top, r, top + 4),
          legsX: [l + 3.5, r - 34],
          floorY: fy,
        );
        c = c.expandToInclude(table.bounds);
      }
      if (spec.scene.contains(Scene.bench)) {
        final l = wx.reduce(math.min) - 14, r = wx.reduce(math.max) + 14;
        final top = wy.reduce(math.max) + hr - 0.6;
        bench = TableGeo(
          slab: Rect.fromLTRB(l, top, r, top + 3.6),
          legsX: [l + 3, r - 3],
          floorY: fy,
        );
        c = c.expandToInclude(bench.bounds);
      }
      if (spec.scene.contains(Scene.door)) {
        final x = math.max(sk.toe.dx, sk.toe2.dx) + kRToe + 1.5;
        final top = sk.head.dy - sk.headR - 4;
        door = DoorGeo(
          leaf: Rect.fromLTRB(x, top, x + 9, fy),
          handleY: (wy[0] + wy[1]) / 2,
        );
        c = c.expandToInclude(door.leaf);
      }
      if (spec.scene.contains(Scene.diamond)) {
        diamond = Offset((wx[0] + wx[1]) / 2, fy + 7);
        c = c.expandToInclude(
          Rect.fromCenter(center: diamond, width: 12, height: 9),
        );
      }
    }

    // Barres parallèles : sous les mains, sur pieds courts (sans sol).
    if (spec.scene.contains(Scene.rails)) {
      final l = wx.reduce(math.min) - 15, r = wx.reduce(math.max) + 15;
      final top = wy.reduce(math.max) + hr - 0.6;
      final lowest =
          [sk.ankle.dy, sk.toe.dy, sk.ankle2.dy, sk.toe2.dy].reduce(math.max) +
          kRToe +
          5;
      rails = TableGeo(
        slab: Rect.fromLTRB(l, top, r, top + 2.8),
        legsX: [l + 3, r - 3],
        floorY: lowest,
      );
      c = c.expandToInclude(rails.bounds);
    }

    const pad = kBoxMargin + 1.5;
    final scale = math.min(
      math.min((kBoxW - 2 * pad) / c.width, (kBoxH - 2 * pad) / c.height),
      1.7,
    );
    final origin = Offset(
      (kBoxW - c.width * scale) / 2 - c.left * scale,
      (kBoxH - c.height * scale) / 2 - c.top * scale,
    );
    final content = Rect.fromLTWH(
      origin.dx + c.left * scale,
      origin.dy + c.top * scale,
      c.width * scale,
      c.height * scale,
    );
    return PoseLayout._(
      skeleton: sk,
      scale: scale,
      origin: origin,
      content: content,
      barY: barY,
      floorY: floorY,
      wallX: wallX,
      chair: chair,
      table: table,
      bench: bench,
      rails: rails,
      door: door,
      diamond: diamond,
      barX0: bx0,
      barX1: bx1,
      modelContent: c,
    );
  }

  final Skeleton skeleton;

  /// Échelle modèle -> viewBox.
  final double scale;
  final Offset origin;

  /// Emprise (corps + matériel) dans le viewBox.
  final Rect content;

  /// Emprise dans le repère modèle.
  final Rect modelContent;

  final double? barY, floorY, wallX;
  final double barX0, barX1;

  /// Mobilier des variantes (null quand la scène n'en contient pas).
  final ChairGeo? chair;
  final TableGeo? table, bench, rails;
  final DoorGeo? door;
  final Offset? diamond;

  Offset toBox(Offset m) => origin + m * scale;

  /// Emprise du seul corps (sans matériel) dans le viewBox.
  Rect get bodyBox {
    final b = skeleton.bodyBounds;
    return Rect.fromLTRB(
      toBox(b.topLeft).dx,
      toBox(b.topLeft).dy,
      toBox(b.bottomRight).dx,
      toBox(b.bottomRight).dy,
    );
  }
}

/// Emprise des repères (alignements, halos, flèches, badges d'erreur).
Rect cueBounds(Skeleton sk, List<Cue> cues) {
  Rect? r;
  void add(Offset c, double radius) {
    final rect = Rect.fromCircle(center: c, radius: radius);
    r = r == null ? rect : r!.expandToInclude(rect);
  }

  for (final k in cues) {
    final a = sk.at(k.a);
    switch (k.kind) {
      case CueKind.axis:
        final b = sk.at(k.b!);
        final d = b - a;
        final l = d.distance;
        if (l < 1) break;
        add(a - d / l * 6, 1.6);
        add(b + d / l * 6, 1.6);
      case CueKind.ring:
        add(a + k.shift, 7.8);
      case CueKind.arrow:
        final s = a + k.shift;
        add(s, 1.5);
        add(s + dir(k.deg, k.len), 3);
      case CueKind.error:
        final p0 = a + k.shift, p1 = p0 + k.ghost;
        add(p0, 1.5);
        add(
          p1 +
              (k.ghost == Offset.zero
                  ? Offset.zero
                  : k.ghost / k.ghost.distance * 3.2),
          4,
        );
    }
  }
  return r ?? Rect.zero;
}
