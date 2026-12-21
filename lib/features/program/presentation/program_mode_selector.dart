import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/program_mode.dart';

/// Choix Hybride / Plan structuré (même contrôle dans Plus › Programme et à
/// la création d'un profil).
class ProgramModeSelector extends StatelessWidget {
  const ProgramModeSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final ProgramMode value;
  final ValueChanged<ProgramMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<ProgramMode>(
            key: const Key('program-mode-selector'),
            showSelectedIcon: false,
            segments: [
              for (final m in ProgramMode.values)
                ButtonSegment(
                  value: m,
                  label: Text(m.label, maxLines: 1, softWrap: false),
                ),
            ],
            selected: {value},
            onSelectionChanged: (v) => onChanged(v.first),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '${value.subtitle} · ${value.hint}',
          key: const Key('program-mode-hint'),
          style: TextStyle(color: p.muted, fontSize: 13, height: 1.4),
        ),
      ],
    );
  }
}
