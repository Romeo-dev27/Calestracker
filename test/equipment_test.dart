import 'dart:convert';
import 'dart:io';

import 'package:calisthenics_app/core/storage/profile_kv.dart';
import 'package:calisthenics_app/core/storage/storage.dart';
import 'package:calisthenics_app/features/backup/data/backup_repository.dart';
import 'package:calisthenics_app/features/backup/domain/backup.dart';
import 'package:calisthenics_app/features/badges/domain/badges.dart';
import 'package:calisthenics_app/features/equipment/data/equipment_repository.dart';
import 'package:calisthenics_app/features/equipment/domain/equipment.dart';
import 'package:calisthenics_app/features/equipment/domain/exercise_substitutions.dart';
import 'package:calisthenics_app/features/equipment/presentation/equipment_providers.dart';
import 'package:calisthenics_app/features/profile/domain/profile.dart';
import 'package:calisthenics_app/features/profile/presentation/profile_providers.dart';
import 'package:calisthenics_app/features/program/domain/program.dart';
import 'package:calisthenics_app/features/skills/widgets/form_illustrations/pose_spec.dart';
import 'package:calisthenics_app/features/stats/domain/stats.dart';
import 'package:calisthenics_app/features/today/domain/day_log.dart';
import 'package:calisthenics_app/features/today/presentation/today_providers.dart';
import 'package:calisthenics_app/features/workout/domain/workout_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'feature_harness.dart';
import 'helpers.dart';

GearSetup gear(Iterable<Gear> g, {BandLevel band = BandLevel.medium}) =>
    GearSetup(gear: {...g}, bandLevel: band);

GearAdaptation? adapt(
  String id,
  String name,
  Level level,
  GearSetup g, {
  String? chosen,
}) => ExerciseSubstitutions.adapt(
  id: id,
  name: name,
  level: level,
  gear: g,
  chosenVariantId: chosen,
);

String? variantOf(
  String id,
  String name,
  Level level,
  GearSetup g, {
  String? chosen,
}) => adapt(id, name, level, g, chosen: chosen)?.variant.id;

