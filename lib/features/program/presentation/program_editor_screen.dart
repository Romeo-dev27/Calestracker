import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/ui.dart';
import '../../profile/domain/program_templates.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../today/presentation/today_providers.dart';
import '../domain/program.dart';
import '../domain/program_mode.dart';
import 'program_mode_providers.dart';
import 'week_editor.dart';

/// Ouvre l'éditeur de programme en plein écran.
void openProgramEditor(BuildContext context) {
  Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute<void>(builder: (_) => const ProgramEditorScreen()));
}

String newProgramId(String prefix) =>
    '$prefix${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

List<T> moveItem<T>(List<T> list, int from, int delta) {
  final to = from + delta;
  if (to < 0 || to >= list.length) return list;
  final out = [...list];
  out.insert(to, out.removeAt(from));
  return out;
}

/// Éditeur du programme : figures, exercices, objectifs, discipline.
/// Chaque changement est enregistré tout de suite (aucun bouton « Sauver »).
class ProgramEditorScreen extends ConsumerWidget {
  const ProgramEditorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final mode = ref.watch(programModeProvider);
    final core = ref.watch(programProvider);
    final structured = mode == ProgramMode.structured;
    Future<void> save(Program next) =>
        ref.read(programProvider.notifier).save(next);
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: Backdrop()),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Retour',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(LucideIcons.arrowLeft),
                        ),
                        Expanded(
                          child: Text(
                            'PROGRAMME',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                        ),
                        Pill(
                          mode.label,
                          key: const Key('editor-mode'),
                          color: p.accentText,
                        ),
                        const SizedBox(width: 8),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                      child: Text(
                        structured
                            ? 'Plan structuré : règle chaque jour de la semaine '
                                  '(thème, repos, exercices). Les jours déjà '
                                  'enregistrés ne sont jamais effacés.'
                            : 'Hybride : tous tes blocs, fondations comprises, '
                                  'chaque jour. Les jours déjà enregistrés ne '
                                  'sont jamais effacés.',
                        style: TextStyle(color: p.muted),
                      ),
                    ),
                    if (structured)
                      WeekEditor(core: core, onSave: save)
                    else
                      _HybridEditor(core: core, onSave: save),
                    const SizedBox(height: 24),
                    _DisciplineEditor(
                      items: core.discipline,
                      onChanged: (d) => save(core.copyWith(discipline: d)),
                    ),
                    const SizedBox(height: 24),
                    TextButton.icon(
                      key: const Key('reset-program'),
                      onPressed: () => _reset(context, ref),
                      icon: const Icon(LucideIcons.rotateCcw, size: 16),
                      label: const Text('Revenir au programme de mon niveau'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _reset(BuildContext context, WidgetRef ref) async {
    final profile = ref.read(activeProfileProvider);
    if (profile == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Réinitialiser le programme ?'),
        content: Text(
          'Le programme (et le plan de la semaine) repartira du modèle '
          '« ${profile.level.label} ». Tes jours déjà enregistrés sont conservés.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Réinitialiser'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref
          .read(programProvider.notifier)
          .save(ProgramTemplates.build(profile.level, profile.goal));
    }
  }
}

/// Éditeur du mode Hybride : tous les blocs actifs (fondations comprises).
/// Dès la première modification, le programme enregistré devient la seule
/// source de vérité (rien n'est réajouté, rien n'est perdu).
class _HybridEditor extends StatelessWidget {
  const _HybridEditor({required this.core, required this.onSave});

  final Program core;
  final Future<void> Function(Program) onSave;

  @override
  Widget build(BuildContext context) {
    final view = ProgramPlan.hybrid(core);
    final skills = view.skills;
    Future<void> saveSkills(List<Skill> next) =>
        onSave(view.copyWith(skills: next, foundationsManaged: true));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < skills.length; i++)
          _SkillEditor(
            key: ValueKey(skills[i].id),
            skill: skills[i],
            canUp: i > 0,
            canDown: i < skills.length - 1,
            onChanged: (s) => saveSkills([
              for (var k = 0; k < skills.length; k++) k == i ? s : skills[k],
            ]),
            onMove: (d) => saveSkills(moveItem(skills, i, d)),
            onDelete: () => saveSkills([
              for (var k = 0; k < skills.length; k++)
                if (k != i) skills[k],
            ]),
          ),
        OutlinedButton.icon(
          key: const Key('add-skill'),
          onPressed: () => saveSkills([
            ...skills,
            Skill(
              id: newProgramId('s'),
              name: 'Nouvelle figure',
              exercises: [
                Exercise(
                  id: newProgramId('e'),
                  name: 'Nouvel exercice',
                  dailyTarget: 20,
                ),
              ],
            ),
          ]),
          icon: const Icon(LucideIcons.plus, size: 18),
          label: const Text('Ajouter une figure'),
        ),
      ],
    );
  }
}

