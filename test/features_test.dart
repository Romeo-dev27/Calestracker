import 'package:calisthenics_app/app.dart';
import 'package:calisthenics_app/core/router/app_router.dart';
import 'package:calisthenics_app/features/profile/presentation/profile_providers.dart';
import 'package:calisthenics_app/features/program/data/program_repository.dart';
import 'package:calisthenics_app/features/program/domain/program.dart';
import 'package:calisthenics_app/features/program/presentation/program_editor_screen.dart';
import 'package:calisthenics_app/features/records/domain/records.dart';
import 'package:calisthenics_app/features/skills/presentation/skills_providers.dart';
import 'package:calisthenics_app/features/stats/domain/stats.dart';
import 'package:calisthenics_app/features/today/data/day_repository.dart';
import 'package:calisthenics_app/features/today/domain/coach.dart';
import 'package:calisthenics_app/features/today/domain/day_log.dart';
import 'package:calisthenics_app/features/today/presentation/today_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class _Days implements DayStore {
  _Days([Map<String, DayLog>? initial]) : saved = {...?initial};
  final Map<String, DayLog> saved;
  @override
  DayLog load(String date) => saved[date] ?? DayLog(date: date);
  @override
  Map<String, DayLog> loadAll() => Map.of(saved);
  @override
  Future<void> save(DayLog log) async => saved[log.date] = log;
}

class _Prog implements ProgramStore {
  Program current = Program.defaults;
  @override
  Program load() => current;
  @override
  Future<void> save(Program program) async => current = program;
}

ProviderContainer _container(_Days days, _Prog prog) => ProviderContainer(
  overrides: [
    profileRepositoryProvider.overrideWithValue(MemoryProfiles()),
    dayRepositoryProvider.overrideWithValue(days),
    programRepositoryProvider.overrideWithValue(prog),
    skillProgressRepositoryProvider.overrideWithValue(MemorySkillProgress()),
  ],
);

