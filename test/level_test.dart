import 'package:calisthenics_app/features/workout/domain/workout_session.dart'
    show kExercisePoses;
import 'package:calisthenics_app/app.dart';
import 'package:calisthenics_app/core/router/app_router.dart';
import 'package:calisthenics_app/core/theme/app_theme.dart';
import 'package:calisthenics_app/core/theme/theme_mode_provider.dart';
import 'package:calisthenics_app/features/profile/domain/profile.dart';
import 'package:calisthenics_app/features/profile/domain/program_templates.dart';
import 'package:calisthenics_app/features/profile/presentation/profile_providers.dart';
import 'package:calisthenics_app/features/program/data/program_repository.dart';
import 'package:calisthenics_app/features/program/domain/program.dart';
import 'package:calisthenics_app/features/records/domain/records.dart';
import 'package:calisthenics_app/features/skills/domain/skill_guides.dart';
import 'package:calisthenics_app/features/skills/domain/skill_insights.dart';
import 'package:calisthenics_app/features/skills/domain/skill_progress.dart';
import 'package:calisthenics_app/features/skills/presentation/skills_providers.dart';
import 'package:calisthenics_app/features/skills/widgets/form_illustrations/form_illustration.dart';
import 'package:calisthenics_app/features/skills/widgets/form_illustrations/pose_spec.dart';
import 'package:calisthenics_app/features/timer/domain/timer_state.dart';
import 'package:calisthenics_app/features/timer/presentation/timer_providers.dart';
import 'package:calisthenics_app/features/today/data/day_repository.dart';
import 'package:calisthenics_app/features/today/domain/day_log.dart';
import 'package:calisthenics_app/features/today/presentation/today_providers.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:calisthenics_app/features/equipment/domain/exercise_substitutions.dart';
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
  _Prog(this.program);
  final Program program;
  @override
  Future<void> save(Program program) async {}
  @override
  Program load() => program;
}

Program _programFor(Level l) => l == Level.beginner
    ? ProgramTemplates.build(Level.beginner, Goal.pull)
    : Program.defaults;

Widget _app(Level level, MemorySkillProgress store, {ThemeMode? mode}) =>
    ProviderScope(
      overrides: [
        dayRepositoryProvider.overrideWithValue(_Days()),
        programRepositoryProvider.overrideWithValue(_Prog(_programFor(level))),
        profileRepositoryProvider.overrideWithValue(
          MemoryProfiles([
            Profile(
              id: 't',
              name: 'Test',
              level: level,
              goal: Goal.pull,
              createdAt: DateTime(2027),
            ),
          ]),
        ),
        skillProgressRepositoryProvider.overrideWithValue(store),
      ],
      child: Consumer(
        builder: (context, ref, _) {
          if (mode != null) {
            Future.microtask(
              () => ref.read(themeModeProvider.notifier).set(mode),
            );
          }
          return const CalisthenicsApp();
        },
      ),
    );

