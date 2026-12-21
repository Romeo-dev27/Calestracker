import 'dart:ui';

import 'anatomy.dart' show kHeadDistDefault;

/// Postures illustrées. Chaque identifiant correspond à une silhouette
/// dessinée en vectoriel (voir `PosePainter`) : aucune image externe.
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

  // ── Variantes « matériel de dépannage » (substitutions) ──
  chairDips,
  benchDips,
  diamondPush,
  tableRow,
  towelRow,
  crowPose,
  elevatedPike,

  // ── Fondations (Chin-ups, Dips, Push-ups) ──
  chinUp,
  barDips,
  pushUp,
}

enum Joint { head, shoulder, elbow, hand, hip, knee, foot }

/// Décor de la scène.
///  - [chairs] : chaise de profil sous les mains (dips entre 2 chaises) ;
///  - [stool] : chaise sous les pieds (pike surélevé) ;
///  - [table] : table robuste en coupe, mains sur son bord ;
///  - [door] : porte fermée + serviette tendue jusqu'à la poignée ;
///  - [bench] : banc / support bas sous les mains ;
///  - [diamond] : losange des mains tracé au sol ;
///  - [rails] : barres parallèles (dips) sous les mains, sur pieds.
enum Scene {
  bar,
  floor,
  wall,
  chairs,
  stool,
  table,
  door,
  bench,
  diamond,
  rails,
}

enum CueKind { axis, arrow, ring, error }

/// Repère pédagogique dessiné par-dessus la silhouette.
///  - [Cue.axis] : ligne d'alignement en pointillés ;
///  - [Cue.ring] : halo sur une articulation clé ;
///  - [Cue.arrow] : flèche de force (poussée / tirage / maintien) ;
///  - [Cue.error] : « erreur fréquente » — fantôme de la mauvaise position
///    (pointillés rouges) et petit badge ✕ sur la zone à ne pas casser.
class Cue {
  const Cue.axis(this.a, this.b)
    : kind = CueKind.axis,
      deg = 0,
      len = 0,
      shift = Offset.zero,
      ghost = Offset.zero;
  const Cue.arrow(this.a, this.deg, {this.len = 15, this.shift = Offset.zero})
    : kind = CueKind.arrow,
      b = null,
      ghost = Offset.zero;
  const Cue.ring(this.a, {this.shift = Offset.zero})
    : kind = CueKind.ring,
      b = null,
      deg = 0,
      len = 0,
      ghost = Offset.zero;
  const Cue.error(this.a, {this.ghost = Offset.zero, this.shift = Offset.zero})
    : kind = CueKind.error,
      b = null,
      deg = 0,
      len = 0;

  final CueKind kind;
  final Joint a;
  final Joint? b;
  final double deg;
  final double len;
  final Offset shift;
  final Offset ghost;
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
    this.headDist = kHeadDistDefault,
    this.arm2,
    this.arm2OnBar = true,
    this.leg2,
    this.scene = const {},
    this.floorJoints = const [Joint.hand],
    this.wallRight = true,
    this.facing = 1,
    this.cues = const [],
  });

  /// Direction épaule -> hanche.
  final double torso;

  /// Direction épaule -> centre de la tête, et distance (cou compris).
  final double head;
  final double headDist;

  /// Directions bras (épaule -> coude, coude -> poignet).
  final Segments arm;

  /// Directions jambe (hanche -> genou, genou -> cheville).
  final Segments leg;

  /// Bras / jambe de l'arrière-plan. Sans valeur, un jumeau légèrement décalé
  /// est généré pour donner la profondeur.
  final Segments? arm2;
  final bool arm2OnBar;
  final Segments? leg2;

  final Set<Scene> scene;
  final List<Joint> floorJoints;
  final bool wallRight;

  /// Côté vers lequel regarde la personne (1 = droite, -1 = gauche).
  final int facing;
  final List<Cue> cues;

  PoseSpec withCues(List<Cue> c) => copyWith(cues: c);

  PoseSpec copyWith({
    double? torso,
    double? head,
    double? headDist,
    Segments? arm,
    Segments? leg,
    Segments? arm2,
    bool? arm2OnBar,
    Segments? leg2,
    List<Cue>? cues,
  }) => PoseSpec(
    torso: torso ?? this.torso,
    head: head ?? this.head,
    headDist: headDist ?? this.headDist,
    arm: arm ?? this.arm,
    leg: leg ?? this.leg,
    arm2: arm2 ?? this.arm2,
    arm2OnBar: arm2OnBar ?? this.arm2OnBar,
    leg2: leg2 ?? this.leg2,
    scene: scene,
    floorJoints: floorJoints,
    wallRight: wallRight,
    facing: facing,
    cues: cues ?? this.cues,
  );
}