class _SkillEditor extends StatelessWidget {
  const _SkillEditor({
    super.key,
    required this.skill,
    required this.canUp,
    required this.canDown,
    required this.onChanged,
    required this.onMove,
    required this.onDelete,
  });

  final Skill skill;
  final bool canUp;
  final bool canDown;
  final ValueChanged<Skill> onChanged;
  final ValueChanged<int> onMove;
  final VoidCallback onDelete;

  Skill _copy({
    String? name,
    List<Exercise>? exercises,
    List<ProgressionStep>? steps,
  }) => Skill(
    id: skill.id,
    name: name ?? skill.name,
    exercises: exercises ?? skill.exercises,
    steps: steps ?? skill.steps,
  );

  @override
  Widget build(BuildContext context) {
    final style = SkillStyle.of(skill.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 5,
                  height: 36,
                  decoration: BoxDecoration(
                    color: style.color,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ProgramTextCell(
                    fieldKey: Key('skill-name-${skill.id}'),
                    value: skill.name,
                    hint: 'Nom de la figure',
                    bold: true,
                    onChanged: (v) =>
                        onChanged(_copy(name: v.trim().isEmpty ? 'Figure' : v)),
                  ),
                ),
                ProgramArrows(canUp: canUp, canDown: canDown, onMove: onMove),
                IconButton(
                  tooltip: 'Supprimer la figure',
                  onPressed: onDelete,
                  icon: Icon(
                    LucideIcons.trash2,
                    size: 18,
                    color: context.pal.danger,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (var i = 0; i < skill.exercises.length; i++)
              ExerciseEditor(
                key: ValueKey(skill.exercises[i].id),
                exercise: skill.exercises[i],
                canUp: i > 0,
                canDown: i < skill.exercises.length - 1,
                onChanged: (e) => onChanged(
                  _copy(
                    exercises: [
                      for (var k = 0; k < skill.exercises.length; k++)
                        k == i ? e : skill.exercises[k],
                    ],
                  ),
                ),
                onMove: (d) => onChanged(
                  _copy(exercises: moveItem(skill.exercises, i, d)),
                ),
                onDelete: () => onChanged(
                  _copy(
                    exercises: [
                      for (var k = 0; k < skill.exercises.length; k++)
                        if (k != i) skill.exercises[k],
                    ],
                  ),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: Key('add-exercise-${skill.id}'),
                onPressed: () => onChanged(
                  _copy(
                    exercises: [
                      ...skill.exercises,
                      Exercise(
                        id: newProgramId('e'),
                        name: 'Nouvel exercice',
                        dailyTarget: 20,
                      ),
                    ],
                  ),
                ),
                icon: const Icon(LucideIcons.plus, size: 16),
                label: const Text('Exercice'),
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 4, 0, 2),
              child: Text(
                'ÉTAPES DE PROGRESSION',
                style: displayStyle(
                  17,
                  color: context.pal.muted,
                  letterSpacing: 1,
                ),
              ),
            ),
            for (var i = 0; i < skill.steps.length; i++)
              _StepEditor(
                key: ValueKey(skill.steps[i].id),
                step: skill.steps[i],
                canUp: i > 0,
                canDown: i < skill.steps.length - 1,
                onChanged: (s) => onChanged(
                  _copy(
                    steps: [
                      for (var k = 0; k < skill.steps.length; k++)
                        k == i ? s : skill.steps[k],
                    ],
                  ),
                ),
                onMove: (d) =>
                    onChanged(_copy(steps: moveItem(skill.steps, i, d))),
                onDelete: () => onChanged(
                  _copy(
                    steps: [
                      for (var k = 0; k < skill.steps.length; k++)
                        if (k != i) skill.steps[k],
                    ],
                  ),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: Key('add-step-${skill.id}'),
                onPressed: () => onChanged(
                  _copy(
                    steps: [
                      ...skill.steps,
                      ProgressionStep(
                        id: newProgramId('st'),
                        name: 'Nouvelle étape',
                        prerequisite: '',
                      ),
                    ],
                  ),
                ),
                icon: const Icon(LucideIcons.plus, size: 16),
                label: const Text('Étape'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepEditor extends StatelessWidget {
  const _StepEditor({
    super.key,
    required this.step,
    required this.canUp,
    required this.canDown,
    required this.onChanged,
    required this.onMove,
    required this.onDelete,
  });

  final ProgressionStep step;
  final bool canUp;
  final bool canDown;
  final ValueChanged<ProgressionStep> onChanged;
  final ValueChanged<int> onMove;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProgramTextCell(
                  fieldKey: Key('step-name-${step.id}'),
                  value: step.name,
                  hint: 'Nom de l\'étape',
                  onChanged: (v) => onChanged(
                    ProgressionStep(
                      id: step.id,
                      name: v.trim().isEmpty ? 'Étape' : v,
                      prerequisite: step.prerequisite,
                    ),
                  ),
                ),
                ProgramTextCell(
                  fieldKey: Key('step-req-${step.id}'),
                  value: step.prerequisite,
                  hint: 'Critère pour valider (ex. 10 s en tuck)',
                  onChanged: (v) => onChanged(
                    ProgressionStep(
                      id: step.id,
                      name: step.name,
                      prerequisite: v,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ProgramArrows(canUp: canUp, canDown: canDown, onMove: onMove),
          IconButton(
            tooltip: 'Supprimer l\'étape',
            onPressed: onDelete,
            icon: Icon(LucideIcons.x, size: 18, color: p.muted),
          ),
        ],
      ),
    );
  }
}

class ExerciseEditor extends StatelessWidget {
  const ExerciseEditor({
    super.key,
    required this.exercise,
    required this.canUp,
    required this.canDown,
    required this.onChanged,
    required this.onMove,
    required this.onDelete,
    this.trailing,
  });

  /// Action supplémentaire avant la suppression (ex. déplacer vers un jour).
  final Widget? trailing;
  final Exercise exercise;
  final bool canUp;
  final bool canDown;
  final ValueChanged<Exercise> onChanged;
  final ValueChanged<int> onMove;
  final VoidCallback onDelete;

  Exercise _copy({String? name, int? target, bool? progression}) => Exercise(
    id: exercise.id,
    name: name ?? exercise.name,
    dailyTarget: target ?? exercise.dailyTarget,
    isProgression: progression ?? exercise.isProgression,
  );

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: p.surfaceHigh,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: ProgramTextCell(
                  fieldKey: Key('ex-name-${exercise.id}'),
                  value: exercise.name,
                  hint: 'Nom de l\'exercice',
                  onChanged: (v) =>
                      onChanged(_copy(name: v.trim().isEmpty ? 'Exercice' : v)),
                ),
              ),
              ProgramArrows(canUp: canUp, canDown: canDown, onMove: onMove),
              ?trailing,
              IconButton(
                tooltip: 'Supprimer l\'exercice',
                onPressed: onDelete,
                icon: Icon(LucideIcons.x, size: 18, color: p.muted),
              ),
            ],
          ),
          Row(
            children: [
              Text(
                'Objectif / jour',
                style: TextStyle(color: p.muted, fontSize: 12),
              ),
              const Spacer(),
              _Stepper(
                value: exercise.dailyTarget,
                keyPrefix: 'ex-${exercise.id}',
                onChanged: (v) => onChanged(_copy(target: v)),
              ),
            ],
          ),
          Row(
            children: [
              Text(
                'Exercice de progression',
                style: TextStyle(color: p.muted, fontSize: 12),
              ),
              const Spacer(),
              Switch(
                value: exercise.isProgression,
                onChanged: (v) => onChanged(_copy(progression: v)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.value,
    required this.keyPrefix,
    required this.onChanged,
  });

  final int value;
  final String keyPrefix;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget btn(String key, IconData icon, int delta) => SizedBox(
      width: 36,
      height: 36,
      child: IconButton(
        key: Key('$keyPrefix-$key'),
        padding: EdgeInsets.zero,
        onPressed: () => onChanged((value + delta).clamp(1, 999)),
        icon: Icon(icon, size: 16, color: p.text),
      ),
    );
    return Row(
      children: [
        btn('minus', LucideIcons.minus, -1),
        SizedBox(
          width: 40,
          child: Text(
            '$value',
            key: Key('$keyPrefix-value'),
            textAlign: TextAlign.center,
            style: displayStyle(24, color: p.text),
          ),
        ),
        btn('plus', LucideIcons.plus, 1),
        btn('plus5', LucideIcons.chevronsRight, 5),
      ],
    );
  }
}

class ProgramArrows extends StatelessWidget {
  const ProgramArrows({
    super.key,
    required this.canUp,
    required this.canDown,
    required this.onMove,
  });

  final bool canUp;
  final bool canDown;
  final ValueChanged<int> onMove;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Monter',
          visualDensity: VisualDensity.compact,
          onPressed: canUp ? () => onMove(-1) : null,
          icon: Icon(LucideIcons.chevronUp, size: 18, color: p.muted),
        ),
        IconButton(
          tooltip: 'Descendre',
          visualDensity: VisualDensity.compact,
          onPressed: canDown ? () => onMove(1) : null,
          icon: Icon(LucideIcons.chevronDown, size: 18, color: p.muted),
        ),
      ],
    );
  }
}

/// Champ texte à contrôleur interne : garde le curseur pendant la frappe.
class ProgramTextCell extends StatefulWidget {
  const ProgramTextCell({
    super.key,
    required this.fieldKey,
    required this.value,
    required this.hint,
    required this.onChanged,
    this.bold = false,
  });

