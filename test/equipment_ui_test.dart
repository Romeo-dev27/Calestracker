import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:calisthenics_app/app.dart';
import 'package:calisthenics_app/core/router/app_router.dart';
import 'package:calisthenics_app/core/storage/profile_kv.dart';
import 'package:calisthenics_app/core/theme/app_theme.dart';
import 'package:calisthenics_app/core/theme/theme_mode_provider.dart';
import 'package:calisthenics_app/features/equipment/domain/equipment.dart';
import 'package:calisthenics_app/features/equipment/presentation/equipment_providers.dart';
import 'package:calisthenics_app/features/equipment/presentation/equipment_picker.dart';
import 'package:calisthenics_app/features/profile/domain/profile.dart';
import 'package:calisthenics_app/features/profile/domain/program_templates.dart';
import 'package:calisthenics_app/features/profile/presentation/profile_providers.dart';
import 'package:calisthenics_app/features/program/domain/program.dart';
import 'package:calisthenics_app/features/skills/presentation/skills_providers.dart';
import 'package:calisthenics_app/features/skills/widgets/form_illustrations/anatomy.dart';
import 'package:calisthenics_app/features/skills/widgets/form_illustrations/form_illustration.dart';
import 'package:calisthenics_app/features/skills/widgets/form_illustrations/pose_painter.dart';
import 'package:calisthenics_app/features/skills/widgets/form_illustrations/pose_spec.dart';
import 'package:calisthenics_app/features/today/presentation/today_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'feature_harness.dart';
import 'helpers.dart';

final _program = Program(
  skills: [
    Skill(
      id: 'pull',
      name: 'Pull',
      steps: Program.defaultStepsFor('pull'),
      exercises: const [
        Exercise(id: 'pullups', name: 'Pull-ups', dailyTarget: 20),
        Exercise(id: 'dips', name: 'Dips', dailyTarget: 15),
      ],
    ),
  ],
  discipline: const [],
);

const _tall = Size(375, 2600);

MemoryProfileKv _kv(EquipmentConfig cfg) =>
    MemoryProfileKv()..data['equipment'] = cfg.toJson();

const _homeChairs = GearSetup(gear: {Gear.floorOnly, Gear.twoChairs});

EquipmentConfig _cfg({GearSetup? home, GearSetup? park, String? active}) =>
    EquipmentConfig(
      home: home ?? _homeChairs,
      park: park ?? GearSetup.all,
      active: active ?? SetupId.home,
    );