// ───────────────────────────── Postures ─────────────────────────────
// Angles en degrés écran (0 = droite, 90 = bas, -90 = haut). La personne
// regarde vers la droite ; le décor (barre, sol, mur) est calculé depuis le
// squelette, donc toujours cohérent avec les mains / pieds.

const _hang = PoseSpec(
  torso: 90,
  head: -45,
  headDist: 15,
  arm: (-90, -90),
  arm2: (-98, -98),
  leg: (91, 92),
  scene: {Scene.bar},
);

const _pullBase = PoseSpec(
  torso: 92,
  head: -78,
  arm: (60, -82),
  leg: (94, 98),
  scene: {Scene.bar},
);

const _bentWall = PoseSpec(
  torso: -86,
  head: 40,
  headDist: 13.5,
  arm: (135, 62),
  leg: (-79, -79),
  scene: {Scene.floor, Scene.wall},
);

const _bentFree = PoseSpec(
  torso: -90,
  head: 40,
  headDist: 13.5,
  arm: (135, 62),
  leg: (-90, -90),
  scene: {Scene.floor},
);

const _flBase = PoseSpec(
  torso: 2,
  head: 184,
  arm: (-86, -86),
  leg: (2, 2),
  scene: {Scene.bar},
);

final Map<PoseId, PoseSpec> _basePoses = {
  // ── Traction / Muscle-up ──
  PoseId.deadHang: _hang.withCues(const [
    Cue.ring(Joint.shoulder),
    Cue.axis(Joint.hand, Joint.foot),
    Cue.error(Joint.shoulder, ghost: Offset(0, -6.5)),
  ]),
  PoseId.scapularPull: _hang.withCues(const [
    Cue.ring(Joint.shoulder),
    Cue.arrow(Joint.hip, -90, len: 14, shift: Offset(-11, 6)),
    Cue.error(Joint.elbow, shift: Offset(7, 0)),
  ]),
  PoseId.pullTop: _pullBase.withCues(const [
    Cue.ring(Joint.shoulder),
    Cue.axis(Joint.head, Joint.foot),
    Cue.arrow(Joint.elbow, 90, len: 12, shift: Offset(-9, -3)),
  ]),
  PoseId.pullNegative: _pullBase
      .copyWith(arm: (22, -85), head: -80)
      .withCues(const [
        Cue.axis(Joint.head, Joint.foot),
        Cue.arrow(Joint.hip, 90, len: 16, shift: Offset(-12, -4)),
        Cue.ring(Joint.elbow),
      ]),
  PoseId.pullChest: const PoseSpec(
    torso: 106,
    head: -92,
    arm: (55, -72),
    leg: (102, 104),
    scene: {Scene.bar},
    cues: [
      Cue.ring(Joint.shoulder),
      Cue.arrow(Joint.hip, 180, len: 12, shift: Offset(-5, 4)),
      Cue.axis(Joint.shoulder, Joint.foot),
    ],
  ),
  PoseId.muTransition: const PoseSpec(
    torso: 102,
    head: -55,
    headDist: 12.5,
    arm: (120, 24),
    leg: (98, 96),
    scene: {Scene.bar},
    cues: [
      Cue.ring(Joint.elbow),
      Cue.arrow(Joint.shoulder, -60, len: 14, shift: Offset(8, -8)),
      Cue.error(Joint.hip, ghost: Offset(-7, 3)),
    ],
  ),
  PoseId.muSupport: const PoseSpec(
    torso: 95,
    head: -80,
    arm: (78, 82),
    leg: (91, 93),
    scene: {Scene.bar},
    cues: [
      Cue.ring(Joint.elbow),
      Cue.arrow(Joint.head, -90, len: 12, shift: Offset(0, -9)),
      Cue.axis(Joint.head, Joint.foot),
    ],
  ),
  PoseId.archer: const PoseSpec(
    torso: 92,
    head: -70,
    arm: (45, -85),
    arm2: (-6, -6),
    leg: (94, 98),
    scene: {Scene.bar},
    cues: [
      Cue.ring(Joint.elbow),
      Cue.arrow(Joint.elbow, 90, len: 12, shift: Offset(-9, -2)),
      Cue.axis(Joint.shoulder, Joint.foot),
    ],
  ),
  PoseId.oneArmPull: const PoseSpec(
    torso: 92,
    head: -78,
    arm: (60, -82),
    arm2: (118, 102),
    arm2OnBar: false,
    leg: (94, 98),
    scene: {Scene.bar},
    cues: [
      Cue.ring(Joint.shoulder),
      Cue.arrow(Joint.elbow, 90, len: 12, shift: Offset(-9, -3)),
      Cue.axis(Joint.head, Joint.foot),
    ],
  ),

  // ── Handstand / Poussée ──
  PoseId.pikePush: const PoseSpec(
    torso: -125,
    head: 122,
    headDist: 15.5,
    arm: (75, 75),
    leg: (108, 108),
    scene: {Scene.floor},
    floorJoints: [Joint.hand, Joint.foot],
    cues: [
      Cue.axis(Joint.shoulder, Joint.hip),
      Cue.arrow(Joint.hip, -90, len: 14, shift: Offset(-6, -9)),
      Cue.ring(Joint.shoulder),
    ],
  ),
  PoseId.frogStand: const PoseSpec(
    torso: -158,
    head: -12,
    headDist: 14,
    arm: (110, 70),
    leg: (50, -160),
    scene: {Scene.floor},
    cues: [
      Cue.ring(Joint.knee),
      Cue.arrow(Joint.head, 0, len: 13, shift: Offset(10, -1)),
      Cue.arrow(Joint.hip, -90, len: 11, shift: Offset(-3, -9)),
    ],
  ),
  PoseId.wallHandstand: const PoseSpec(
    torso: -85,
    head: 44,
    headDist: 16,
    arm: (93, 93),
    leg: (-79, -79),
    scene: {Scene.floor, Scene.wall},
    cues: [
      Cue.axis(Joint.hand, Joint.foot),
      Cue.ring(Joint.shoulder),
      Cue.arrow(Joint.shoulder, -90, len: 13, shift: Offset(-12, 0)),
      Cue.error(Joint.hip, ghost: Offset(-7, 1)),
    ],
  ),
  PoseId.hspuNegWall: _bentWall.withCues(const [
    Cue.ring(Joint.elbow),
    Cue.arrow(Joint.hip, 90, len: 16, shift: Offset(-13, -6)),
    Cue.error(Joint.hip, ghost: Offset(-6, 1)),
  ]),
  PoseId.hspuWall: _bentWall.copyWith(arm: (118, 80)).withCues(const [
    Cue.ring(Joint.elbow),
    Cue.arrow(Joint.hip, -90, len: 16, shift: Offset(-13, -2)),
    Cue.error(Joint.hip, ghost: Offset(-6, 1)),
  ]),
  PoseId.freeHandstand: const PoseSpec(
    torso: -90,
    head: 46,
    headDist: 15,
    arm: (90, 90),
    leg: (-90, -90),
    scene: {Scene.floor},
    cues: [
      Cue.axis(Joint.hand, Joint.foot),
      Cue.ring(Joint.shoulder),
      Cue.arrow(Joint.shoulder, -90, len: 13, shift: Offset(-12, 0)),
      Cue.error(Joint.hip, ghost: Offset(-7, 1)),
    ],
  ),
  PoseId.hspuNegFree: _bentFree.withCues(const [
    Cue.ring(Joint.elbow),
    Cue.arrow(Joint.hip, 90, len: 16, shift: Offset(-13, -6)),
    Cue.error(Joint.hip, ghost: Offset(-6, 1)),
  ]),
  PoseId.hspuFree: _bentFree.copyWith(arm: (118, 80)).withCues(const [
    Cue.ring(Joint.elbow),
    Cue.arrow(Joint.hip, -90, len: 16, shift: Offset(-13, -2)),
    Cue.error(Joint.hip, ghost: Offset(-6, 1)),
  ]),
  PoseId.oneArmHandstand: const PoseSpec(
    torso: -86,
    head: 46,
    headDist: 15,
    arm: (90, 90),
    arm2: (-12, -12),
    arm2OnBar: false,
    leg: (-88, -88),
    scene: {Scene.floor},
    cues: [
      Cue.axis(Joint.hand, Joint.foot),
      Cue.ring(Joint.shoulder),
      Cue.arrow(Joint.shoulder, -90, len: 13, shift: Offset(-12, 0)),
    ],
  ),

  // ── Front Lever / Core ──
  PoseId.hollow: const PoseSpec(
    torso: 9,
    head: -130,
    headDist: 15.5,
    arm: (178, 178),
    leg: (-17, -17),
    scene: {Scene.floor},
    floorJoints: [Joint.hip],
    cues: [
      Cue.ring(Joint.hip),
      Cue.arrow(Joint.hip, 90, len: 11, shift: Offset(0, -13)),
      Cue.error(Joint.hip, ghost: Offset(0, 7)),
    ],
  ),
  PoseId.flTuck: _flBase
      .copyWith(leg: (-132, 46), leg2: (-132, 46))
      .withCues(const [
        Cue.axis(Joint.shoulder, Joint.hip),
        Cue.arrow(Joint.hip, -90, len: 12, shift: Offset(2, 11)),
      ]),
  PoseId.flAdvTuck: _flBase
      .copyWith(leg: (-45, 45), leg2: (-45, 45))
      .withCues(const [
        Cue.axis(Joint.shoulder, Joint.hip),
        Cue.arrow(Joint.hip, -90, len: 12, shift: Offset(0, 11)),
      ]),
  PoseId.flOneLeg: const PoseSpec(
    torso: 2,
    head: 184,
    arm: (-86, -86),
    leg: (2, 2),
    leg2: (-140, 50),
    scene: {Scene.bar},
    cues: [
      Cue.axis(Joint.shoulder, Joint.foot),
      Cue.ring(Joint.shoulder),
      Cue.arrow(Joint.hip, -90, len: 12, shift: Offset(0, 9)),
    ],
  ),
  PoseId.flStraddle: const PoseSpec(
    torso: 2,
    head: 184,
    arm: (-86, -86),
    leg: (14, 14),
    leg2: (-8, -8),
    scene: {Scene.bar},
    cues: [
      Cue.axis(Joint.shoulder, Joint.hip),
      Cue.ring(Joint.shoulder),
      Cue.arrow(Joint.hip, -90, len: 12, shift: Offset(0, 9)),
    ],
  ),
  PoseId.flFull: _flBase.withCues(const [
    Cue.axis(Joint.head, Joint.foot),
    Cue.ring(Joint.shoulder),
    Cue.arrow(Joint.hip, -90, len: 12, shift: Offset(0, 9)),
    Cue.error(Joint.hip, ghost: Offset(0, 8)),
  ]),
};

