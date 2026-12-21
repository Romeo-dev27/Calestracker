import 'package:flutter/foundation.dart';

import '../../profile/domain/profile.dart';
import '../../program/domain/program.dart';
import '../../skills/widgets/form_illustrations/pose_spec.dart';
import 'equipment.dart';

/// Moteur de substitution : pur (aucune dépendance Flutter / Hive), testable.
///
/// Principe : l'exercice du programme garde SON identifiant (`pullups`,
/// `hspu`...). Seul l'affichage change (nom, schéma, consigne de sécurité).
/// L'historique, les streaks, les volumes, les records et les badges, tous
/// indexés par cet identifiant, restent donc strictement unifiés. Dès que le
/// matériel manquant est coché, l'exercice standard revient tout seul.

/// Mouvement « canonique » qui exige du matériel.
enum Movement {
  /// Tractions (barre ou anneaux).
  pullUp('Sans barre de traction', {Gear.pullupBar, Gear.rings}),

  /// Tractions / négatives à un bras.
  oneArmPull('Sans barre de traction', {Gear.pullupBar, Gear.rings}),

  /// Exercices suspendus : leg raises, front lever raises / négatives.
  hangCore('Sans barre de traction', {Gear.pullupBar, Gear.rings}),

  /// Dips.
  dip('Sans barre à dips', {Gear.dipBars, Gear.rings}),

  /// Poussée verticale au mur (HSPU au mur).
  wallPush('Sans mur dégagé', {Gear.clearWall}),

  /// Tenue en équilibre au mur (Wall Handstand).
  wallHold('Sans mur dégagé', {Gear.clearWall}),

  /// Variante assistée à l'élastique (Débutant / Intermédiaire).
  bandAssisted('Sans élastiques', {Gear.bands});

  const Movement(this.missingLabel, this.needsAny);

  /// Fin du badge « Adapté · … ».
  final String missingLabel;

  /// Il suffit d'un de ces équipements pour faire l'exercice standard.
  final Set<Gear> needsAny;
}

/// Une variante de remplacement.
@immutable
class Variant {
  const Variant({
    required this.id,
    required this.name,
    required this.cue,
    this.needsAny = const {},
    this.levels = const {},
    this.pose,
    this.safety,
  });

  final String id;
  final String name;

  /// Consigne d'exécution en une phrase.
  final String cue;

  /// Équipement requis (un seul suffit). Vide : aucun matériel.
  final Set<Gear> needsAny;

  /// Niveaux concernés (vide : tous).
  final Set<Level> levels;

  /// Schéma vectoriel (null : pas d'illustration).
  final PoseId? pose;

  /// Micro-alerte de sécurité (mobilier de la maison...).
  final String? safety;

  bool availableWith(GearSetup g, Level level) =>
      (needsAny.isEmpty || g.hasAny(needsAny)) &&
      (levels.isEmpty || levels.contains(level));
}

const _chairSafety = 'Vérifie la stabilité des chaises avant de commencer.';
const _tableSafety = 'Vérifie que la table est stable et ne bascule pas.';
const _doorSafety =
    'Ferme bien la porte et vérifie que la serviette est solide.';
const _supportSafety = 'Vérifie que le support est stable et ne glisse pas.';

