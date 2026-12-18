import 'package:hive/hive.dart';

import '../../program/data/program_repository.dart';
import '../../program/domain/program.dart';
import '../../skills/data/skill_progress_repository.dart';
import '../../today/data/day_repository.dart';
import '../../today/domain/day_log.dart';
import '../domain/backup.dart';

class BackupRepository {
  BackupRepository({
    required Box<String> daysBox,
    required Box<String> programBox,
  }) : _days = daysBox,
       _program = programBox;

  final Box<String> _days;
  final Box<String> _program;

  BackupData export() {
    final repo = DayRepository(_days);
    final logs = <DayLog>[
      for (final key in _days.keys.cast<String>().where(
        (k) => k.startsWith('day:'),
      ))
        repo.load(key.substring(4)),
    ];
    final Program program = ProgramRepository(_program).load();
    return BackupData(
      program: program,
      days: logs,
      skillProgress: SkillProgressRepository(_program).load(),
    );
  }

  /// Remplace les données par celles de la sauvegarde (déjà validée par
  /// [BackupData.parse]). Les nouvelles données sont préparées en mémoire,
  /// puis écrites en une seule opération.
  Future<void> replaceWith(BackupData data) async {
    final entries = {
      for (final d in data.days)
        DayRepository.keyFor(d.date): DayRepository.encode(d),
    };
    await _days.clear();
    await _days.putAll(entries);
    await ProgramRepository(_program).save(data.program);
    await SkillProgressRepository(_program).save(data.skillProgress);
  }
}
