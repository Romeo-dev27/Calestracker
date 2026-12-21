import 'dart:convert';

import 'package:calisthenics_app/app.dart';
import 'package:calisthenics_app/core/router/app_router.dart';
import 'package:calisthenics_app/core/storage/profile_kv.dart';
import 'package:calisthenics_app/core/widgets/ui.dart';
import 'package:calisthenics_app/features/backup/domain/backup_validator.dart';
import 'package:calisthenics_app/features/coach/domain/overload_suggestion.dart';
import 'package:calisthenics_app/features/program/data/program_mode_repository.dart';
import 'package:calisthenics_app/features/program/domain/program.dart';
import 'package:calisthenics_app/features/program/domain/program_mode.dart';
import 'package:calisthenics_app/features/program/presentation/program_editor_screen.dart';
import 'package:calisthenics_app/features/today/presentation/today_providers.dart';
import 'package:calisthenics_app/features/today/presentation/widgets/exercise_tile.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'feature_harness.dart';

Widget _box(String key, double h) => SizedBox(
  key: Key(key),
  height: h,
  child: const ColoredBox(color: Colors.red),
);

Future<void> _pumpBento(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: Bento(
            items: [
              BentoItem(_box('a', 300), weight: 3),
              BentoItem(_box('b', 100)),
              BentoItem(_box('c', 100)),
              BentoItem(_box('d', 100)),
              BentoItem(_box('wide', 50), span: 2),
              BentoItem(_box('e', 80)),
            ],
          ),
        ),
      ),
    ),
  );
}

Rect _r(WidgetTester t, String key) => t.getRect(find.byKey(Key(key)));

Rect _card(WidgetTester t, String text) => t.getRect(
  find.ancestor(of: find.text(text), matching: find.byType(AppCard)).first,
);

DateTime _monday = DateTime(2027, 1, 4, 12);