/// Catalogue des variantes (identifiants stables : stockés dans les choix).
const Map<String, Variant> kVariants = {
  'chair-dips': Variant(
    id: 'chair-dips',
    name: 'Dips entre 2 chaises',
    cue: 'Coudes à 90°, épaules loin des oreilles, dos proche des chaises.',
    needsAny: {Gear.twoChairs},
    pose: PoseId.chairDips,
    safety: _chairSafety,
  ),
  'bench-dips': Variant(
    id: 'bench-dips',
    name: 'Dips sur banc / support bas',
    cue: 'Mains derrière toi, descends coudes à 90°, dos près du banc.',
    levels: {Level.beginner},
    pose: PoseId.benchDips,
    safety: _supportSafety,
  ),
  'diamond-pushups': Variant(
    id: 'diamond-pushups',
    name: 'Diamond Push-ups',
    cue: 'Mains en losange sous la poitrine, coudes serrés, corps gainé.',
    pose: PoseId.diamondPush,
  ),
  'pike-pushups': Variant(
    id: 'pike-pushups',
    name: 'Pike Push-ups',
    cue: 'Hanches hautes, tête qui descend entre les mains.',
    pose: PoseId.pikePush,
  ),
  'aus-pullups': Variant(
    id: 'aus-pullups',
    name: 'Australian Pull-ups sous table',
    cue: 'Corps gainé en planche, tire la poitrine vers le bord de la table.',
    needsAny: {Gear.sturdyTable},
    pose: PoseId.tableRow,
    safety: _tableSafety,
  ),
  'towel-row': Variant(
    id: 'towel-row',
    name: 'Towel Door Rows',
    cue:
        'Serviette tendue, penche-toi en arrière, tire la poitrine vers la porte.',
    pose: PoseId.towelRow,
    safety: _doorSafety,
  ),
  'floor-pulls': Variant(
    id: 'floor-pulls',
    name: 'Floor Pulls',
    cue: 'Allongé, glisse vers tes mains en tirant sur un sol lisse.',
  ),
  'pike-elevated': Variant(
    id: 'pike-elevated',
    name: 'Pike Push-ups surélevés',
    cue: 'Pieds sur la chaise, hanches hautes, tête entre les mains.',
    needsAny: {Gear.twoChairs, Gear.sturdyTable},
    pose: PoseId.elevatedPike,
    safety: 'Cale la chaise contre un mur : elle ne doit pas glisser.',
  ),
  'frog-stand': Variant(
    id: 'frog-stand',
    name: 'Frog Stand',
    cue: 'Genoux sur les coudes, regard devant les mains, bascule doucement.',
    pose: PoseId.frogStand,
  ),
  'crow-pose': Variant(
    id: 'crow-pose',
    name: 'Crow Pose',
    cue:
        'Bras presque tendus, genoux sur les triceps, regard au sol devant toi.',
    pose: PoseId.crowPose,
  ),
  'slow-negatives': Variant(
    id: 'slow-negatives',
    name: 'Négatives lentes',
    cue: 'Pars en haut, descends en 5 s, bras tendus en bas.',
    needsAny: {Gear.pullupBar, Gear.rings},
    pose: PoseId.pullNegative,
  ),
  'scap-pulls': Variant(
    id: 'scap-pulls',
    name: 'Scapular Pulls',
    cue: 'Bras tendus, descends les omoplates, pause 2 s en haut.',
    needsAny: {Gear.pullupBar, Gear.rings},
    pose: PoseId.scapularPull,
  ),
  'floor-leg-raises': Variant(
    id: 'floor-leg-raises',
    name: 'Leg raises au sol',
    cue: 'Dos plaqué, jambes tendues, monte à la verticale sans cambrer.',
    pose: PoseId.hollow,
  ),
  'hollow-hold': Variant(
    id: 'hollow-hold',
    name: 'Hollow Body Hold',
    cue: 'Bas du dos plaqué, bras et jambes tendus, tiens la position.',
    pose: PoseId.hollow,
  ),
};

/// Chaînes de repli, dans l'ordre de préférence. La première variante
/// disponible avec le matériel du profil est proposée par défaut ; les autres
/// forment la liste « Changer de variante ».
const Map<Movement, List<String>> kFallbackChains = {
  Movement.pullUp: ['aus-pullups', 'towel-row', 'floor-pulls'],
  Movement.oneArmPull: ['aus-pullups', 'towel-row', 'floor-pulls'],
  Movement.hangCore: ['floor-leg-raises', 'hollow-hold'],
  Movement.dip: ['chair-dips', 'bench-dips', 'diamond-pushups', 'pike-pushups'],
  Movement.wallPush: ['pike-elevated', 'frog-stand', 'crow-pose'],
  Movement.wallHold: ['frog-stand', 'crow-pose', 'pike-elevated'],
  Movement.bandAssisted: ['slow-negatives', 'scap-pulls'],
};

/// Résultat : l'exercice est remplacé par [variant].
@immutable
class GearAdaptation {
  const GearAdaptation({
    required this.movement,
    required this.variant,
    required this.options,
    required this.chosen,
  });

  final Movement movement;
  final Variant variant;

  /// Toutes les variantes compatibles (dont [variant]).
  final List<Variant> options;

  /// true : variante choisie à la main (sinon, proposée automatiquement).
  final bool chosen;

  String get reason => movement.missingLabel;

  /// « Adapté · Sans barre à dips ».
  String get badge => 'Adapté · $reason';

  String? get safety => variant.safety;
  PoseId? get pose => variant.pose;
  bool get hasChoice => options.length > 1;
}

/// Option facultative proposée en plus de l'exercice standard.
@immutable
class Bonus {
  const Bonus(this.label);
  final String label;
}

abstract final class ExerciseSubstitutions {
  static const _byId = <String, Movement?>{
    'pullups': Movement.pullUp,
    // Fondations : Chin-ups = barre ; Dips = barre à dips ; Push-ups = rien.
    'chinups': Movement.pullUp,
    'dips': Movement.dip,
    'pushups': null,
    'diamond-push-ups': null,
    'archer-push-ups': null,
    'hollow-body': null,
    'neg-1arm-pullups': Movement.oneArmPull,
    'hspu': Movement.wallPush,
    'no-wall-negatives': null, // se fait au sol : aucun matériel requis
    'leg-raises': Movement.hangCore,
    'fl-raises': Movement.hangCore,
    'fl-negatives': Movement.hangCore,
    // Étapes de progression.
    'pull-1': Movement.pullUp,
    'pull-2': Movement.pullUp,
    'pull-5': Movement.pullUp,
    'hs-1': Movement.wallHold,
    'hs-2': Movement.wallPush,
    'hs-3': Movement.wallPush,
  };

  static String _norm(String s) {
    const from = 'àâäéèêëîïôöùûüç';
    const to = 'aaaeeeeiioouuuc';
    final b = StringBuffer();
    for (final r in s.toLowerCase().runes) {
      final c = String.fromCharCode(r);
      final i = from.indexOf(c);
      b.write(i >= 0 ? to[i] : c);
    }
    return b.toString();
  }

