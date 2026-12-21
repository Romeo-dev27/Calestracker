import 'dart:convert';
import 'dart:io';

import 'package:calisthenics_app/app.dart';
import 'package:calisthenics_app/core/router/app_router.dart';
import 'package:calisthenics_app/core/storage/migrations.dart';
import 'package:calisthenics_app/core/storage/storage.dart';
import 'package:calisthenics_app/features/backup/data/backup_repository.dart';
import 'package:calisthenics_app/features/profile/data/profile_repository.dart';
import 'package:calisthenics_app/features/profile/domain/profile.dart';
import 'package:calisthenics_app/features/profile/domain/program_templates.dart';
import 'package:calisthenics_app/features/profile/presentation/profile_providers.dart';
import 'package:calisthenics_app/features/program/data/program_repository.dart';
import 'package:calisthenics_app/features/program/domain/program.dart';
import 'package:calisthenics_app/features/skills/data/skill_progress_repository.dart';
import 'package:calisthenics_app/features/skills/domain/skill_progress.dart';
import 'package:calisthenics_app/features/skills/presentation/skills_providers.dart';
import 'package:calisthenics_app/features/today/data/day_repository.dart';
import 'package:calisthenics_app/features/today/domain/day_log.dart';
import 'package:calisthenics_app/features/today/presentation/today_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'helpers.dart';

class _Boxes {
  _Boxes(this.dir, this.days, this.program, this.meta);
  final Directory dir;
  final Box<String> days;
  final Box<String> program;
  final Box<String> meta;

  static Future<_Boxes> open() async {
    final dir = Directory.systemTemp.createTempSync('calestracker_hive');
    Hive.init(dir.path);
    return _Boxes(
      dir,
      await Hive.openBox<String>(Boxes.days),
      await Hive.openBox<String>(Boxes.program),
      await Hive.openBox<String>(Boxes.meta),
    );
  }

  Future<void> close() async {
    await Hive.close();
    dir.deleteSync(recursive: true);
  }
}

