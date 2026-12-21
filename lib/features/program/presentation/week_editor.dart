import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../domain/program.dart';
import '../domain/program_mode.dart';
import 'program_editor_screen.dart';

const _short = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
const _long = [
  'Lundi',
  'Mardi',
  'Mercredi',
  'Jeudi',
  'Vendredi',
  'Samedi',
  'Dimanche',
];

/// Éditeur du Plan structuré : 7 jours, chacun avec son thème, son repos et
/// ses exercices. Chaque changement est enregistré tout de suite dans le
/// programme du profil (le split reste propre à chaque profil).
class WeekEditor extends StatefulWidget {
  const WeekEditor({super.key, required this.core, required this.onSave});

  final Program core;
  final Future<void> Function(Program) onSave;

  @override
  State<WeekEditor> createState() => _WeekEditorState();
}

class _WeekEditorState extends State<WeekEditor> {
  late int _day = clock.now().weekday;

  WeekPlan get _week => widget.core.week ?? WeekPlan.defaults;

  Future<void> _saveWeek(WeekPlan week, {Program? core}) =>
      widget.onSave((core ?? widget.core).copyWith(week: week));

  Future<void> _saveDay(SplitDay day) => _saveWeek(_week.withDay(_day, day));

  Skill _withExercises(Skill s, List<Exercise> ex) =>
      Skill(id: s.id, name: s.name, steps: s.steps, exercises: ex);

  /// Ajoute [e] au bloc Fondations du programme (créé au besoin).
  Program _addToFoundations(Program core, Exercise e) {
    final has = core.skills.any((s) => s.id == FoundationIds.skill);
    return core.copyWith(
      skills: has
          ? [
              for (final s in core.skills)
                s.id == FoundationIds.skill
                    ? _withExercises(s, [...s.exercises, e])
                    : s,
            ]
          : [
              ...core.skills,
              Skill(
                id: FoundationIds.skill,
                name: 'Fondations',
                exercises: [e],
              ),
            ],
    );
  }

  /// Modifie un exercice : dans son bloc s'il existe, sinon (fondation pas
  /// encore au programme) il rejoint le bloc Fondations.
  Future<void> _editExercise(Exercise e) {
    final core = widget.core;
    if (!core.allExercises.any((x) => x.id == e.id)) {
      return widget.onSave(_addToFoundations(core, e));
    }
    return widget.onSave(
      core.copyWith(
        skills: [
          for (final s in core.skills)
            _withExercises(s, [
              for (final x in s.exercises) x.id == e.id ? e : x,
            ]),
        ],
      ),
    );
  }

  Future<void> _moveTo(String id, int target) {
    final from = _week.dayOf(_day);
    final to = _week.dayOf(target);
    return _saveWeek(
      _week
          .withDay(
            _day,
            from.copyWith(
              exerciseIds: [
                for (final x in from.exerciseIds)
                  if (x != id) x,
              ],
            ),
          )
          .withDay(
            target,
            to.copyWith(
              exerciseIds: [
                ...to.exerciseIds,
                if (!to.exerciseIds.contains(id)) id,
              ],
            ),
          ),
    );
  }