void main() {
  group('coach', () {
    CoachLine line(int target, int done) => coachPlan(
      Program(
        skills: [
          Skill(
            id: 's',
            name: 'S',
            exercises: [
              Exercise(id: 'x', name: 'Pull-ups', dailyTarget: target),
            ],
          ),
        ],
        discipline: const [],
      ),
      DayLog(date: '2027-01-01', reps: {'x': done}),
    ).single;

    test('50 pull-ups : 5×10 puis 3×10 + 4 après 16', () {
      expect(line(50, 0).plan, '5×10');
      expect(line(50, 0).sentence, 'Il te reste 5×10 Pull-ups');
      expect(line(50, 16).plan, '3×10 + 4');
      expect(line(50, 16).totalSets, 4);
      expect(line(50, 16).nextSet, 10);
    });

    test('petits objectifs et fin de série', () {
      expect(line(20, 0).plan, '4×5');
      expect(line(10, 7).plan, '3');
      expect(line(10, 7).nextSet, 3);
      expect(line(5, 0).plan, '1×5');
      expect(setSizeFor(3), 3);
    });

    test('exercices terminés absents, le plus en retard d\'abord', () {
      final log = const DayLog(
        date: '2027-01-01',
      ).addReps('pullups', 50).addReps('hspu', 15);
      final ids = coachPlan(Program.defaults, log).map((l) => l.exercise.id);
      expect(ids.contains('pullups'), isFalse);
      expect(ids.first, isNot('hspu'));
      expect(ids.last, 'hspu'); // 15/20 : le plus proche de l'objectif
    });

    test('phrase du jour stable', () {
      expect(
        focusOfDay(DateTime(2027, 3, 4)),
        focusOfDay(DateTime(2027, 3, 4)),
      );
    });
  });

  group('records', () {
    test('baseline : meilleur jour par exercice, jour exclu', () {
      final days = {
        '2027-01-01': const DayLog(date: '2027-01-01', reps: {'pullups': 30}),
        '2027-01-02': const DayLog(
          date: '2027-01-02',
          reps: {'pullups': 45},
          holds: {'front-lever': 9},
        ),
        '2027-01-03': const DayLog(date: '2027-01-03', reps: {'pullups': 99}),
      };
      final b = RecordBaseline.fromDays(days, excludeDate: '2027-01-03');
      expect(b.reps['pullups'], 45);
      expect(b.holds['front-lever'], 9);
    });

    test('battre le record des reps déclenche un PR, une seule fois', () {
      final yesterday = DateTime.now().subtract(const Duration(days: 3));
      final key =
          '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
      final days = _Days({
        key: DayLog(date: key, reps: const {'pullups': 30}),
      });
      final c = _container(days, _Prog());
      addTearDown(c.dispose);
      final today = c.read(todayProvider.notifier);
      today.addReps('pullups', 30); // égalité : pas un record
      expect(c.read(prEventProvider), isNull);
      expect(c.read(todayRecordsProvider), isEmpty);
      today.addReps('pullups', 1); // 31 > 30 : record
      final e = c.read(prEventProvider)!;
      expect(e.value, 31);
      expect(e.previous, 30);
      expect(e.label, 'Pull-ups');
      expect(c.read(todayRecordsProvider), {'pullups'});
      final first = e;
      today.addReps('pullups', 1); // déjà battu : pas de nouvel événement
      expect(identical(c.read(prEventProvider), first), isTrue);
    });

    test('record de hold battu, pas de PR sans historique', () {
      final past = DateTime.now().subtract(const Duration(days: 2));
      final key =
          '${past.year}-${past.month.toString().padLeft(2, '0')}-${past.day.toString().padLeft(2, '0')}';
      final c = _container(
        _Days({
          key: DayLog(date: key, holds: const {'handstand': 20}),
        }),
        _Prog(),
      );
      addTearDown(c.dispose);
      final today = c.read(todayProvider.notifier);
      today.recordHold('handstand', 15);
      expect(c.read(prEventProvider), isNull);
      today.recordHold('handstand', 24);
      final e = c.read(prEventProvider)!;
      expect(e.isHold, isTrue);
      expect(e.label, 'Handstand');
      expect(e.message, contains('24s'));
      // Aucun historique sur ce hold : le premier score n'est pas un « record ».
      today.recordHold('front-lever', 10);
      expect(c.read(prEventProvider)!.label, 'Handstand');
    });

    test('jalons : premier jour validé, volume cumulé', () {
      final full = {
        for (final e in Program.defaults.allExercises) e.id: e.dailyTarget,
      };
      final days = {'2027-01-01': DayLog(date: '2027-01-01', reps: full)};
      final ms = computeMilestones(
        days,
        Program.defaults,
        const StreakStats(current: 1, best: 1),
      );
      expect(ms.firstWhere((m) => m.id == 'first-day').achieved, isTrue);
      expect(ms.firstWhere((m) => m.id == 'streak-7').achieved, isFalse);
      expect(ms.firstWhere((m) => m.id == 'reps-1k').current, 155);
      final recs = computeRecords(days, Program.defaults);
      expect(recs.firstWhere((r) => r.label == 'Pull-ups').value, 50);
    });
  });

  group('éditeur de programme', () {
    testWidgets('ajouter / modifier / supprimer, enregistré tout de suite', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      appRouter.go(Routes.more);
      final prog = _Prog();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profileRepositoryProvider.overrideWithValue(MemoryProfiles()),
            dayRepositoryProvider.overrideWithValue(_Days()),
            programRepositoryProvider.overrideWithValue(prog),
            skillProgressRepositoryProvider.overrideWithValue(
              MemorySkillProgress(),
            ),
          ],
          child: const CalisthenicsApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      final open = find.byKey(const Key('edit-program'));
      await tester.ensureVisible(open);
      await tester.tap(open);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      // Objectif des pull-ups : 50 -> 51 -> 56.
      await tester.tap(find.byKey(const Key('ex-pullups-plus')));
      await tester.pump();
      expect(prog.current.allExercises.first.dailyTarget, 51);
      await tester.tap(find.byKey(const Key('ex-pullups-plus5')));
      await tester.pump();
      expect(prog.current.allExercises.first.dailyTarget, 56);

      // Renommer une figure.
      await tester.enterText(
        find.byKey(const Key('skill-name-pull')),
        'Tractions',
      );
      await tester.pump();
      expect(prog.current.skills.first.name, 'Tractions');

      // Ajouter un exercice.
      await tester.ensureVisible(find.byKey(const Key('add-exercise-pull')));
      await tester.tap(find.byKey(const Key('add-exercise-pull')));
      await tester.pump();
      expect(prog.current.skills.first.exercises.length, 3);

      // Ajouter une habitude de discipline.
      await tester.scrollUntilVisible(
        find.byKey(const Key('add-discipline')),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ProgramEditorScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(find.byKey(const Key('add-discipline')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('add-discipline')));
      await tester.pump();
      expect(prog.current.discipline.length, 4);

      // Ajouter une figure personnalisée, puis ouvrir sa page (aucune étape).
      await tester.scrollUntilVisible(
        find.byKey(const Key('add-skill')),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ProgramEditorScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(find.byKey(const Key('add-skill')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('add-skill')));
      await tester.pump();
      // 3 figures + bloc Fondations (Hybride) + la nouvelle figure.
      expect(prog.current.skills.length, 5);
      final custom = prog.current.skills.last;
      expect(custom.steps, isEmpty);
      // Page de la figure sans étape : pas de plantage.
      Navigator.of(
        tester.element(find.byType(ProgramEditorScreen)),
        rootNavigator: true,
      ).pop();
      await tester.pump(const Duration(milliseconds: 500));
      appRouter.go('${Routes.skills}/${custom.id}');
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      expect(find.textContaining('pas encore d\'étapes'), findsOneWidget);
      appRouter.go(Routes.today);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      expect(find.text('Nouvelle figure'), findsOneWidget);
    });
  });

  testWidgets('éditeur, profils et accueil : aucun overflow à 375 px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    appRouter.go(Routes.more);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          profileRepositoryProvider.overrideWithValue(MemoryProfiles()),
          dayRepositoryProvider.overrideWithValue(_Days()),
          programRepositoryProvider.overrideWithValue(_Prog()),
          skillProgressRepositoryProvider.overrideWithValue(
            MemorySkillProgress(),
          ),
        ],
        child: const CalisthenicsApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    for (final key in ['edit-program', 'manage-profiles']) {
      final btn = find.byKey(Key(key));
      await tester.ensureVisible(btn);
      await tester.pump();
      await tester.tap(btn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull, reason: key);
      if (key == 'manage-profiles') {
        await tester.tap(find.byKey(const Key('new-profile')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull, reason: 'onboarding');
        expect(find.byKey(const Key('onboarding-name')), findsOneWidget);
      }
      Navigator.of(
        tester.element(find.byType(Scaffold).last),
        rootNavigator: true,
      ).popUntil((r) => r.isFirst);
      await tester.pump(const Duration(milliseconds: 500));
    }
  });
}
