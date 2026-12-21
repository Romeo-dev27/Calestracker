import 'package:calisthenics_app/core/router/app_router.dart';
import 'package:calisthenics_app/core/storage/profile_kv.dart';
import 'package:calisthenics_app/features/backup/domain/backup.dart';
import 'package:calisthenics_app/features/equipment/domain/equipment.dart';
import 'package:calisthenics_app/features/equipment/domain/exercise_substitutions.dart';
import 'package:calisthenics_app/features/profile/domain/profile.dart';
import 'package:calisthenics_app/features/profile/domain/program_templates.dart';
import 'package:calisthenics_app/features/profile/presentation/profile_providers.dart';
import 'package:calisthenics_app/features/program/data/program_mode_repository.dart';
import 'package:calisthenics_app/features/program/domain/program.dart';
import 'package:calisthenics_app/features/program/domain/program_mode.dart';
import 'package:calisthenics_app/features/program/presentation/program_mode_providers.dart';
import 'package:calisthenics_app/features/skills/widgets/form_illustrations/pose_spec.dart';
import 'package:calisthenics_app/features/stats/domain/stats.dart';
import 'package:calisthenics_app/features/today/domain/day_log.dart';
import 'package:calisthenics_app/features/today/presentation/widgets/exercise_tile.dart';
import 'package:calisthenics_app/features/workout/domain/workout_session.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'feature_harness.dart';
import 'helpers.dart';

const _tall = Size(375, 2600);
final _core = Program.defaults;

List<String> _ids(Program p) => [for (final e in p.allExercises) e.id];

/// Journée de [_core] entièrement validée.
DayLog _fullDay(String date, {ProgramMode? mode}) => DayLog(
  date: date,
  mode: mode,
  reps: {for (final e in _core.allExercises) e.id: e.dailyTarget},
  discipline: {for (final d in _core.discipline) d.id},
);

