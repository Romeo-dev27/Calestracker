import 'package:calisthenics_app/app.dart';
import 'package:calisthenics_app/core/router/app_router.dart';
import 'package:calisthenics_app/features/program/data/program_repository.dart';
import 'package:calisthenics_app/features/program/domain/program.dart';
import 'package:calisthenics_app/features/stats/domain/stats.dart';
import 'package:calisthenics_app/features/stats/presentation/widgets/heatmap.dart';
import 'package:calisthenics_app/features/today/data/day_repository.dart';
import 'package:calisthenics_app/features/today/domain/day_log.dart';
import 'package:calisthenics_app/features/today/presentation/today_providers.dart';
import 'package:clock/clock.dart';
import 'package:calisthenics_app/features/profile/presentation/profile_providers.dart';
import 'package:calisthenics_app/features/skills/presentation/skills_providers.dart';
import 'helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const p = Program.defaults;

/// Jour où tous les objectifs sont atteints.
DayLog full(String date, {Set<String> discipline = const {}}) {
  var l = DayLog(date: date, discipline: discipline);
  for (final e in p.allExercises) {
    l = l.addReps(e.id, e.dailyTarget);
  }
  return l;
}

class _Days implements DayStore {
  _Days(this.saved);
  final Map<String, DayLog> saved;
  @override
  DayLog load(String date) => saved[date] ?? DayLog(date: date);
  @override
  Map<String, DayLog> loadAll() => Map.of(saved);
  @override
  Future<void> save(DayLog log) async => saved[log.date] = log;
}

class _Prog implements ProgramStore {
  @override
  Future<void> save(Program program) async {}
  @override
  Program load() => Program.defaults;
}

void main() {
  group('streaks', () {
    final days = {
      for (final d in [
        '2027-01-01',
        '2027-01-02',
        '2027-01-03',
        '2027-01-05',
        '2027-01-06',
      ])
        d: full(d),
    };

    test('meilleur streak et streak actuel', () {
      final s = computeStreaks(days, p, DateTime(2027, 1, 6, 20));
      expect(s.best, 3);
      expect(s.current, 2);
    });

    test('aujourd\'hui non validé : la série d\'hier est conservée', () {
      final s = computeStreaks(days, p, DateTime(2027, 1, 7, 9));
      expect(s.current, 2);
    });

    test('un jour manqué casse la série', () {
      final s = computeStreaks(days, p, DateTime(2027, 1, 8));
      expect(s.current, 0);
      expect(s.best, 3);
    });

    test('jour partiel non validé', () {
      final partial = {
        '2027-01-01': const DayLog(date: '2027-01-01').addReps('pullups', 50),
      };
      expect(computeStreaks(partial, p, DateTime(2027, 1, 1)).best, 0);
    });
  });

  group('weekly summary', () {
    test('semaine du lundi au dimanche', () {
      // 2027-01-01 est un vendredi : sa semaine commence le lundi 2026-12-28.
      expect(weekStart(DateTime(2027, 1, 1)), DateTime(2026, 12, 28));
      expect(weekStart(DateTime(2027, 1, 3)), DateTime(2026, 12, 28));
      expect(weekStart(DateTime(2027, 1, 4)), DateTime(2027, 1, 4));
    });

    test('totaux, jours validés et % discipline', () {
      final days = {
        '2027-01-04': full(
          '2027-01-04',
          discipline: {'eating', 'sleep', 'focus'},
        ),
        '2027-01-05': const DayLog(
          date: '2027-01-05',
        ).addReps('pullups', 30).toggleDiscipline('sleep'),
      };
      final s = weeklySummary(
        days,
        p,
        DateTime(2027, 1, 6),
        DateTime(2027, 1, 6),
      );
      expect(s.start, DateTime(2027, 1, 4));
      expect(s.elapsedDays, 3); // lun, mar, mer
      expect(s.validatedDays, 1);
      expect(s.repsByExercise['pullups'], 80);
      expect(s.targetByExercise['pullups'], 150);
      expect(s.totalReps, 155 + 30); // 155 = total d'un jour complet
      expect(s.disciplinePct, closeTo(4 / 9, 1e-9));
    });
  });

  test('heatLevel', () {
    expect(heatLevel(null, p), 0);
    expect(heatLevel(const DayLog(date: 'x'), p), 0);
    expect(heatLevel(full('x'), p), 4);
    expect(
      heatLevel(const DayLog(date: 'x').addReps('pullups', 50), p),
      inInclusiveRange(1, 3),
    );
  });

  test('géométrie heatmap 2027', () {
    final g = HeatmapGrid(2027);
    expect(g.dayCount, 365);
    expect(g.offset, 4); // 1er janvier 2027 = vendredi
    expect(g.indexAt(g.originOf(0) + const Offset(2, 2)), 0);
    expect(g.indexAt(g.originOf(364) + const Offset(2, 2)), 364);
    expect(
      g.indexAt(const Offset(2, HeatmapGrid.top + 2)),
      isNull,
    ); // lundi avant le 1er
  });

  Future<void> pumpApp(WidgetTester tester, Map<String, DayLog> saved) {
    // Le routeur est global : on repart toujours de l'onglet Today.
    appRouter.go(Routes.today);
    return tester.pumpWidget(
      ProviderScope(
        overrides: [
          dayRepositoryProvider.overrideWithValue(_Days(saved)),
          programRepositoryProvider.overrideWithValue(_Prog()),
          profileRepositoryProvider.overrideWithValue(MemoryProfiles()),
          skillProgressRepositoryProvider.overrideWithValue(
            MemorySkillProgress(),
          ),
        ],
        child: const CalisthenicsApp(),
      ),
    );
  }

  testWidgets('heatmap : toucher une case affiche le résumé du jour', (
    tester,
  ) async {
    await withClock(Clock.fixed(DateTime(2027, 1, 10, 12)), () async {
      tester.view.physicalSize = const Size(900, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpApp(tester, {'2027-01-02': full('2027-01-02')});
      await tester.pump();
      await tester.tap(find.text('Stats'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.text('1 jour'),
        findsOneWidget,
      ); // 2027-01-02 validé, hier ≠ continu
      final g = HeatmapGrid(2027);
      final target =
          tester.getTopLeft(find.byKey(const Key('heatmap'))) +
          g.originOf(1) +
          const Offset(5, 5); // 2 janvier
      await tester.tapAt(target);
      await tester.pump();
      expect(find.byKey(const Key('day-summary')), findsOneWidget);
      expect(find.textContaining('jour validé'), findsOneWidget);
      expect(find.text('sam. 2 janv.'), findsOneWidget);
    });
  });

  testWidgets('bandeau du vendredi mène à la Weekly Review', (tester) async {
    await withClock(Clock.fixed(DateTime(2027, 1, 1, 12)), () async {
      await pumpApp(tester, {});
      await tester.pump();
      expect(find.byKey(const Key('friday-banner')), findsOneWidget);
      await tester.tap(find.byKey(const Key('friday-banner')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('week-range')), findsOneWidget);
      expect(find.text('lun. 28 déc. – dim. 3 janv.'), findsOneWidget);
    });
  });

  testWidgets('pas de bandeau les autres jours', (tester) async {
    await withClock(Clock.fixed(DateTime(2027, 1, 4, 12)), () async {
      await pumpApp(tester, {});
      await tester.pump();
      expect(find.byKey(const Key('friday-banner')), findsNothing);
    });
  });
}
