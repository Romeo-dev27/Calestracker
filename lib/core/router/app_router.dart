import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/more/presentation/more_screen.dart';
import '../../features/skills/presentation/skill_detail_screen.dart';
import '../../features/skills/presentation/skills_screen.dart';
import '../../features/stats/presentation/stats_screen.dart';
import '../../features/timer/presentation/timer_screen.dart';
import '../../features/today/presentation/today_screen.dart';
import '../widgets/app_shell.dart';

abstract final class Routes {
  static const today = '/today';
  static const timer = '/timer';
  static const skills = '/skills';
  static const stats = '/stats';
  static const more = '/more';
}

final GoRouter appRouter = GoRouter(
  initialLocation: Routes.today,
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AppShell(shell: shell),
      branches: [
        _branch(Routes.today, const TodayScreen()),
        _branch(Routes.timer, const TimerScreen()),
        _branch(
          Routes.skills,
          const SkillsScreen(),
          subRoutes: [
            GoRoute(
              path: ':id',
              pageBuilder: (context, state) => CustomTransitionPage<void>(
                key: state.pageKey,
                child: SkillDetailScreen(skillId: state.pathParameters['id']!),
                transitionsBuilder: (_, animation, __, child) =>
                    FadeTransition(opacity: animation, child: child),
              ),
            ),
          ],
        ),
        _branch(Routes.stats, const StatsScreen()),
        _branch(Routes.more, const MoreScreen()),
      ],
    ),
  ],
);

StatefulShellBranch _branch(
  String path,
  Widget screen, {
  List<RouteBase> subRoutes = const [],
}) => StatefulShellBranch(
  routes: [
    GoRoute(
      path: path,
      pageBuilder: (context, state) => CustomTransitionPage<void>(
        key: state.pageKey,
        child: screen,
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
      routes: subRoutes,
    ),
  ],
);
