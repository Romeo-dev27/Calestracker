import 'package:calisthenics_app/core/router/app_router.dart';
import 'package:calisthenics_app/core/storage/profile_kv.dart';
import 'package:calisthenics_app/core/utils/date_utils.dart';
import 'package:calisthenics_app/features/coach/domain/overload_suggestion.dart';
import 'package:calisthenics_app/features/profile/domain/profile.dart';
import 'package:calisthenics_app/features/program/domain/program.dart';
import 'package:calisthenics_app/features/stats/domain/stats.dart';
import 'package:calisthenics_app/features/today/domain/day_log.dart';
import 'package:calisthenics_app/core/theme/app_theme.dart';
import 'package:calisthenics_app/features/coach/presentation/overload_pill.dart';
import 'package:calisthenics_app/features/profile/presentation/profile_providers.dart';
import 'package:calisthenics_app/features/today/presentation/today_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'feature_harness.dart';
import 'helpers.dart';

const p = Program.defaults;

Map<String, DayLog> sessions(
  DateTime today,
  List<int> daysAgo,
  int reps, {
  String id = 'hspu',
}) => {
  for (final d in daysAgo)
    dayKey(addDays(today, -d)): DayLog(
      date: dayKey(addDays(today, -d)),
      reps: {id: reps},
    ),
};

/// Profil Débutant : l'écran Today n'affiche que les cartes communes.
MemoryProfiles beginner() => MemoryProfiles([
  Profile(id: 'b', name: 'B', level: Level.beginner, createdAt: DateTime(2027)),
]);

void main() {
  final today = DateTime(2027, 3, 20);

  group('surcharge progressive : analyse', () {
    test('3 séances d\'affilée à 100 % : suggestion', () {
      final s = suggestOverload(
        days: sessions(today, [1, 3, 5], 20),
        program: p,
        today: today,
      );
      expect(s, isNotNull);
      expect(s!.exercise.id, 'hspu');
      expect(s.newTarget, 22); // 20 : +10 % = 2, 4 séries -> +2
      expect(s.message, contains('Passer à 22'));
    });

    test('pas assez de séances, ou une séance ratée : rien', () {
      expect(
        suggestOverload(
          days: sessions(today, [1, 3], 20),
          program: p,
          today: today,
        ),
        isNull,
      );
      final days = sessions(today, [1, 3, 5], 20)
        ..[dayKey(addDays(today, -2))] = DayLog(
          date: dayKey(addDays(today, -2)),
          reps: const {'hspu': 12},
        );
      expect(suggestOverload(days: days, program: p, today: today), isNull);
    });

    test('hors de la fenêtre de 14 jours : ignoré', () {
      expect(
        suggestOverload(
          days: sessions(today, [1, 3, 15], 20),
          program: p,
          today: today,
        ),
        isNull,
      );
    });

    test('ignorée : silence pendant 7 jours, puis revient', () {
      final days = sessions(today, [0, 1, 2], 20);
      expect(
        suggestOverload(
          days: days,
          program: p,
          today: today,
          snoozedUntil: {'hspu': '2027-03-27'},
        ),
        isNull,
      );
      expect(
        suggestOverload(
          days: days,
          program: p,
          today: today,
          snoozedUntil: {'hspu': '2027-03-20'},
        ),
        isNotNull,
      );
    });

    test('nouvel objectif : +10 % ou +1 rep / série, au moins +1', () {
      expect(nextTarget(50), 55);
      expect(nextTarget(10), 11);
      expect(nextTarget(5), 6);
      expect(nextTarget(3), 4);
      expect(nextTarget(100), 110);
    });

    test('seul l\'objectif ciblé change dans le programme', () {
      final next = withExerciseTarget(p, 'hspu', 22);
      expect(
        next.allExercises.firstWhere((e) => e.id == 'hspu').dailyTarget,
        22,
      );
      expect(
        next.allExercises.firstWhere((e) => e.id == 'pullups').dailyTarget,
        50,
      );
      expect(next.skills.first.steps, p.skills.first.steps);
      expect(next.discipline.length, p.discipline.length);
    });
  });

  testWidgets('Today : « Accepter » met à jour le programme en 1 clic', (
    tester,
  ) async {
    final now = DateTime.now();
    final program = MemProgram();
    await pumpApp(
      tester,
      route: Routes.today,
      program: program,
      profiles: beginner(),
      days: MemDays(sessions(now, [1, 2, 3], 20)),
    );
    expect(find.byKey(const Key('overload-suggestion')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('overload-accept')));
    await tester.tap(find.byKey(const Key('overload-accept')));
    await tester.pumpAndSettle();
    expect(
      program.program.allExercises
          .firstWhere((e) => e.id == 'hspu')
          .dailyTarget,
      22,
    );
    expect(find.byKey(const Key('overload-suggestion')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Today : « Ignorer » masque la suggestion 7 jours', (
    tester,
  ) async {
    final now = DateTime.now();
    final kv = MemoryProfileKv();
    await pumpApp(
      tester,
      route: Routes.today,
      kv: kv,
      profiles: beginner(),
      days: MemDays(sessions(now, [1, 2, 3], 20)),
    );
    await tester.ensureVisible(find.byKey(const Key('overload-ignore')));
    await tester.tap(find.byKey(const Key('overload-ignore')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('overload-suggestion')), findsNothing);
    expect(
      (kv.data['overload-snooze'] as Map)['hspu'],
      dayKey(addDays(now, 7)),
    );
  });

  testWidgets('Today : rien à proposer, aucune place prise', (tester) async {
    await pumpApp(tester, route: Routes.today);
    expect(find.byKey(const Key('overload-suggestion')), findsNothing);
    expect(find.byKey(const Key('start-workout')), findsOneWidget);
  });

  for (final width in const [320.0, 375.0]) {
    testWidgets('suggestion sans overflow à ${width.toInt()} px', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dayRepositoryProvider.overrideWithValue(
              MemDays(
                sessions(DateTime.now(), [1, 2, 3], 5, id: 'no-wall-negatives'),
              ),
            ),
            programRepositoryProvider.overrideWithValue(MemProgram()),
            profileRepositoryProvider.overrideWithValue(MemoryProfiles()),
            profileKvProvider.overrideWithValue(MemoryProfileKv()),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: width,
                  child: const OverloadSuggestionPill(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('overload-skill')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
