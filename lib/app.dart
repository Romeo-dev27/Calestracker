import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/platform/web_bridge.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_mode_provider.dart';
import 'features/profile/presentation/onboarding_screen.dart';
import 'features/profile/presentation/pin/pin_gate.dart';
import 'features/profile/presentation/pin/pin_providers.dart';
import 'features/profile/presentation/profile_providers.dart';

class CalisthenicsApp extends ConsumerWidget {
  const CalisthenicsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasProfile = ref.watch(
      activeProfileProvider.select((p) => p != null),
    );
    // Profil protégé par PIN et pas encore déverrouillé : écran de code.
    final locked = ref.watch(activeProfileLockedProvider);
    return MaterialApp.router(
      title: 'Calestracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      themeAnimationDuration: const Duration(milliseconds: 300),
      routerConfig: appRouter,
      // Aucun profil (premier lancement ou dernier profil supprimé) : on
      // affiche l'accueil à la place de l'app, dans son propre Navigator.
      builder: (context, child) => _ThemeColorSync(
        child: hasProfile && locked
            ? Navigator(
                key: const ValueKey('pin-gate-navigator'),
                onGenerateRoute: (_) => MaterialPageRoute<void>(
                  builder: (_) => const PinGateScreen(),
                ),
              )
            : hasProfile
            ? child!
            : Navigator(
                onGenerateRoute: (_) => MaterialPageRoute<void>(
                  builder: (_) => const OnboardingScreen(),
                ),
              ),
      ),
    );
  }
}

/// PWA : la barre système (theme-color) suit le thème clair / sombre affiché.
class _ThemeColorSync extends StatefulWidget {
  const _ThemeColorSync({required this.child});
  final Widget child;

  @override
  State<_ThemeColorSync> createState() => _ThemeColorSyncState();
}

class _ThemeColorSyncState extends State<_ThemeColorSync> {
  int? _last;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final color = context.pal.background.toARGB32();
    if (color != _last) {
      _last = color;
      setBrowserThemeColor(color);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
