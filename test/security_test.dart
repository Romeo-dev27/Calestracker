import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:calisthenics_app/core/router/app_router.dart';
import 'package:calisthenics_app/core/security/pin_hasher.dart';
import 'package:calisthenics_app/core/security/sanitize.dart';
import 'package:calisthenics_app/core/storage/storage.dart';
import 'package:calisthenics_app/features/backup/data/backup_repository.dart';
import 'package:calisthenics_app/features/backup/domain/backup.dart';
import 'package:calisthenics_app/features/profile/data/profile_repository.dart';
import 'package:calisthenics_app/features/profile/domain/profile.dart';
import 'package:calisthenics_app/features/profile/presentation/pin/pin_providers.dart';
import 'package:calisthenics_app/features/program/domain/program.dart';
import 'package:calisthenics_app/features/today/data/day_repository.dart';
import 'package:calisthenics_app/features/today/domain/day_log.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'feature_harness.dart';
import 'helpers.dart';

/// Sauvegarde valide, modifiable avant sérialisation.
Map<String, dynamic> validBackup() =>
    jsonDecode(
          BackupData(
            program: Program.defaults,
            days: [
              const DayLog(
                date: '2027-01-01',
                reps: {'pullups': 50},
                discipline: {'sleep'},
                holds: {'front-lever': 12},
              ),
            ],
          ).toJsonString(),
        )
        as Map<String, dynamic>;

void expectRejected(Map<String, dynamic> j, [String? part]) {
  expect(
    () => BackupData.parse(jsonEncode(j)),
    throwsA(
      isA<BackupException>().having(
        (e) => e.message,
        'message',
        part == null ? isNotEmpty : contains(part),
      ),
    ),
  );
}

