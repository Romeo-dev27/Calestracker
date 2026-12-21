import 'dart:io';

import 'package:calisthenics_app/app.dart';
import 'package:calisthenics_app/core/storage/storage.dart';
import 'package:calisthenics_app/features/program/data/program_repository.dart';
import 'package:calisthenics_app/features/program/domain/program.dart';
import 'package:calisthenics_app/features/today/data/day_repository.dart';
import 'package:calisthenics_app/features/today/domain/day_log.dart';
import 'package:calisthenics_app/features/today/presentation/today_providers.dart';
import 'package:calisthenics_app/features/profile/presentation/profile_providers.dart';
import 'package:calisthenics_app/features/skills/presentation/skills_providers.dart';
import 'package:calisthenics_app/features/today/presentation/widgets/exercise_tile.dart';
import 'helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

/// Faux stockage en mémoire pour les tests de widgets.
class _MemoryDays implements DayStore {
  final saved = <String, DayLog>{};
  @override
  DayLog load(String date) => saved[date] ?? DayLog(date: date);
  @override
  Map<String, DayLog> loadAll() => Map.of(saved);
  @override
  Future<void> save(DayLog log) async => saved[log.date] = log;
}

class _MemoryProgram implements ProgramStore {
  @override
  Future<void> save(Program program) async {}
  @override
  Program load() => Program.defaults;
}

void main() {
  test('progression globale : exercices et discipline pèsent autant', () {
    const p = Program.defaults; // 7 exercices + 3 cases = 10 unités
    var log = const DayLog(date: '2027-01-01');
    expect(log.progress(p), 0);
    log = log.addReps('pullups', 50).toggleDiscipline('sleep');
    expect(log.progress(p), closeTo(0.2, 1e-9));
    log = log.addReps('pullups', 100); // dépassement plafonné
    expect(log.progress(p), closeTo(0.2, 1e-9));
  });

  test('JSON aller-retour', () {
    final log = const DayLog(
      date: '2027-01-01',
    ).addReps('hspu', 7).toggleDiscipline('focus');
    final back = DayLog.fromJson(log.toJson());
    expect(back.repsOf('hspu'), 7);
    expect(back.discipline, {'focus'});
  });

  test('Hive : un jour est relu à l\'identique après réouverture', () async {
    final dir = Directory.systemTemp.createTempSync('hive_test');
    Hive.init(dir.path);
    var box = await Hive.openBox<String>(Boxes.days);
    await DayRepository(
      box,
    ).save(const DayLog(date: '2027-01-02').addReps('hspu', 12));
    await Hive.close();
    box = await Hive.openBox<String>(Boxes.days);
    expect(DayRepository(box).load('2027-01-02').repsOf('hspu'), 12);
    expect(box.containsKey('day:2027-01-02'), isTrue);
    await Hive.close();
    dir.deleteSync(recursive: true);
  });

  test('Programme : valeurs par défaut écrites une seule fois', () async {
    final dir = Directory.systemTemp.createTempSync('hive_test');
    Hive.init(dir.path);
    final box = await Hive.openBox<String>(Boxes.program);
    final repo = ProgramRepository(box);
    expect(repo.load().skills.length, 3);
    expect(box.length, 1);
    await Hive.close();
    dir.deleteSync(recursive: true);
  });

  testWidgets('Today : +5 incrémente et la navigation fonctionne', (
    tester,
  ) async {
    final days = _MemoryDays();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dayRepositoryProvider.overrideWithValue(days),
          programRepositoryProvider.overrideWithValue(_MemoryProgram()),
          profileRepositoryProvider.overrideWithValue(MemoryProfiles()),
          skillProgressRepositoryProvider.overrideWithValue(
            MemorySkillProgress(),
          ),
        ],
        child: const CalisthenicsApp(),
      ),
    );
    await tester.pump();
    expect(
      find.text('0 / 50'),
      findsNWidgets(3),
    ); // Pull-ups, Leg Raises, Push-ups
    final plus5 = find.descendant(
      of: find.byType(ExerciseTile).first,
      matching: find.text('+5'),
    );
    await tester.ensureVisible(plus5);
    await tester.pump();
    await tester.tap(plus5);
    await tester.pump();
    expect(find.text('5 / 50'), findsOneWidget);
    expect(days.saved.values.single.repsOf('pullups'), 5);
    await tester.tap(find.text('Timer'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key("timer-display")), findsOneWidget);
  });
}
