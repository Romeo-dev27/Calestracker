import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/ui.dart';
import '../../equipment/domain/equipment.dart';
import '../../equipment/presentation/equipment_picker.dart';
import '../../program/domain/program_mode.dart';
import '../../program/presentation/program_mode_selector.dart';
import '../domain/profile.dart';
import '../domain/program_templates.dart';
import 'profile_providers.dart';

/// Création d'un profil : prénom, niveau, objectif, couleur. Sert d'écran
/// d'accueil au premier lancement et de formulaire « Nouveau profil ».
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.canCancel = false});

  /// true quand l'écran est ouvert depuis l'app (bouton fermer visible).
  final bool canCancel;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _name = TextEditingController();
  Level _level = Level.intermediate;
  Goal _goal = Goal.balanced;
  int _color = 0;
  bool _busy = false;
  EquipmentConfig _equipment = EquipmentConfig.initial;
  ProgramMode _programMode = ProgramMode.hybrid;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _busy = true);
    HapticFeedback.mediumImpact();
    final nav = Navigator.of(context);
    await ref
        .read(profilesProvider.notifier)
        .create(
          name: _name.text,
          level: _level,
          goal: _goal,
          colorIndex: _color,
          equipment: _equipment,
          programMode: _programMode,
        );
    if (widget.canCancel && nav.mounted && nav.canPop()) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final program = ProgramTemplates.build(_level, _goal);
    final color = kAvatarColors[_color];
    final name = _name.text.trim();
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: Backdrop()),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Wordmark(fontSize: 22),
                          const Spacer(),
                          if (widget.canCancel)
                            IconButton(
                              tooltip: 'Fermer',
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(LucideIcons.x),
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const _WelcomeBanner(),
                      const SizedBox(height: 24),
                      Text(
                        widget.canCancel ? 'NOUVEAU PROFIL' : 'À TOI DE JOUER.',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Un profil = ton nom, ton objectif et ta progression, '
                        'séparés de ceux des autres. Tout reste sur cet appareil.',
                        style: TextStyle(color: p.muted, height: 1.4),
                      ),
                      const SizedBox(height: 24),
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SectionLabel('Ton prénom ou pseudo'),
                            Row(
                              children: [
                                ProfileAvatar(
                                  initial: name.isEmpty
                                      ? '?'
                                      : name[0].toUpperCase(),
                                  color: color,
                                  size: 52,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: TextField(
                                    key: const Key('onboarding-name'),
                                    controller: _name,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    maxLength: 24,
                                    onChanged: (_) => setState(() {}),
                                    onSubmitted: (_) => _submit(),
                                    decoration: const InputDecoration(
                                      hintText: 'Ex. Romeo',
                                      counterText: '',
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 10,
                              children: [
                                for (var i = 0; i < kAvatarColors.length; i++)
                                  Semantics(
                                    button: true,
                                    selected: i == _color,
                                    label: 'Couleur ${i + 1}',
                                    child: GestureDetector(
                                      onTap: () => setState(() => _color = i),
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 180,
                                        ),
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: kAvatarColors[i],
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: i == _color
                                                ? p.text
                                                : Colors.transparent,
                                            width: 2.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SectionLabel('Ton niveau'),
                            for (final l in Level.values)
                              _Choice(
                                key: Key('level-${l.name}'),
                                title: l.title,
                                hint: l.hint,
                                selected: l == _level,
                                onTap: () => setState(() => _level = l),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SectionLabel('Objectif principal'),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final g in Goal.values)
                                  ChoiceChip(
                                    key: Key('goal-${g.name}'),
                                    label: Text(g.label),
                                    selected: g == _goal,
                                    onSelected: (_) =>
                                        setState(() => _goal = g),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            const SectionLabel('Ton programme de départ'),
                            for (final s in program.skills)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 4,
                                      height: 16,
                                      decoration: BoxDecoration(
                                        color: SkillStyle.of(s.id).color,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        '${s.exercises.first.dailyTarget} ${s.exercises.first.name} / jour',
                                        style: TextStyle(
                                          color: p.muted,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Text(
                              'Tu pourras tout modifier ensuite dans Plus › Programme.',
                              style: TextStyle(color: p.muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      AppCard(
                        key: const Key('onboarding-program-mode'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SectionLabel('Mode de programme'),
                            ProgramModeSelector(
                              value: _programMode,
                              onChanged: (m) =>
                                  setState(() => _programMode = m),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      AppCard(
                        key: const Key('onboarding-equipment'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SectionLabel('Ton matériel'),
                            Text(
                              'Coche ce que tu as sous la main : tes exercices '
                              's\'adaptent tout seuls. Maison et Parc se règlent '
                              'séparément, modifiables à tout moment.',
                              style: TextStyle(
                                color: p.muted,
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: SetupSwitch(
                                active: _equipment.active,
                                onChanged: (id) => setState(
                                  () => _equipment = _equipment.copyWith(
                                    active: id,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            EquipmentPicker(
                              setup: _equipment.activeSetup,
                              onToggle: (g) => setState(
                                () => _equipment = _equipment.withSetup(
                                  _equipment.active,
                                  _equipment.activeSetup.toggle(g),
                                ),
                              ),
                              onBandLevel: (l) => setState(
                                () => _equipment = _equipment.withSetup(
                                  _equipment.active,
                                  _equipment.activeSetup.withBandLevel(l),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 56,
                        child: FilledButton(
                          key: const Key('onboarding-submit'),
                          onPressed: _busy ? null : _submit,
                          child: Text(
                            widget.canCancel ? 'CRÉER LE PROFIL' : 'COMMENCER',
                            style: displayStyle(
                              22,
                              color: p.onAccent,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bandeau d'accueil : dit d'emblée que l'app est dédiée à la calisthénie.
class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner();

  static const _facts = [
    '100 % Calisthénie',
    'Entraînement au poids du corps',
    '100 % Hors-ligne & Privé',
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return AppCard(
      key: const Key('onboarding-welcome'),
      hero: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'BIENVENUE SUR CALESTRACKER',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 10),
          Text(
            'Ton coach et tracker personnel pour passer de débutant à athlète '
            'élite au poids du corps (Calisthénie & Street Workout).',
            style: TextStyle(color: p.muted, height: 1.4),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in _facts)
                Pill(f, color: p.accent, icon: LucideIcons.check),
            ],
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    super.key,
    required this.title,
    required this.hint,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String hint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        selected: selected,
        child: PressScale(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: selected ? p.accentSoft : p.surfaceHigh,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? p.accent.withValues(alpha: 0.6) : p.border,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  selected ? LucideIcons.circleCheck : LucideIcons.circle,
                  size: 20,
                  color: selected ? p.accentText : p.muted,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        hint,
                        style: TextStyle(color: p.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
