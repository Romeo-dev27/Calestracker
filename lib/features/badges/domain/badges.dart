import '../../../core/utils/date_utils.dart';
import '../../profile/domain/profile.dart';
import '../../program/domain/program.dart';
import '../../stats/domain/stats.dart';
import '../../today/domain/day_log.dart';

/// Icône d'un badge (traduite en icône Lucide côté présentation : le domaine
/// reste pur Dart).
enum BadgeIcon {
  flame,
  star,
  dumbbell,
  timer,
  calendar,
  trophy,
  shield,
  target,
}

/// État d'un badge pour le profil actif : progression et déblocage.
class BadgeStatus {
  const BadgeStatus({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.current,
    required this.target,
  });

  final String id;
  final String title;
  final String description;
  final BadgeIcon icon;
  final int current;
  final int target;

  bool get earned => current >= target;
  double get ratio => target <= 0 ? 1 : (current / target).clamp(0.0, 1.0);
}

/// Seuils adaptés au niveau du profil (un débutant n'a pas les mêmes jalons).
class BadgeThresholds {
  const BadgeThresholds({
    required this.perfectDays,
    required this.pullups,
    required this.holdSeconds,
    required this.activeDaysInMonth,
    required this.monthlyChallenge,
  });

  final int perfectDays;
  final int pullups;
  final int holdSeconds;
  final int activeDaysInMonth;

  /// Jours validés à atteindre dans le mois (défi mensuel).
  final int monthlyChallenge;

  static BadgeThresholds of(Level level) => switch (level) {
    Level.beginner => const BadgeThresholds(
      perfectDays: 3,
      pullups: 250,
      holdSeconds: 15,
      activeDaysInMonth: 10,
      monthlyChallenge: 8,
    ),
    Level.intermediate => const BadgeThresholds(
      perfectDays: 5,
      pullups: 500,
      holdSeconds: 20,
      activeDaysInMonth: 15,
      monthlyChallenge: 12,
    ),
    Level.advanced => const BadgeThresholds(
      perfectDays: 7,
      pullups: 1000,
      holdSeconds: 30,
      activeDaysInMonth: 20,
      monthlyChallenge: 16,
    ),
  };
}

const _monthNames = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

String _fmt(int n) =>
    n >= 1000 ? '${n ~/ 1000} ${(n % 1000).toString().padLeft(3, '0')}' : '$n';

/// Défi du mois : valider un nombre de jours dans le mois calendaire.
class MonthlyChallenge {
  const MonthlyChallenge({
    required this.year,
    required this.month,
    required this.current,
    required this.target,
  });

  final int year;
  final int month;
  final int current;
  final int target;

  String get id => challengeId(year, month);
  String get title => 'Défi de ${_monthNames[month - 1]}';
  String get description => 'Valide $target jours dans le mois';
  bool get done => current >= target;
  double get ratio => (current / target).clamp(0.0, 1.0);

  static String challengeId(int year, int month) =>
      'challenge-$year-${month.toString().padLeft(2, '0')}';
}

/// Titre lisible d'un badge débloqué, y compris un défi mensuel passé.
String? titleOfChallenge(String id) {
  final m = RegExp(r'^challenge-(\d{4})-(\d{2})$').firstMatch(id);
  if (m == null) return null;
  final month = int.parse(m.group(2)!);
  if (month < 1 || month > 12) return null;
  return 'Défi ${_monthNames[month - 1]} ${m.group(1)}';
}

/// Exercices comptés comme « pull-ups » (tractions de base, hors négatives).
bool _isPullup(Exercise e) {
  if (e.id == 'pullups') return true;
  final n = e.name.toLowerCase();
  return !e.isProgression &&
      (n.contains('pull-up') || n.contains('pullup') || n.contains('traction'));
}

MonthlyChallenge monthlyChallengeOf(
  Map<String, DayLog> days,
  Program p,
  Level level,
  DateTime month,
) {
  var validated = 0;
  for (final log in days.values) {
    final d = _tryDate(log.date);
    if (d == null || d.year != month.year || d.month != month.month) continue;
    if (isValidated(log, p)) validated++;
  }
  return MonthlyChallenge(
    year: month.year,
    month: month.month,
    current: validated,
    target: BadgeThresholds.of(level).monthlyChallenge,
  );
}

DateTime? _tryDate(String key) {
  try {
    return dateFromKey(key);
  } catch (_) {
    return null;
  }
}