void main() {
  group('guides pédagogiques', () {
    test('chaque étape de chaque niveau a un guide complet et illustré', () {
      for (final level in Level.values) {
        for (final goal in Goal.values) {
          for (final s in ProgramTemplates.build(level, goal).skills) {
            for (final step in s.steps) {
              final g = guideFor(step);
              expect(kStepGuides.containsKey(step.id), isTrue, reason: step.id);
              expect(g.pose, isNotNull, reason: step.id);
              expect(g.cues.length, 3, reason: step.id);
              expect(g.mistake, isNotEmpty);
              expect(g.criterion, isNotEmpty);
              expect(g.restSeconds, greaterThan(0));
              if (g.isHold) expect(g.holdSeconds, isNotNull);
            }
          }
        }
      }
    });

    test('chaque posture est dessinée et utilisée', () {
      final used = {
        for (final g in kStepGuides.values) g.pose,
        for (final v in kVariants.values) v.pose,
        ...kExercisePoses.values,
      };
      for (final id in PoseId.values) {
        expect(kPoses.containsKey(id), isTrue, reason: '$id');
        expect(used.contains(id), isTrue, reason: '$id inutilisée');
      }
    });

    test('étape personnalisée : guide générique sans schéma', () {
      const step = ProgressionStep(
        id: 'x',
        name: 'Ma figure',
        prerequisite: '5 reps',
      );
      final g = guideFor(step);
      expect(g.pose, isNull);
      expect(g.criterion, '5 reps');
      expect(g.cues.length, 3);
    });

    test('Débutant : étapes d\'initiation en tête, Avancé inchangé', () {
      final b = ProgramTemplates.build(Level.beginner, Goal.balanced);
      expect(b.skills.first.steps.first.id, 'pull-b1');
      expect(b.skills.first.steps.length, greaterThan(7));
      final a = ProgramTemplates.build(Level.advanced, Goal.balanced);
      expect(
        [for (final s in a.skills) s.steps.map((e) => e.id).toList()],
        [
          for (final s in Program.defaults.skills)
            s.steps.map((e) => e.id).toList(),
        ],
      );
      // Les ids ajoutés sont uniques dans leur figure.
      for (final s in b.skills) {
        expect(s.steps.map((e) => e.id).toSet().length, s.steps.length);
      }
    });

    test('formatRest', () {
      expect(formatRest(60), '60 s');
      expect(formatRest(90), '90 s');
      expect(formatRest(120), '2 min');
    });
  });

  group('indicateurs', () {
    final skill = Program.defaults.skills.firstWhere((s) => s.id == 'pull');
    final today = DateTime(2027, 1, 6);

    test('préparation : étapes validées + volume récent', () {
      expect(skillReadiness(skill, const SkillProgress(), {}, today), 0);
      final one = const SkillProgress().validateCurrent(skill, '2027-01-01');
      final base = skillReadiness(skill, one, {}, today);
      expect(base, closeTo(1 / skill.steps.length, 1e-9));
      final days = {
        '2027-01-05': const DayLog(
          date: '2027-01-05',
          reps: {'neg-1arm-pullups': 35},
        ),
      };
      final withReps = skillReadiness(skill, one, days, today);
      expect(withReps, greaterThan(base));
      // 35 reps = 100 % de l'objectif de progression (10 × 7 × 50 %).
      expect(withReps, closeTo(2 / skill.steps.length, 1e-9));
      var all = const SkillProgress();
      for (var i = 0; i < skill.steps.length; i++) {
        all = all.validateCurrent(skill, '2027-01-01');
      }
      expect(skillReadiness(skill, all, {}, today), 1);
    });

    test('surcharge progressive et défi de volume', () {
      final p = Program.defaults;
      // Semaines précédentes : 100 reps/semaine ; semaine en cours : 40.
      final days = <String, DayLog>{
        for (final d in [
          '2026-12-07',
          '2026-12-14',
          '2026-12-21',
          '2026-12-28',
        ])
          d: DayLog(date: d, reps: const {'pullups': 100}),
        '2027-01-04': const DayLog(date: '2027-01-04', reps: {'pullups': 40}),
      };
      final o = overloadOf(days, p, today);
      expect(o.thisWeek, 40);
      expect(o.average, 100);
      expect(o.challenge, 105);
      expect(o.change, closeTo(-60, 1e-9));
      expect(overloadOf({}, p, today).challenge, isNull);
    });

    test('record à portée', () {
      final base = RecordBaseline(reps: const {'pullups': 50});
      final near = prNearToday(
        Program.defaults,
        const DayLog(date: 'd', reps: {'pullups': 45, 'hspu': 3}),
        base,
      );
      expect(near.length, 1);
      expect(near.first.remaining, 6);
    });

    test('focus technique : étape en cours de la figure visée', () {
      final p = ProgramTemplates.build(Level.beginner, Goal.pull);
      final f = techniqueFocus(p, const SkillProgress(), 'pull', today)!;
      expect(f.step.id, 'pull-b1');
      expect(f.guide.cues, contains(f.cue));
    });
  });

  group('illustrations', () {
    for (final mode in [Brightness.light, Brightness.dark]) {
      for (final width in [280.0, 375.0, 900.0]) {
        testWidgets(
          'toutes les postures sans overflow ($mode, ${width.toInt()}px)',
          (tester) async {
            tester.view.physicalSize = Size(width, 4000);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            await tester.pumpWidget(
              MaterialApp(
                theme: mode == Brightness.dark
                    ? AppTheme.dark()
                    : AppTheme.light(),
                home: Scaffold(
                  body: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (final id in PoseId.values)
                          FormIllustration(pose: id),
                      ],
                    ),
                  ),
                ),
              ),
            );
            expect(tester.takeException(), isNull);
            expect(
              find.byType(FormIllustration),
              findsNWidgets(PoseId.values.length),
            );
          },
        );
      }
    }
  });

  group('interface adaptative', () {
    Future<void> open(
      WidgetTester tester,
      Level level,
      String route, {
      Size size = const Size(375, 812),
      MemorySkillProgress? store,
      ThemeMode mode = ThemeMode.dark,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      appRouter.go(Routes.today);
      await tester.pumpWidget(
        _app(level, store ?? MemorySkillProgress(), mode: mode),
      );
      await tester.pump(const Duration(milliseconds: 400));
      appRouter.go(route);
      await tester.pump(const Duration(milliseconds: 500));
    }

    for (final size in const [Size(375, 812), Size(1280, 900)]) {
      for (final mode in const [ThemeMode.dark, ThemeMode.light]) {
        for (final level in Level.values) {
          testWidgets(
            '${level.name} ${size.width.toInt()}px $mode : écrans sans overflow',
            (tester) async {
              await withClock(Clock.fixed(DateTime(2027, 1, 6, 12)), () async {
                await open(tester, level, Routes.today, size: size, mode: mode);
                for (final r in [
                  Routes.today,
                  Routes.skills,
                  '${Routes.skills}/pull',
                  '${Routes.skills}/handstand',
                  '${Routes.skills}/front-lever',
                ]) {
                  appRouter.go(r);
                  await tester.pump(const Duration(milliseconds: 500));
                  expect(
                    tester.takeException(),
                    isNull,
                    reason: '$r ${level.name}',
                  );
                }
              });
            },
          );
        }
      }
    }

    testWidgets('Today s\'adapte au niveau', (tester) async {
      await withClock(Clock.fixed(DateTime(2027, 1, 6, 12)), () async {
        await open(
          tester,
          Level.beginner,
          Routes.today,
          size: const Size(1280, 1400),
        );
        expect(find.byKey(const Key('warmup-card')), findsOneWidget);
        expect(find.byKey(const Key('technique-focus')), findsOneWidget);
        expect(find.byKey(const Key('overload-card')), findsNothing);
        expect(find.byKey(const Key('readiness-card')), findsNothing);
        expect(find.byKey(const Key('volume-card')), findsNothing);
        // Cocher un exercice d'échauffement.
        await tester.tap(find.byKey(const Key('warmup-wrist-circles')));
        await tester.pump();
        expect(find.text('1 / 5'), findsOneWidget);
      });
    });

    testWidgets('Today Intermédiaire : préparation et repos conseillé', (
      tester,
    ) async {
      await withClock(Clock.fixed(DateTime(2027, 1, 6, 12)), () async {
        await open(
          tester,
          Level.intermediate,
          Routes.today,
          size: const Size(1280, 1400),
        );
        expect(find.byKey(const Key('readiness-card')), findsOneWidget);
        expect(find.byKey(const Key('warmup-card')), findsNothing);
        expect(find.byKey(const Key('overload-card')), findsNothing);
      });
    });

    testWidgets('Today Avancé : surcharge progressive et volume', (
      tester,
    ) async {
      await withClock(Clock.fixed(DateTime(2027, 1, 6, 12)), () async {
        await open(
          tester,
          Level.advanced,
          Routes.today,
          size: const Size(1280, 1400),
        );
        expect(find.byKey(const Key('overload-card')), findsOneWidget);
        expect(find.byKey(const Key('volume-card')), findsOneWidget);
        expect(find.byKey(const Key('warmup-card')), findsNothing);
        expect(find.byKey(const Key('readiness-card')), findsNothing);
      });
    });

    testWidgets(
      'Débutant : cartes guidées avec schéma, forme, erreur, critère',
      (tester) async {
        await withClock(Clock.fixed(DateTime(2027, 1, 6, 12)), () async {
          final store = MemorySkillProgress();
          await open(
            tester,
            Level.beginner,
            '${Routes.skills}/pull',
            store: store,
            size: const Size(1280, 3000),
          );
          expect(find.byKey(const Key('step-guide-pull-b1')), findsOneWidget);
          expect(find.byKey(const Key('step-guide-pull-7')), findsOneWidget);
          expect(find.text('Forme juste'.toUpperCase()), findsWidgets);
          expect(find.text('Erreur fréquente'.toUpperCase()), findsWidgets);
          expect(find.byType(FormIllustration), findsWidgets);
          expect(find.byKey(const Key('validate-step')), findsNothing);
          // Étape 1 = Dead Hang : tenue chronométrable + validation directe.
          expect(find.byKey(const Key('test-posture-pull-b1')), findsOneWidget);
          await tester.tap(find.byKey(const Key('master-pull-b1')));
          await tester.pump();
          expect(store.saved.validated.keys, ['pull-b1']);
          // Étape 2 (Scapular Pulls) : dynamique, pas de bouton « Tester ».
          expect(find.byKey(const Key('test-posture-pull-b2')), findsNothing);
          expect(find.byKey(const Key('master-pull-b2')), findsOneWidget);
        });
      },
    );

    testWidgets('Débutant : « Tester cette posture » ouvre le Timer en Hold', (
      tester,
    ) async {
      await withClock(Clock.fixed(DateTime(2027, 1, 6, 12)), () async {
        await open(
          tester,
          Level.beginner,
          '${Routes.skills}/pull',
          size: const Size(1280, 3000),
        );
        await tester.tap(find.byKey(const Key('test-posture-pull-b1')));
        await tester.pump(const Duration(milliseconds: 500));
        final container = ProviderScope.containerOf(
          tester.element(find.byType(CalisthenicsApp)),
        );
        final s = container.read(timerProvider);
        expect(s.mode, TimerMode.hold);
        expect(s.holdKind, HoldKind.deadHang);
        expect(find.byKey(const Key('timer-display')), findsOneWidget);
      });
    });

    testWidgets('Intermédiaire : rappels de forme repliables + préparation', (
      tester,
    ) async {
      await withClock(Clock.fixed(DateTime(2027, 1, 6, 12)), () async {
        await open(
          tester,
          Level.intermediate,
          '${Routes.skills}/front-lever',
          size: const Size(375, 3000),
        );
        expect(find.byKey(const Key('step-guide-fl-1')), findsNothing);
        expect(find.byKey(const Key('readiness')), findsOneWidget);
        expect(find.byKey(const Key('validate-step')), findsOneWidget);
        expect(find.byKey(const Key('form-reminder-fl-1')), findsOneWidget);
        expect(find.byKey(const Key('form-reminder-body-fl-1')), findsNothing);
        await tester.tap(find.byKey(const Key('form-reminder-fl-1')));
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          find.byKey(const Key('form-reminder-body-fl-1')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('form-reminder-fl-1')));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byKey(const Key('form-reminder-body-fl-1')), findsNothing);
      });
    });

    testWidgets('Avancé : écran Skills identique à l\'existant', (
      tester,
    ) async {
      await withClock(Clock.fixed(DateTime(2027, 1, 6, 12)), () async {
        await open(
          tester,
          Level.advanced,
          '${Routes.skills}/front-lever',
          size: const Size(800, 2400),
        );
        expect(find.byType(FormIllustration), findsNothing);
        expect(find.byKey(const Key('readiness')), findsNothing);
        expect(find.byKey(const Key('validate-step')), findsOneWidget);
        expect(find.byKey(const Key('evolution-chart')), findsOneWidget);
        appRouter.go(Routes.skills);
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byKey(const Key('readiness-front-lever')), findsNothing);
        expect(find.byKey(const Key('criterion-front-lever')), findsNothing);
      });
    });
  });
}
