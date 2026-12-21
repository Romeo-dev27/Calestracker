import 'package:calisthenics_app/core/router/app_router.dart';
import 'package:calisthenics_app/core/storage/profile_kv.dart';
import 'package:calisthenics_app/core/utils/date_utils.dart';
import 'package:calisthenics_app/features/badges/domain/badges.dart';
import 'package:calisthenics_app/features/profile/domain/profile.dart';
import 'package:calisthenics_app/features/program/domain/program.dart';
import 'package:calisthenics_app/features/share/domain/share_card_data.dart';
import 'package:calisthenics_app/features/share/presentation/story_card.dart';
import 'package:calisthenics_app/features/stats/domain/stats.dart';
import 'package:calisthenics_app/features/today/domain/day_log.dart';
import 'package:calisthenics_app/features/today/presentation/today_providers.dart';
import 'package:calisthenics_app/core/theme/app_theme.dart';
import 'package:calisthenics_app/features/badges/presentation/badges_showcase.dart';
import 'package:calisthenics_app/features/profile/presentation/profile_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'feature_harness.dart';
import 'helpers.dart';

const p = Program.defaults;

/// Journée complète (toutes les reps + toutes les cases).
DayLog full(String date) => DayLog(
  date: date,
  reps: {for (final e in p.allExercises) e.id: e.dailyTarget},
  discipline: {for (final d in p.discipline) d.id},
);

Map<String, DayLog> run(DateTime start, int n) => {
  for (var i = 0; i < n; i++)
    dayKey(addDays(start, i)): full(dayKey(addDays(start, i))),
};

BadgeStatus badge(List<BadgeStatus> all, String id) =>
    all.firstWhere((b) => b.id == id);

