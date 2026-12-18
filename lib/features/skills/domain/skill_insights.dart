import 'dart:math' as math;

import '../../../core/utils/date_utils.dart';
import '../../program/domain/program.dart';
import '../../records/domain/records.dart';
import '../../stats/domain/stats.dart';
import '../../today/domain/day_log.dart';
import 'skill_guides.dart';
import 'skill_progress.dart';

/// Préparation (0..1) à la figure finale : étapes déjà validées + part de
/// l'étape en cours, estimée avec le volume des 7 derniers jours sur les
/// exercices de progression (50 % de la cible hebdomadaire = étape prête).
double skillReadiness(
  Skill skill,
  SkillProgress progress,
  Map<String, DayLog> days,
  DateTime today,
) {
  if (skill.steps.isEmpty) return 0;
  final idx = progress.currentIndex(skill);
  if (idx >= skill.steps.length) return 1;
  final exos = skill.exercises.where((e) => e.isProgression).toList();
  final used = exos.isEmpty ? skill.exercises : exos;
  final weeklyGoal = used.fold<int>(0, (a, e) => a + e.dailyTarget) * 7 * 0.5;
  var reps = 0;
  for (var d = 0; d < 7; d++) {
    final log = days[dayKey(addDays(today, -d))];
    if (log == null) continue;
    for (final e in used) {
      reps += log.repsOf(e.id);
    }
  }
  final stepShare = weeklyGoal <= 0 ? 0.0 : math.min(1.0, reps / weeklyGoal);
  return ((idx + stepShare) / skill.steps.length).clamp(0.0, 1.0);
}

/// Surcharge progressive : volume de la semaine vs moyenne des 4 semaines
/// précédentes, et défi de la semaine (moyenne + 5 %).
class Overload {
  const Overload({
    required this.thisWeek,
    required this.average,
    required this.challenge,
  });

  final int thisWeek;

  /// Moyenne des 4 semaines précédentes (0 : pas assez d'historique).
  final double average;

  /// Volume visé cette semaine (null sans historique).
  final int? challenge;

  /// Variation de la semaine en cours (cumul) vs la moyenne, en %.
  double? get change =>
      average <= 0 ? null : (thisWeek - average) / average * 100;

  double get challengeRatio =>
      challenge == null || challenge! <= 0 ? 0 : thisWeek / challenge!;
}

Overload overloadOf(Map<String, DayLog> days, Program program, DateTime today) {
  final totals = weeklyTotals(days, program, today, weeks: 5);
  final prev = totals.sublist(0, 4);
  final avg = prev.fold<int>(0, (a, b) => a + b) / prev.length;
  return Overload(
    thisWeek: totals.last,
    average: avg,
    challenge: avg <= 0 ? null : (avg * 1.05).ceil(),
  );
}

/// Un record « à portée » : il reste peu de reps pour le battre aujourd'hui.
class PrNear {
  const PrNear({
    required this.exercise,
    required this.best,
    required this.today,
  });
  final Exercise exercise;
  final int best;
  final int today;
  int get remaining => best - today + 1;
}

List<PrNear> prNearToday(Program program, DayLog log, RecordBaseline base) {
  final out = <PrNear>[];
  for (final e in program.allExercises) {
    final best = base.reps[e.id] ?? 0;
    final done = log.repsOf(e.id);
    if (best > 0 && done > 0 && done <= best && done >= best * 0.6) {
      out.add(PrNear(exercise: e, best: best, today: done));
    }
  }
  out.sort((a, b) => a.remaining.compareTo(b.remaining));
  return out;
}

/// Focus technique du jour (Débutant) : un repère de l'étape en cours.
class TechniqueFocus {
  const TechniqueFocus({
    required this.skill,
    required this.step,
    required this.guide,
    required this.cue,
  });
  final Skill skill;
  final ProgressionStep step;
  final StepGuide guide;
  final String cue;
}

TechniqueFocus? techniqueFocus(
  Program program,
  SkillProgress progress,
  String goalSkillId,
  DateTime today,
) {
  final open = program.skills
      .where((s) => s.steps.isNotEmpty && !progress.isMastered(s))
      .toList();
  if (open.isEmpty) return null;
  final skill =
      open.where((s) => s.id == goalSkillId).firstOrNull ?? open.first;
  final step = skill.steps[progress.currentIndex(skill)];
  final guide = guideFor(step);
  // Un repère différent chaque jour, qui tourne sur les 3 points de la forme.
  final cue = guide.cues[(today.weekday + today.day) % guide.cues.length];
  return TechniqueFocus(skill: skill, step: step, guide: guide, cue: cue);
}

/// Échauffement articulaire rapide avant la séance.
class WarmupItem {
  const WarmupItem(this.id, this.label, this.detail);
  final String id;
  final String label;
  final String detail;
}

const kWarmup = [
  WarmupItem('wrist-circles', 'Cercles de poignets', '10 dans chaque sens'),
  WarmupItem(
    'wrist-ext',
    'Flexions / extensions de poignets',
    '10 mains à plat',
  ),
  WarmupItem('shoulder-circles', 'Cercles d\'épaules', '10 grands cercles'),
  WarmupItem('scap-hang', 'Suspension active', '2 × 15 s, épaules actives'),
  WarmupItem('cat-cow', 'Chat / vache', '8 allers-retours, dos mobile'),
];
