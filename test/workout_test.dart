import 'package:calisthenics_app/core/router/app_router.dart';
import 'package:calisthenics_app/features/profile/domain/profile.dart';
import 'package:calisthenics_app/features/program/domain/program.dart';
import 'package:calisthenics_app/features/skills/domain/skill_progress.dart';
import 'package:calisthenics_app/features/timer/domain/timer_state.dart';
import 'package:calisthenics_app/features/today/domain/day_log.dart';
import 'package:calisthenics_app/features/today/presentation/today_providers.dart';
import 'package:calisthenics_app/features/workout/domain/workout_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'feature_harness.dart';
import 'helpers.dart';

const p = Program.defaults;

final small = Program(
  skills: [
    Skill(
      id: 'pull',
      name: 'Pull',
      steps: Program.defaultStepsFor('pull'),
      exercises: [Exercise(id: 'pullups', name: 'Pull-ups', dailyTarget: 12)],
    ),
  ],
  discipline: const [],
);

void main() {
  group('séance guidée : déroulé', () {
    test('ce qu\'il reste, découpé en séries, dans l\'ordre du programme', () {
      final s = WorkoutSession.build(
        program: p,
        log: const DayLog(date: '2027-01-04', reps: {'pullups': 26}),
      );
      final first = s.items.first;
      expect(first.exerciseId, 'pullups');
      expect(first.sets, [10, 10, 4]); // 24 restants
      expect(first.restSeconds, greaterThan(0));
      expect(first.pose, isNotNull); // étape en cours illustrée
      expect(s.items.map((i) => i.exerciseId), contains('fl-negatives'));
    });

    test('exercices terminés : sautés ; tout fait : séance vide', () {
      final done = DayLog(
        date: '2027-01-04',
        reps: {for (final e in p.allExercises) e.id: e.dailyTarget},
        holds: const {'handstand': 999, 'dead-hang': 999, 'frog-stand': 999},
      );
      final s = WorkoutSession.build(program: p, log: done);
      expect(s.items.where((i) => !i.isHold), isEmpty);
    });

    test('série → repos → série → fin', () {
      var s = WorkoutSession.build(
        program: small,
        log: const DayLog(date: '2027-01-04'),
      );
      expect(s.items.single.sets, [5, 5, 2]);
      expect(s.phase, WorkoutPhase.work);
      expect(s.currentTarget, 5);
      s = s.completeSet();
      expect(s.phase, WorkoutPhase.rest);
      expect(s.set, 1);
      expect(s.completeSet().phase, WorkoutPhase.rest); // pas de double clic
      s = s.endRest();
      expect(s.phase, WorkoutPhase.work);
      s = s.completeSet().endRest();
      expect(s.currentTarget, 2);
      s = s.completeSet();
      expect(s.phase, WorkoutPhase.done);
      expect(s.progress, 1);
    });

    test('passer un exercice compte ses séries restantes', () {
      var s = WorkoutSession.build(
        program: p,
        log: const DayLog(date: 'x'),
      );
      final total = s.totalSets;
      final firstSets = s.items.first.sets.length;
      s = s.skipItem();
      expect(s.completedSets, firstSets);
      expect(s.index, 1);
      expect(s.totalSets, total);
    });

    test('figure isométrique en cours : bloc Hold chronométré', () {
      // Débutant au tout début du Handstand : étape « au mur » = tenue.
      final s = WorkoutSession.build(
        program: p,
        log: const DayLog(date: '2027-01-04'),
        progress: const SkillProgress(),
      );
      final holds = s.items.where((i) => i.isHold).toList();
      expect(holds, isNotEmpty);
      expect(holds.first.hold, HoldKind.handstand);
      expect(holds.first.sets.first, greaterThan(0));
    });
  });

  testWidgets('Lancer la séance : 1 tap par série, repos auto, fermeture', (
    tester,
  ) async {
    final days = MemDays();
    final device = FakeDevice();
    await pumpApp(
      tester,
      route: Routes.today,
      days: days,
      device: device,
      program: MemProgram(small),
      overrides: [todayPlanProvider.overrideWithValue(small)],
      profiles: MemoryProfiles([
        Profile(
          id: 'i',
          name: 'I',
          level: Level.intermediate,
          createdAt: DateTime(2027),
        ),
      ]),
    );
    await tester.tap(find.byKey(const Key('start-workout')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workout-player')), findsOneWidget);
    expect(device.awake.last, isTrue);
    expect(find.text('PULL-UPS'), findsOneWidget);

    await tester.tap(find.byKey(const Key('workout-validate')));
    await tester.pump();
    expect(days.saved.values.single.repsOf('pullups'), 5);
    // Repos lancé, illustration de la posture (Intermédiaire).
    expect(find.byKey(const Key('workout-rest-clock')), findsOneWidget);
    expect(find.byKey(const Key('workout-figure')), findsOneWidget);
    expect(device.awake.last, isTrue);

    // Le repos se termine : bip, et la série suivante s'affiche seule.
    await tester.pump(const Duration(seconds: 200));
    await tester.pump();
    expect(device.alerts, greaterThanOrEqualTo(1));
    expect(find.byKey(const Key('workout-validate')), findsOneWidget);

    await tester.tap(find.byKey(const Key('workout-validate')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('workout-skip-rest')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('workout-validate')));
    await tester.pump();
    expect(find.byKey(const Key('workout-done')), findsOneWidget);
    expect(days.saved.values.single.repsOf('pullups'), 12);

    await tester.tap(find.byKey(const Key('workout-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workout-player')), findsNothing);
    expect(device.awake.last, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Avancé : pas d\'illustration entre les séries', (tester) async {
    await pumpApp(
      tester,
      route: Routes.today,
      program: MemProgram(small),
      overrides: [todayPlanProvider.overrideWithValue(small)],
    );
    await tester.tap(find.byKey(const Key('start-workout')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workout-validate')));
    await tester.pump();
    expect(find.byKey(const Key('workout-rest-clock')), findsOneWidget);
    expect(find.byKey(const Key('workout-figure')), findsNothing);
    await tester.tap(find.byKey(const Key('workout-close')));
    await tester.pumpAndSettle();
  });

  testWidgets('séance guidée sans overflow (375 px et desktop)', (
    tester,
  ) async {
    for (final size in const [Size(320, 640), Size(1280, 800)]) {
      await pumpApp(
        tester,
        route: Routes.today,
        size: size,
        profiles: MemoryProfiles([
          Profile(
            id: 'b',
            name: 'B',
            level: Level.beginner,
            createdAt: DateTime(2027),
          ),
        ]),
      );
      await tester.tap(find.byKey(const Key('start-workout')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('workout-validate')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: '$size');
      await tester.tap(find.byKey(const Key('workout-close')));
      await tester.pumpAndSettle();
    }
  });
}
