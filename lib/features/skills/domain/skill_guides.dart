import '../../program/domain/program.dart';
import '../../timer/domain/timer_state.dart';
import '../widgets/form_illustrations/pose_spec.dart';

/// Guide pédagogique d'une étape de progression : posture illustrée, repères
/// de forme, erreur fréquente, critère de passage et conseils de rythme.
class StepGuide {
  const StepGuide({
    required this.pose,
    required this.cues,
    required this.mistake,
    required this.criterion,
    required this.tempo,
    required this.restSeconds,
    this.hold,
    this.holdSeconds,
  });

  /// Posture à illustrer (null : étape personnalisée sans schéma).
  final PoseId? pose;

  /// Les 3 repères essentiels de la forme juste.
  final List<String> cues;

  /// Erreur fréquente à éviter (une phrase).
  final String mistake;

  /// Critère clair pour passer à l'étape suivante.
  final String criterion;

  /// Tempo conseillé (texte court).
  final String tempo;

  /// Repos conseillé entre deux séries, en secondes.
  final int restSeconds;

  /// Tenue chronométrable (étape statique) : permet « Tester cette posture ».
  final HoldKind? hold;
  final int? holdSeconds;

  bool get isHold => hold != null;

  /// Repos conseillé, lisible (« 2 min », « 90 s »).
  String get restLabel => formatRest(restSeconds);

  /// Guide générique pour une étape que l'utilisateur a créée lui-même.
  factory StepGuide.generic(ProgressionStep step) => StepGuide(
    pose: null,
    cues: const [
      'Corps gainé de la tête aux pieds',
      'Mouvement contrôlé, sans élan',
      'Respire : expire pendant l\'effort',
    ],
    mistake: 'Ne sacrifie jamais la forme pour gagner une rep de plus.',
    criterion: step.prerequisite.isEmpty
        ? 'Répétitions propres, sans compensation'
        : step.prerequisite,
    tempo: 'Contrôlé : 2 s montée · 3 s descente',
    restSeconds: 120,
  );
}

String formatRest(int seconds) =>
    seconds > 60 && seconds % 60 == 0 ? '${seconds ~/ 60} min' : '$seconds s';

/// Guide d'une étape : celui du catalogue si l'id est connu, sinon générique.
StepGuide guideFor(ProgressionStep step) =>
    kStepGuides[step.id] ?? StepGuide.generic(step);

/// Étapes ajoutées en tête des figures pour les profils Débutant.
const Map<String, List<ProgressionStep>> kBeginnerLeadSteps = {
  'pull': [
    ProgressionStep(
      id: 'pull-b1',
      name: 'Dead Hang',
      prerequisite: '3×30 s propres',
    ),
    ProgressionStep(
      id: 'pull-b2',
      name: 'Scapular Pulls',
      prerequisite: '3×10 bras tendus, pause 2 s en haut',
    ),
    ProgressionStep(
      id: 'pull-b3',
      name: 'Pull-ups négatifs',
      prerequisite: '3×5 négatives de 5 s contrôlées',
    ),
  ],
  'handstand': [
    ProgressionStep(
      id: 'hs-b1',
      name: 'Pike Push-up',
      prerequisite: '3×8 avec la tête qui frôle le sol',
    ),
    ProgressionStep(
      id: 'hs-b2',
      name: 'Frog Stand',
      prerequisite: '3×20 s propres',
    ),
  ],
  'front-lever': [
    ProgressionStep(
      id: 'fl-b1',
      name: 'Hollow Body Hold',
      prerequisite: '3×30 s, bas du dos plaqué',
    ),
  ],
};

