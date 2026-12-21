import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/ui.dart';
import '../../program/domain/program_mode.dart';
import '../../today/presentation/today_providers.dart';
import '../domain/equipment.dart';
import 'equipment_picker.dart';
import 'equipment_providers.dart';

/// Ouvre « Mon matériel » en plein écran (Plus › Mon matériel).
void openEquipment(BuildContext context) {
  Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute<void>(builder: (_) => const EquipmentScreen()));
}

/// Modifie le matériel du jeu actif (Maison ou Parc). Chaque tap est
/// enregistré tout de suite.
class EquipmentScreen extends ConsumerWidget {
  const EquipmentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final cfg = ref.watch(equipmentProvider);
    final notifier = ref.read(equipmentProvider.notifier);
    final resolver = ref.watch(adaptationResolverProvider);
    final program = ProgramPlan.hybrid(ref.watch(programProvider));
    final adapted = [
      for (final e in program.allExercises)
        if (resolver.exercise(e) case final a?) (e, a),
    ];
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
                          key: const Key('equipment-back'),
                          tooltip: 'Retour',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(LucideIcons.arrowLeft),
                        ),
                        Text(
                          'MON MATÉRIEL',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                      child: Text(
                        'Coche ce dont tu disposes : les exercices s\'adaptent '
                        'tout seuls. Ton historique et tes progrès ne changent jamais.',
                        style: TextStyle(color: p.muted),
                      ),
                    ),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SectionLabel('Où t\'entraînes-tu ?'),
                          SizedBox(
                            width: double.infinity,
                            child: KeyedSubtree(
                              key: const Key('setup-switch'),
                              child: SetupSwitch(
                                active: cfg.active,
                                onChanged: notifier.setActive,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          EquipmentPicker(
                            setup: cfg.activeSetup,
                            onToggle: notifier.toggle,
                            onBandLevel: notifier.setBandLevel,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    AppCard(
                      key: const Key('equipment-impact'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SectionLabel(
                            'Avec ton matériel (${SetupId.label(cfg.active)})',
                          ),
                          if (adapted.isEmpty)
                            Text(
                              'Tout ton programme se fait tel quel.',
                              style: TextStyle(color: p.muted),
                            )
                          else
                            for (final (e, a) in adapted)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Icon(
                                        LucideIcons.repeat2,
                                        size: 16,
                                        color: p.accentText,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text.rich(
                                        TextSpan(
                                          children: [
                                            TextSpan(
                                              text: e.name,
                                              style: TextStyle(color: p.muted),
                                            ),
                                            const TextSpan(text: '  →  '),
                                            TextSpan(
                                              text: a.variant.name,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                        ],
                      ),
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
}