void main() {
  group('import JSON : validation stricte', () {
    test('une sauvegarde valide passe', () {
      final d = BackupData.parse(jsonEncode(validBackup()));
      expect(d.days.single.repsOf('pullups'), 50);
    });

    test('reps négatives, aberrantes, décimales ou de mauvais type', () {
      for (final bad in <Object>[-1, 10000, 1e12, 3.5, '12', true]) {
        final j = validBackup();
        (j['days'] as List).first['reps'] = {'pullups': bad};
        expectRejected(j);
      }
      // 12.0 (entier écrit en décimal) reste accepté.
      final ok = validBackup();
      (ok['days'] as List).first['reps'] = {'pullups': 12.0};
      expect(
        BackupData.parse(jsonEncode(ok)).days.single.repsOf('pullups'),
        12,
      );
    });

    test('hold hors bornes, objectif nul ou géant', () {
      var j = validBackup();
      (j['days'] as List).first['holds'] = {'front-lever': 4000};
      expectRejected(j, 'hors limites');
      j = validBackup();
      ((j['program']['skills'] as List).first['exercises'] as List)
              .first['dailyTarget'] =
          0;
      expectRejected(j);
      j = validBackup();
      ((j['program']['skills'] as List).first['exercises'] as List)
              .first['dailyTarget'] =
          999999;
      expectRejected(j);
    });

    test('dates impossibles ou hors bornes', () {
      for (final date in ['2027-02-31', '1850-01-01', '2027-13-01', 'demain']) {
        final j = validBackup();
        (j['days'] as List).first['date'] = date;
        expectRejected(j, 'Date invalide');
      }
    });

    test('identifiants piégés et structures inattendues', () {
      var j = validBackup();
      (j['days'] as List).first['reps'] = {'<img src=x>': 3};
      expectRejected(j, 'identifiant');
      j = validBackup();
      j['program'] = 'pas un objet';
      expectRejected(j);
      j = validBackup();
      j['days'] = {'2027-01-01': {}};
      expectRejected(j);
      j = validBackup();
      j['skillProgress'] = {'pull-1': 'hier'};
      expectRejected(j);
      j = validBackup();
      final ex =
          ((j['program']['skills'] as List).first['exercises'] as List).first;
      ((j['program']['skills'] as List).first['exercises'] as List).add(ex);
      expectRejected(j, 'double');
    });

    test('trop d\'éléments ou fichier trop lourd', () {
      final j = validBackup();
      j['days'] = [
        for (var i = 0; i < 6001; i++)
          {'date': '2027-01-01', 'reps': <String, int>{}},
      ];
      expectRejected(j, 'Trop de jours');
      expect(
        () => BackupData.parse(' ' * (5 * 1024 * 1024 + 1)),
        throwsA(isA<BackupException>()),
      );
    });

    test('textes nettoyés : contrôle, bidi et longueur', () {
      final j = validBackup();
      (j['program']['skills'] as List).first['name'] =
          'Pull\u202E\u0000 <b>up</b>\n\n${'x' * 500}';
      final name = BackupData.parse(jsonEncode(j)).program.skills.first.name;
      expect(name.contains('\u202E'), isFalse);
      expect(name.contains('\u0000'), isFalse);
      expect(name.contains('\n'), isFalse);
      expect(name.runes.length, lessThanOrEqualTo(80));
      // Le texte est gardé tel quel (Flutter n'interprète jamais de HTML).
      expect(name, startsWith('Pull <b>up</b>'));
      expect(sanitizeText('  a \t b  '), 'a b');
    });

    test('jamais de plantage : entrées arbitraires -> BackupException', () {
      final rng = Random(42);
      final samples = <String>[
        '',
        'null',
        '[]',
        '{"app":"calisthenics-2027"}',
        '{"app":"calisthenics-2027","schemaVersion":2,"program":{},"days":[]}',
        '{"app":"calisthenics-2027","schemaVersion":2.5}',
        for (var i = 0; i < 50; i++)
          String.fromCharCodes(
            List.generate(rng.nextInt(80), (_) => 32 + rng.nextInt(90)),
          ),
      ];
      for (final s in samples) {
        expect(
          () => BackupData.parse(s),
          throwsA(isA<BackupException>()),
          reason: s,
        );
      }
    });

    test('rejet atomique : les données Hive restent intactes', () async {
      final dir = Directory.systemTemp.createTempSync('sec_test');
      Hive.init(dir.path);
      final days = await Hive.openBox<String>(Boxes.days);
      final program = await Hive.openBox<String>(Boxes.program);
      final repo = DayRepository(days, prefix: 'user:a:');
      await repo.save(const DayLog(date: '2027-05-05', reps: {'hspu': 9}));
      final before = Map.of(days.toMap());

      final j = validBackup();
      (j['days'] as List).add({
        'date': '2027-01-02',
        'reps': {'hspu': -5},
      });
      try {
        final data = BackupData.parse(jsonEncode(j));
        await BackupRepository(
          daysBox: days,
          programBox: program,
          prefix: 'user:a:',
        ).replaceWith(data);
        fail('aurait dû être rejeté');
      } on BackupException {
        // attendu
      }
      expect(days.toMap(), before);

      // Import valide : remplace uniquement CE profil, sans trou.
      await days.put('user:b:day:2027-05-05', '{"date":"2027-05-05"}');
      await BackupRepository(
        daysBox: days,
        programBox: program,
        prefix: 'user:a:',
      ).replaceWith(BackupData.parse(jsonEncode(validBackup())));
      expect(days.containsKey('user:a:day:2027-05-05'), isFalse);
      expect(days.containsKey('user:a:day:2027-01-01'), isTrue);
      expect(days.containsKey('user:b:day:2027-05-05'), isTrue);
      await Hive.close();
      dir.deleteSync(recursive: true);
    });
  });

  group('PIN : empreinte salée', () {
    test('PBKDF2-HMAC-SHA256 conforme (vecteur RFC 7914)', () {
      final dk = PinHasher.pbkdf2(
        utf8.encode('passwd'),
        utf8.encode('salt'),
        1,
        64,
      );
      expect(
        dk.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
        '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc'
        '49ca9cccf179b645991664b39d77ef317c71b845b1e30bd509112041d3a19783',
      );
    });

    test('hash / vérification, sel aléatoire, jamais le PIN en clair', () {
      final a = PinHasher.hash('1234', iterations: 1000);
      final b = PinHasher.hash('1234', iterations: 1000);
      expect(a.salt, isNot(b.salt));
      expect(a.hash, isNot(b.hash));
      expect(PinHasher.verify('1234', a), isTrue);
      expect(PinHasher.verify('1235', a), isFalse);
      expect(PinHasher.verify('12345', a), isFalse);
      final json = jsonEncode(a.toJson());
      expect(json.contains('1234'), isFalse);
      expect(PinHasher.hash('0000').iterations, PinHasher.defaultIterations);
    });

    test('formats refusés', () {
      for (final bad in ['123', '12a4', '', '١٢٣٤', '12 4']) {
        expect(() => PinHasher.hash(bad), throwsArgumentError, reason: bad);
      }
      expect(PinHash.fromJson({'alg': 'md5'}), isNull);
      expect(PinHash.fromJson({'alg': 'pbkdf2-sha256', 'iter': 0}), isNull);
      expect(PinHasher.constantTimeEquals([1, 2], [1, 2]), isTrue);
      expect(PinHasher.constantTimeEquals([1, 2], [1, 3]), isFalse);
      expect(PinHasher.constantTimeEquals([1], [1, 2]), isFalse);
    });

    test('profil : PIN stocké haché, rétrocompatible', () async {
      final legacy = Profile.fromJson({
        'id': 'x',
        'name': 'Ancien',
        'createdAt': '2027-01-01T00:00:00.000',
      });
      expect(legacy.isLocked, isFalse);
      expect(legacy.toJson().containsKey('pin'), isFalse);

      final dir = Directory.systemTemp.createTempSync('pin_test');
      Hive.init(dir.path);
      final meta = await Hive.openBox<String>(Boxes.meta);
      final repo = LocalProfileRepository(
        meta: meta,
        days: await Hive.openBox<String>(Boxes.days),
        program: await Hive.openBox<String>(Boxes.program),
      );
      final p = await repo.create(
        name: 'Mo\u202Ei\u0000',
        level: Level.beginner,
        goal: Goal.pull,
        colorIndex: 0,
      );
      expect(p.name, 'Moi');
      await repo.update(p.withPin(PinHasher.hash('4321', iterations: 500)));
      final raw = meta.get('profiles')!;
      expect(raw.contains('4321'), isFalse);
      final back = repo.profiles().single;
      expect(back.isLocked, isTrue);
      expect(PinHasher.verify('4321', back.pin!), isTrue);
      await Hive.close();
      dir.deleteSync(recursive: true);
    });

    test('anti force brute : blocage croissant après 5 erreurs', () {
      final profile = Profile(
        id: 'g',
        name: 'G',
        createdAt: DateTime(2027),
        pin: PinHasher.hash('2468', iterations: 200),
      );
      var now = DateTime(2027, 1, 1, 12);
      withClock(Clock(() => now), () {
        final guard = PinGuard();
        for (var i = 0; i < 4; i++) {
          expect(guard.check(profile, '0000'), PinCheck.wrong);
        }
        expect(guard.check(profile, '0000'), PinCheck.lockedOut);
        // Même le bon code est refusé pendant le blocage.
        expect(guard.check(profile, '2468'), PinCheck.lockedOut);
        now = now.add(const Duration(seconds: 31));
        expect(guard.check(profile, '2468'), PinCheck.ok);
      });
    });
  });

  testWidgets('profil protégé : écran PIN, mauvais code puis déverrouillage', (
    tester,
  ) async {
    await pumpApp(
      tester,
      route: Routes.today,
      profiles: MemoryProfiles([
        Profile(
          id: 'l',
          name: 'Lock',
          createdAt: DateTime(2027),
          pin: PinHasher.hash('1357', iterations: 200),
        ),
      ]),
    );
    expect(find.byKey(const Key('pin-gate')), findsOneWidget);
    expect(find.byKey(const Key('start-workout')), findsNothing);
    Future<void> type(String pin) async {
      for (final d in pin.split('')) {
        await tester.tap(find.byKey(Key('pin-key-$d')));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
    }

    await type('1111');
    expect(find.byKey(const Key('pin-error')), findsOneWidget);
    expect(find.byKey(const Key('pin-gate')), findsOneWidget);
    await type('1357');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('pin-gate')), findsNothing);
    expect(find.byKey(const Key('start-workout')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Plus > Protection : définir un PIN (saisi deux fois)', (
    tester,
  ) async {
    final profiles = MemoryProfiles();
    await pumpApp(
      tester,
      route: Routes.more,
      size: const Size(1280, 1600),
      profiles: profiles,
    );
    await tester.tap(find.byKey(const Key('pin-set')));
    await tester.pumpAndSettle();
    Future<void> type(String pin) async {
      for (final d in pin.split('')) {
        await tester.tap(find.byKey(Key('pin-key-$d')).last);
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
    }

    await type('2580');
    expect(find.text('Confirme le code'), findsOneWidget);
    await type('2580');
    final saved = profiles.profiles().single;
    expect(saved.isLocked, isTrue);
    expect(PinHasher.verify('2580', saved.pin!), isTrue);
    // Déjà authentifié : pas d'écran de verrouillage immédiat.
    expect(find.byKey(const Key('pin-gate')), findsNothing);
    expect(find.byKey(const Key('pin-remove')), findsOneWidget);
  });
}
