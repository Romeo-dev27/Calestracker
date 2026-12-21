import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/web_bridge.dart';
import '../../../core/theme/app_theme.dart';
import 'reminders_providers.dart';

const _dayLetters = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
const _dayNames = [
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
  'dimanche',
];

/// Contenu de la section « Rappels d'entraînement » (onglet Plus).
class RemindersControls extends ConsumerStatefulWidget {
  const RemindersControls({super.key});

  @override
  ConsumerState<RemindersControls> createState() => _RemindersControlsState();
}

class _RemindersControlsState extends ConsumerState<RemindersControls> {
  NotifyPermission? _perm;

  @override
  void initState() {
    super.initState();
    _perm = ref.read(reminderPlatformProvider).permission();
  }

  Future<void> _toggle(bool on) async {
    final n = ref.read(remindersProvider.notifier);
    final s = ref.read(remindersProvider);
    await n.save(s.copyWith(enabled: on));
    if (on && _perm == NotifyPermission.prompt) {
      // Demande la permission au moment du geste (exigé par les navigateurs).
      final r = await ref.read(reminderPlatformProvider).request();
      if (mounted) setState(() => _perm = r);
    }
  }

  Future<void> _pickTime() async {
    final s = ref.read(remindersProvider);
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: s.hour, minute: s.minute),
      helpText: 'Heure du rappel',
    );
    if (t == null) return;
    await ref
        .read(remindersProvider.notifier)
        .save(s.copyWith(hour: t.hour, minute: t.minute));
  }

  void _toggleDay(int d) {
    HapticFeedback.selectionClick();
    final s = ref.read(remindersProvider);
    final days = {...s.weekdays};
    if (!days.remove(d)) days.add(d);
    ref.read(remindersProvider.notifier).save(s.copyWith(weekdays: days));
  }

  String _permissionHint() => switch (_perm) {
    NotifyPermission.granted => 'Notifications autorisées.',
    NotifyPermission.denied =>
      'Notifications bloquées : le rappel s\'affiche dans l\'app.',
    NotifyPermission.prompt => 'La permission sera demandée à l\'activation.',
    _ => 'Rappel affiché dans l\'app pendant qu\'elle est ouverte.',
  };

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = ref.watch(remindersProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                s.enabled ? s.summary : 'Désactivés',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Switch(
              key: const Key('reminders-switch'),
              value: s.enabled,
              onChanged: _toggle,
            ),
          ],
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          child: !s.enabled
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LayoutBuilder(
                        builder: (context, c) {
                          final size = ((c.maxWidth - 6 * 6) / 7).clamp(
                            30.0,
                            44.0,
                          );
                          return Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              for (var d = 1; d <= 7; d++)
                                _DayDot(
                                  key: Key('reminder-day-$d'),
                                  letter: _dayLetters[d - 1],
                                  label: _dayNames[d - 1],
                                  on: s.weekdays.contains(d),
                                  size: size,
                                  onTap: () => _toggleDay(d),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          key: const Key('reminder-time'),
                          onPressed: _pickTime,
                          icon: const Icon(Icons.schedule, size: 18),
                          label: Text('Heure : ${s.timeLabel}'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${_permissionHint()} Pas de rappel si ta journée est '
                        'déjà validée.',
                        style: TextStyle(color: p.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({
    super.key,
    required this.letter,
    required this.label,
    required this.on,
    required this.size,
    required this.onTap,
  });

  final String letter;
  final String label;
  final bool on;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Semantics(
      button: true,
      checked: on,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: on ? p.accentSoft : p.surfaceHigh,
            border: Border.all(
              color: on ? p.accent.withValues(alpha: 0.5) : p.border,
            ),
          ),
          child: ExcludeSemantics(
            child: Text(
              letter,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: on ? p.accentText : p.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