void main() {
  group('migration v1 -> v2', () {
    test(
      'les données existantes passent dans le profil par défaut, sans perte',
      () async {
        final b = await _Boxes.open();
        addTearDown(b.close);
        // Données au format v1 (avant les profils).
        final d1 = const DayLog(date: '2027-01-01').addReps('pullups', 50);
        final d2 = const DayLog(date: '2027-01-02')
            .addReps('hspu', 20)
            .toggleDiscipline('sleep')
            .recordHold('front-lever', 12);
        await b.days.put('day:2027-01-01', DayRepository.encode(d1));
        await b.days.put('day:2027-01-02', DayRepository.encode(d2));
        final custom = Program.defaults.toJson();
        await b.program.put('program', jsonEncode(custom));
        await b.program.put(
          'skill-progress',
          jsonEncode(const SkillProgress({'pull-1': '2027-01-01'}).toJson()),
        );
        await b.meta.put('schemaVersion', '1');
        await b.meta.put('themeMode', 'light');

        await runMigrations(meta: b.meta, days: b.days, program: b.program);

        final prefix = profilePrefix(kDefaultProfileId);
        // Relu via les repositories du profil : exactement les mêmes données.
        final repo = DayRepository(b.days, prefix: prefix);
        expect(repo.loadAll().keys, {'2027-01-01', '2027-01-02'});
        expect(repo.load('2027-01-01').repsOf('pullups'), 50);
        expect(repo.load('2027-01-02').holds['front-lever'], 12);
        expect(repo.load('2027-01-02').discipline, {'sleep'});
        expect(
          ProgramRepository(b.program, prefix: prefix).load().toJson(),
          custom,
        );
        expect(
          SkillProgressRepository(b.program, prefix: prefix).load().validated,
          {'pull-1': '2027-01-01'},
        );
        // Anciennes clés supprimées, version et profil créés, réglages intacts.
        expect(b.days.keys.where((k) => '$k'.startsWith('day:')), isEmpty);
        expect(b.program.containsKey('program'), isFalse);
        expect(b.meta.get('schemaVersion'), '2');
        expect(b.meta.get('themeMode'), 'light');
        final profiles = LocalProfileRepository(
          meta: b.meta,
          days: b.days,
          program: b.program,
        ).profiles();
        expect(profiles.single.id, kDefaultProfileId);
        expect(b.meta.get('activeProfile'), kDefaultProfileId);
      },
    );

    test('rejouer la migration ne change rien (idempotente)', () async {
      final b = await _Boxes.open();
      addTearDown(b.close);
      await b.days.put(
        'day:2027-03-01',
        DayRepository.encode(
          const DayLog(date: '2027-03-01').addReps('pullups', 7),
        ),
      );
      await b.meta.put('schemaVersion', '1');
      await runMigrations(meta: b.meta, days: b.days, program: b.program);
      final snapshot = Map.of(b.days.toMap());
      final profilesRaw = b.meta.get('profiles');
      await runMigrations(meta: b.meta, days: b.days, program: b.program);
      expect(b.days.toMap(), snapshot);
      expect(b.meta.get('profiles'), profilesRaw);
    });

    test(
      'reprise après interruption : copie faite mais ancienne clé restante',
      () async {
        final b = await _Boxes.open();
        addTearDown(b.close);
        final log = const DayLog(date: '2027-04-01').addReps('hspu', 9);
        await b.days.put('day:2027-04-01', DayRepository.encode(log));
        // Copie déjà faite par une migration interrompue (version encore à 1).
        await b.days.put(
          'user:default:day:2027-04-01',
          DayRepository.encode(log),
        );
        await b.meta.put('schemaVersion', '1');
        await runMigrations(meta: b.meta, days: b.days, program: b.program);
        final repo = DayRepository(
          b.days,
          prefix: profilePrefix(kDefaultProfileId),
        );
        expect(repo.load('2027-04-01').repsOf('hspu'), 9);
        expect(b.days.length, 1);
      },
    );

    test('installation neuve : rien à migrer, aucun profil créé', () async {
      final b = await _Boxes.open();
      addTearDown(b.close);
      await runMigrations(meta: b.meta, days: b.days, program: b.program);
      expect(b.meta.get('schemaVersion'), '2');
      expect(b.meta.containsKey('profiles'), isFalse);
    });

    test('une base déjà en v2 n\'est pas touchée', () async {
      final b = await _Boxes.open();
      addTearDown(b.close);
      await b.meta.put('schemaVersion', '2');
      await b.days.put('day:2027-01-01', 'garde-moi');
      await runMigrations(meta: b.meta, days: b.days, program: b.program);
      expect(b.days.get('day:2027-01-01'), 'garde-moi');
    });
  });

  group('isolation multi-profils (Hive)', () {
    test('deux profils ne voient jamais les données de l\'autre', () async {
      final b = await _Boxes.open();
      addTearDown(b.close);
      final profiles = LocalProfileRepository(
        meta: b.meta,
        days: b.days,
        program: b.program,
      );
      final a = await profiles.create(
        name: 'Alice',
        level: Level.beginner,
        goal: Goal.pull,
        colorIndex: 1,
      );
      final c = await profiles.create(
        name: 'Chloé',
        level: Level.advanced,
        goal: Goal.frontLever,
        colorIndex: 2,
      );
      expect(profiles.activeProfileId(), c.id);
      final da = DayRepository(b.days, prefix: profilePrefix(a.id));
      final dc = DayRepository(b.days, prefix: profilePrefix(c.id));
      await da.save(const DayLog(date: '2027-02-01').addReps('pullups', 12));
      await dc.save(const DayLog(date: '2027-02-01').addReps('pullups', 40));
      await dc.save(const DayLog(date: '2027-02-02').addReps('hspu', 3));
      expect(da.loadAll().length, 1);
      expect(dc.loadAll().length, 2);
      expect(da.load('2027-02-01').repsOf('pullups'), 12);
      expect(dc.load('2027-02-01').repsOf('pullups'), 40);
      // Programmes indépendants.
      await ProgramRepository(
        b.program,
        prefix: profilePrefix(a.id),
      ).save(ProgramTemplates.build(Level.beginner, Goal.pull));
      expect(
        ProgramRepository(
          b.program,
          prefix: profilePrefix(c.id),
        ).load().allExercises.first.dailyTarget,
        50, // charge les défauts du profil C, pas le programme d'Alice
      );
    });

    test('supprimer un profil efface seulement ses données', () async {
      final b = await _Boxes.open();
      addTearDown(b.close);
      final profiles = LocalProfileRepository(
        meta: b.meta,
        days: b.days,
        program: b.program,
      );
      final a = await profiles.create(
        name: 'A',
        level: Level.advanced,
        goal: Goal.pull,
        colorIndex: 0,
      );
      final c = await profiles.create(
        name: 'C',
        level: Level.advanced,
        goal: Goal.pull,
        colorIndex: 0,
      );
      for (final p in [a, c]) {
        await DayRepository(
          b.days,
          prefix: profilePrefix(p.id),
        ).save(const DayLog(date: '2027-02-01').addReps('pullups', 5));
        await ProgramRepository(
          b.program,
          prefix: profilePrefix(p.id),
        ).save(Program.defaults);
      }
      final next = await profiles.delete(c.id);
      expect(next, a.id);
      expect(profiles.profiles().map((p) => p.id), [a.id]);
      expect(profiles.activeProfileId(), a.id);
      expect(
        b.days.keys.every((k) => '$k'.startsWith('user:${a.id}:')),
        isTrue,
      );
      expect(
        b.program.keys.every((k) => '$k'.startsWith('user:${a.id}:')),
        isTrue,
      );
      expect(b.days.length, 1);
      // Supprimer le dernier profil : plus aucun profil actif.
      expect(await profiles.delete(a.id), isNull);
      expect(profiles.activeProfileId(), isNull);
      expect(b.days.isEmpty && b.program.isEmpty, isTrue);
    });

    test('export / import ne concerne que le profil actif', () async {
      final b = await _Boxes.open();
      addTearDown(b.close);
      final pa = profilePrefix('a');
      final pb = profilePrefix('b');
      await DayRepository(
        b.days,
        prefix: pa,
      ).save(const DayLog(date: '2027-05-01').addReps('pullups', 11));
      await DayRepository(
        b.days,
        prefix: pb,
      ).save(const DayLog(date: '2027-05-01').addReps('pullups', 22));
      BackupRepository repo(String prefix) => BackupRepository(
        daysBox: b.days,
        programBox: b.program,
        prefix: prefix,
      );
      final exported = repo(pa).export();
      expect(exported.days.single.repsOf('pullups'), 11);
      // Import d'une sauvegarde dans B : A reste intact.
      await repo(pb).replaceWith(exported);
      expect(
        DayRepository(b.days, prefix: pb).load('2027-05-01').repsOf('pullups'),
        11,
      );
      expect(
        DayRepository(b.days, prefix: pa).load('2027-05-01').repsOf('pullups'),
        11,
      );
      await repo(pa).replaceWith(repo(pa).export()..days.clear()); // A vidé
      expect(DayRepository(b.days, prefix: pa).loadAll(), isEmpty);
      expect(DayRepository(b.days, prefix: pb).loadAll().length, 1);
    });
  });

  group('programme initial', () {
    test('Avancé = programme 2027 exact, objectif en tête', () {
      final p = ProgramTemplates.build(Level.advanced, Goal.frontLever);
      expect(p.skills.first.id, 'front-lever');
      final byId = {for (final e in p.allExercises) e.id: e.dailyTarget};
      expect(byId['pullups'], 50);
      expect(byId['hspu'], 20);
      expect(byId['leg-raises'], 50);
      expect(p.discipline.length, 3);
    });

    test('Débutant : objectifs réduits, jamais sous 3, tous des entiers', () {
      final p = ProgramTemplates.build(Level.beginner, Goal.balanced);
      for (final e in p.allExercises) {
        expect(e.dailyTarget, greaterThanOrEqualTo(3));
      }
      final byId = {for (final e in p.allExercises) e.id: e.dailyTarget};
      expect(byId['pullups'], 15);
      expect(byId['hspu'], 6);
      expect(p.skills.first.id, 'pull'); // équilibré : ordre d'origine
    });
  });

  group('parcours dans l\'app', () {
    testWidgets('onboarding -> Today, puis changement de profil isolé', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      appRouter.go(Routes.today);
      // Stockage en mémoire partagé, clé = préfixe du profil actif.
      final shared = <String, DayLog>{};
      final seeded = <String, Program>{};
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profileRepositoryProvider.overrideWithValue(MemoryProfiles([])),
            programSeederProvider.overrideWithValue(
              (id, program) async => seeded[id] = program,
            ),
            dayRepositoryProvider.overrideWith(
              (ref) => _PrefixedDays(shared, ref.watch(profilePrefixProvider)),
            ),
            programRepositoryProvider.overrideWith(
              (ref) => _SeededProgram(
                seeded,
                ref.watch(activeProfileProvider)?.id ?? '',
              ),
            ),
            skillProgressRepositoryProvider.overrideWithValue(
              MemorySkillProgress(),
            ),
          ],
          child: const CalisthenicsApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      // Aucun profil : l'accueil est affiché.
      expect(find.byKey(const Key('onboarding-name')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('onboarding-name')), 'Léa');
      await tester.tap(find.byKey(const Key('level-beginner')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('onboarding-submit')));
      await tester.tap(find.byKey(const Key('onboarding-submit')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      // Today, avec le programme Débutant (15 pull-ups) créé pour Léa.
      expect(find.byKey(const Key('onboarding-name')), findsNothing);
      expect(
        find.text('0 / 15'),
        findsNWidgets(3),
      ); // pull-ups, leg raises, push-ups
      expect(find.textContaining('LÉA'), findsWidgets);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(CalisthenicsApp)),
      );
      final lea = container.read(activeProfileProvider)!;
      container.read(todayProvider.notifier).addReps('pullups', 5);
      await tester.pump();
      expect(find.text('5 / 15'), findsOneWidget);

      // Nouveau profil : ses données sont vides, celles de Léa restent.
      final tom = await container
          .read(profilesProvider.notifier)
          .create(
            name: 'Tom',
            level: Level.advanced,
            goal: Goal.pull,
            colorIndex: 2,
          );
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('0 / 50'), findsWidgets);
      expect(container.read(todayProvider).repsOf('pullups'), 0);
      container.read(todayProvider.notifier).addReps('pullups', 8);
      await container.read(profilesProvider.notifier).switchTo(lea.id);
      await tester.pump(const Duration(milliseconds: 600));
      expect(container.read(todayProvider).repsOf('pullups'), 5);
      await container.read(profilesProvider.notifier).switchTo(tom.id);
      await tester.pump(const Duration(milliseconds: 600));
      expect(container.read(todayProvider).repsOf('pullups'), 8);

      // Supprimer le dernier profil ramène à l'accueil.
      await container.read(profilesProvider.notifier).delete(lea.id);
      await container.read(profilesProvider.notifier).delete(tom.id);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byKey(const Key('onboarding-name')), findsOneWidget);
    });
  });
}

class _PrefixedDays implements DayStore {
  _PrefixedDays(this._all, this._prefix);
  final Map<String, DayLog> _all;
  final String _prefix;
  @override
  DayLog load(String date) => _all['$_prefix$date'] ?? DayLog(date: date);
  @override
  Map<String, DayLog> loadAll() => {
    for (final e in _all.entries)
      if (e.key.startsWith(_prefix)) e.value.date: e.value,
  };
  @override
  Future<void> save(DayLog log) async => _all['$_prefix${log.date}'] = log;
}

class _SeededProgram implements ProgramStore {
  _SeededProgram(this._seeded, this._id);
  final Map<String, Program> _seeded;
  final String _id;
  @override
  Program load() => _seeded[_id] ?? Program.defaults;
  @override
  Future<void> save(Program program) async => _seeded[_id] = program;
}