void main() {
  group('Today : adaptation discrète', () {
    testWidgets('badge, micro-alerte de sécurité et nom du substitut', (
      tester,
    ) async {
      await pumpApp(
        tester,
        route: Routes.today,
        size: _tall,
        program: MemProgram(_program),
        kv: _kv(_cfg()),
      );
      expect(find.text('Dips entre 2 chaises'), findsOneWidget);
      expect(
        find.text('Towel Door Rows'),
        findsNWidgets(2),
      ); // Pull-ups + Chin-ups
      expect(find.text('Adapté · Sans barre à dips'), findsOneWidget);
      expect(find.text('Adapté · Sans barre de traction'), findsNWidgets(2));
      expect(
        find.text('Vérifie la stabilité des chaises avant de commencer.'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Ferme bien la porte et vérifie que la serviette est solide.',
        ),
        findsNWidgets(2),
      );
      // Les objectifs (donc la progression) sont ceux de l'exercice d'origine.
      expect(find.text('0 / 20'), findsNWidgets(2));
      expect(find.text('0 / 15'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('« Changer de variante » : choix manuel, même progression', (
      tester,
    ) async {
      await pumpApp(
        tester,
        route: Routes.today,
        size: _tall,
        program: MemProgram(_program),
        kv: _kv(
          _cfg(
            home: const GearSetup(
              gear: {Gear.floorOnly, Gear.twoChairs, Gear.pullupBar},
            ),
          ),
        ),
      );
      await tester.tap(find.text('+5').at(1)); // Dips (2e tuile)
      await tester.pump();
      expect(find.text('5 / 15'), findsOneWidget);

      await tester.tap(find.byKey(const Key('change-variant-dips')));
      await tester.pumpAndSettle();
      expect(find.text('CHOISIR UNE VARIANTE'), findsOneWidget);
      expect(find.byKey(const Key('variant-chair-dips')), findsOneWidget);
      expect(find.byKey(const Key('variant-diamond-pushups')), findsOneWidget);
      expect(find.byType(FormIllustration), findsWidgets);
      await tester.tap(find.byKey(const Key('variant-diamond-pushups')));
      await tester.pumpAndSettle();

      expect(find.text('Diamond Push-ups'), findsNWidgets(2));
      expect(find.text('Dips entre 2 chaises'), findsNothing);
      // Les 5 reps déjà faites sont toujours là : même identifiant.
      expect(find.text('5 / 15'), findsOneWidget);
      // Plus de mobilier : plus de micro-alerte.
      expect(
        find.text('Vérifie la stabilité des chaises avant de commencer.'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('bascule Maison / Parc en 1 tap', (tester) async {
      await pumpApp(
        tester,
        route: Routes.today,
        size: _tall,
        program: MemProgram(_program),
        kv: _kv(_cfg()),
      );
      expect(find.byKey(const Key('adapted-badge')), findsNWidgets(3));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(CalisthenicsApp)),
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('today-setup-switch')),
          matching: find.text('Parc'),
        ),
      );
      await tester.pumpAndSettle();
      expect(container.read(equipmentProvider).active, SetupId.park);
      expect(find.byKey(const Key('adapted-badge')), findsNothing);
      expect(find.text('Dips'), findsOneWidget);
      expect(find.text('Pull-ups'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('today-setup-switch')),
          matching: find.text('Maison'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('adapted-badge')), findsNWidgets(3));
    });

    testWidgets('profil existant (rien enregistré) : aucun changement', (
      tester,
    ) async {
      await pumpApp(
        tester,
        route: Routes.today,
        size: _tall,
        program: MemProgram(_program),
      );
      expect(find.byKey(const Key('adapted-badge')), findsNothing);
      expect(find.text('Pull-ups'), findsOneWidget);
      expect(find.text('Dips'), findsOneWidget);
      expect(find.byKey(const Key('gear-switch-card')), findsOneWidget);
    });

    testWidgets('bonus optionnel avec haltères (Intermédiaire)', (
      tester,
    ) async {
      await pumpApp(
        tester,
        route: Routes.today,
        size: _tall,
        profiles: MemoryProfiles([
          Profile(
            id: 'i',
            name: 'I',
            level: Level.intermediate,
            createdAt: DateTime(2027),
          ),
        ]),
        kv: _kv(
          _cfg(
            home: const GearSetup(
              gear: {Gear.pullupBar, Gear.dipBars, Gear.weights},
            ),
          ),
        ),
      );
      expect(find.byKey(const Key('bonus-line')), findsWidgets);
      expect(find.textContaining('Renforcement poignets'), findsWidgets);
    });
  });

  group('Séance guidée', () {
    testWidgets('utilise le substitut : nom, sécurité, schéma', (tester) async {
      await pumpApp(
        tester,
        route: Routes.today,
        size: const Size(375, 900),
        program: MemProgram(_program),
        kv: _kv(_cfg()),
      );
      await tester.ensureVisible(find.byKey(const Key('start-workout')));
      await tester.tap(find.byKey(const Key('start-workout')));
      await tester.pumpAndSettle();
      expect(find.text('TOWEL DOOR ROWS'), findsOneWidget);
      expect(find.byKey(const Key('workout-adapted')), findsOneWidget);
      expect(find.textContaining('remplace Pull-ups'), findsOneWidget);
      expect(find.byKey(const Key('safety-line')), findsOneWidget);
      // Avancé : le schéma s'affiche quand même pour une variante.
      expect(find.byType(FormIllustration), findsOneWidget);
      // La série validée est créditée à l'exercice d'origine.
      final container = ProviderScope.containerOf(
        tester.element(find.byKey(const Key('workout-player'))),
      );
      await tester.tap(find.byKey(const Key('workout-validate')));
      await tester.pump();
      expect(container.read(todayProvider).repsOf('pullups'), greaterThan(0));
      expect(container.read(todayProvider).repsOf('towel-row'), 0);
      await tester.tap(find.byKey(const Key('workout-close')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('Plus › Mon matériel', () {
    testWidgets('modifier le matériel adapte puis rétablit le standard', (
      tester,
    ) async {
      await pumpApp(
        tester,
        route: Routes.more,
        size: const Size(375, 1400),
        program: MemProgram(_program),
        kv: _kv(_cfg()),
      );
      await tester.ensureVisible(find.byKey(const Key('edit-equipment')));
      await tester.tap(find.byKey(const Key('edit-equipment')));
      await tester.pumpAndSettle();
      expect(find.text('MON MATÉRIEL'), findsOneWidget);
      // Les 11 équipements sont proposés, par groupe.
      for (final g in Gear.values) {
        expect(find.byKey(Key('gear-${g.id}')), findsOneWidget, reason: g.id);
      }
      expect(find.text('Indispensables'.toUpperCase()), findsOneWidget);
      expect(find.text('Accessoires'.toUpperCase()), findsOneWidget);
      expect(find.text('Mobilier de dépannage'.toUpperCase()), findsOneWidget);
      expect(find.textContaining('Towel Door Rows'), findsNWidgets(2));

      final container = ProviderScope.containerOf(
        tester.element(find.byType(EquipmentPicker)),
      );
      await tester.ensureVisible(find.byKey(const Key('gear-pullup_bar')));
      await tester.tap(find.byKey(const Key('gear-pullup_bar')));
      await tester.pumpAndSettle();
      expect(container.read(gearSetupProvider).has(Gear.pullupBar), isTrue);
      expect(find.textContaining('Towel Door Rows'), findsNothing);

      // Élastiques : le niveau de résistance apparaît.
      expect(find.byKey(const Key('band-level')), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('gear-bands')));
      await tester.tap(find.byKey(const Key('gear-bands')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('band-level')), findsOneWidget);
      await tester.tap(find.text('Fort'));
      await tester.pumpAndSettle();
      expect(container.read(gearSetupProvider).bandLevel, BandLevel.strong);

      // Bascule sur le jeu Parc (tout coché) depuis l'écran.
      await tester.ensureVisible(find.byKey(const Key('setup-switch')));
      await tester.tap(find.text('Parc'));
      await tester.pumpAndSettle();
      expect(container.read(equipmentProvider).active, SetupId.park);
      expect(find.text('Tout ton programme se fait tel quel.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Onboarding : étape matériel', () {
    testWidgets('grille de cartes, Maison / Parc, enregistré à la création', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(375, 2200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      appRouter.go(Routes.today);
      final seeded = <String, EquipmentConfig>{};
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profileRepositoryProvider.overrideWithValue(MemoryProfiles([])),
            programSeederProvider.overrideWithValue((id, program) async {}),
            equipmentSeederProvider.overrideWithValue(
              (id, cfg) async => seeded[id] = cfg,
            ),
            skillProgressRepositoryProvider.overrideWithValue(
              MemorySkillProgress(),
            ),
            dayRepositoryProvider.overrideWithValue(MemDays()),
            programRepositoryProvider.overrideWithValue(MemProgram()),
            profileKvProvider.overrideWithValue(MemoryProfileKv()),
          ],
          child: const CalisthenicsApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('onboarding-equipment')), findsOneWidget);
      for (final g in Gear.values) {
        expect(find.byKey(Key('gear-${g.id}')), findsOneWidget, reason: g.id);
      }
      // Maison : on décoche le mur, on coche 2 chaises.
      await tester.ensureVisible(find.byKey(const Key('gear-clear_wall')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('gear-clear_wall')));
      await tester.tap(find.byKey(const Key('gear-two_chairs')));
      await tester.pump();
      // Parc : on coche les anneaux.
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('onboarding-equipment')),
          matching: find.text('Parc'),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('gear-rings')));
      await tester.pump();

      await tester.enterText(find.byKey(const Key('onboarding-name')), 'Léa');
      await tester.ensureVisible(find.byKey(const Key('onboarding-submit')));
      await tester.tap(find.byKey(const Key('onboarding-submit')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      final cfg = seeded.values.single;
      expect(cfg.home.has(Gear.clearWall), isFalse);
      expect(cfg.home.has(Gear.twoChairs), isTrue);
      expect(cfg.home.has(Gear.pullupBar), isTrue);
      expect(cfg.park.has(Gear.rings), isTrue);
      expect(cfg.park.has(Gear.twoChairs), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sans overflow (320 px et desktop, clair et sombre)', (
      tester,
    ) async {
      for (final size in const [Size(320, 640), Size(1280, 800)]) {
        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          appRouter.go(Routes.today);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                profileRepositoryProvider.overrideWithValue(MemoryProfiles([])),
                profileKvProvider.overrideWithValue(MemoryProfileKv()),
              ],
              child: const CalisthenicsApp(),
            ),
          );
          final container = ProviderScope.containerOf(
            tester.element(find.byType(CalisthenicsApp)),
          );
          container.read(themeModeProvider.notifier).set(mode);
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.byKey(const Key('onboarding-equipment')), findsOneWidget);
          // Fait défiler jusqu'à la grille et la bascule Maison / Parc.
          await tester.ensureVisible(find.byKey(const Key('gear-rings')));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '$size $mode');
        }
      }
    });
  });

  group('Skills : étape adaptée', () {
    testWidgets('Débutant : variante, schéma et même étape', (tester) async {
      await pumpApp(
        tester,
        route: '${Routes.skills}/handstand',
        size: const Size(375, 5000),
        program: MemProgram(ProgramFor.beginner()),
        profiles: MemoryProfiles([
          Profile(
            id: 'b',
            name: 'B',
            level: Level.beginner,
            createdAt: DateTime(2027),
          ),
        ]),
        kv: _kv(_cfg(home: const GearSetup(gear: {Gear.floorOnly}))),
      );
      // « Handstand au mur » (hs-1) sans mur : Frog Stand, même étape.
      expect(find.byKey(const Key('step-guide-hs-1')), findsOneWidget);
      expect(find.byKey(const Key('variant-info-hs-1')), findsOneWidget);
      expect(find.textContaining('Variante : Frog Stand'), findsWidgets);
      expect(find.text('1. Handstand au mur'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('illustrations des variantes matériel', () {
    const ids = [
      PoseId.chairDips,
      PoseId.benchDips,
      PoseId.diamondPush,
      PoseId.tableRow,
      PoseId.towelRow,
      PoseId.crowPose,
      PoseId.elevatedPike,
    ];

    for (final id in ids) {
      test('$id : mobilier dans la carte, posé au sol, hors de la tête', () {
        final l = PoseLayout(kPoses[id]!);
        final sk = l.skeleton;
        const safe = Rect.fromLTWH(0, 0, kBoxW, kBoxH);
        final inner = safe.deflate(kBoxMargin);
        // Tout (corps + mobilier) reste dans les marges de la carte.
        final c = l.content;
        expect(c.left, greaterThanOrEqualTo(inner.left), reason: '$c');
        expect(c.right, lessThanOrEqualTo(inner.right), reason: '$c');
        expect(c.top, greaterThanOrEqualTo(inner.top), reason: '$c');
        expect(c.bottom, lessThanOrEqualTo(inner.bottom), reason: '$c');

        final props = <Rect>[
          if (l.chair != null) l.chair!.bounds,
          if (l.table != null) l.table!.bounds,
          if (l.bench != null) l.bench!.bounds,
          if (l.door != null) l.door!.leaf,
        ];
        // Aucun accessoire ne chevauche la tête.
        for (final r in props) {
          final nearest = Offset(
            sk.head.dx.clamp(r.left, r.right),
            sk.head.dy.clamp(r.top, r.bottom),
          );
          // Les chaises / tables sont « creuses » : on teste le plateau et
          // l'assise, qui sont les seules masses pleines proches du haut.
          if (l.table != null && r == l.table!.bounds) {
            final slab = l.table!.slab;
            final n = Offset(
              sk.head.dx.clamp(slab.left, slab.right),
              sk.head.dy.clamp(slab.top, slab.bottom),
            );
            expect((n - sk.head).distance - sk.headR, greaterThan(1));
          } else if (l.door != null && r == l.door!.leaf) {
            expect((nearest - sk.head).distance - sk.headR, greaterThan(1));
          }
        }
        // Mobilier posé sur le sol.
        final floor = l.floorY!;
        for (final f in [
          l.chair?.floorY,
          l.table?.floorY,
          l.bench?.floorY,
          l.door?.leaf.bottom,
        ]) {
          if (f != null) expect(f, closeTo(floor, 1e-9));
        }
      });
    }

    test('dips entre 2 chaises : mains posées sur l\'assise, coudes ~90°', () {
      final l = PoseLayout(kPoses[PoseId.chairDips]!);
      final sk = l.skeleton;
      final seat = l.chair!.seatY;
      expect(sk.wrist.dy + kRHand, closeTo(seat, 1.2));
      expect(sk.wrist2.dy + kRHand, closeTo(seat, 2.5));
      // Flexion du coude : angle entre bras et avant-bras.
      final a = (sk.shoulder - sk.elbow);
      final b = (sk.wrist - sk.elbow);
      final cos = (a.dx * b.dx + a.dy * b.dy) / (a.distance * b.distance);
      final deg = math.acos(cos) * 180 / math.pi;
      expect(deg, inInclusiveRange(70, 110));
    });

    test(
      'Australian pull-ups : mains sur le bord de la table, corps aligné',
      () {
        final l = PoseLayout(kPoses[PoseId.tableRow]!);
        final sk = l.skeleton;
        final slab = l.table!.slab;
        expect(sk.wrist.dy, closeTo(slab.center.dy, 2.5));
        expect(sk.wrist.dx, lessThanOrEqualTo(slab.right));
        // Corps en gainage : épaule, hanche et cheville quasi alignées.
        final d = sk.ankle - sk.shoulder;
        final h = sk.hip - sk.shoulder;
        final cross = (d.dx * h.dy - d.dy * h.dx).abs() / d.distance;
        expect(cross, lessThan(1.5));
      },
    );

    test('Towel Door Rows : serviette tendue des mains à la poignée', () {
      final l = PoseLayout(kPoses[PoseId.towelRow]!);
      final sk = l.skeleton;
      final d = l.door!;
      expect(d.handleY, closeTo((sk.wrist.dy + sk.wrist2.dy) / 2, 1e-9));
      // Les pieds sont au pied de la porte, la poignée à hauteur des mains.
      expect(d.leaf.left, greaterThan(sk.toe.dx));
      expect(d.leaf.top, lessThan(sk.head.dy - sk.headR));
    });

    for (final p in [AppPalette.light, AppPalette.dark]) {
      test('rendu pixel des 7 schémas (${p.isDark ? 'sombre' : 'clair'}) : '
          'non vide, rien ne touche les bords', () async {
        const size = Size(375, 160);
        final card = p.surfaceHigh.withValues(alpha: p.isDark ? 0.55 : 0.7);
        final backdrop = Color.alphaBlend(card, p.surface);
        for (final id in ids) {
          final rec = ui.PictureRecorder();
          final canvas = Canvas(rec);
          canvas.drawRect(Offset.zero & size, Paint()..color = backdrop);
          PosePainter(
            spec: kPoses[id]!,
            body: p.text,
            scene: p.muted,
            cue: p.accent,
            danger: p.danger,
            backdrop: backdrop,
          ).paint(canvas, size);
          final img = await rec.endRecording().toImage(
            size.width.toInt(),
            size.height.toInt(),
          );
          final data = (await img.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          final layout = PoseLayout(kPoses[id]!);
          final (fs, fo) = PosePainter.fit(size);
          // Ligne du sol en pixels : le sol s'étire volontairement sur toute
          // la largeur, on ne regarde donc que les lignes au-dessus.
          final floorPx =
              (layout.toBox(Offset(0, layout.floorY!)).dy * fs + fo.dy)
                  .floor() -
              2;
          int drawn = 0, minX = 1 << 30, maxX = -1, minY = 1 << 30;
          for (var y = 0; y < floorPx; y++) {
            for (var x = 0; x < size.width.toInt(); x++) {
              final i = (y * size.width.toInt() + x) * 4;
              final dr = (data.getUint8(i) - (backdrop.r * 255).round()).abs();
              final dg = (data.getUint8(i + 1) - (backdrop.g * 255).round())
                  .abs();
              final db = (data.getUint8(i + 2) - (backdrop.b * 255).round())
                  .abs();
              if (dr + dg + db > 24) {
                drawn++;
                minX = math.min(minX, x);
                maxX = math.max(maxX, x);
                minY = math.min(minY, y);
              }
            }
          }
          expect(drawn, greaterThan(400), reason: '$id vide');
          expect(minX, greaterThanOrEqualTo(4), reason: '$id touche la gauche');
          expect(
            maxX,
            lessThanOrEqualTo(size.width.toInt() - 5),
            reason: '$id touche la droite',
          );
          expect(minY, greaterThanOrEqualTo(4), reason: '$id touche le haut');
        }
      });
    }
  });
}

/// Programme Débutant complet (avec les étapes d'initiation).
abstract final class ProgramFor {
  static Program beginner() =>
      ProgramTemplates.build(Level.beginner, Goal.balanced);
}