final dipsProgram = Program(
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

EquipmentConfig configOf(GearSetup home, {GearSetup? park, String? active}) =>
    EquipmentConfig(
      home: home,
      park: park ?? GearSetup.parkDefault,
      active: active ?? SetupId.home,
    );

void main() {
  group('moteur de substitution', () {
    test('matériel complet : aucune adaptation (rien ne disparaît)', () {
      for (final level in Level.values) {
        for (final e in Program.defaults.allExercises) {
          expect(
            adapt(e.id, e.name, level, GearSetup.all),
            isNull,
            reason: '${e.id} / $level',
          );
        }
      }
    });

    test('Sans barre à dips : chaises > banc (Débutant) > diamond > pike', () {
      const none = Gear.floorOnly;
      // 2 chaises : dips entre 2 chaises, toutes niveaux.
      for (final l in Level.values) {
        expect(
          variantOf('dips', 'Dips', l, gear([none, Gear.twoChairs])),
          'chair-dips',
        );
      }
      // Sans chaises : banc pour le Débutant, Diamond Push-ups sinon.
      expect(
        variantOf('dips', 'Dips', Level.beginner, gear([none])),
        'bench-dips',
      );
      expect(
        variantOf('dips', 'Dips', Level.intermediate, gear([none])),
        'diamond-pushups',
      );
      expect(
        variantOf('dips', 'Dips', Level.advanced, gear([none])),
        'diamond-pushups',
      );
      // Alternatives proposées : Diamond puis Pike (banc réservé Débutant).
      final a = adapt('dips', 'Dips', Level.advanced, gear([none]))!;
      expect(a.options.map((v) => v.id), ['diamond-pushups', 'pike-pushups']);
      expect(a.reason, 'Sans barre à dips');
      expect(a.badge, 'Adapté · Sans barre à dips');
    });

    test('barre à dips (ou anneaux) : dips standard', () {
      expect(
        adapt('dips', 'Dips', Level.advanced, gear([Gear.dipBars])),
        isNull,
      );
      expect(adapt('dips', 'Dips', Level.advanced, gear([Gear.rings])), isNull);
    });

    test('Sans barre de traction : table > serviette > floor pulls', () {
      for (final id in ['pullups', 'neg-1arm-pullups']) {
        final g1 = gear([Gear.floorOnly, Gear.sturdyTable]);
        expect(variantOf(id, 'x', Level.advanced, g1), 'aus-pullups');
        final a = adapt(id, 'x', Level.advanced, g1)!;
        expect(a.options.map((v) => v.id), [
          'aus-pullups',
          'towel-row',
          'floor-pulls',
        ]);
        final g2 = gear([Gear.floorOnly]);
        expect(variantOf(id, 'x', Level.advanced, g2), 'towel-row');
        expect(adapt(id, 'x', Level.advanced, g2)!.options.map((v) => v.id), [
          'towel-row',
          'floor-pulls',
        ]);
      }
      expect(
        adapt('pullups', 'Pull-ups', Level.advanced, gear([Gear.pullupBar])),
        isNull,
      );
      // Anneaux = point d'accroche équivalent.
      expect(
        adapt('pullups', 'Pull-ups', Level.advanced, gear([Gear.rings])),
        isNull,
      );
    });

    test('exercices suspendus sans barre : repli au sol', () {
      for (final id in ['leg-raises', 'fl-raises', 'fl-negatives']) {
        final a = adapt(id, id, Level.advanced, gear([Gear.floorOnly]))!;
        expect(a.options.map((v) => v.id), ['floor-leg-raises', 'hollow-hold']);
      }
    });

    test(
      'Sans élastiques (Débutant / Intermédiaire) : négatives ou scapular',
      () {
        const assisted = 'Pull-ups assistés (élastique)';
        final withBar = gear([Gear.pullupBar]);
        for (final l in [Level.beginner, Level.intermediate]) {
          final a = adapt('custom1', assisted, l, withBar)!;
          expect(a.options.map((v) => v.id), ['slow-negatives', 'scap-pulls']);
          expect(a.reason, 'Sans élastiques');
        }
        // Avec élastiques : inchangé. Avancé : jamais concerné.
        expect(
          adapt(
            'custom1',
            assisted,
            Level.beginner,
            gear([Gear.pullupBar, Gear.bands]),
          ),
          isNull,
        );
        expect(adapt('custom1', assisted, Level.advanced, withBar), isNull);
      },
    );

    test('Sans mur dégagé : pike surélevé > frog stand > crow pose', () {
      final furniture = gear([Gear.floorOnly, Gear.twoChairs]);
      expect(
        variantOf('hspu', 'HSPU', Level.advanced, furniture),
        'pike-elevated',
      );
      final noFurniture = gear([Gear.floorOnly]);
      expect(
        variantOf('hspu', 'HSPU', Level.advanced, noFurniture),
        'frog-stand',
      );
      expect(
        adapt(
          'hspu',
          'HSPU',
          Level.advanced,
          noFurniture,
        )!.options.map((v) => v.id),
        ['frog-stand', 'crow-pose'],
      );
      // Tenue « Handstand au mur » : frog stand d'abord.
      expect(
        variantOf('hs-1', 'Handstand au mur', Level.beginner, furniture),
        'frog-stand',
      );
      // Avec mur : standard.
      expect(
        adapt('hspu', 'HSPU', Level.advanced, gear([Gear.clearWall])),
        isNull,
      );
      // Un exercice qui se fait au sol n'est jamais touché.
      expect(
        adapt(
          'no-wall-negatives',
          'No-Wall Negatives',
          Level.advanced,
          gear([]),
        ),
        isNull,
      );
    });

    test(
      'plusieurs manques à la fois : chaque exercice a son propre repli',
      () {
        final g = gear([Gear.floorOnly, Gear.twoChairs, Gear.sturdyTable]);
        expect(
          variantOf('pullups', 'Pull-ups', Level.advanced, g),
          'aus-pullups',
        );
        expect(variantOf('dips', 'Dips', Level.advanced, g), 'chair-dips');
        expect(variantOf('hspu', 'HSPU', Level.advanced, g), 'pike-elevated');
      },
    );

    test(
      'choix manuel : respecté tant qu\'il est compatible, sinon ignoré',
      () {
        final g = gear([Gear.floorOnly, Gear.sturdyTable]);
        expect(
          variantOf(
            'pullups',
            'Pull-ups',
            Level.advanced,
            g,
            chosen: 'floor-pulls',
          ),
          'floor-pulls',
        );
        expect(
          adapt(
            'pullups',
            'Pull-ups',
            Level.advanced,
            g,
            chosen: 'floor-pulls',
          )!.chosen,
          isTrue,
        );
        // La table disparaît : le choix « aus-pullups » n'est plus compatible.
        expect(
          variantOf(
            'pullups',
            'Pull-ups',
            Level.advanced,
            gear([Gear.floorOnly]),
            chosen: 'aus-pullups',
          ),
          'towel-row',
        );
        // Variante inconnue : ignorée.
        expect(
          variantOf('pullups', 'Pull-ups', Level.advanced, g, chosen: 'nope'),
          'aus-pullups',
        );
      },
    );

    test('bonus : lest (Avancé) ou renforcement poignets / épaules', () {
      List<String> bonus(Level l, GearSetup g, String id, String n) =>
          ExerciseSubstitutions.bonuses(
            id: id,
            name: n,
            level: l,
            gear: g,
          ).map((b) => b.label).toList();
      final loaded = gear([Gear.pullupBar, Gear.dipBars, Gear.weightedVest]);
      expect(bonus(Level.advanced, loaded, 'pullups', 'Pull-ups'), [
        'Pull-ups lestés',
      ]);
      expect(bonus(Level.advanced, loaded, 'dips', 'Dips'), ['Dips lestés']);
      final dumbbells = gear([Gear.pullupBar, Gear.weights]);
      expect(bonus(Level.beginner, dumbbells, 'pullups', 'Pull-ups'), [
        'Renforcement poignets & épaules',
      ]);
      // Sans lest ni haltères : rien. Exercice adapté : pas de bonus.
      expect(
        bonus(Level.advanced, gear([Gear.pullupBar]), 'pullups', 'Pull-ups'),
        isEmpty,
      );
      expect(
        bonus(Level.advanced, gear([Gear.weights]), 'pullups', 'Pull-ups'),
        isEmpty,
      );
    });

    test('mobilier maison : micro-alerte de sécurité', () {
      for (final id in [
        'chair-dips',
        'aus-pullups',
        'towel-row',
        'pike-elevated',
      ]) {
        expect(kVariants[id]!.safety, isNotNull, reason: id);
      }
      expect(kVariants['chair-dips']!.safety, contains('chaises'));
      expect(kVariants['towel-row']!.safety, contains('serviette'));
      for (final v in kVariants.values) {
        expect(v.name, isNotEmpty);
        expect(v.cue, isNotEmpty);
      }
    });

    test('chaque variante illustrée a sa posture dessinée', () {
      for (final v in kVariants.values) {
        if (v.pose != null) expect(kPoses[v.pose], isNotNull, reason: v.id);
      }
      // Les 7 nouvelles variantes ont toutes un schéma.
      for (final id in [
        'chair-dips',
        'bench-dips',
        'diamond-pushups',
        'aus-pullups',
        'towel-row',
        'crow-pose',
        'pike-elevated',
      ]) {
        expect(kVariants[id]!.pose, isNotNull, reason: id);
      }
    });
  });

  group('configuration & persistance', () {
    test('JSON aller-retour (Maison / Parc / élastiques / choix)', () {
      final cfg = EquipmentConfig(
        home: gear([Gear.floorOnly, Gear.bands], band: BandLevel.strong),
        park: gear([Gear.pullupBar, Gear.dipBars]),
        active: SetupId.park,
        choices: const {'pullups': 'towel-row'},
      );
      final back = EquipmentConfig.tryParse(
        jsonDecode(jsonEncode(cfg.toJson())),
      );
      expect(back, cfg);
      expect(back!.home.bandLevel, BandLevel.strong);
      expect(back.activeSetup.has(Gear.pullupBar), isTrue);
    });

    test('lecture tolérante : inconnus ignorés, garbage -> null', () {
      final cfg = EquipmentConfig.tryParse({
        'active': 'moon',
        'setups': {
          'home': {
            'gear': ['pullup_bar', 'laser', 3],
            'band': 'huge',
          },
        },
        'choices': {'ok': 'towel-row', 'bad key!': 'x', 'k': 5},
      })!;
      expect(cfg.active, SetupId.home);
      expect(cfg.home.gear, {Gear.pullupBar});
      expect(cfg.home.bandLevel, BandLevel.medium);
      expect(cfg.park.gear, isEmpty);
      expect(cfg.choices, {'ok': 'towel-row'});
      expect(EquipmentConfig.tryParse('nope'), isNull);
      expect(EquipmentConfig.tryParse({'setups': 3}), isNull);
    });

    test(
      'profil existant : « legacy » = tout le matériel ; nouveau profil : défauts',
      () {
        expect(EquipmentConfig.legacy.home.gear, Gear.values.toSet());
        expect(EquipmentConfig.legacy.park.gear, Gear.values.toSet());
        expect(EquipmentConfig.initial.home.has(Gear.clearWall), isTrue);
        expect(EquipmentConfig.initial.park.has(Gear.clearWall), isFalse);
      },
    );

    late Directory dir;
    late Box<String> box;
    setUp(() async {
      dir = Directory.systemTemp.createTempSync('equipment_test');
      Hive.init(dir.path);
      box = await Hive.openBox<String>(Boxes.program);
    });
    tearDown(() async {
      await Hive.close();
      dir.deleteSync(recursive: true);
    });

    test(
      'Hive : clés additives user:<id>:equipment, isolées par profil',
      () async {
        await box.put('user:a:program', '{"keep":1}');
        final a = EquipmentRepository(HiveProfileKv(box, prefix: 'user:a:'));
        final b = EquipmentRepository(HiveProfileKv(box, prefix: 'user:b:'));
        expect(a.load(), isNull); // profil existant : rien d'enregistré
        await a.save(configOf(gear([Gear.floorOnly]), active: SetupId.park));
        await b.save(configOf(GearSetup.all));
        expect(box.keys, containsAll(['user:a:equipment', 'user:b:equipment']));
        expect(a.load()!.active, SetupId.park);
        expect(a.load()!.home.gear, {Gear.floorOnly});
        expect(b.load()!.home.gear, Gear.values.toSet());
        // Aucune donnée existante n'a bougé.
        expect(box.get('user:a:program'), '{"keep":1}');
      },
    );

    test('Hive : le choix Maison / Parc survit à une réouverture', () async {
      final kv = HiveProfileKv(box, prefix: 'user:test:');
      final c1 = ProviderContainer(
        overrides: [
          profileKvProvider.overrideWithValue(kv),
          profileRepositoryProvider.overrideWithValue(MemoryProfiles()),
        ],
      );
      addTearDown(c1.dispose);
      expect(c1.read(equipmentProvider), EquipmentConfig.legacy);
      await c1.read(equipmentProvider.notifier).toggle(Gear.pullupBar);
      await c1.read(equipmentProvider.notifier).setActive(SetupId.park);
      expect(c1.read(equipmentProvider).active, SetupId.park);

      await Hive.close();
      Hive.init(dir.path);
      box = await Hive.openBox<String>(Boxes.program);
      final c2 = ProviderContainer(
        overrides: [
          profileKvProvider.overrideWithValue(
            HiveProfileKv(box, prefix: 'user:test:'),
          ),
          profileRepositoryProvider.overrideWithValue(MemoryProfiles()),
        ],
      );
      addTearDown(c2.dispose);
      final cfg = c2.read(equipmentProvider);
      expect(cfg.active, SetupId.park);
      // Le jeu Maison (actif au moment du décochage) a perdu la barre ; le
      // jeu Parc est resté complet.
      expect(cfg.home.has(Gear.pullupBar), isFalse);
      expect(cfg.park.has(Gear.pullupBar), isTrue);
    });

    test(
      'bascule Maison / Parc : le matériel actif change immédiatement',
      () async {
        final kv = MemoryProfileKv();
        final c = ProviderContainer(
          overrides: [
            profileKvProvider.overrideWithValue(kv),
            profileRepositoryProvider.overrideWithValue(MemoryProfiles()),
          ],
        );
        addTearDown(c.dispose);
        final n = c.read(equipmentProvider.notifier);
        await n.replace(
          configOf(
            gear([Gear.pullupBar, Gear.clearWall]),
            park: gear([Gear.floorOnly]),
          ),
        );
        expect(c.read(gearSetupProvider).has(Gear.pullupBar), isTrue);
        expect(
          c
              .read(adaptationResolverProvider)
              .exercise(dipsProgram.allExercises[0]),
          isNull,
        );
        await n.setActive(SetupId.park);
        expect(c.read(gearSetupProvider).has(Gear.pullupBar), isFalse);
        final a = c
            .read(adaptationResolverProvider)
            .exercise(dipsProgram.allExercises[0]);
        expect(a?.variant.id, 'towel-row');
        expect(kv.data['equipment'], isA<Map>());
      },
    );
  });

  group('historique & surcharge progressive unifiés', () {
    test(
      'même identifiant : reps, streak et badges inchangés par le matériel',
      () async {
        // 3 jours validés, reps comptées sous les ids du programme.
        final days = MemDays({
          for (var d = 1; d <= 3; d++)
            '2027-01-0$d': DayLog(
              date: '2027-01-0$d',
              reps: {
                for (final e in Program.defaults.allExercises)
                  e.id: e.dailyTarget,
              },
              discipline: {for (final i in Program.defaults.discipline) i.id},
            ),
        });
        final c = ProviderContainer(
          overrides: [
            profileKvProvider.overrideWithValue(MemoryProfileKv()),
            profileRepositoryProvider.overrideWithValue(MemoryProfiles()),
            dayRepositoryProvider.overrideWithValue(days),
            programRepositoryProvider.overrideWithValue(MemProgram()),
          ],
        );
        addTearDown(c.dispose);
        final eq = c.read(equipmentProvider.notifier);

        String snapshot() {
          final all = days.loadAll();
          final streak = computeStreaks(
            all,
            Program.defaults,
            DateTime(2027, 1, 3),
          );
          final badges = earnedBadgeIds(all, Program.defaults, Level.advanced);
          final ids = badges.toList()..sort();
          return '${streak.current}/${streak.best}/$ids/'
              '${all['2027-01-01']!.repsOf('pullups')}';
        }

        await eq.replace(EquipmentConfig.legacy);
        final standard = snapshot();
        await eq.replace(configOf(gear([Gear.floorOnly])));
        final pull = Program.defaults.allExercises.first;
        expect(
          c.read(adaptationResolverProvider).exercise(pull)!.variant.name,
          'Towel Door Rows',
        );
        expect(snapshot(), standard);
        await eq.toggle(Gear.pullupBar);
        expect(c.read(adaptationResolverProvider).exercise(pull), isNull);
        expect(snapshot(), standard);
        expect(standard, startsWith('3/3/'));
      },
    );

    test(
      'séance : le substitut affiche son nom mais crédite l\'exercice d\'origine',
      () {
        final resolver = AdaptationResolver(
          level: Level.advanced,
          gear: gear([Gear.floorOnly, Gear.twoChairs]),
        );
        final s = WorkoutSession.build(
          program: dipsProgram,
          log: const DayLog(date: '2027-01-04'),
          resolver: resolver,
        );
        final dips = s.items.firstWhere((i) => i.exerciseId == 'dips');
        expect(dips.name, 'Dips entre 2 chaises');
        expect(dips.variantOf, 'Dips');
        expect(dips.pose, PoseId.chairDips);
        expect(dips.safety, contains('chaises'));
        final pull = s.items.firstWhere((i) => i.exerciseId == 'pullups');
        expect(pull.name, 'Towel Door Rows');
        expect(pull.safety, contains('porte'));
      },
    );

    test(
      'matériel acheté puis coché : retour automatique au standard, reps conservées',
      () async {
        final days = MemDays();
        final c = ProviderContainer(
          overrides: [
            profileKvProvider.overrideWithValue(MemoryProfileKv()),
            profileRepositoryProvider.overrideWithValue(MemoryProfiles()),
            dayRepositoryProvider.overrideWithValue(days),
            programRepositoryProvider.overrideWithValue(
              MemProgram(dipsProgram),
            ),
          ],
        );
        addTearDown(c.dispose);
        final eq = c.read(equipmentProvider.notifier);
        await eq.replace(configOf(gear([Gear.floorOnly, Gear.twoChairs])));
        final dips = dipsProgram.allExercises[1];
        expect(
          c.read(adaptationResolverProvider).exercise(dips)!.variant.id,
          'chair-dips',
        );

        c.read(todayProvider.notifier).addReps('dips', 10);
        await eq.choose('dips', 'chair-dips');
        expect(c.read(todayProvider).repsOf('dips'), 10);

        // Achat des barres à dips : l'exercice standard revient tout seul.
        await eq.toggle(Gear.dipBars);
        expect(c.read(adaptationResolverProvider).exercise(dips), isNull);
        c.read(todayProvider.notifier).addReps('dips', 5);
        expect(c.read(todayProvider).repsOf('dips'), 15);
        expect(days.saved.values.single.repsOf('dips'), 15);
      },
    );
  });

  group('sauvegarde JSON (export / import)', () {
    test('le matériel est exporté puis réimporté à l\'identique', () {
      final cfg = EquipmentConfig(
        home: gear([Gear.pullupBar, Gear.bands], band: BandLevel.light),
        park: gear([Gear.floorOnly, Gear.twoChairs]),
        active: SetupId.park,
        choices: const {'pullups': 'towel-row'},
      );
      final json = BackupData(
        program: Program.defaults,
        days: const [],
        equipment: cfg,
      ).toJsonString();
      expect(BackupData.parse(json).equipment, cfg);
    });

    test('ancienne sauvegarde sans matériel : accepté, rien à remplacer', () {
      final json = BackupData(
        program: Program.defaults,
        days: const [],
      ).toJsonString();
      expect(jsonDecode(json), isNot(contains('equipment')));
      expect(BackupData.parse(json).equipment, isNull);
    });

    test('validation stricte du matériel importé', () {
      Map<String, dynamic> base(Object? equipment) => {
        ...jsonDecode(
              BackupData(
                program: Program.defaults,
                days: const [],
              ).toJsonString(),
            )
            as Map<String, dynamic>,
        'equipment': equipment,
      };
      Object? setup(List<Object?> gear) => {'gear': gear, 'band': 'medium'};
      Object? eq({Object? active = 'home', Object? home, Object? choices}) => {
        'active': active,
        'setups': {
          'home': home ?? setup(['pullup_bar']),
          'park': setup(['floor_only']),
        },
        'choices': ?choices,
      };
      void rejects(Object? equipment) => expect(
        () => BackupData.parse(jsonEncode(base(equipment))),
        throwsA(isA<BackupException>()),
      );
      expect(BackupData.parse(jsonEncode(base(eq()))).equipment, isNotNull);
      rejects('texte');
      rejects(eq(active: 'moon'));
      rejects(eq(home: setup(['laser'])));
      rejects(eq(home: setup(List.filled(40, 'pullup_bar'))));
      rejects(
        eq(
          home: {
            'gear': ['pullup_bar'],
            'band': 'huge',
          },
        ),
      );
      rejects(eq(choices: {'pullups': 'hack'}));
      rejects(eq(choices: {'bad key!': 'towel-row'}));
      rejects(eq(choices: ['x']));
      rejects({'active': 'home', 'setups': 3});
    });

    test(
      'Hive : l\'import écrit le matériel, une ancienne sauvegarde le laisse intact',
      () async {
        final dir = Directory.systemTemp.createTempSync('equipment_backup');
        Hive.init(dir.path);
        final days = await Hive.openBox<String>(Boxes.days);
        final program = await Hive.openBox<String>(Boxes.program);
        addTearDown(() async {
          await Hive.close();
          dir.deleteSync(recursive: true);
        });
        const prefix = 'user:me:';
        final repo = BackupRepository(
          daysBox: days,
          programBox: program,
          prefix: prefix,
        );
        final cfg = configOf(gear([Gear.floorOnly]), active: SetupId.park);
        await repo.replaceWith(
          BackupData(program: Program.defaults, days: const [], equipment: cfg),
        );
        expect(repo.export().equipment, cfg);
        await repo.replaceWith(
          BackupData(program: Program.defaults, days: const []),
        );
        expect(repo.export().equipment, cfg); // conservé
      },
    );
  });
}
