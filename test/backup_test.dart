import 'dart:io';

import 'package:calisthenics_app/core/storage/storage.dart';
import 'package:calisthenics_app/features/backup/data/backup_repository.dart';
import 'package:calisthenics_app/features/backup/domain/backup.dart';
import 'package:calisthenics_app/features/program/data/program_repository.dart';
import 'package:calisthenics_app/features/skills/data/skill_progress_repository.dart';
import 'package:calisthenics_app/features/skills/domain/skill_progress.dart';
import 'package:calisthenics_app/features/today/data/day_repository.dart';
import 'package:calisthenics_app/features/today/domain/day_log.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

void main() {
  late Directory dir;
  late Box<String> days;
  late Box<String> program;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('backup_test');
    Hive.init(dir.path);
    days = await Hive.openBox<String>(Boxes.days);
    program = await Hive.openBox<String>(Boxes.program);
  });

  tearDown(() async {
    await Hive.close();
    dir.deleteSync(recursive: true);
  });

  BackupRepository repo() =>
      BackupRepository(daysBox: days, programBox: program);

  test('export puis import restituent les mêmes données', () async {
    final dayRepo = DayRepository(days);
    await dayRepo.save(
      const DayLog(
        date: '2027-01-01',
      ).addReps('pullups', 50).recordHold('front-lever', 12),
    );
    await dayRepo.save(
      const DayLog(date: '2027-01-02').toggleDiscipline('sleep'),
    );
    final json = repo().export().toJsonString();

    await days.clear();
    expect(days.isEmpty, isTrue);
    await repo().replaceWith(BackupData.parse(json));

    expect(days.length, 2);
    final back = dayRepo.load('2027-01-01');
    expect(back.repsOf('pullups'), 50);
    expect(back.holds['front-lever'], 12);
    expect(dayRepo.load('2027-01-02').discipline, {'sleep'});
  });

  test('un import remplace les jours existants', () async {
    final dayRepo = DayRepository(days);
    await dayRepo.save(const DayLog(date: '2027-03-03').addReps('hspu', 5));
    final json = BackupData(
      program: ProgramRepository(program).load(),
      days: [const DayLog(date: '2027-01-01')],
    ).toJsonString();
    await repo().replaceWith(BackupData.parse(json));
    expect(days.keys, ['day:2027-01-01']);
  });

  group('validation (rien n\'est modifié si le fichier est invalide)', () {
    test('JSON invalide', () {
      expect(
        () => BackupData.parse('pas du json'),
        throwsA(isA<BackupException>()),
      );
    });
    test('autre application', () {
      expect(
        () => BackupData.parse('{"app":"autre","schemaVersion":1}'),
        throwsA(isA<BackupException>()),
      );
    });
    test('version trop récente', () {
      expect(
        () =>
            BackupData.parse('{"app":"calisthenics-2027","schemaVersion":99}'),
        throwsA(isA<BackupException>()),
      );
    });
    test('jour avec date invalide ou doublon', () {
      final good = BackupData(
        program: ProgramRepository(program).load(),
        days: [const DayLog(date: '2027-01-01')],
      ).toJsonString();
      expect(
        () => BackupData.parse(good.replaceAll('2027-01-01', 'demain')),
        throwsA(isA<BackupException>()),
      );
      final dup = BackupData(
        program: ProgramRepository(program).load(),
        days: [
          const DayLog(date: '2027-01-01'),
          const DayLog(date: '2027-01-01'),
        ],
      ).toJsonString();
      expect(() => BackupData.parse(dup), throwsA(isA<BackupException>()));
    });
    test('programme manquant', () {
      expect(
        () => BackupData.parse(
          '{"app":"calisthenics-2027","schemaVersion":1,"days":[]}',
        ),
        throwsA(isA<BackupException>()),
      );
    });
  });

  test('la progression des figures est exportée et restaurée', () async {
    await SkillProgressRepository(
      program,
    ).save(const SkillProgress({'fl-1': '2027-01-03'}));
    final json = repo().export().toJsonString();
    await program.delete('skill-progress');
    await repo().replaceWith(BackupData.parse(json));
    expect(SkillProgressRepository(program).load().validated, {
      'fl-1': '2027-01-03',
    });
  });

  test('sauvegarde ancienne sans progression : acceptée', () {
    final json = BackupData(
      program: ProgramRepository(program).load(),
      days: const [],
    ).toJsonString().replaceAll('"skillProgress": {},', '');
    expect(BackupData.parse(json).skillProgress.validated, isEmpty);
  });

  test('anciennes données sans "holds" restent lisibles', () {
    final log = DayLog.fromJson({
      'date': '2027-01-01',
      'reps': {'hspu': 3},
      'discipline': [],
    });
    expect(log.holds, isEmpty);
    expect(log.repsOf('hspu'), 3);
  });
}
