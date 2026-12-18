import 'dart:math' as math;
import 'dart:ui';

/// Postures illustrées. Chaque identifiant correspond à une silhouette
/// dessinée en vectoriel (voir [PosePainter]) : aucune image externe.
enum PoseId {
  deadHang,
  scapularPull,
  pullTop,
  pullNegative,
  pullChest,
  muTransition,
  muSupport,
  archer,
  oneArmPull,
  pikePush,
  frogStand,
  wallHandstand,
  hspuNegWall,
  hspuWall,
  freeHandstand,
  hspuNegFree,
  hspuFree,
  oneArmHandstand,
  hollow,
  flTuck,
  flAdvTuck,
  flOneLeg,
  flStraddle,
  flFull,
}

enum Joint { head, shoulder, elbow, hand, hip, knee, foot }

/// Décor de la scène.
enum Scene { bar, floor, wall }

enum CueKind { axis, arrow, ring }

/// Annotation de forme (alignement, direction, point clé), dessinée en accent.
class Cue {
  const Cue.axis(this.a, this.b)
    : kind = CueKind.axis,
      deg = 0,
      len = 0,
      shift = Offset.zero;
  const Cue.arrow(this.a, this.deg, {this.len = 14, this.shift = Offset.zero})
    : kind = CueKind.arrow,
      b = null;
  const Cue.ring(this.a)
    : kind = CueKind.ring,
      b = null,
      deg = 0,
      len = 0,
      shift = Offset.zero;

  final CueKind kind;
  final Joint a;
  final Joint? b;
  final double deg;
  final double len;
  final Offset shift;
}

typedef Segments = (double, double);

/// Posture de profil décrite par des angles (degrés écran : 0 = droite,
/// 90 = bas, -90 = haut). Le squelette est reconstruit depuis l'épaule, ce qui
/// garantit des proportions identiques d'une posture à l'autre.
class PoseSpec {
  const PoseSpec({
    required this.torso,
    required this.head,
    required this.arm,
    required this.leg,
    this.arm2,
    this.arm2OnBar = true,
    this.leg2,
    this.scene = const {},
    this.floorJoints = const [Joint.hand],
    this.wallRight = true,
    this.cues = const [],
  });

  /// Direction épaule -> hanche.
  final double torso;

  /// Direction épaule -> tête.
  final double head;

  /// Directions bras (épaule -> coude, coude -> main).
  final Segments arm;

  /// Directions jambe (hanche -> genou, genou -> pied).
  final Segments leg;

  /// Second bras / seconde jambe (dessinés plus discrets).
  final Segments? arm2;
  final bool arm2OnBar;
  final Segments? leg2;

  final Set<Scene> scene;
  final List<Joint> floorJoints;
  final bool wallRight;
  final List<Cue> cues;

  PoseSpec withCues(List<Cue> c) => PoseSpec(
    torso: torso,
    head: head,
    arm: arm,
    leg: leg,
    arm2: arm2,
    arm2OnBar: arm2OnBar,
    leg2: leg2,
    scene: scene,
    floorJoints: floorJoints,
    wallRight: wallRight,
    cues: c,
  );
}

// Longueurs des segments (unités arbitraires, proportions d'un adulte).
const double kTorsoLen = 26;
const double kUpperArm = 16;
const double kForearm = 14;
const double kThigh = 24;
const double kShin = 23;
const double kHeadDist = 10;
const double kHeadRadius = 5.5;

Offset _dir(double deg, double len) {
  final r = deg * math.pi / 180;
  return Offset(math.cos(r) * len, math.sin(r) * len);
}

/// Squelette résolu d'une posture.
class PoseGeometry {
  PoseGeometry(PoseSpec s) {
    shoulder = Offset.zero;
    head = _dir(s.head, kHeadDist);
    hip = _dir(s.torso, kTorsoLen);
    elbow = shoulder + _dir(s.arm.$1, kUpperArm);
    hand = elbow + _dir(s.arm.$2, kForearm);
    knee = hip + _dir(s.leg.$1, kThigh);
    foot = knee + _dir(s.leg.$2, kShin);
    if (s.arm2 != null) {
      elbow2 = shoulder + _dir(s.arm2!.$1, kUpperArm);
      hand2 = elbow2! + _dir(s.arm2!.$2, kForearm);
    }
    if (s.leg2 != null) {
      knee2 = hip + _dir(s.leg2!.$1, kThigh);
      foot2 = knee2! + _dir(s.leg2!.$2, kShin);
    }
  }