  final Key fieldKey;
  final String value;
  final String hint;
  final bool bold;
  final ValueChanged<String> onChanged;

  @override
  State<ProgramTextCell> createState() => _ProgramTextCellState();
}

class _ProgramTextCellState extends State<ProgramTextCell> {
  late final _c = TextEditingController(text: widget.value);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: widget.fieldKey,
      controller: _c,
      maxLength: 40,
      onChanged: widget.onChanged,
      style: TextStyle(
        fontWeight: widget.bold ? FontWeight.w800 : FontWeight.w600,
        fontSize: widget.bold ? 17 : 15,
      ),
      decoration: InputDecoration(
        hintText: widget.hint,
        counterText: '',
        border: InputBorder.none,
        isDense: true,
      ),
    );
  }
}

class _DisciplineEditor extends StatelessWidget {
  const _DisciplineEditor({required this.items, required this.onChanged});

  final List<DisciplineItem> items;
  final ValueChanged<List<DisciplineItem>> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'HABITUDES DE DISCIPLINE',
            style: displayStyle(22, color: context.pal.text, letterSpacing: 1),
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < items.length; i++)
            Row(
              key: ValueKey(items[i].id),
              children: [
                Expanded(
                  child: ProgramTextCell(
                    fieldKey: Key('disc-${items[i].id}'),
                    value: items[i].label,
                    hint: 'Habitude',
                    onChanged: (v) => onChanged([
                      for (var k = 0; k < items.length; k++)
                        k == i
                            ? DisciplineItem(
                                id: items[i].id,
                                label: v.trim().isEmpty ? 'Habitude' : v,
                              )
                            : items[k],
                    ]),
                  ),
                ),
                ProgramArrows(
                  canUp: i > 0,
                  canDown: i < items.length - 1,
                  onMove: (d) => onChanged(moveItem(items, i, d)),
                ),
                IconButton(
                  tooltip: 'Supprimer',
                  onPressed: () => onChanged([
                    for (var k = 0; k < items.length; k++)
                      if (k != i) items[k],
                  ]),
                  icon: Icon(LucideIcons.x, size: 18, color: context.pal.muted),
                ),
              ],
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('add-discipline'),
              onPressed: () => onChanged([
                ...items,
                DisciplineItem(
                  id: newProgramId('d'),
                  label: 'Nouvelle habitude',
                ),
              ]),
              icon: const Icon(LucideIcons.plus, size: 16),
              label: const Text('Habitude'),
            ),
          ),
        ],
      ),
    );
  }
}