  /// Mouvement exigeant du matériel pour cet exercice / cette étape, ou null.
  /// L'identifiant connu prime ; sinon on reconnaît les noms usuels (utile
  /// pour les exercices ajoutés dans l'éditeur de programme).
  static Movement? movementOf(String id, String name) {
    if (_byId.containsKey(id)) return _byId[id];
    final n = _norm(name);
    bool has(String s) => n.contains(s);
    if (has('elastique') ||
        RegExp(r'\bbands?\b').hasMatch(n) ||
        has('assist')) {
      return Movement.bandAssisted;
    }
    if (RegExp(r'\bdips?\b').hasMatch(n)) return Movement.dip;
    if (has('chin-up') || has('chinup') || has('chin up')) {
      return Movement.pullUp;
    }
    if (has('pull') &&
        (has('1-arm') || has('one arm') || has('un bras') || has('1 bras'))) {
      return Movement.oneArmPull;
    }
    if (has('pull-up') || has('pullup') || has('traction')) {
      return Movement.pullUp;
    }
    if (has('hspu') || (has('handstand') && has('push'))) {
      return Movement.wallPush;
    }
    if (has('handstand') && (has('wall') || has('mur'))) {
      return Movement.wallHold;
    }
    if (has('leg raise') || has('front lever') || has('toes to bar')) {
      return Movement.hangCore;
    }
    return null;
  }

  /// Matériel du standard disponible ?
  static bool standardAvailable(Movement m, GearSetup g) =>
      g.hasAny(m.needsAny);

  /// Variantes compatibles (dans l'ordre de la chaîne de repli).
  static List<Variant> optionsFor(Movement m, Level level, GearSetup g) => [
    for (final id in kFallbackChains[m] ?? const <String>[])
      if (kVariants[id]!.availableWith(g, level)) kVariants[id]!,
  ];

  /// GearAdaptation d'un exercice (ou d'une étape) pour ce matériel, ou null si
  /// l'exercice standard reste réalisable (ou n'a pas d'équivalent).
  /// [chosenVariantId] : choix manuel de l'utilisateur, appliqué seulement
  /// s'il est encore compatible avec le matériel actif.
  static GearAdaptation? adapt({
    required String id,
    required String name,
    required Level level,
    required GearSetup gear,
    String? chosenVariantId,
  }) {
    final m = movementOf(id, name);
    if (m == null) return null;
    // Les élastiques ne concernent que Débutant / Intermédiaire.
    if (m == Movement.bandAssisted && level == Level.advanced) return null;
    if (standardAvailable(m, gear)) return null;
    final options = optionsFor(m, level, gear);
    if (options.isEmpty) return null;
    final picked = options.where((v) => v.id == chosenVariantId).firstOrNull;
    return GearAdaptation(
      movement: m,
      variant: picked ?? options.first,
      options: options,
      chosen: picked != null,
    );
  }

  /// Bonus facultatifs quand l'exercice standard est réalisable : variantes
  /// lestées (Avancé) ou renforcement poignets / épaules (autres niveaux).
  static List<Bonus> bonuses({
    required String id,
    required String name,
    required Level level,
    required GearSetup gear,
  }) {
    final m = movementOf(id, name);
    if (m == null || !standardAvailable(m, gear)) return const [];
    final loaded = gear.has(Gear.weights) || gear.has(Gear.weightedVest);
    if (!loaded) return const [];
    if (level == Level.advanced) {
      return switch (m) {
        Movement.pullUp ||
        Movement.oneArmPull => const [Bonus('Pull-ups lestés')],
        Movement.dip => const [Bonus('Dips lestés')],
        _ => const [],
      };
    }
    if (gear.has(Gear.weights) &&
        const {
          Movement.pullUp,
          Movement.oneArmPull,
          Movement.wallPush,
          Movement.wallHold,
        }.contains(m)) {
      return const [Bonus('Renforcement poignets & épaules')];
    }
    return const [];
  }
}

/// Résout les adaptations d'un profil (niveau + matériel actif + choix).
@immutable
class AdaptationResolver {
  const AdaptationResolver({
    required this.level,
    required this.gear,
    this.choices = const {},
  });

  /// Aucun changement : tout le matériel (profil existant, tests).
  static const none = AdaptationResolver(
    level: Level.advanced,
    gear: GearSetup.all,
  );

  final Level level;
  final GearSetup gear;
  final Map<String, String> choices;

  GearAdaptation? exercise(Exercise e) => ExerciseSubstitutions.adapt(
    id: e.id,
    name: e.name,
    level: level,
    gear: gear,
    chosenVariantId: choices[e.id],
  );

  GearAdaptation? step(ProgressionStep s) => ExerciseSubstitutions.adapt(
    id: s.id,
    name: s.name,
    level: level,
    gear: gear,
    chosenVariantId: choices[s.id],
  );

  List<Bonus> bonusesOf(Exercise e) => ExerciseSubstitutions.bonuses(
    id: e.id,
    name: e.name,
    level: level,
    gear: gear,
  );
}
