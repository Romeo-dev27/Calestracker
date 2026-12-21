import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../features/badges/presentation/badges_providers.dart';
import '../../features/profile/presentation/profile_providers.dart';
import '../../features/reminders/presentation/reminders_providers.dart';
import '../../features/profile/presentation/profile_switcher.dart';
import '../../features/stats/presentation/stats_providers.dart';
import '../../features/today/presentation/today_providers.dart';
import 'brand.dart';
import '../theme/app_theme.dart';
import '../theme/theme_mode_provider.dart';
import 'ui.dart';
import '../../features/badges/domain/badges.dart';

class _Dest {
  const _Dest(this.icon, this.label);
  final IconData icon;
  final String label;
}

const _destinations = <_Dest>[
  _Dest(LucideIcons.layoutDashboard, 'Today'),
  _Dest(LucideIcons.timer, 'Timer'),
  _Dest(LucideIcons.network, 'Skills'),
  _Dest(LucideIcons.chartNoAxesColumn, 'Stats'),
  _Dest(LucideIcons.menu, 'Plus'),
];

/// Coque de l'app : dock flottant en bas sur mobile, sidebar fixe à gauche
/// sur tablette / desktop (≥ 768 px).
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  void _go(int i) {
    HapticFeedback.selectionClick();
    shell.goBranch(i, initialLocation: i == shell.currentIndex);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Record battu : toast + vibration, quel que soit l'écran.
    ref.listen(prEventProvider, (_, e) {
      if (e == null) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            key: const Key('pr-toast'),
            duration: const Duration(seconds: 4),
            backgroundColor: context.pal.accent,
            content: Row(
              children: [
                Icon(LucideIcons.trophy, color: context.pal.onAccent),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    e.message,
                    style: TextStyle(
                      color: context.pal.onAccent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
    });
    // Badges : le registre est initialisé dès l'ouverture (sans toast pour
    // l'existant), puis chaque nouveau badge déclenche un toast discret.
    ref.listen(badgeLedgerProvider, (_, __) {});
    ref.listen(earnedBadgeIdsProvider, (_, earned) {
      ref.read(badgeLedgerProvider);
      final fresh = ref.read(badgeLedgerProvider.notifier).sync(earned);
      if (fresh.isEmpty) return;
      final catalog = ref.read(badgesProvider);
      final title = badgeTitle(fresh.first, catalog);
      final more = fresh.length > 1 ? ' (+${fresh.length - 1})' : '';
      showBadgeToast(context, 'Badge débloqué : $title$more');
    });
    final body = shell;
    final name = ref.watch(activeProfileProvider.select((p) => p?.name));
    return ReminderTicker(profileName: name, child: _layout(context, body));
  }

  Widget _layout(BuildContext context, Widget body) {
    if (isWide(context)) {
      return Scaffold(
        body: Stack(
          children: [
            const Positioned.fill(child: Backdrop()),
            Row(
              children: [
                _Sidebar(index: shell.currentIndex, onSelect: _go),
                Expanded(child: SafeArea(child: body)),
              ],
            ),
          ],
        ),
      );
    }
    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          const Positioned.fill(child: Backdrop()),
          SafeArea(bottom: false, child: body),
        ],
      ),
      bottomNavigationBar: _Dock(index: shell.currentIndex, onSelect: _go),
    );
  }
}

/// Dock flottant en pilule, avec léger flou.
class _Dock extends StatelessWidget {
  const _Dock({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SafeArea(
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              height: 68,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: p.surface.withValues(alpha: p.isDark ? 0.78 : 0.86),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < _destinations.length; i++)
                    Expanded(
                      flex: i == index ? 3 : 2,
                      child: _DockItem(
                        dest: _destinations[i],
                        selected: i == index,
                        onTap: () => onSelect(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.dest,
    required this.selected,
    required this.onTap,
  });

  final _Dest dest;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Semantics(
      button: true,
      selected: selected,
      label: dest.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.symmetric(
              horizontal: selected ? 10 : 8,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: selected ? p.accentSoft : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  dest.icon,
                  size: 22,
                  color: selected ? p.accentText : p.muted,
                ),
                Flexible(
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                    child: selected
                        ? Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                dest.label,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: p.accentText,
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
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

/// Sidebar fixe : logo, onglets, streak du jour et bascule clair / sombre.
class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final streak = ref.watch(streakProvider).current;
    return Container(
      width: 232,
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(right: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 22, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Wordmark(fontSize: 21),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              for (var i = 0; i < _destinations.length; i++)
                _SideItem(
                  dest: _destinations[i],
                  selected: i == index,
                  onTap: () => onSelect(i),
                ),
              const Spacer(),
              _ProfileButton(),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.surfaceHigh,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.flame, size: 20, color: p.warning),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '$streak ${streak > 1 ? 'jours' : 'jour'} de streak',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          fontFeatures: tabular,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                key: const Key('theme-toggle'),
                onPressed: () => ref
                    .read(themeModeProvider.notifier)
                    .toggle(Theme.of(context).brightness),
                icon: Icon(
                  p.isDark ? LucideIcons.sun : LucideIcons.moon,
                  size: 16,
                ),
                label: Text(p.isDark ? 'Mode clair' : 'Mode sombre'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SideItem extends StatelessWidget {
  const _SideItem({
    required this.dest,
    required this.selected,
    required this.onTap,
  });

  final _Dest dest;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? p.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                Icon(
                  dest.icon,
                  size: 19,
                  color: selected ? p.accentText : p.muted,
                ),
                const SizedBox(width: 12),
                Text(
                  dest.label,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: selected ? p.accentText : p.text,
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

/// Profil actif dans la sidebar : un clic ouvre le sélecteur.
class _ProfileButton extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final profile = ref.watch(activeProfileProvider);
    if (profile == null) return const SizedBox.shrink();
    return Material(
      color: p.surfaceHigh,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: const Key('profile-button'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => showProfileSwitcher(context),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ProfileAvatar(
                initial: profile.initial,
                color: profile.color,
                size: 34,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      profile.level.label,
                      style: TextStyle(color: p.muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Icon(LucideIcons.chevronsUpDown, size: 16, color: p.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Toast discret affiché au déblocage d'un badge.
void showBadgeToast(BuildContext context, String message) {
  final p = context.pal;
  // Pas de hideCurrentSnackBar : le toast passe après un éventuel toast de
  // record au lieu de l'effacer.
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      key: const Key('badge-toast'),
      duration: const Duration(seconds: 3),
      backgroundColor: p.surfaceHigh,
      content: Row(
        children: [
          Icon(LucideIcons.award, color: p.warning, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: p.text, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ),
  );
}
