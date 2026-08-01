import 'package:dailygram/app/view/app_shell.dart';
import 'package:dailygram/features/calendar/presentation/calendar_page.dart';
import 'package:dailygram/features/settings/presentation/appearance_settings_page.dart';
import 'package:dailygram/features/settings/presentation/rollover_settings_page.dart';
import 'package:dailygram/features/settings/presentation/settings_page.dart';
import 'package:dailygram/features/statistics/presentation/statistics_page.dart';
import 'package:dailygram/features/today/presentation/today_page.dart';
import 'package:go_router/go_router.dart';

GoRouter createAppRouter() {
  return GoRouter(
    initialLocation: '/today',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/today',
                builder: (context, state) => const TodayPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/calendar',
                builder: (context, state) => const CalendarPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/statistics',
                builder: (context, state) => const StatisticsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsPage(),
                routes: [
                  GoRoute(
                    path: 'appearance',
                    builder: (context, state) => const AppearanceSettingsPage(),
                  ),
                  GoRoute(
                    path: 'rollover',
                    builder: (context, state) => const RolloverSettingsPage(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

final appRouter = createAppRouter();
