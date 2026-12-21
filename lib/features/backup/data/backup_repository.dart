import 'package:hive/hive.dart';

import '../../../core/storage/profile_kv.dart';
import '../../equipment/data/equipment_repository.dart';
import '../../program/data/program_mode_repository.dart';
import '../../program/data/program_repository.dart';
import '../../program/domain/program.dart';
import '../../skills/data/skill_progress_repository.dart';
import '../../today/data/day_repository.dart';
import '../domain/backup.dart';

class BackupRepository {
  BackupRepository({
    required Box<String> daysBox,
    required Box<String> programBox,
    this.prefix = '',
  }) : _days = daysBox,
       _program = programBox;

  /// Préfixe du profil : une sauvegarde ne concerne que CE profil.
  final String prefix;

  final Box<String> _days;
  final Box<String> _program;

  EquipmentRepository get _equipment =>
      EquipmentRepository(HiveProfileKv(_program, prefix: prefix));

  ProgramModeRepository get _modes =>
      ProgramModeRepository(HiveProfileKv(_program, prefix: prefix));

  BackupData export() {
    final repo = DayRepository(_days, prefix: prefix);
    final logs = repo.loadAll().values.toList();
    final Program program = ProgramRepository(_program, prefix: prefix).load();
    return BackupData(
      program: program,
      days: logs,
      skillProgress: SkillProgressRepository(_program, prefix: prefix).load(),
      equipment: _equipment.load(),
      programMode: _modes.load(),
    );
  }

  /// Remplace les données par celles de la sauvegarde (déjà validée par
  /// [BackupData.parse]). Les nouvelles données sont préparées en mémoire,
  /// puis écrites en une seule opération.
  Future<void> replaceWith(BackupData data) async {
    final entries = {
      for (final d in data.days)
        DayRepository.keyFor(d.date, prefix: prefix): DayRepository.encode(d),
    };
    final dayPrefix = '${prefix}day:';
    // 1. Les nouvelles journées sont écrites d'abord (une seule opération) ;
    // 2. puis seules les journées absentes de la sauvegarde sont retirées.
    // Une interruption ne laisse donc jamais le profil vide.
    await _days.putAll(entries);
    await _days.deleteAll(
      _days.keys.cast<String>().where(
        (k) => k.startsWith(dayPrefix) && !entries.containsKey(k),
      ),
    );
    await ProgramRepository(_program, prefix: prefix).save(data.program);
    await SkillProgressRepository(
      _program,
      prefix: prefix,
    ).save(data.skillProgress);
    // Matériel : seulement si la sauvegarde en contient un (les anciennes
    // sauvegardes laissent la configuration actuelle intacte).
    final equipment = data.equipment;
    if (equipment != null) await _equipment.save(equipment);
    final mode = data.programMode;
    if (mode != null) await _modes.save(mode);
  }
}
