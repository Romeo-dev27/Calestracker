import '../../program/domain/program.dart';
import '../../skills/domain/skill_guides.dart';
import 'profile.dart';

/// Construit le programme initial d'un nouveau profil à partir de son niveau
/// et de son objectif. « Avancé » = exactement le programme 2027 de référence.
abstract final class ProgramTemplates {
  static Program build(Level level, Goal goal) {
    final base = Program.defaults;
    final skills = [
      for (final s in base.skills)
        Skill(
          id: s.id,
          name: s.name,
          steps: [
            if (level == Level.beginner) ...?kBeginnerLeadSteps[s.id],
            ...s.steps,
          ],
          exercises: [
            for (final e in s.exercises)
              Exercise(
                id: e.id,
                name: e.name,
                dailyTarget: scaleTarget(e.dailyTarget, level.scale),
                isProgression: e.isProgression,
              ),
          ],
        ),
    ];
    // L'objectif choisi passe en tête de liste.
    skills.sort((a, b) {
      int rank(Skill s) => s.id == goal.skillId ? 0 : 1;
      return rank(a).compareTo(rank(b));
    });
    return Program(skills: skills, discipline: base.discipline);
  }

  /// Arrondit à un objectif « propre » (multiple de 5 au-delà de 10), au
  /// minimum 3.
  static int scaleTarget(int target, double scale) {
    final raw = target * scale;
    if (scale >= 1) return target;
    if (raw >= 15) return (raw / 5).round() * 5;
    return raw.round().clamp(3, 15);
  }
}