void main() {
  group('badges : règles', () {
    test('jours parfaits : seuil adapté au niveau', () {
      final days = run(DateTime(2027, 1, 4), 5);
      expect(
        badge(computeBadges(days, p, Level.beginner), 'perfect-days').earned,
        isTrue,
      );
      expect(
        badge(
          computeBadges(days, p, Level.intermediate),
          'perfect-days',
        ).earned,
        isTrue,
      );
      final adv = badge(computeBadges(days, p, Level.advanced), 'perfect-days');
      expect(adv.earned, isFalse);
      expect(adv.current, 5);
      expect(adv.title, '7 jours parfaits');
    });

    test('une série interrompue ne compte pas', () {
      final days = {
        ...run(DateTime(2027, 1, 4), 3),
        ...run(DateTime(2027, 1, 8), 3), // trou le 7
      };
      expect(
        badge(computeBadges(days, p, Level.advanced), 'perfect-days').current,
        3,
      );
    });

    test('100 % sur une semaine : lundi → dimanche complets', () {
      // 4 janvier 2027 = lundi.
      expect(
        badge(
          computeBadges(run(DateTime(2027, 1, 4), 7), p, Level.advanced),
          'perfect-week',
        ).earned,
        isTrue,
      );
      // 7 jours mais à cheval sur deux semaines : pas de badge.
      expect(
        badge(
          computeBadges(run(DateTime(2027, 1, 6), 7), p, Level.advanced),
          'perfect-week',
        ).earned,
        isFalse,
      );
    });

    test('1 000 pull-ups cumulés (avancé), 250 (débutant)', () {
      final days = {
        for (var i = 0; i < 20; i++)
          dayKey(addDays(DateTime(2027, 2, 1), i)): DayLog(
            date: dayKey(addDays(DateTime(2027, 2, 1), i)),
            reps: const {'pullups': 50},
          ),
      };
      expect(
        badge(computeBadges(days, p, Level.advanced), 'pullups-total').earned,
        isTrue,
      );
      final few = Map.fromEntries(days.entries.take(5));
      expect(
        badge(computeBadges(few, p, Level.beginner), 'pullups-total').earned,
        isTrue,
      );
      expect(
        badge(computeBadges(few, p, Level.advanced), 'pullups-total').earned,
        isFalse,
      );
    });

    test('premier hold et record battu', () {
      final days = {
        '2027-01-01': const DayLog(
          date: '2027-01-01',
          reps: {'hspu': 10},
          holds: {'front-lever': 12},
        ),
        '2027-01-02': const DayLog(
          date: '2027-01-02',
          reps: {'hspu': 8},
          holds: {'handstand': 31},
        ),
      };
      var all = computeBadges(days, p, Level.advanced);
      expect(badge(all, 'first-hold').earned, isTrue);
      expect(badge(all, 'pr-beaten').earned, isFalse);
      days['2027-01-03'] = const DayLog(date: '2027-01-03', reps: {'hspu': 11});
      all = computeBadges(days, p, Level.advanced);
      expect(badge(all, 'pr-beaten').earned, isTrue);
    });

    test('1er mois actif et défi mensuel', () {
      final days = {
        for (var d = 1; d <= 20; d++)
          dayKey(DateTime(2027, 3, d)): full(dayKey(DateTime(2027, 3, d))),
      };
      expect(
        badge(computeBadges(days, p, Level.advanced), 'active-month').earned,
        isTrue,
      );
      final c = monthlyChallengeOf(
        days,
        p,
        Level.advanced,
        DateTime(2027, 3, 25),
      );
      expect(c.current, 20);
      expect(c.done, isTrue);
      expect(c.title, 'Défi de mars');
      expect(
        earnedBadgeIds(days, p, Level.advanced),
        contains('challenge-2027-03'),
      );
      expect(titleOfChallenge('challenge-2027-03'), 'Défi mars 2027');
      expect(titleOfChallenge('challenge-2027-13'), isNull);
    });

    test('historique vide : aucun badge, aucun plantage', () {
      final all = computeBadges(const {}, p, Level.beginner);
      expect(all.where((b) => b.earned), isEmpty);
      expect(earnedBadgeIds(const {}, p, Level.beginner), isEmpty);
    });
  });

  testWidgets('Stats affiche la vitrine des badges (desktop)', (tester) async {
    await pumpApp(
      tester,
      route: Routes.stats,
      size: const Size(1280, 900),
      days: MemDays(run(DateTime(2026, 11, 2), 7)),
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('badges-card')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('monthly-challenge')), findsOneWidget);
    expect(find.byKey(const Key('badge-perfect-days')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final width in const [320.0, 375.0]) {
    testWidgets('vitrine des badges sans overflow à ${width.toInt()} px', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dayRepositoryProvider.overrideWithValue(
              MemDays(run(DateTime(2026, 11, 2), 7)),
            ),
            programRepositoryProvider.overrideWithValue(MemProgram()),
            profileRepositoryProvider.overrideWithValue(MemoryProfiles()),
            profileKvProvider.overrideWithValue(MemoryProfileKv()),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Center(
                  child: SizedBox(width: width, child: const BadgesShowcase()),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.byKey(const Key('badge-perfect-week')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('déblocage : toast discret, une seule fois, puis persistant', (
    tester,
  ) async {
    final kv = MemoryProfileKv();
    final today = DateTime.now();
    // 3 jours parfaits (= 150 pull-ups) juste avant aujourd'hui.
    final days = run(addDays(today, -3), 3);
    await pumpApp(
      tester,
      route: Routes.today,
      days: MemDays(days),
      kv: kv,
      profiles: MemoryProfiles([
        Profile(
          id: 'b',
          name: 'B',
          level: Level.beginner,
          createdAt: DateTime(2027),
        ),
      ]),
    );
    // Existant enregistré sans toast.
    expect(find.byKey(const Key('badge-toast')), findsNothing);
    final ledger = kv.data['badges'] as Map;
    expect(ledger.containsKey('perfect-days'), isTrue);
    expect(ledger.containsKey('pullups-total'), isFalse);

    // 150 + 120 = 270 pull-ups : le seuil débutant (250) est franchi.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    container.read(todayProvider.notifier).addReps('pullups', 120);
    await tester.pump();
    // Record battu en même temps : le toast record passe d'abord (4 s), le
    // toast badge suit dans la file au lieu de l'effacer.
    expect(find.byKey(const Key('pr-toast')), findsOneWidget);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.byKey(const Key('badge-toast')), findsOneWidget);
    expect(find.textContaining('Badge débloqué'), findsOneWidget);
    expect((kv.data['badges'] as Map).containsKey('pullups-total'), isTrue);
  });

  testWidgets('carte Story 1080×1920 : badges affichés sans overflow', (
    tester,
  ) async {
    final data =
        ShareCardData.day(
          log: full('2027-01-04'),
          program: p,
          date: DateTime(2027, 1, 4),
          streak: 7,
        ).withBadges([
          '7 jours parfaits',
          '100 % sur une semaine',
          'Défi mars 2027',
          'x',
        ]);
    expect(data.badges.length, 3);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(child: StoryCard(data: data)),
      ),
    );
    expect(find.byKey(const Key('story-badges')), findsOneWidget);
    expect(find.text('7 jours parfaits'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