  Future<void> _add(List<Exercise> catalog, SplitDay day) async {
    final inDay = day.exerciseIds.toSet();
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                key: const Key('pick-new'),
                leading: const Icon(LucideIcons.plus),
                title: const Text('Créer un nouvel exercice'),
                onTap: () => Navigator.pop(ctx, '\u0000new'),
              ),
              for (final e in catalog)
                if (!inDay.contains(e.id))
                  ListTile(
                    key: Key('pick-${e.id}'),
                    title: Text(e.name),
                    subtitle: Text('Objectif ${e.dailyTarget} / jour'),
                    onTap: () => Navigator.pop(ctx, e.id),
                  ),
            ],
          ),
        ),
      ),
    );
    if (choice == null) return;
    if (choice == '\u0000new') {
      final e = Exercise(
        id: newProgramId('e'),
        name: 'Nouvel exercice',
        dailyTarget: 20,
      );
      await _saveWeek(
        _week.withDay(
          _day,
          day.copyWith(exerciseIds: [...day.exerciseIds, e.id]),
        ),
        core: _addToFoundations(widget.core, e),
      );
      return;
    }
    await _saveDay(day.copyWith(exerciseIds: [...day.exerciseIds, choice]));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final day = _week.dayOf(_day);
    final catalog = ProgramPlan.catalog(widget.core);
    final byId = {for (final e in catalog) e.id: e};
    final ids = [
      for (final id in day.exerciseIds)
        if (byId.containsKey(id)) id,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (var d = 1; d <= 7; d++) ...[
              if (d > 1) const SizedBox(width: 4),
              Expanded(
                child: _DayPill(
                  key: Key('week-day-$d'),
                  label: _short[d - 1],
                  selected: d == _day,
                  rest: _week.dayOf(d).isRest,
                  onTap: () => setState(() => _day = d),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _long[_day - 1].toUpperCase(),
                style: displayStyle(22, color: p.text, letterSpacing: 1),
              ),
              ProgramTextCell(
                key: ValueKey('title-$_day'),
                fieldKey: Key('day-title-$_day'),
                value: day.title,
                hint: 'Thème du jour (ex. Pull + Core)',
                bold: true,
                onChanged: (v) => _saveDay(
                  day.copyWith(title: v.trim().isEmpty ? 'Jour' : v),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Repos actif',
                      style: TextStyle(color: p.muted, fontSize: 13),
                    ),
                  ),
                  Switch(
                    key: const Key('day-rest'),
                    value: day.rest,
                    onChanged: (v) => _saveDay(day.copyWith(rest: v)),
                  ),
                ],
              ),
              if (day.rest)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4, right: 8),
                  child: Text(
                    'Jour de repos : aucun exercice demandé. Tes exercices '
                    'du jour sont gardés si tu repasses en entraînement.',
                    style: TextStyle(color: p.muted, fontSize: 13),
                  ),
                )
              else ...[
                for (var i = 0; i < ids.length; i++)
                  ExerciseEditor(
                    key: ValueKey('$_day-${ids[i]}'),
                    exercise: byId[ids[i]]!,
                    canUp: i > 0,
                    canDown: i < ids.length - 1,
                    onChanged: _editExercise,
                    onMove: (d) => _saveDay(
                      day.copyWith(exerciseIds: moveItem(ids, i, d)),
                    ),
                    onDelete: () => _saveDay(
                      day.copyWith(
                        exerciseIds: [
                          for (var k = 0; k < ids.length; k++)
                            if (k != i) ids[k],
                        ],
                      ),
                    ),
                    trailing: PopupMenuButton<int>(
                      key: Key('move-ex-${ids[i]}'),
                      tooltip: 'Déplacer vers un autre jour',
                      icon: Icon(
                        LucideIcons.arrowRightLeft,
                        size: 18,
                        color: p.muted,
                      ),
                      onSelected: (d) => _moveTo(ids[i], d),
                      itemBuilder: (_) => [
                        for (var d = 1; d <= 7; d++)
                          if (d != _day)
                            PopupMenuItem(
                              key: Key('move-to-$d'),
                              value: d,
                              child: Text(_long[d - 1]),
                            ),
                      ],
                    ),
                  ),
                if (ids.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8, right: 8),
                    child: Text(
                      'Aucun exercice : ajoute-en un, ou passe ce jour en repos.',
                      style: TextStyle(color: p.muted, fontSize: 13),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('add-day-exercise'),
                    onPressed: () => _add(catalog, day),
                    icon: const Icon(LucideIcons.plus, size: 16),
                    label: const Text('Exercice'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _DayPill extends StatelessWidget {
  const _DayPill({
    super.key,
    required this.label,
    required this.selected,
    required this.rest,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool rest;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: PressScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? p.accentSoft : p.surfaceHigh,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? p.accent.withValues(alpha: 0.5) : p.border,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: selected
                  ? p.accentText
                  : rest
                  ? p.muted.withValues(alpha: 0.6)
                  : p.text,
            ),
          ),
        ),
      ),
    );
  }
}
