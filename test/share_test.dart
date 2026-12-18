import 'dart:typed_data';

import 'package:calisthenics_app/app.dart';
import 'package:calisthenics_app/core/router/app_router.dart';
import 'package:calisthenics_app/core/theme/app_theme.dart';
import 'package:calisthenics_app/features/program/data/program_repository.dart';
import 'package:calisthenics_app/features/skills/data/skill_progress_repository.dart';
import 'package:calisthenics_app/features/skills/domain/skill_progress.dart';
import 'package:calisthenics_app/features/skills/presentation/skills_providers.dart';
import 'package:calisthenics_app/features/today/data/day_repository.dart';
import 'package:calisthenics_app/features/today/presentation/today_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:calisthenics_app/features/program/domain/program.dart';
import 'package:calisthenics_app/features/share/domain/share_card_data.dart';
import 'package:calisthenics_app/features/share/presentation/story_card.dart';
import 'package:calisthenics_app/features/stats/domain/stats.dart';
import 'package:calisthenics_app/features/today/domain/day_log.dart';
import 'dart:ui' show instantiateImageCodec;

import 'package:calisthenics_app/features/profile/presentation/profile_providers.dart';
import 'helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const p = Program.defaults;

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
  @override
  SkillProgress load() => const SkillProgress();
  @override
  Future<void> save(SkillProgress p) async {}
}

void main() {
  test('données de la carte du jour', () {
    final log = const DayLog(
      date: '2027-01-04',
    ).addReps('pullups', 50).toggleDiscipline('sleep');
    final d = ShareCardData.day(
      log: log,
      program: p,
      date: DateTime(2027, 1, 4),
      streak: 3,
    );
    expect(d.bigValue, '20 %'); // (1 exercice + 1 case) / 10
    expect(d.rows.length, 7);
    expect(d.stats.first.value, '1/3');
    expect(d.stats[1].value, '3 j');
  });

  test('données de la carte de la semaine', () {
    final days = {
      '2027-01-04': const DayLog(date: '2027-01-04').addReps('pullups', 50),
    };
    final s = weeklySummary(
      days,
      p,
      DateTime(2027, 1, 4),
      DateTime(2027, 1, 5),
    );
    final d = ShareCardData.week(summary: s, program: p);
    expect(d.bigValue, '50');
    expect(d.rows.first.target, 100); // 50 × 2 jours écoulés
  });

  testWidgets('la carte est exportée en PNG 1080 × 1920', (tester) async {
    final key = GlobalKey();
    final data = ShareCardData.day(
      log: const DayLog(date: '2027-01-04').addReps('hspu', 20),
      program: p,
      date: DateTime(2027, 1, 4),
      streak: 1,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Center(
            child: FittedBox(
              child: RepaintBoundary(
                key: key,
                child: StoryCard(data: data),
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull); // aucun débordement de mise en page
    final png = (await tester.runAsync(() => captureStoryPng(key)))!;
    expect(png.sublist(0, 4), Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]));
    final codec = (await tester.runAsync(() => decodeImage(png)))!;
    expect(codec, (1080, 1920));
  });

  testWidgets('Plus : ouvrir la carte du jour puis de la semaine', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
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
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('share-day')));
    await tester.tap(find.byKey(const Key('share-day')), warnIfMissed: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('0 %'), findsOneWidget);
    await tester.tap(find.text('Semaine'));
    await tester.pump();
    expect(find.text('reps cette semaine'), findsOneWidget);
    expect(find.byKey(const Key('save-card')), findsOneWidget);
  });
}

Future<(int, int)> decodeImage(Uint8List bytes) async {
  final codec = await instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  return (frame.image.width, frame.image.height);
}
