import '../../../core/security/sanitize.dart';
import '../../equipment/domain/equipment.dart';
import '../../equipment/domain/exercise_substitutions.dart';
import '../../program/domain/program.dart';
import '../../program/domain/program_mode.dart';
import '../../skills/domain/skill_progress.dart';
import '../../today/domain/day_log.dart';

/// Validation stricte d'une sauvegarde importée : schéma, types, bornes,
/// tailles. Tout est vérifié en mémoire AVANT la moindre écriture ; la
/// moindre anomalie lève une [FormatException] au message lisible.
abstract final class BackupLimits {
  /// Taille maximale du fichier (octets / caractères).
  static const int maxBytes = 5 * 1024 * 1024;
  static const int maxDays = 6000;
  static const int maxSkills = 30;
  static const int maxExercisesPerSkill = 30;
  static const int maxStepsPerSkill = 40;
  static const int maxDiscipline = 30;
  static const int maxEntriesPerDay = 200;
  static const int maxEquipmentChoices = 200;
  static const int maxDailyTarget = 10000;

  /// Même plafond que [DayLog.addReps].
  static const int maxReps = 9999;
  static const int maxHoldSeconds = 3600;
  static const int maxNameLength = 80;
  static const int maxTextLength = 240;
  static const int minYear = 2000;
  static const int maxYear = 2100;
}

final _idRe = RegExp(r'^[A-Za-z0-9_-]{1,64}$');
final _dateRe = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

Never _fail(String msg) => throw FormatException(msg);

Map<String, Object?> _map(Object? v, String where) {
  if (v is! Map) _fail('$where : objet attendu.');
  for (final k in v.keys) {
    if (k is! String) _fail('$where : clé invalide.');
  }
  return v.cast<String, Object?>();
}

List<Object?> _list(Object? v, String where, int max) {
  if (v is! List) _fail('$where : liste attendue.');
  if (v.length > max) _fail('$where : trop d\'éléments (max $max).');
  return v;
}

String _id(Object? v, String where) {
  if (v is! String || !_idRe.hasMatch(v)) {
    _fail('$where : identifiant invalide.');
  }
  return v;
}

String _text(
  Object? v,
  String where, {
  required int max,
  bool allowEmpty = false,
}) {
  if (v is! String) _fail('$where : texte attendu.');
  final s = sanitizeText(v, maxLength: max);
  if (s.isEmpty && !allowEmpty) _fail('$where : texte vide.');
  return s;
}

/// Entier borné. Les nombres décimaux « entiers » (12.0) sont acceptés, pas
/// les autres (12.5), ni NaN / infini, ni les valeurs hors bornes.
int _int(Object? v, String where, {required int min, required int max}) {
  if (v is! num || v.isNaN || v.isInfinite || v != v.roundToDouble()) {
    _fail('$where : nombre entier attendu.');
  }
  final i = v.toInt();
  if (i < min || i > max) _fail('$where : valeur hors limites ($min à $max).');
  return i;
}

bool _bool(Object? v, String where, {bool fallback = false}) {
  if (v == null) return fallback;
  if (v is! bool) _fail('$where : booléen attendu.');
  return v;
}

/// Date « AAAA-MM-JJ » réelle (pas de 2027-02-31) dans des bornes sensées.
String validDate(Object? v, String where) {
  if (v is! String) _fail('$where : date attendue.');
  final m = _dateRe.firstMatch(v);
  if (m == null) _fail('Date invalide dans la sauvegarde : "$v".');
  final y = int.parse(m.group(1)!);
  final mo = int.parse(m.group(2)!);
  final d = int.parse(m.group(3)!);
  final dt = DateTime(y, mo, d);
  if (y < BackupLimits.minYear ||
      y > BackupLimits.maxYear ||
      dt.year != y ||
      dt.month != mo ||
      dt.day != d) {
    _fail('Date invalide dans la sauvegarde : "$v".');
  }
  return v;
}

Program validateProgram(Object? raw) {
  final j = _map(raw, 'Programme');
  final skillsRaw = _list(j['skills'], 'Programme', BackupLimits.maxSkills);
  final seenEx = <String>{};
  final skills = <Skill>[];
  for (final (i, s) in skillsRaw.indexed) {
    final sm = _map(s, 'Figure ${i + 1}');
    final id = _id(sm['id'], 'Figure ${i + 1}');
    final exercises = <Exercise>[];
    for (final e in _list(
      sm['exercises'],
      'Exercices de $id',
      BackupLimits.maxExercisesPerSkill,
    )) {
      final em = _map(e, 'Exercice');
      final eid = _id(em['id'], 'Exercice');
      if (!seenEx.add(eid)) _fail('Exercice en double : $eid.');
      exercises.add(
        Exercise(
          id: eid,
          name: _text(
            em['name'],
            'Exercice $eid',
            max: BackupLimits.maxNameLength,
          ),
          dailyTarget: _int(
            em['dailyTarget'],
            'Objectif de $eid',
            min: 1,
            max: BackupLimits.maxDailyTarget,
          ),
          isProgression: _bool(em['isProgression'], 'Exercice $eid'),
        ),
      );
    }
    final List<ProgressionStep> steps;
    if (sm['steps'] == null) {
      steps = Program.defaultStepsFor(id);
    } else {
      steps = [
        for (final st in _list(
          sm['steps'],
          'Étapes de $id',
          BackupLimits.maxStepsPerSkill,
        ))
          () {
            final stm = _map(st, 'Étape');
            final sid = _id(stm['id'], 'Étape');
            return ProgressionStep(
              id: sid,
              name: _text(
                stm['name'],
                'Étape $sid',
                max: BackupLimits.maxNameLength,
              ),
              prerequisite: stm['prerequisite'] == null
                  ? ''
                  : _text(
                      stm['prerequisite'],
                      'Étape $sid',
                      max: BackupLimits.maxTextLength,
                      allowEmpty: true,
                    ),
            );
          }(),
      ];
    }
    skills.add(
      Skill(
        id: id,
        name: _text(sm['name'], 'Figure $id', max: BackupLimits.maxNameLength),
        exercises: exercises,
        steps: steps,
      ),
    );
  }
  final discipline = [
    for (final d in _list(
      j['discipline'],
      'Discipline',
      BackupLimits.maxDiscipline,
    ))
      () {
        final dm = _map(d, 'Habitude');
        final did = _id(dm['id'], 'Habitude');
        return DisciplineItem(
          id: did,
          label: _text(
            dm['label'],
            'Habitude $did',
            max: BackupLimits.maxTextLength,
          ),
        );
      }(),
  ];
  return Program(
    skills: skills,
    discipline: discipline,
    week: _validateWeek(j['week']),
    foundationsManaged: j['foundationsManaged'] == true,
  );
}