void main() {
  group('Mode de programme : modèle', () {
    test('absent ou inconnu : Hybride', () {
      expect(ProgramMode.parse(null), ProgramMode.hybrid);
      expect(ProgramMode.parse('???'), ProgramMode.hybrid);
      expect(ProgramMode.parse('structured'), ProgramMode.structured);
      expect(ProgramMode.tryParse('nope'), isNull);
    });

    test('stockage additif : user:<id>:program_mode, défaut Hybride', () async {
      final kv = MemoryProfileKv();
      final repo = ProgramModeRepository(kv);
      expect(repo.load(), isNull); // profil existant : rien n'est écrit
      await repo.save(ProgramMode.structured);
      expect(kv.data[kProgramModeKey], 'structured');
      expect(ProgramModeRepository(kv).load(), ProgramMode.structured);
    });
  });

  group('Hybride : tout, tous les jours + fondations', () {
    test('programme du profil intact + Chin-ups / Dips / Push-ups', () {
      final p = ProgramPlan.hybrid(_core);
      expect(_ids(p).take(_ids(_core).length), _ids(_core));
      for (final id in ['chinups', 'dips', 'pushups']) {
        expect(_ids(p), contains(id));
      }
      // Progressions Diamond / Archer.
      expect(_ids(p), containsAll(['diamond-push-ups', 'archer-push-ups']));
      // Le programme enregistré n'est pas modifié.
      expect(_ids(_core), isNot(contains('chinups')));
    });

    test('jamais de doublon si le profil a déjà un exercice', () {
      final custom = Program(
        skills: [
          const Skill(
            id: 'x',
            name: 'X',
            exercises: [Exercise(id: 'dips', name: 'Dips', dailyTarget: 12)],
          ),
        ],
        discipline: const [],
      );
      final ids = _ids(ProgramPlan.hybrid(custom));
      expect(ids.where((i) => i == 'dips').length, 1);
      expect(
        ProgramPlan.hybrid(
          custom,
        ).allExercises.firstWhere((e) => e.id == 'dips').dailyTarget,
        12,
      );
    });

    test('objectifs proportionnels au profil (Débutant)', () {
      final beginner = ProgramTemplates.build(Level.beginner, Goal.balanced);
      final pull = beginner.allExercises
          .firstWhere((e) => e.id == 'pullups')
          .dailyTarget;
      final f = ProgramPlan.foundations(beginner);
      final push = f.firstWhere((e) => e.id == 'pushups').dailyTarget;
      expect(push, lessThan(50));
      expect(push, pull); // 50 pull-ups ↔ 50 push-ups : même ratio
      expect(f.every((e) => e.dailyTarget >= 3), isTrue);
      expect(f.firstWhere((e) => e.id == 'chinups').dailyTarget, 6);
    });
  });

  group('Plan structuré : split 5 jours', () {
    Set<String> day(int weekday) =>
        _ids(ProgramPlan.structured(_core, weekday)).toSet();

    test('Lundi : Pull + Core', () {
      expect(ProgramPlan.dayOf(DateTime.monday).title, 'Pull + Core');
      expect(day(DateTime.monday), {
        'pullups',
        'neg-1arm-pullups',
        'chinups',
        'leg-raises',
      });
    });

    test('Mardi : Push + Skills', () {
      expect(
        day(DateTime.tuesday),
        containsAll(['hspu', 'no-wall-negatives', 'dips', 'pushups']),
      );
      expect(day(DateTime.tuesday), isNot(contains('pullups')));
    });

    test('Mercredi : Front Lever + Core', () {
      expect(day(DateTime.wednesday), {
        'fl-raises',
        'fl-negatives',
        'hollow-body',
      });
    });

    test('Jeudi : Pull Volume', () {
      expect(day(DateTime.thursday), {'chinups', 'pullups', 'leg-raises'});
    });

    test('Vendredi : Push Volume + Weekly Review', () {
      expect(day(DateTime.friday), containsAll(['dips', 'pushups', 'hspu']));
      expect(day(DateTime.friday), isNot(contains('pullups')));
    });

    test('Samedi / Dimanche : repos actif, aucun exercice', () {
      for (final d in [DateTime.saturday, DateTime.sunday]) {
        expect(ProgramPlan.dayOf(d).isRest, isTrue);
        expect(ProgramPlan.structured(_core, d).allExercises, isEmpty);
        // La discipline reste affichée.
        expect(
          ProgramPlan.structured(_core, d).discipline.length,
          _core.discipline.length,
        );
      }
    });

    test('les objectifs du profil priment (pull-ups personnalisés)', () {
      final custom = Program(
        skills: [
          const Skill(
            id: 'pull',
            name: 'Pull',
            exercises: [
              Exercise(id: 'pullups', name: 'Pull-ups', dailyTarget: 7),
            ],
          ),
        ],
        discipline: const [],
      );
      final mon = ProgramPlan.structured(custom, DateTime.monday);
      expect(
        mon.allExercises.firstWhere((e) => e.id == 'pullups').dailyTarget,
        7,
      );
      // Exercice absent du profil (leg raises supprimés) : simplement omis.
      expect(_ids(mon), isNot(contains('leg-raises')));
    });
  });

  group('Changer de mode ne perd rien', () {
    test('streak et validation du passé strictement inchangés', () {
      final today = DateTime(2027, 1, 6);
      final days = {
        for (var i = 1; i <= 5; i++)
          dayKey2(i): _fullDay(dayKey2(i)), // avant les modes : mode null
      };
      final before = computeStreaks(days, _core, today);
      expect(before.current, 5);
      // Hybride puis Structuré aujourd'hui : l'historique est évalué pareil.
      final withToday = {
        ...days,
        '2027-01-06': DayLog(
          date: '2027-01-06',
        ).stamped(ProgramMode.structured),
      };
      expect(computeStreaks(withToday, _core, today).current, 5);
      expect(computeStreaks(withToday, _core, today).best, 5);
    });

    test('journée d\'avant les modes déjà entamée : jamais re-notée', () {
      final legacy = _fullDay('2027-01-04');
      expect(legacy.mode, isNull);
      expect(legacy.stamped(ProgramMode.hybrid).mode, isNull);
      expect(isValidated(legacy.stamped(ProgramMode.hybrid), _core), isTrue);
      // Une journée vide prend le mode actif.
      expect(
        DayLog(date: '2027-01-04').stamped(ProgramMode.hybrid).mode,
        ProgramMode.hybrid,
      );
    });

    test('une journée Hybride exige aussi les fondations', () {
      final log = _fullDay('2027-01-04', mode: ProgramMode.hybrid);
      expect(isValidated(log, _core), isFalse);
      final full = DayLog(
        date: '2027-01-04',
        mode: ProgramMode.hybrid,
        reps: {
          for (final e in ProgramPlan.hybrid(_core).allExercises)
            e.id: e.dailyTarget,
        },
        discipline: {for (final d in _core.discipline) d.id},
      );
      expect(isValidated(full, _core), isTrue);
    });

    test('Structuré : validation selon le split du jour de la journée', () {
      // Lundi 2027-01-04 : seuls les 4 exercices du lundi comptent.
      final mon = ProgramPlan.structured(_core, DateTime.monday);
      final log = DayLog(
        date: '2027-01-04',
        mode: ProgramMode.structured,
        reps: {for (final e in mon.allExercises) e.id: e.dailyTarget},
        discipline: {for (final d in _core.discipline) d.id},
      );
      expect(isValidated(log, _core), isTrue);
      expect(log.progress(_core), 1.0);
      // Samedi (repos actif) : validé quand la discipline est cochée.
      final sat = DayLog(
        date: '2027-01-09',
        mode: ProgramMode.structured,
        discipline: {for (final d in _core.discipline) d.id},
      );
      expect(isValidated(sat, _core), isTrue);
      expect(isValidated(DayLog(date: '2027-01-09'), _core), isFalse);
    });

    test('le mode du jour survit à l\'enregistrement et à la sauvegarde', () {
      final log = _fullDay('2027-01-04', mode: ProgramMode.structured);
      expect(DayLog.fromJson(log.toJson()).mode, ProgramMode.structured);
      // Données d'avant les modes : toujours lisibles, sans mode.
      final old = {
        'date': '2027-01-04',
        'reps': {'pullups': 3},
      };
      expect(DayLog.fromJson(old).mode, isNull);
      final data = BackupData(
        program: _core,
        days: [log],
        programMode: ProgramMode.structured,
      );
      final back = BackupData.parse(data.toJsonString());
      expect(back.programMode, ProgramMode.structured);
      expect(back.days.single.mode, ProgramMode.structured);
      expect(back.days.single.reps, log.reps);
      // Sauvegarde ancienne : pas de mode, on garde celui du profil.
      final legacy = BackupData(program: _core, days: const []);
      expect(BackupData.parse(legacy.toJsonString()).programMode, isNull);
    });
  });

  group('Équipement : Chin-ups, Dips, Push-ups', () {
    const home = GearSetup(gear: {Gear.floorOnly, Gear.twoChairs});

    GearAdaptation? adapt(
      String id,
      String name,
      GearSetup g, [
      Level l = Level.intermediate,
    ]) => ExerciseSubstitutions.adapt(id: id, name: name, level: l, gear: g);

    test('Chin-ups sans barre : rows (table / serviette)', () {
      final a = adapt('chinups', 'Chin-ups', home)!;
      expect(a.movement, Movement.pullUp);
      expect(a.variant.id, 'towel-row');
      final withTable = adapt(
        'chinups',
        'Chin-ups',
        const GearSetup(gear: {Gear.floorOnly, Gear.sturdyTable}),
      )!;
      expect(withTable.variant.id, 'aus-pullups');
      expect(adapt('chinups', 'Chin-ups', GearSetup.all), isNull);
    });

    test('Dips sans barres : chaises, banc (Débutant)', () {
      expect(adapt('dips', 'Dips', home)!.variant.id, 'chair-dips');
      final bench = adapt(
        'dips',
        'Dips',
        const GearSetup(gear: {Gear.floorOnly}),
        Level.beginner,
      )!;
      expect(bench.options.map((v) => v.id), contains('bench-dips'));
      expect(adapt('dips', 'Dips', GearSetup.all), isNull);
    });

    test('Push-ups : aucun matériel, jamais remplacés', () {
      for (final g in [
        home,
        GearSetup.all,
        const GearSetup(gear: {Gear.floorOnly}),
      ]) {
        expect(adapt('pushups', 'Push-ups', g), isNull);
      }
    });

    test('un exercice renommé reste reconnu', () {
      expect(
        ExerciseSubstitutions.movementOf('custom', 'Chin-up lestées'),
        Movement.pullUp,
      );
    });

    test('l\'identifiant (donc l\'historique) ne change jamais', () {
      final p = ProgramPlan.hybrid(_core);
      final resolver = AdaptationResolver(
        level: Level.intermediate,
        gear: home,
      );
      for (final e in p.allExercises) {
        resolver.exercise(e); // ne lève pas, ne modifie rien
      }
      expect(_ids(p), contains('chinups'));
    });
  });

  group('Illustrations des fondations', () {
    test('Chin-ups, Dips, Push-ups ont leur schéma', () {
      for (final id in [PoseId.chinUp, PoseId.barDips, PoseId.pushUp]) {
        expect(kPoses[id], isNotNull, reason: '$id');
      }
      expect(kExercisePoses['chinups'], PoseId.chinUp);
      expect(kExercisePoses['dips'], PoseId.barDips);
      expect(kExercisePoses['pushups'], PoseId.pushUp);
      expect(kPoses[PoseId.barDips]!.scene, contains(Scene.rails));
    });

    test('la séance guidée utilise le schéma de l\'exercice', () {
      final s = WorkoutSession.build(
        program: ProgramPlan.hybrid(_core),
        log: DayLog(date: '2027-01-04'),
      );
      PoseId? poseOf(String id) =>
          s.items.firstWhere((i) => i.exerciseId == id).pose;
      expect(poseOf('chinups'), PoseId.chinUp);
      expect(poseOf('dips'), PoseId.barDips);
      expect(poseOf('pushups'), PoseId.pushUp);
    });
  });

  group('Écrans', () {
    Future<T> on<T>(DateTime d, Future<T> Function() body) =>
        withClock(Clock.fixed(d), body);

    final monday = DateTime(2027, 1, 4, 12);
    final saturday = DateTime(2027, 1, 9, 12);

    testWidgets('Hybride (défaut) : Today affiche les 3 fondations', (
      tester,
    ) async {
      await on(monday, () async {
        await pumpApp(tester, route: Routes.today, size: _tall);
        for (final t in ['Chin-ups', 'Dips', 'Push-ups', 'Pull-ups', 'HSPU']) {
          expect(find.text(t), findsOneWidget, reason: t);
        }
        expect(find.byKey(const Key('plan-banner')), findsNothing);
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('Structuré, lundi : seulement Pull + Core', (tester) async {
      await on(monday, () async {
        final kv = MemoryProfileKv()..data[kProgramModeKey] = 'structured';
        await pumpApp(tester, route: Routes.today, size: _tall, kv: kv);
        expect(find.text('Pull + Core'), findsOneWidget);
        for (final t in [
          'Pull-ups',
          'Negative 1-Arm Pull-ups',
          'Chin-ups',
          'Leg Raises',
        ]) {
          expect(find.text(t), findsOneWidget, reason: t);
        }
        for (final t in ['HSPU', 'Dips', 'Push-ups']) {
          expect(find.text(t), findsNothing, reason: t);
        }
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('Structuré, samedi : repos actif, discipline seule', (
      tester,
    ) async {
      await on(saturday, () async {
        final kv = MemoryProfileKv()..data[kProgramModeKey] = 'structured';
        await pumpApp(tester, route: Routes.today, size: _tall, kv: kv);
        expect(find.text('Repos actif'), findsOneWidget);
        expect(find.byType(ExerciseTile), findsNothing);
        expect(find.byKey(const Key('plan-rest-hold')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('Plus › Programme : le sélecteur change et mémorise le mode', (
      tester,
    ) async {
      await on(monday, () async {
        final kv = MemoryProfileKv();
        final days = MemDays({'2027-01-03': _fullDay('2027-01-03')});
        await pumpApp(
          tester,
          route: Routes.more,
          size: _tall,
          kv: kv,
          days: days,
        );
        expect(find.byKey(const Key('program-mode-selector')), findsOneWidget);
        expect(find.textContaining('Daily All-In'), findsOneWidget);
        await tester.tap(find.text('Plan structuré'));
        await tester.pumpAndSettle();
        expect(kv.data[kProgramModeKey], 'structured');
        expect(find.textContaining('Split 5 jours'), findsOneWidget);
        // Retour à Hybride : la clé suit, l'historique n'a pas bougé.
        await tester.tap(find.text('Hybride'));
        await tester.pumpAndSettle();
        expect(kv.data[kProgramModeKey], 'hybrid');
        expect(days.saved.length, 1);
        expect(days.saved['2027-01-03']!.reps, _fullDay('2027-01-03').reps);
        expect(days.saved['2027-01-03']!.mode, isNull);
      });
    });

    testWidgets('Création de profil : le mode choisi est enregistré', (
      tester,
    ) async {
      final seeded = <(String, ProgramMode)>[];
      await pumpApp(
        tester,
        route: Routes.today,
        size: const Size(375, 2200),
        profiles: MemoryProfiles(const []),
        overrides: [
          programSeederProvider.overrideWithValue((id, p) async {}),
          programModeSeederProvider.overrideWithValue(
            (id, mode) async => seeded.add((id, mode)),
          ),
        ],
      );
      expect(find.byKey(const Key('onboarding-program-mode')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('onboarding-name')), 'Zoé');
      await tester.tap(find.text('Plan structuré'));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('onboarding-submit')));
      await tester.tap(find.byKey(const Key('onboarding-submit')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(seeded.single.$2, ProgramMode.structured);
    });
  });
}

String dayKey2(int d) => '2027-01-${d.toString().padLeft(2, '0')}';