// ───────────── Variantes matériel (même moteur anatomique) ─────────────

final Map<PoseId, PoseSpec> kEquipmentPoses = {
  PoseId.chairDips: const PoseSpec(
    torso: 86,
    head: -80,
    arm: (168, 90),
    arm2: (174, 92),
    leg: (20, 22),
    leg2: (20, 22),
    scene: {Scene.chairs, Scene.floor},
    floorJoints: [Joint.foot],
    cues: [
      Cue.ring(Joint.elbow),
      Cue.axis(Joint.shoulder, Joint.hip),
      Cue.arrow(Joint.shoulder, -90, len: 12, shift: Offset(10, -6)),
    ],
  ),
  PoseId.benchDips: const PoseSpec(
    torso: 82,
    head: -84,
    arm: (166, 90),
    arm2: (170, 92),
    leg: (18, 20),
    leg2: (18, 20),
    scene: {Scene.bench, Scene.floor},
    floorJoints: [Joint.foot],
    cues: [
      Cue.ring(Joint.elbow),
      Cue.axis(Joint.shoulder, Joint.hip),
      Cue.error(Joint.hip, ghost: Offset(8, 3)),
    ],
  ),
  PoseId.diamondPush: const PoseSpec(
    torso: 166,
    head: 8,
    headDist: 13.5,
    arm: (150, 78),
    arm2: (150, 78),
    leg: (166, 166),
    leg2: (166, 166),
    scene: {Scene.floor, Scene.diamond},
    floorJoints: [Joint.hand, Joint.foot],
    cues: [
      Cue.ring(Joint.elbow),
      Cue.axis(Joint.shoulder, Joint.foot),
      Cue.arrow(Joint.shoulder, -90, len: 12, shift: Offset(2, -10)),
    ],
  ),
  PoseId.tableRow: const PoseSpec(
    torso: 12,
    head: 192,
    arm: (-55, -105),
    arm2: (-48, -100),
    leg: (12, 12),
    leg2: (12, 12),
    scene: {Scene.table, Scene.floor},
    floorJoints: [Joint.foot],
    cues: [
      Cue.axis(Joint.head, Joint.foot),
      Cue.ring(Joint.shoulder),
      Cue.arrow(Joint.hip, -90, len: 12, shift: Offset(0, 9)),
    ],
  ),
  PoseId.towelRow: const PoseSpec(
    torso: 70,
    head: -86,
    arm: (100, -12),
    arm2: (106, -8),
    leg: (70, 70),
    leg2: (70, 70),
    scene: {Scene.door, Scene.floor},
    floorJoints: [Joint.foot],
    cues: [
      Cue.axis(Joint.head, Joint.foot),
      Cue.ring(Joint.elbow),
      Cue.error(Joint.hip, ghost: Offset(-6, 2)),
    ],
  ),
  PoseId.crowPose: const PoseSpec(
    torso: -148,
    head: -14,
    headDist: 14,
    arm: (97, 85),
    leg: (55, -158),
    scene: {Scene.floor},
    cues: [
      Cue.ring(Joint.knee),
      Cue.arrow(Joint.head, 0, len: 13, shift: Offset(10, -1)),
      Cue.arrow(Joint.hip, -90, len: 11, shift: Offset(-3, -9)),
    ],
  ),
  PoseId.elevatedPike: const PoseSpec(
    torso: -140,
    head: 132,
    headDist: 15.5,
    arm: (75, 75),
    leg: (140, 140),
    leg2: (140, 140),
    scene: {Scene.floor, Scene.stool},
    floorJoints: [Joint.hand],
    cues: [
      Cue.axis(Joint.shoulder, Joint.hip),
      Cue.arrow(Joint.hip, -90, len: 14, shift: Offset(-6, -9)),
      Cue.ring(Joint.shoulder),
    ],
  ),
};

