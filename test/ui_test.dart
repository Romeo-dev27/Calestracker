import 'package:calisthenics_app/app.dart';
import 'package:calisthenics_app/core/router/app_router.dart';
import 'package:calisthenics_app/core/theme/app_theme.dart';
import 'package:calisthenics_app/core/theme/theme_mode_provider.dart';
import 'package:calisthenics_app/core/widgets/app_shell.dart';
import 'package:calisthenics_app/features/program/data/program_repository.dart';
import 'package:calisthenics_app/features/program/domain/program.dart';
import 'package:calisthenics_app/features/skills/data/skill_progress_repository.dart';
import 'package:calisthenics_app/features/skills/domain/skill_progress.dart';
import 'package:calisthenics_app/features/skills/presentation/skills_providers.dart';
import 'package:calisthenics_app/features/stats/domain/stats.dart';
import 'package:calisthenics_app/features/today/data/day_repository.dart';
import 'package:calisthenics_app/features/today/domain/day_log.dart';
import 'package:calisthenics_app/features/today/presentation/today_providers.dart';
import 'package:calisthenics_app/features/profile/presentation/profile_providers.dart';
import 'helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Days implements DayStore {
  final saved = <String, DayLog>{};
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

class _Progress implements SkillProgressStore {
  @override
  SkillProgress load() => const SkillProgress();
  @override
  Future<void> save(SkillProgress p) async {}
}

void main() {
  test('percentChange et weeklyTotals', () {
    expect(percentChange(118, 100), closeTo(18, 1e-9));
    expect(percentChange(50, 100), closeTo(-50, 1e-9));
    expect(percentChange(5, 0), isNull);
    final days = {
      '2027-01-04': const DayLog(date: '2027-01-04', reps: {'pullups': 30}),
      '2026-12-30': const DayLog(date: '2026-12-30', reps: {'hspu': 10}),
    };
    final totals = weeklyTotals(days, Program.defaults, DateTime(2027, 1, 6));
    expect(totals.length, 8);
    expect(totals.last, 30);
    expect(totals[6], 10);
  });

  test('palettes clair et sombre distinctes et lisibles', () {
    expect(AppPalette.dark.background, const Color(0xFF0C0B0A));
    expect(AppPalette.light.background, isNot(AppPalette.dark.background));
    expect(AppPalette.light.text.computeLuminance(), lessThan(0.05));
  });

  for (final size in const [Size(375, 812), Size(1280, 800)]) {
    for (final mode in const [ThemeMode.dark, ThemeMode.light]) {
      testWidgets('aucun overflow : ${size.width.toInt()}px, $mode', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        appRouter.go(Routes.today);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dayRepositoryProvider.overrideWithValue(_Days()),
              programRepositoryProvider.overrideWithValue(_Prog()),
              profileRepositoryProvider.overrideWithValue(MemoryProfiles()),
              skillProgressRepositoryProvider.overrideWithValue(_Progress()),
            ],
            child: Consumer(
              builder: (context, ref, _) {
                Future.microtask(
                  () => ref.read(themeModeProvider.notifier).set(mode),
                );
                return const CalisthenicsApp();
              },
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
        for (final r in [
          Routes.today,
          Routes.timer,
          Routes.skills,
          '${Routes.skills}/pull',
          Routes.stats,
          Routes.more,
        ]) {
          appRouter.go(r);
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull, reason: r);
        }
        // Mobile : dock flottant ; desktop : sidebar fixe avec bascule de thème.
        expect(
          find.byKey(const Key('theme-toggle')),
          size.width >= 768 ? findsOneWidget : findsNothing,
        );
        expect(find.byType(AppShell), findsOneWidget);
      });
    }
  }

  testWidgets('Plus > Apparence change le thème', (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    appRouter.go(Routes.more);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dayRepositoryProvider.overrideWithValue(_Days()),
          programRepositoryProvider.overrideWithValue(_Prog()),
          profileRepositoryProvider.overrideWithValue(MemoryProfiles()),
          skillProgressRepositoryProvider.overrideWithValue(_Progress()),
        ],
        child: const CalisthenicsApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Clair'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    Brightness current() =>
        Theme.of(tester.element(find.byType(AppShell))).brightness;
    expect(current(), Brightness.light);
    await tester.tap(find.byKey(const Key('theme-toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(current(), Brightness.dark);
  });
}