/// Calcule tous les badges permanents du profil, à partir de son historique.
List<BadgeStatus> computeBadges(
  Map<String, DayLog> days,
  Program p,
  Level level,
) {
  final t = BadgeThresholds.of(level);
  final sorted = days.values.where((l) => _tryDate(l.date) != null).toList()
    ..sort((a, b) => a.date.compareTo(b.date));

  // Plus longue série de jours validés / de discipline complète.
  int longestRun(bool Function(DayLog) ok) {
    var best = 0;
    var run = 0;
    DateTime? prev;
    for (final log in sorted) {
      final d = dateFromKey(log.date);
      if (!ok(log)) {
        run = 0;
        prev = d;
        continue;
      }
      run = (prev != null && dayKey(addDays(prev, 1)) == log.date && run > 0)
          ? run + 1
          : 1;
      prev = d;
      if (run > best) best = run;
    }
    return best;
  }

  final perfectRun = longestRun((l) => isValidated(l, p));
  final disciplineRun = p.discipline.isEmpty
      ? 0
      : longestRun(
          (l) => p.discipline.every((d) => l.discipline.contains(d.id)),
        );

  // Semaine (lundi → dimanche) à 100 % : chaque jour complet, reps ET cases.
  var perfectWeekDays = 0;
  final weeks = <String, int>{};
  for (final log in sorted) {
    if (log.progress(p) < 0.999) continue;
    final k = dayKey(weekStart(dateFromKey(log.date)));
    weeks[k] = (weeks[k] ?? 0) + 1;
  }
  for (final n in weeks.values) {
    if (n > perfectWeekDays) perfectWeekDays = n;
  }

  // Volume de pull-ups cumulé.
  final pullIds = {
    for (final e in p.allExercises)
      if (_isPullup(e)) e.id,
  };
  var pullups = 0;
  for (final log in sorted) {
    for (final id in pullIds) {
      pullups += log.repsOf(id);
    }
  }

  // Meilleure tenue, tous types confondus.
  var bestHold = 0;
  for (final log in sorted) {
    for (final s in log.holds.values) {
      if (s > bestHold) bestHold = s;
    }
  }

  // Mois le plus actif (au moins une rep dans la journée).
  final active = <String, int>{};
  for (final log in sorted) {
    if (!log.reps.values.any((v) => v > 0)) continue;
    final k = log.date.substring(0, 7);
    active[k] = (active[k] ?? 0) + 1;
  }
  final bestMonth = active.values.fold<int>(0, (a, b) => a > b ? a : b);

  // Record personnel battu : un jour dépasse le meilleur des jours précédents.
  var prBeaten = 0;
  final bestReps = <String, int>{};
  final bestHolds = <String, int>{};
  for (final log in sorted) {
    for (final e in log.reps.entries) {
      final b = bestReps[e.key] ?? 0;
      if (b > 0 && e.value > b) prBeaten++;
      if (e.value > b) bestReps[e.key] = e.value;
    }
    for (final e in log.holds.entries) {
      final b = bestHolds[e.key] ?? 0;
      if (b > 0 && e.value > b) prBeaten++;
      if (e.value > b) bestHolds[e.key] = e.value;
    }
  }

  return [
    BadgeStatus(
      id: 'perfect-days',
      title: '${t.perfectDays} jours parfaits',
      description: '${t.perfectDays} jours validés d\'affilée',
      icon: BadgeIcon.flame,
      current: perfectRun,
      target: t.perfectDays,
    ),
    BadgeStatus(
      id: 'perfect-week',
      title: '100 % sur une semaine',
      description: 'Lundi → dimanche, reps et discipline complètes',
      icon: BadgeIcon.star,
      current: perfectWeekDays,
      target: 7,
    ),
    BadgeStatus(
      id: 'pullups-total',
      title: '${_fmt(t.pullups)} pull-ups cumulés',
      description: 'Volume total de tractions',
      icon: BadgeIcon.dumbbell,
      current: pullups,
      target: t.pullups,
    ),
    BadgeStatus(
      id: 'first-hold',
      title: 'Premier hold ${t.holdSeconds} s',
      description: 'Une tenue de ${t.holdSeconds} s chronométrée',
      icon: BadgeIcon.timer,
      current: bestHold,
      target: t.holdSeconds,
    ),
    BadgeStatus(
      id: 'active-month',
      title: '1er mois actif',
      description: '${t.activeDaysInMonth} jours d\'entraînement dans un mois',
      icon: BadgeIcon.calendar,
      current: bestMonth,
      target: t.activeDaysInMonth,
    ),
    BadgeStatus(
      id: 'pr-beaten',
      title: 'Record personnel battu',
      description: 'Dépasse ton meilleur jour sur un exercice',
      icon: BadgeIcon.trophy,
      current: prBeaten > 0 ? 1 : 0,
      target: 1,
    ),
    BadgeStatus(
      id: 'discipline-week',
      title: 'Discipline de fer',
      description: '7 jours de suite, toutes les habitudes cochées',
      icon: BadgeIcon.shield,
      current: disciplineRun,
      target: 7,
    ),
  ];
}

/// Ids de tout ce qui est acquis aujourd'hui : badges + défis mensuels réussis.
Set<String> earnedBadgeIds(Map<String, DayLog> days, Program p, Level level) {
  final ids = {
    for (final b in computeBadges(days, p, level))
      if (b.earned) b.id,
  };
  final months = <String>{
    for (final log in days.values)
      if (_tryDate(log.date) != null) log.date.substring(0, 7),
  };
  for (final m in months) {
    final d = dateFromKey('$m-01');
    final c = monthlyChallengeOf(days, p, level, d);
    if (c.done) ids.add(c.id);
  }
  return ids;
}

/// Titre d'un badge à partir de son id (badges permanents et défis).
String badgeTitle(String id, List<BadgeStatus> catalog) =>
    catalog.where((b) => b.id == id).map((b) => b.title).firstOrNull ??
    titleOfChallenge(id) ??
    id;
