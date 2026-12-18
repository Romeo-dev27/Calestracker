import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../../../core/storage/storage.dart';
import '../../../core/utils/date_utils.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../program/domain/program.dart';
import '../data/skill_progress_repository.dart';
import '../domain/skill_progress.dart';

final skillProgressRepositoryProvider = Provider<SkillProgressStore>(
  (ref) => SkillProgressRepository(
    Hive.box<String>(Boxes.program),
    prefix: ref.watch(profilePrefixProvider),
  ),
);

class SkillProgressNotifier extends Notifier<SkillProgress> {
  @override
  SkillProgress build() => ref.watch(skillProgressRepositoryProvider).load();

  void validateCurrent(Skill skill) =>
      _set(state.validateCurrent(skill, dayKey(clock.now())));

  void undoLast(Skill skill) => _set(state.undoLast(skill));

  void _set(SkillProgress next) {
    state = next;
    ref.read(skillProgressRepositoryProvider).save(next);
  }
}

final skillProgressProvider =
    NotifierProvider<SkillProgressNotifier, SkillProgress>(
      SkillProgressNotifier.new,
    );