/// Toutes les postures (catalogue de base + variantes matériel).
final Map<PoseId, PoseSpec> kPoses = {
  ..._basePoses,
  ...kEquipmentPoses,
  ...kFoundationPoses,
};

// ───────────── Fondations : Chin-ups, Dips, Push-ups ─────────────

final Map<PoseId, PoseSpec> kFoundationPoses = {
  // Chin-up : prise supination, menton au-dessus de la barre, coudes devant.
  PoseId.chinUp: const PoseSpec(
    torso: 96,
    head: -82,
    arm: (76, -88),
    leg: (100, 142),
    scene: {Scene.bar},
    cues: [
      Cue.ring(Joint.elbow),
      Cue.axis(Joint.shoulder, Joint.hip),
      Cue.arrow(Joint.elbow, 90, len: 12, shift: Offset(-9, -3)),
    ],
  ),
  // Dip aux barres parallèles : appui bras tendus, épaules abaissées.
  PoseId.barDips: const PoseSpec(
    torso: 88,
    head: -86,
    arm: (92, 90),
    arm2: (96, 92),
    leg: (96, 150),
    leg2: (100, 154),
    scene: {Scene.rails},
    cues: [
      Cue.ring(Joint.shoulder),
      Cue.axis(Joint.shoulder, Joint.hip),
      Cue.arrow(Joint.shoulder, 90, len: 11, shift: Offset(-10, -4)),
    ],
  ),
  // Push-up en haut : planche gainée, mains sous les épaules.
  PoseId.pushUp: const PoseSpec(
    torso: 157.5,
    head: -14,
    headDist: 14,
    arm: (92, 90),
    arm2: (92, 90),
    leg: (157.5, 157.5),
    leg2: (157.5, 157.5),
    scene: {Scene.floor},
    floorJoints: [Joint.hand, Joint.foot],
    cues: [
      Cue.axis(Joint.shoulder, Joint.foot),
      Cue.ring(Joint.shoulder),
      Cue.error(Joint.hip, ghost: Offset(0, 7)),
    ],
  ),
};