  late final Offset shoulder, head, hip, elbow, hand, knee, foot;
  Offset? elbow2, hand2, knee2, foot2;

  Offset at(Joint j) => switch (j) {
    Joint.head => head,
    Joint.shoulder => shoulder,
    Joint.elbow => elbow,
    Joint.hand => hand,
    Joint.hip => hip,
    Joint.knee => knee,
    Joint.foot => foot,
  };

  List<Offset> get all => [
    shoulder,
    head,
    hip,
    elbow,
    hand,
    knee,
    foot,
    ?elbow2,
    ?hand2,
    ?knee2,
    ?foot2,
  ];
}

// ───────────────────────────── Postures ─────────────────────────────

const _hangLegs = (92.0, 94.0);

const _pullTopBase = PoseSpec(
  torso: 92,
  head: -70,
  arm: (55, -75),
  leg: (94, 98),
  scene: {Scene.bar},
);

const _bentWall = PoseSpec(
  torso: -88,
  head: 85,
  arm: (135, 50),
  leg: (-84, -84),
  scene: {Scene.floor, Scene.wall},
);

const _bentFree = PoseSpec(
  torso: -90,
  head: 85,
  arm: (135, 50),
  leg: (-90, -90),
  scene: {Scene.floor},
);

const _flBase = PoseSpec(
  torso: 2,
  head: 185,
  arm: (-86, -86),
  leg: (2, 2),
  scene: {Scene.bar},
);