const Map<String, StepGuide> kStepGuides = {
  // ── Pull ──
  'pull-b1': StepGuide(
    pose: PoseId.deadHang,
    cues: [
      'Mains un peu plus larges que les épaules',
      'Épaules actives, loin des oreilles',
      'Corps gainé, jambes serrées',
    ],
    mistake: 'Ne te laisse pas pendre « mou », épaules collées aux oreilles.',
    criterion: '3×30 s propres avant de passer au niveau suivant',
    tempo: 'Tenue statique',
    restSeconds: 90,
    hold: HoldKind.deadHang,
    holdSeconds: 30,
  ),
  'pull-b2': StepGuide(
    pose: PoseId.scapularPull,
    cues: [
      'Bras tendus du début à la fin',
      'Descends les omoplates, poitrine vers la barre',
      'Monte de quelques cm sans plier les coudes',
    ],
    mistake: 'Ne plie pas les coudes : le mouvement vient des épaules.',
    criterion: '3×10 avec 2 s de pause en haut',
    tempo: 'Montée 1 s · pause 2 s · descente 2 s',
    restSeconds: 60,
  ),
  'pull-b3': StepGuide(
    pose: PoseId.pullNegative,
    cues: [
      'Pars menton au-dessus de la barre (saute ou marchepied)',
      'Descends en 5 s, coudes vers les hanches',
      'Termine bras tendus, épaules actives',
    ],
    mistake: 'Ne te laisse pas tomber d\'un coup en bas de la descente.',
    criterion: '3×5 négatives de 5 s contrôlées',
    tempo: 'Descente 5 s',
    restSeconds: 120,
  ),
  'pull-1': StepGuide(
    pose: PoseId.pullTop,
    cues: [
      'Départ bras tendus, épaules actives',
      'Menton au-dessus de la barre',
      'Corps gainé, aucun élan',
    ],
    mistake: 'Ne te balance pas pour grappiller une rep.',
    criterion: '15 pull-ups stricts propres',
    tempo: 'Montée 2 s · haut 1 s · descente 3 s',
    restSeconds: 120,
  ),
  'pull-2': StepGuide(
    pose: PoseId.pullChest,
    cues: [
      'Tire vite, poitrine vers la barre',
      'Coudes vers l\'arrière et les hanches',
      'Légère rétroversion du bassin, jambes devant',
    ],
    mistake: 'Ne tire pas avec le cou : pousse la barre vers le bas.',
    criterion: '10 pull-ups poitrine à la barre',
    tempo: 'Montée explosive · descente 2 s',
    restSeconds: 150,
  ),
  'pull-3': StepGuide(
    pose: PoseId.muTransition,
    cues: [
      'Pars en appui au-dessus de la barre, bras tendus',
      'Descends en 5 s en passant lentement la transition',
      'Garde la barre collée à la poitrine',
    ],
    mistake: 'Ne lâche pas la transition : c\'est elle qu\'on travaille.',
    criterion: '5 négatives de 5 s contrôlées',
    tempo: 'Descente 5 s',
    restSeconds: 150,
  ),
  'pull-4': StepGuide(
    pose: PoseId.muSupport,
    cues: [
      'Tire haut : la barre vient au niveau du nombril',
      'Bascule les épaules au-dessus de la barre',
      'Termine bras tendus, épaules hautes',
    ],
    mistake: 'Ne casse pas les hanches pour prendre de l\'élan.',
    criterion: '1 muscle-up propre, sans élan',
    tempo: 'Explosif en bas · contrôlé en haut',
    restSeconds: 180,
  ),
  'pull-5': StepGuide(
    pose: PoseId.archer,
    cues: [
      'Un bras tire, l\'autre reste tendu sur la barre',
      'Bassin et épaules restent alignés',
      'Redescends du même côté, en contrôle',
    ],
    mistake: 'Ne plie pas le bras tendu : il doit rester droit.',
    criterion: '8 archer pull-ups par côté',
    tempo: 'Montée 2 s · descente 3 s',
    restSeconds: 150,
  ),
  'pull-6': StepGuide(
    pose: PoseId.oneArmPull,
    cues: [
      'Pars menton au-dessus, une seule main sur la barre',
      'Descends en 5 s, épaule engagée',
      'Garde le corps droit, ne tourne pas',
    ],
    mistake: 'Ne laisse pas l\'épaule monter aux oreilles en bas.',
    criterion: '5 négatives 1 bras (5 s) par côté',
    tempo: 'Descente 5 s',
    restSeconds: 180,
  ),
  'pull-7': StepGuide(
    pose: PoseId.oneArmPull,
    cues: [
      'Engage l\'épaule avant de tirer',
      'Main libre le long du corps, sans aide',
      'Menton au-dessus de la barre',
    ],
    mistake: 'Ne te tords pas le dos pour compenser.',
    criterion: '1 traction à un bras complète',
    tempo: 'Maximal, 1 à 2 essais',
    restSeconds: 240,
  ),
  // ── Handstand ──
  'hs-b1': StepGuide(
    pose: PoseId.pikePush,
    cues: [
      'Hanches hautes, jambes quasi tendues',
      'Dos droit, la tête passe entre les bras',
      'Coudes à 45°, pas écartés',
    ],
    mistake: 'Ne transforme pas le pike en pompe : garde les hanches hautes.',
    criterion: '3×8 avec la tête qui frôle le sol',
    tempo: 'Descente 2 s · poussée 1 s',
    restSeconds: 90,
  ),
  'hs-b2': StepGuide(
    pose: PoseId.frogStand,
    cues: [
      'Genoux posés sur le haut des bras',
      'Regard 30 cm devant les mains',
      'Doigts écartés, poussée active dans le sol',
    ],
    mistake: 'Ne fixe pas tes pieds : le regard devant évite de basculer.',
    criterion: '3×20 s propres',
    tempo: 'Tenue statique',
    restSeconds: 90,
    hold: HoldKind.frogStand,
    holdSeconds: 20,
  ),
  'hs-1': StepGuide(
    pose: PoseId.wallHandstand,
    cues: [
      'Ventre face au mur, bras tendus et poussés',
      'Épaules ouvertes, oreilles entre les bras',
      'Dos droit, bassin en légère rétroversion',
    ],
    mistake: 'Ne cambre pas le bas du dos pour aller chercher le mur.',
    criterion: '60 s au mur, ventre au mur',
    tempo: 'Tenue statique',
    restSeconds: 90,
    hold: HoldKind.handstand,
    holdSeconds: 60,
  ),
  'hs-2': StepGuide(
    pose: PoseId.hspuNegWall,
    cues: [
      'Descends en 5 s, coudes à 45°',
      'La tête passe légèrement devant les mains',
      'Gaine fort : aucune cambrure',
    ],
    mistake: 'Ne t\'effondre pas en bas de la descente.',
    criterion: '5 négatives contrôlées (5 s)',
    tempo: 'Descente 5 s',
    restSeconds: 150,
  ),
  'hs-3': StepGuide(
    pose: PoseId.hspuWall,
    cues: [
      'Pousse jusqu\'à avoir les bras complètement tendus',
      'Garde la ligne : dos plat, pas de cambrure',
      'Tête entre les bras en bas du mouvement',
    ],
    mistake: 'N\'utilise pas les jambes contre le mur pour t\'aider.',
    criterion: '10 HSPU au mur',
    tempo: 'Descente 2 s · poussée contrôlée',
    restSeconds: 150,
  ),
  'hs-4': StepGuide(
    pose: PoseId.freeHandstand,
    cues: [
      'Les doigts rattrapent l\'équilibre',
      'Épaules ouvertes, dos aligné',
      'Corps gainé des mains aux pieds',
    ],
    mistake: 'Ne rattrape pas l\'équilibre en cambrant le dos.',
    criterion: '30 s sans mur',
    tempo: 'Tenue statique',
    restSeconds: 90,
    hold: HoldKind.handstand,
    holdSeconds: 30,
  ),
  'hs-5': StepGuide(
    pose: PoseId.hspuNegFree,
    cues: [
      'Descends en 5 s sans appui',
      'Coudes proches du corps, tête devant les mains',
      'Gaine fort, jambes jointes',
    ],
    mistake: 'Ne laisse pas les jambes partir en arrière.',
    criterion: '5 négatives no-wall contrôlées',
    tempo: 'Descente 5 s',
    restSeconds: 150,
  ),
  'hs-6': StepGuide(
    pose: PoseId.hspuFree,
    cues: [
      'Pousse droit, mains stables',
      'Dos plat, bassin au-dessus des épaules',
      'Bras tendus en haut, épaules ouvertes',
    ],
    mistake: 'Ne pousse pas en avant : tu perds l\'équilibre.',
    criterion: '5 HSPU sans mur',
    tempo: 'Descente 3 s · poussée contrôlée',
    restSeconds: 180,
  ),
  'hs-7': StepGuide(
    pose: PoseId.oneArmHandstand,
    cues: [
      'Décale doucement le poids sur la main d\'appui',
      'Épaule ouverte, bras d\'appui verrouillé',
      'Corps gainé et aligné',
    ],
    mistake: 'Ne brusque pas le transfert : la main libre part en dernier.',
    criterion: '5 s sur un bras',
    tempo: 'Tenues courtes, qualité d\'abord',
    restSeconds: 180,
    hold: HoldKind.handstand,
    holdSeconds: 5,
  ),
  // ── Front lever ──
  'fl-b1': StepGuide(
    pose: PoseId.hollow,
    cues: [
      'Bas du dos plaqué au sol',
      'Bassin en rétroversion, abdos serrés',
      'Bras et jambes tendus, épaules décollées',
    ],
    mistake: 'Ne cambre pas le bas du dos : s\'il décolle, replie les jambes.',
    criterion: '3×30 s, bas du dos plaqué',
    tempo: 'Tenue statique',
    restSeconds: 60,
    hold: HoldKind.hollowBody,
    holdSeconds: 30,
  ),
  'fl-1': StepGuide(
    pose: PoseId.flTuck,
    cues: [
      'Bras tendus, épaules abaissées',
      'Dos rond, genoux proches de la poitrine',
      'Bassin à hauteur des épaules',
    ],
    mistake: 'Ne plie pas les bras pour compenser.',
    criterion: '15 s en tuck',
    tempo: 'Tenue statique',
    restSeconds: 120,
    hold: HoldKind.frontLever,
    holdSeconds: 15,
  ),
  'fl-2': StepGuide(
    pose: PoseId.flAdvTuck,
    cues: [
      'Dos plat, hanches ouvertes à 90°',
      'Genoux éloignés de la poitrine',
      'Bassin en rétroversion',
    ],
    mistake: 'Ne laisse pas les hanches tomber sous les épaules.',
    criterion: '12 s en advanced tuck',
    tempo: 'Tenue statique',
    restSeconds: 150,
    hold: HoldKind.frontLever,
    holdSeconds: 12,
  ),
  'fl-3': StepGuide(
    pose: PoseId.flOneLeg,
    cues: [
      'Une jambe tendue dans l\'axe du corps',
      'Bassin parallèle au sol',
      'Alterne les jambes à chaque série',
    ],
    mistake: 'Ne tourne pas le bassin pour t\'alléger.',
    criterion: '10 s par jambe',
    tempo: 'Tenue statique',
    restSeconds: 150,
    hold: HoldKind.frontLever,
    holdSeconds: 10,
  ),
  'fl-4': StepGuide(
    pose: PoseId.flStraddle,
    cues: [
      'Jambes écartées et tendues',
      'Corps horizontal, bras tendus',
      'Omoplates abaissées, gainage serré',
    ],
    mistake: 'Ne casse pas les hanches : pas de « V » en bas.',
    criterion: '8 s en straddle',
    tempo: 'Tenue statique',
    restSeconds: 180,
    hold: HoldKind.frontLever,
    holdSeconds: 8,
  ),
  'fl-5': StepGuide(
    pose: PoseId.flFull,
    cues: [
      'Corps en planche de la tête aux pieds',
      'Bras tendus, épaules abaissées',
      'Bassin en rétroversion, fessiers serrés',
    ],
    mistake: 'Ne cambre pas le bas du dos.',
    criterion: '5 s en full',
    tempo: 'Tenue statique',
    restSeconds: 180,
    hold: HoldKind.frontLever,
    holdSeconds: 5,
  ),
};