void main() {
  group('Bento masonry', () {
    testWidgets(
      'desktop : 2 colonnes indépendantes, aucun vide sous la carte courte',
      (tester) async {
        await _pumpBento(tester, const Size(1280, 900));
        expect(tester.takeException(), isNull);
        final a = _r(tester, 'a');
        final b = _r(tester, 'b');
        final c = _r(tester, 'c');
        final d = _r(tester, 'd');
        // A (haute) à gauche ; B, C, D s'empilent à droite, sans trou.
        expect(a.left, lessThan(b.left));
        expect(b.left, c.left);
        expect(c.left, d.left);
        expect(b.top, a.top);
        expect(c.top, b.bottom + 16);
        expect(d.top, c.bottom + 16);
        // Colonnes équilibrées : la droite (3×100 + 2×16) ≈ la gauche (300).
        expect((d.bottom - a.bottom).abs(), lessThan(40));
        // Carte pleine largeur : sous les deux colonnes, puis nouvelle maçonnerie.
        final wide = _r(tester, 'wide');
        expect(wide.top, greaterThanOrEqualTo(a.bottom + 16));
        expect(wide.width, greaterThan(a.width * 1.9));
        expect(_r(tester, 'e').top, wide.bottom + 16);
      },
    );

    testWidgets('mobile < 768 px : une seule colonne', (tester) async {
      await _pumpBento(tester, const Size(375, 900));
      expect(tester.takeException(), isNull);
      final keys = ['a', 'b', 'c', 'd', 'wide', 'e'];
      for (var i = 1; i < keys.length; i++) {
        final prev = _r(tester, keys[i - 1]);
        final cur = _r(tester, keys[i]);
        expect(cur.left, prev.left, reason: keys[i]);
        expect(cur.top, prev.bottom + 16, reason: keys[i]);
      }
    });
  });

  group('Écrans en masonry', () {
    testWidgets('Today desktop : Front Lever se cale sous Muscle Up', (
      tester,
    ) async {
      await withClock(Clock.fixed(_monday), () async {
        await pumpApp(
          tester,
          route: Routes.today,
          size: const Size(1280, 1800),
        );
        expect(tester.takeException(), isNull);
        final pull = _card(tester, 'Muscle Up / 1-Arm Pull-Up');
        final hand = _card(tester, '1-Arm Handstand / HSPU');
        final fl = _card(tester, 'Front Lever');
        expect(hand.left, greaterThan(pull.left)); // 2 colonnes
        expect(fl.left, pull.left);
        expect(fl.top, pull.bottom + 16); // aucun vide sous la carte courte
      });
    });

    testWidgets('Plus desktop : Matériel se cale sous Profil', (tester) async {
      await pumpApp(tester, route: Routes.more, size: const Size(1280, 1800));
      expect(tester.takeException(), isNull);
      final profil = _card(tester, 'Profil');
      final prog = _card(tester, 'Programme');
      final mat = _card(tester, 'Mon matériel');
      expect(prog.left, greaterThan(profil.left));
      expect(mat.left, profil.left);
      expect(mat.top, profil.bottom + 16);
    });

    testWidgets('Today et Plus mobile : colonne unique, aucun overflow', (
      tester,
    ) async {
      await pumpApp(tester, route: Routes.more, size: const Size(375, 1500));
      final profil = _card(tester, 'Profil');
      final prog = _card(tester, 'Programme');
      expect(prog.left, profil.left);
      expect(prog.top, profil.bottom + 16);
      expect(tester.takeException(), isNull);
      appRouter.go(Routes.today);
      await tester.pump(const Duration(milliseconds: 500));
      final pull = _card(tester, 'Muscle Up / 1-Arm Pull-Up');
      final hand = _card(tester, '1-Arm Handstand / HSPU');
      expect(hand.left, pull.left);
      expect(tester.takeException(), isNull);
    });
  });

  group('Programme : stockage', () {
    test(
      'le split et l\'état des fondations survivent à JSON et sauvegarde',
      () {
        final week = WeekPlan.defaults.withDay(
          DateTime.monday,
          const SplitDay('Pull lourd', ['pullups'], rest: false),
        );
        final p = Program.defaults.copyWith(
          week: week,
          foundationsManaged: true,
        );
        final back = Program.fromJson(
          Map<String, dynamic>.from(jsonDecode(jsonEncode(p.toJson())) as Map),
        );
        expect(back.foundationsManaged, isTrue);
        expect(back.week!.dayOf(1).title, 'Pull lourd');
        expect(back.week!.dayOf(1).exerciseIds, ['pullups']);
        expect(back.week!.dayOf(6).isRest, isTrue);
        final restored = validateProgram(jsonDecode(jsonEncode(p.toJson())));
        expect(restored.foundationsManaged, isTrue);
        expect(restored.week!.dayOf(1).title, 'Pull lourd');
        // Une objectif ajusté par le coach ne perd pas le split.
        final tuned = withExerciseTarget(p, 'pullups', 55);
        expect(tuned.week!.dayOf(1).title, 'Pull lourd');
        expect(tuned.foundationsManaged, isTrue);
      },
    );

    test('programme existant (sans nouvelles clés) : rien ne change', () {
      final old = jsonDecode(jsonEncode(Program.defaults.toJson())) as Map;
      expect(old.containsKey('week'), isFalse);
      expect(old.containsKey('foundationsManaged'), isFalse);
      final p = Program.fromJson(Map<String, dynamic>.from(old));
      expect(p.week, isNull);
      expect(p.foundationsManaged, isFalse);
      expect(ProgramPlan.dayOf(1, p).title, 'Pull + Core');
      expect(
        ProgramPlan.hybrid(p).allExercises.map((e) => e.id),
        contains('chinups'),
      );
    });

    test('Hybride géré : un bloc Fondations supprimé ne revient pas', () {
      final managed = Program.defaults.copyWith(foundationsManaged: true);
      expect(
        ProgramPlan.hybrid(managed).allExercises.map((e) => e.id),
        isNot(contains('chinups')),
      );
    });

    test(
      'jour en repos : plus aucun exercice, repasser en séance les rend',
      () {
        final week = WeekPlan.defaults.withDay(
          DateTime.monday,
          WeekPlan.defaults.dayOf(1).copyWith(rest: true),
        );
        final core = Program.defaults.copyWith(week: week);
        expect(ProgramPlan.structured(core, 1).allExercises, isEmpty);
        final back = core.copyWith(
          week: week.withDay(1, week.dayOf(1).copyWith(rest: false)),
        );
        expect(ProgramPlan.structured(back, 1).allExercises, isNotEmpty);
      },
    );
  });

  group('Éditeur de programme selon le mode', () {
    const tall = Size(375, 3600);

    Future<void> openEditor(WidgetTester tester) async {
      // Même ouverture que « Modifier mon programme » (Plus › Programme),
      // depuis Aujourd'hui pour garder Plus hors de la mise en page.
      openProgramEditor(tester.element(find.byType(Scaffold).first));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
    }

    testWidgets('Hybride : tous les blocs, Fondations comprises, modifiables', (
      tester,
    ) async {
      await withClock(Clock.fixed(_monday), () async {
        final prog = MemProgram();
        await pumpApp(tester, route: Routes.today, size: tall, program: prog);
        await openEditor(tester);
        expect(tester.takeException(), isNull);
        final mode = tester.widget<Pill>(find.byKey(const Key('editor-mode')));
        expect(mode.label, 'Hybride');
        expect(find.byKey(const Key('week-day-1')), findsNothing);
        for (final id in ['pull', 'handstand', 'front-lever', 'foundations']) {
          expect(find.byKey(Key('skill-name-$id')), findsOneWidget, reason: id);
        }
        for (final id in ['chinups', 'dips', 'pushups']) {
          expect(find.byKey(Key('ex-name-$id')), findsOneWidget, reason: id);
        }
        // Rien n'est écrit tant qu'on ne modifie rien.
        expect(prog.program.foundationsManaged, isFalse);

        // Ajouter un exercice au bloc Fondations.
        await tester.ensureVisible(
          find.byKey(const Key('add-exercise-foundations')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('add-exercise-foundations')));
        await tester.pump();
        final found = prog.program.skills.firstWhere(
          (s) => s.id == 'foundations',
        );
        expect(found.exercises.length, 6);
        expect(prog.program.foundationsManaged, isTrue);
        expect(prog.program.skills.length, 4);

        // Supprimer un exercice de fondations : il ne revient pas.
        final del = find.descendant(
          of: find.byKey(const ValueKey('chinups')),
          matching: find.byTooltip('Supprimer l\'exercice'),
        );
        await tester.ensureVisible(del);
        await tester.pump();
        await tester.tap(del);
        await tester.pump();
        final ids = prog.program.allExercises.map((e) => e.id);
        expect(ids, isNot(contains('chinups')));
        expect(ids, containsAll(['dips', 'pushups']));

        // Renommer le bloc : Today le reflète tout de suite.
        await tester.ensureVisible(
          find.byKey(const Key('skill-name-foundations')),
        );
        await tester.pump();
        await tester.enterText(
          find.byKey(const Key('skill-name-foundations')),
          'Base',
        );
        await tester.pump();
        expect(prog.program.skills.any((s) => s.name == 'Base'), isTrue);
        final container = ProviderScope.containerOf(
          tester.element(find.byType(CalisthenicsApp)),
        );
        final plan = container.read(todayPlanProvider);
        expect(plan.skills.any((s) => s.name == 'Base'), isTrue);
        expect(plan.allExercises.map((e) => e.id), isNot(contains('chinups')));
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets(
      'Plan structuré : éditeur 7 jours, modifs persistées et reflétées',
      (tester) async {
        await withClock(Clock.fixed(_monday), () async {
          final prog = MemProgram();
          final kv = MemoryProfileKv()..data[kProgramModeKey] = 'structured';
          await pumpApp(
            tester,
            route: Routes.more,
            size: tall,
            program: prog,
            kv: kv,
          );
          await openEditor(tester);
          expect(tester.takeException(), isNull);
          final mode = tester.widget<Pill>(
            find.byKey(const Key('editor-mode')),
          );
          expect(mode.label, 'Plan structuré');
          // Pas de blocs Hybride : un éditeur par jour.
          expect(find.byKey(const Key('add-skill')), findsNothing);
          for (final (i, l) in [
            'Lun',
            'Mar',
            'Mer',
            'Jeu',
            'Ven',
            'Sam',
            'Dim',
          ].indexed) {
            expect(
              find.descendant(
                of: find.byKey(Key('week-day-${i + 1}')),
                matching: find.text(l),
              ),
              findsOneWidget,
              reason: l,
            );
          }
          // Aujourd'hui (lundi) est sélectionné : Pull + Core.
          TextField title(int d) =>
              tester.widget<TextField>(find.byKey(Key('day-title-$d')));
          expect(title(1).controller!.text, 'Pull + Core');
          for (final id in [
            'pullups',
            'neg-1arm-pullups',
            'chinups',
            'leg-raises',
          ]) {
            expect(find.byKey(Key('ex-name-$id')), findsOneWidget, reason: id);
          }

          // Thème du jour.
          await tester.enterText(
            find.byKey(const Key('day-title-1')),
            'Pull lourd',
          );
          await tester.pump();
          expect(prog.program.week!.dayOf(1).title, 'Pull lourd');

          // Ajouter un exercice du catalogue (HSPU) au lundi.
          await tester.ensureVisible(find.byKey(const Key('add-day-exercise')));
          await tester.tap(find.byKey(const Key('add-day-exercise')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('pick-hspu')));
          await tester.pumpAndSettle();
          expect(prog.program.week!.dayOf(1).exerciseIds, contains('hspu'));

          // Réordonner : la 2e ligne monte (négatives 1 bras avant pull-ups).
          await tester.tap(find.byTooltip('Monter').at(1));
          await tester.pump();
          expect(prog.program.week!.dayOf(1).exerciseIds.take(2), [
            'neg-1arm-pullups',
            'pullups',
          ]);

          // Déplacer Leg Raises vers mercredi.
          await tester.ensureVisible(
            find.byKey(const Key('move-ex-leg-raises')),
          );
          await tester.tap(find.byKey(const Key('move-ex-leg-raises')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('move-to-3')));
          await tester.pumpAndSettle();
          expect(
            prog.program.week!.dayOf(1).exerciseIds,
            isNot(contains('leg-raises')),
          );
          expect(
            prog.program.week!.dayOf(3).exerciseIds,
            contains('leg-raises'),
          );

          // Retirer Chin-ups du lundi (il reste dans le catalogue).
          await tester.ensureVisible(find.byKey(const ValueKey('1-chinups')));
          await tester.tap(
            find.descendant(
              of: find.byKey(const ValueKey('1-chinups')),
              matching: find.byTooltip('Supprimer l\'exercice'),
            ),
          );
          await tester.pump();
          expect(
            prog.program.week!.dayOf(1).exerciseIds,
            isNot(contains('chinups')),
          );

          // Mardi, puis samedi (repos actif) : bascule Repos actif.
          await tester.ensureVisible(find.byKey(const Key('week-day-2')));
          await tester.tap(find.byKey(const Key('week-day-2')));
          await tester.pump();
          expect(title(2).controller!.text, 'Push + Skills');
          await tester.tap(find.byKey(const Key('week-day-6')));
          await tester.pump();
          expect(
            tester.widget<Switch>(find.byKey(const Key('day-rest'))).value,
            isTrue,
          );
          await tester.tap(find.byKey(const Key('day-rest')));
          await tester.pump();
          expect(prog.program.week!.dayOf(6).rest, isFalse);
          await tester.tap(find.byKey(const Key('day-rest')));
          await tester.pump();
          expect(prog.program.week!.dayOf(6).isRest, isTrue);

          // Le programme enregistré (Hive) garde tout le reste.
          expect(prog.program.foundationsManaged, isFalse);
          expect(prog.program.skills.length, 3);

          // Today (lundi, structuré) reflète le plan édité tout de suite.
          final container = ProviderScope.containerOf(
            tester.element(find.byType(CalisthenicsApp)),
          );
          final plan = container.read(todayPlanProvider);
          expect(plan.allExercises.map((e) => e.id).toList(), [
            'neg-1arm-pullups',
            'pullups',
            'hspu',
          ]);
          Navigator.of(
            tester.element(find.byType(Scaffold).last),
            rootNavigator: true,
          ).popUntil((r) => r.isFirst);
          await tester.pump(const Duration(milliseconds: 500));
          appRouter.go(Routes.today);
          await tester.pump(const Duration(milliseconds: 600));
          expect(find.text('Pull lourd'), findsOneWidget);
          expect(find.text('HSPU'), findsOneWidget);
          expect(find.text('Leg Raises'), findsNothing);
          expect(find.byType(ExerciseTile), findsNWidgets(3));
          expect(tester.takeException(), isNull);
        });
      },
    );

    testWidgets('Éditeur de programme : aucun overflow à 375 px (2 modes)', (
      tester,
    ) async {
      for (final structured in [false, true]) {
        final kv = MemoryProfileKv();
        if (structured) kv.data[kProgramModeKey] = 'structured';
        await pumpApp(tester, route: Routes.today, size: tall, kv: kv);
        await openEditor(tester);
        expect(tester.takeException(), isNull, reason: '$structured');
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}