WeekPlan? _validateWeek(Object? raw) {
  if (raw == null) return null;
  final m = _map(raw, 'Plan de la semaine');
  final days = <int, SplitDay>{};
  for (var d = 1; d <= 7; d++) {
    final where = 'Plan, jour $d';
    final dm = _map(m['$d'], where);
    final ids = _list(dm['ids'], where, BackupLimits.maxExercisesPerSkill * 4);
    final hint = dm['hint'];
    days[d] = SplitDay(
      _text(dm['title'], where, max: BackupLimits.maxNameLength),
      [for (final id in ids) _id(id, where)],
      restHint: hint == null
          ? null
          : _text(
              hint,
              where,
              max: BackupLimits.maxTextLength,
              allowEmpty: true,
            ),
      rest: dm['rest'] == true,
    );
  }
  return WeekPlan(days);
}

Map<String, int> _counters(Object? raw, String where, int max) {
  if (raw == null) return const {};
  final m = _map(raw, where);
  if (m.length > BackupLimits.maxEntriesPerDay) {
    _fail('$where : trop d\'entrées.');
  }
  return {
    for (final e in m.entries)
      _id(e.key, where): _int(e.value, '$where (${e.key})', min: 0, max: max),
  };
}

DayLog validateDay(Object? raw) {
  final j = _map(raw, 'Jour');
  final date = validDate(j['date'], 'Jour');
  final discipline = j['discipline'] == null
      ? const <String>[]
      : _list(
          j['discipline'],
          'Discipline du $date',
          BackupLimits.maxEntriesPerDay,
        );
  return DayLog(
    date: date,
    reps: _counters(j['reps'], 'Reps du $date', BackupLimits.maxReps),
    discipline: {for (final d in discipline) _id(d, 'Discipline du $date')},
    holds: _counters(j['holds'], 'Holds du $date', BackupLimits.maxHoldSeconds),
    mode: ProgramMode.tryParse(j['mode']),
  );
}

SkillProgress validateSkillProgress(Object? raw) {
  if (raw == null) return const SkillProgress();
  final m = _map(raw, 'Progression');
  if (m.length > BackupLimits.maxSkills * BackupLimits.maxStepsPerSkill) {
    _fail('Progression : trop d\'entrées.');
  }
  return SkillProgress({
    for (final e in m.entries)
      _id(e.key, 'Progression'): validDate(e.value, 'Progression'),
  });
}

GearSetup _validateSetup(Object? raw, String where) {
  final m = _map(raw, where);
  final ids = _list(m['gear'], where, Gear.values.length);
  final gear = <Gear>{};
  for (final id in ids) {
    final g = Gear.byId(id);
    if (g == null) _fail('$where : équipement inconnu.');
    gear.add(g);
  }
  final band = m['band'];
  if (band != null &&
      BandLevel.values.where((b) => b.id == band).firstOrNull == null) {
    _fail('$where : résistance d\'élastique inconnue.');
  }
  return GearSetup(gear: gear, bandLevel: BandLevel.parse(band));
}

/// Matériel (Maison / Parc + variantes choisies). Absent des sauvegardes
/// plus anciennes : null (la configuration actuelle du profil est conservée).
EquipmentConfig? validateEquipment(Object? raw) {
  if (raw == null) return null;
  final m = _map(raw, 'Matériel');
  final setups = _map(m['setups'], 'Matériel');
  final active = m['active'];
  if (active != SetupId.home && active != SetupId.park) {
    _fail('Matériel : configuration active inconnue.');
  }
  final choices = <String, String>{};
  if (m['choices'] != null) {
    final c = _map(m['choices'], 'Variantes');
    if (c.length > BackupLimits.maxEquipmentChoices) {
      _fail('Variantes : trop d\'entrées.');
    }
    for (final e in c.entries) {
      final key = _id(e.key, 'Variantes');
      final variant = _id(e.value, 'Variantes');
      if (!kVariants.containsKey(variant)) {
        _fail('Variantes : variante inconnue.');
      }
      choices[key] = variant;
    }
  }
  return EquipmentConfig(
    home: _validateSetup(setups[SetupId.home], 'Matériel Maison'),
    park: _validateSetup(setups[SetupId.park], 'Matériel Parc'),
    active: active as String,
    choices: choices,
  );
}
