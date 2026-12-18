import 'package:calisthenics_app/app.dart';
import 'package:calisthenics_app/core/router/app_router.dart';
import 'package:calisthenics_app/features/program/data/program_repository.dart';
import 'package:calisthenics_app/features/program/domain/program.dart';
import 'package:calisthenics_app/features/skills/data/skill_progress_repository.dart';
import 'package:calisthenics_app/features/skills/domain/skill_progress.dart';
import 'package:calisthenics_app/features/skills/presentation/skills_providers.dart';
import 'package:calisthenics_app/features/today/data/day_repository.dart';
import 'package:calisthenics_app/features/today/domain/day_log.dart';
import 'package:calisthenics_app/features/today/presentation/today_providers.dart';
import 'package:clock/clock.dart';
import 'package:calisthenics_app/features/profile/presentation/profile_providers.dart';
import 'helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final skill = Program.defaults.skills.firstWhere((s) => s.id == 'front-lever');

class _Days implements DayStore {
  @override
  DayLog load(String date) => DayLog(date: date);
  @override
  Map<String, DayLog> loadAll() => {};
  @override
  Future<void> save(DayLog log) async {}
}

class _Prog implements ProgramStore {
  @override
  Future<void> save(Program program) async {}
  @override
  Program load() => Program.defaults;
}

class _Progress implements SkillProgressStore {
  SkillProgress saved = const SkillProgress();
  @override
  SkillProgress load() => saved;
  @override
  Future<void> save(SkillProgress p) async => saved = p;
}

void main() {
  group('SkillProgress', () {
    test('l\'étape en cours est la première non validée', () {
      var p = const SkillProgress();
      expect(p.currentIndex(skill), 0);
      p = p.validateCurrent(skill, '2027-01-05');
      expect(p.currentIndex(skill), 1);
      expect(p.validated[skill.steps[0].id], '2027-01-05');
    });

    test('validations jusqu\'à la maîtrise, puis plus rien', () {
      var p = const SkillProgress();
      for (var i = 0; i < skill.steps.length; i++) {
        p = p.validateCurrent(skill, '2027-02-01');
      }
      expect(p.isMastered(skill), isTrue);
      expect(
        p.validateCurrent(skill, '2027-02-02').validated.length,
        skill.steps.length,
      );
    });

    test('annuler la dernière validation', () {
      var p = const SkillProgress()
          .validateCurrent(skill, '2027-01-01')
          .validateCurrent(skill, '2027-01-02');
      p = p.undoLast(skill);
      expect(p.currentIndex(skill), 1);
      expect(const SkillProgress().undoLast(skill).validated, isEmpty);
    });

    test('JSON aller-retour', () {
      final p = const SkillProgress().validateCurrent(skill, '2027-01-01');
      expect(SkillProgress.fromJson(p.toJson()).validated, p.validated);
    });
  });

  test('anciennes données de programme sans étapes : étapes par défaut', () {
    final old = Program.defaults.toJson();
    for (final s in old['skills'] as List) {
      (s as Map).remove('steps');
    }
    final p = Program.fromJson(old);
    expect(p.skills.every((s) => s.steps.isNotEmpty), isTrue);
    expect(p.skills.first.exercises.length, 2); // le reste est conservé
  });

  test('volume hebdomadaire par figure', () {
    // 2027-01-06 = mercredi ; sa semaine commence le lundi 4 janvier.
    final days = {
      '2027-01-04': const DayLog(date: '2027-01-04').addReps('leg-raises', 50),
      '2027-01-06': const DayLog(
        date: '2027-01-06',
      ).addReps('fl-raises', 10).addReps('pullups', 99),
      '2026-12-29': const DayLog(date: '2026-12-29').addReps('fl-negatives', 7),
    };
    final v = weeklyVolume(skill, days, DateTime(2027, 1, 6));
    expect(v.length, 8);
    expect(v.last, 60); // pullups n'appartient pas à cette figure
    expect(v[6], 7);
    expect(v.sublist(0, 6), everyElement(0));
  });

  testWidgets('écran Skills : ouvrir une figure et valider l\'étape', (
    tester,
  ) async {
    await withClock(Clock.fixed(DateTime(2027, 1, 6, 12)), () async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = _Progress();
      appRouter.go(Routes.today);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dayRepositoryProvider.overrideWithValue(_Days()),
            programRepositoryProvider.overrideWithValue(_Prog()),
            profileRepositoryProvider.overrideWithValue(MemoryProfiles()),
            skillProgressRepositoryProvider.overrideWithValue(store),
          ],
          child: const CalisthenicsApp(),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Skills'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Étape actuelle : Tuck Front Lever'), findsOneWidget);
      await tester.tap(find.byKey(const Key('skill-front-lever')));
      await tester.pump(); // go_router résout la route
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const Key('evolution-chart')), findsOneWidget);
      expect(find.byKey(const Key('current-step')), findsOneWidget);
      await tester.tap(find.byKey(const Key('validate-step')));
      await tester.pump();
      expect(find.text('Advanced tuck'), findsWidgets);
      expect(store.saved.validated.length, 1);
      await tester.tap(find.byKey(const Key('undo-step')));
      await tester.pump();
      expect(store.saved.validated, isEmpty);
    });
  });
}
