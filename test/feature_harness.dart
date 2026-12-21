import 'package:calisthenics_app/app.dart';
import 'package:calisthenics_app/core/router/app_router.dart';
import 'package:calisthenics_app/core/storage/profile_kv.dart';
import 'package:calisthenics_app/features/profile/presentation/profile_providers.dart';
import 'package:calisthenics_app/features/program/data/program_repository.dart';
import 'package:calisthenics_app/features/program/domain/program.dart';
import 'package:calisthenics_app/features/skills/presentation/skills_providers.dart';
import 'package:calisthenics_app/features/timer/data/timer_device.dart';
import 'package:calisthenics_app/features/timer/presentation/timer_providers.dart';
import 'package:calisthenics_app/features/today/data/day_repository.dart';
import 'package:calisthenics_app/features/today/domain/day_log.dart';
import 'package:calisthenics_app/features/today/presentation/today_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class MemDays implements DayStore {
  MemDays([Map<String, DayLog>? initial]) : saved = {...?initial};
  final Map<String, DayLog> saved;
  @override
  DayLog load(String date) => saved[date] ?? DayLog(date: date);
  @override
  Map<String, DayLog> loadAll() => Map.of(saved);
  @override
  Future<void> save(DayLog log) async => saved[log.date] = log;
}

class MemProgram implements ProgramStore {
  MemProgram([this.program = Program.defaults]);
  Program program;
  @override
  Program load() => program;
  @override
  Future<void> save(Program p) async => program = p;
}

class FakeDevice implements TimerDevice {
  int alerts = 0;
  final awake = <bool>[];
  @override
  Future<void> alert() async => alerts++;
  @override
  Future<void> keepAwake(bool on) async => awake.add(on);
}

/// Monte l'app complète avec un stockage en mémoire.
Future<void> pumpApp(
  WidgetTester tester, {
  required String route,
  MemDays? days,
  MemProgram? program,
  MemoryProfiles? profiles,
  MemoryProfileKv? kv,
  FakeDevice? device,
  Size size = const Size(375, 812),
  List overrides = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  appRouter.go(route);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        dayRepositoryProvider.overrideWithValue(days ?? MemDays()),
        programRepositoryProvider.overrideWithValue(program ?? MemProgram()),
        profileRepositoryProvider.overrideWithValue(
          profiles ?? MemoryProfiles(),
        ),
        skillProgressRepositoryProvider.overrideWithValue(
          MemorySkillProgress(),
        ),
        profileKvProvider.overrideWithValue(kv ?? MemoryProfileKv()),
        timerDeviceProvider.overrideWithValue(device ?? FakeDevice()),
        ...overrides.cast(),
      ],
      child: const CalisthenicsApp(),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}