final Map<PoseId, PoseSpec> kPoses = {
  PoseId.deadHang: const PoseSpec(
    torso: 90,
    head: -78,
    arm: (-88, -88),
    leg: _hangLegs,
    scene: {Scene.bar},
    cues: [Cue.ring(Joint.shoulder), Cue.axis(Joint.hand, Joint.foot)],
  ),
  PoseId.scapularPull: const PoseSpec(
    torso: 90,
    head: -78,
    arm: (-90, -90),
    leg: _hangLegs,
    scene: {Scene.bar},
    cues: [
      Cue.ring(Joint.shoulder),
      Cue.arrow(Joint.hip, -90, len: 14, shift: Offset(-9, 4)),
    ],
  ),
  PoseId.pullTop: _pullTopBase.withCues(const [
    Cue.ring(Joint.shoulder),
    Cue.axis(Joint.shoulder, Joint.foot),
  ]),
  PoseId.pullNegative: _pullTopBase.withCues(const [
    Cue.axis(Joint.shoulder, Joint.foot),
    Cue.arrow(Joint.hip, 90, len: 16, shift: Offset(-10, 2)),
  ]),
  PoseId.pullChest: const PoseSpec(
    torso: 75,
    head: -80,
    arm: (80, -60),
    leg: (80, 85),
    scene: {Scene.bar},
    cues: [
      Cue.ring(Joint.shoulder),
      Cue.arrow(Joint.hip, 0, len: 12, shift: Offset(6, 0)),
    ],
  ),
  PoseId.muTransition: const PoseSpec(
    torso: 80,
    head: -40,
    arm: (70, 125),
    leg: (100, 95),
    scene: {Scene.bar},
    cues: [
      Cue.ring(Joint.elbow),
      Cue.arrow(Joint.shoulder, -45, len: 14, shift: Offset(8, -4)),
    ],
  ),
  PoseId.muSupport: const PoseSpec(
    torso: 88,
    head: -92,
    arm: (90, 90),
    leg: (92, 96),
    scene: {Scene.bar},
    cues: [
      Cue.ring(Joint.shoulder),
      Cue.arrow(Joint.head, -90, len: 12, shift: Offset(0, -8)),
    ],
  ),
  PoseId.archer: const PoseSpec(
    torso: 92,
    head: -70,
    arm: (55, -75),
    arm2: (-2, -2),
    leg: (94, 98),
    scene: {Scene.bar},
    cues: [Cue.ring(Joint.shoulder), Cue.axis(Joint.shoulder, Joint.foot)],
  ),
  PoseId.oneArmPull: const PoseSpec(
    torso: 92,
    head: -70,
    arm: (55, -75),
    arm2: (95, 95),
    arm2OnBar: false,
    leg: (94, 98),
    scene: {Scene.bar},
    cues: [Cue.ring(Joint.shoulder), Cue.axis(Joint.shoulder, Joint.foot)],
  ),
  PoseId.pikePush: const PoseSpec(
    torso: -135,
    head: 95,
    arm: (65, 65),
    leg: (104, 104),
    scene: {Scene.floor},
    floorJoints: [Joint.hand, Joint.foot],
    cues: [
      Cue.axis(Joint.shoulder, Joint.hip),
      Cue.arrow(Joint.hip, -90, len: 14, shift: Offset(-8, -8)),
    ],
  ),
  PoseId.frogStand: const PoseSpec(
    torso: -165,
    head: 15,
    arm: (110, 70),
    leg: (50, 150),
    scene: {Scene.floor},
    cues: [
      Cue.ring(Joint.knee),
      Cue.arrow(Joint.head, 35, len: 12, shift: Offset(8, 2)),
    ],
  ),
  PoseId.wallHandstand: const PoseSpec(
    torso: -86,
    head: 110,
    arm: (92, 92),
    leg: (-82, -82),
    scene: {Scene.floor, Scene.wall},
    cues: [Cue.axis(Joint.hand, Joint.foot), Cue.ring(Joint.shoulder)],
  ),
  PoseId.hspuNegWall: _bentWall.withCues(const [
    Cue.ring(Joint.elbow),
    Cue.arrow(Joint.hip, 90, len: 16, shift: Offset(-14, -4)),
  ]),
  PoseId.hspuWall: _bentWall.withCues(const [
    Cue.ring(Joint.elbow),
    Cue.arrow(Joint.hip, -90, len: 16, shift: Offset(-14, -2)),
  ]),
  PoseId.freeHandstand: const PoseSpec(
    torso: -90,
    head: 110,
    arm: (90, 90),
    leg: (-90, -90),
    scene: {Scene.floor},
    cues: [Cue.axis(Joint.hand, Joint.foot), Cue.ring(Joint.shoulder)],
  ),
  PoseId.hspuNegFree: _bentFree.withCues(const [
    Cue.ring(Joint.elbow),
    Cue.arrow(Joint.hip, 90, len: 16, shift: Offset(-14, -4)),
  ]),
  PoseId.hspuFree: _bentFree.withCues(const [
    Cue.ring(Joint.elbow),
    Cue.arrow(Joint.hip, -90, len: 16, shift: Offset(-14, -2)),
  ]),
  PoseId.oneArmHandstand: const PoseSpec(
    torso: -88,
    head: 110,
    arm: (90, 90),
    arm2: (-15, -15),
    arm2OnBar: false,
    leg: (-90, -90),
    scene: {Scene.floor},
    cues: [Cue.axis(Joint.hand, Joint.foot), Cue.ring(Joint.shoulder)],
  ),
  PoseId.hollow: const PoseSpec(
    torso: 6,
    head: 195,
    arm: (190, 190),
    leg: (-14, -14),
    scene: {Scene.floor},
    floorJoints: [Joint.hip],
    cues: [
      Cue.ring(Joint.hip),
      Cue.arrow(Joint.hip, 90, len: 10, shift: Offset(-4, -16)),
    ],
  ),
  PoseId.flTuck: _flBase
      .withCues(const [
        Cue.axis(Joint.shoulder, Joint.hip),
        Cue.ring(Joint.shoulder),
      ])
      .copyLeg(const (140, 30)),
  PoseId.flAdvTuck: _flBase
      .withCues(const [
        Cue.axis(Joint.shoulder, Joint.hip),
        Cue.ring(Joint.shoulder),
      ])
      .copyLeg(const (100, 5)),
  PoseId.flOneLeg: const PoseSpec(
    torso: 2,
    head: 185,
    arm: (-86, -86),
    leg: (2, 2),
    leg2: (115, 20),
    scene: {Scene.bar},
    cues: [Cue.axis(Joint.shoulder, Joint.foot), Cue.ring(Joint.shoulder)],
  ),
  PoseId.flStraddle: const PoseSpec(
    torso: 2,
    head: 185,
    arm: (-86, -86),
    leg: (6, 6),
    leg2: (15, 15),
    scene: {Scene.bar},
    cues: [Cue.axis(Joint.shoulder, Joint.foot), Cue.ring(Joint.shoulder)],
  ),
  PoseId.flFull: _flBase.withCues(const [
    Cue.axis(Joint.head, Joint.foot),
    Cue.ring(Joint.shoulder),
    Cue.arrow(Joint.hip, -90, len: 12, shift: Offset(0, -6)),
  ]),
};

extension on PoseSpec {
  PoseSpec copyLeg(Segments l) => PoseSpec(
    torso: torso,
    head: head,
    arm: arm,
    leg: l,
    arm2: arm2,
    arm2OnBar: arm2OnBar,
    leg2: leg2,
    scene: scene,
    floorJoints: floorJoints,
    wallRight: wallRight,
    cues: cues,
  );
}
