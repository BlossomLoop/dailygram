import 'package:dailygram/app/view/app_shell.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/calendar/presentation/calendar_page.dart';
import 'package:dailygram/features/habits/presentation/habit_form_page.dart';
import 'package:dailygram/features/habits/presentation/habit_detail_page.dart';
import 'package:dailygram/features/habits/presentation/habits_page.dart';
import 'package:dailygram/features/onboarding/presentation/onboarding_page.dart';
import 'package:dailygram/features/onboarding/presentation/startup_gate_page.dart';
import 'package:dailygram/features/records/application/historical_record_controller.dart';
import 'package:dailygram/features/records/presentation/historical_record_page.dart';
import 'package:dailygram/features/settings/presentation/appearance_settings_page.dart';
import 'package:dailygram/features/settings/presentation/rollover_settings_page.dart';
import 'package:dailygram/features/settings/presentation/settings_page.dart';
import 'package:dailygram/features/statistics/presentation/statistics_page.dart';
import 'package:dailygram/features/today/presentation/today_page.dart';
import 'package:go_router/go_router.dart';

GoRouter createAppRouter({String initialLocation = '/startup'}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/startup',
        builder: (context, state) => const StartupGatePage(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingPage(),
      ),
      GoRoute(path: '/habits', builder: (context, state) => const HabitsPage()),
      GoRoute(
        path: '/habits/new',
        builder: (context, state) => const HabitFormPage(),
      ),
      GoRoute(
        path: '/habits/:habitId/edit',
        builder: (context, state) =>
            HabitFormPage(habitId: state.pathParameters['habitId']!),
      ),
      GoRoute(
        path: '/habits/:habitId/history/:businessDate',
        builder: (context, state) {
          try {
            return HistoricalRecordPage(
              keyValue: HistoricalRecordKey(
                habitId: state.pathParameters['habitId']!,
                businessDate: BusinessDate.parse(
                  state.pathParameters['businessDate']!,
                ),
              ),
            );
          } on FormatException {
            return const InvalidHistoricalRecordDatePage();
          }
        },
      ),
      GoRoute(
        path: '/habits/:habitId',
        builder: (context, state) =>
            HabitDetailPage(habitId: state.pathParameters['habitId']!),
      ),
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
