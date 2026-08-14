import 'dart:async';

import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/app/providers/widget_providers.dart';
import 'package:dailygram/app/view/app_shell.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/anniversaries/presentation/anniversaries_page.dart';
import 'package:dailygram/features/anniversaries/presentation/anniversary_detail_page.dart';
import 'package:dailygram/features/anniversaries/presentation/anniversary_form_page.dart';
import 'package:dailygram/features/calendar/presentation/calendar_page.dart';
import 'package:dailygram/features/habits/presentation/habit_form_page.dart';
import 'package:dailygram/features/habits/presentation/habit_detail_page.dart';
import 'package:dailygram/features/habits/presentation/habits_page.dart';
import 'package:dailygram/features/onboarding/presentation/onboarding_page.dart';
import 'package:dailygram/features/onboarding/presentation/startup_gate_page.dart';
import 'package:dailygram/features/records/application/historical_record_controller.dart';
import 'package:dailygram/features/reminders/application/pending_notification_target.dart';
import 'package:dailygram/features/reminders/presentation/reminder_diagnostics_page.dart';
import 'package:dailygram/features/reminders/presentation/reminder_settings_page.dart';
import 'package:dailygram/features/records/presentation/historical_record_page.dart';
import 'package:dailygram/features/settings/presentation/appearance_settings_page.dart';
import 'package:dailygram/features/settings/presentation/rollover_settings_page.dart';
import 'package:dailygram/features/settings/presentation/settings_page.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/statistics/presentation/habit_statistics_page.dart';
import 'package:dailygram/features/statistics/presentation/statistics_page.dart';
import 'package:dailygram/features/today/presentation/today_page.dart';
import 'package:dailygram/features/widgets/application/pending_widget_launch_target.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

const _habitDetailRouteName = 'habit-detail';
const _anniversaryDetailRouteName = 'anniversary-detail';
const _todayRouteName = 'today';

GoRouter createAppRouter({String initialLocation = StartupGatePage.routePath}) {
  return GoRouter(
    restorationScopeId: 'dailygram-router',
    initialLocation: initialLocation,
    routes: [
      ShellRoute(
        restorationScopeId: 'dailygram-launch-shell',
        builder: (context, state, child) =>
            _AppLaunchCoordinator(currentPath: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: StartupGatePage.routePath,
            builder: (context, state) => const StartupGatePage(),
          ),
          GoRoute(
            path: '/onboarding',
            builder: (context, state) => const OnboardingPage(),
          ),
          GoRoute(
            path: '/habits',
            builder: (context, state) => const HabitsPage(),
          ),
          GoRoute(
            path: '/anniversaries',
            builder: (context, state) => const AnniversariesPage(),
          ),
          GoRoute(
            path: '/anniversaries/new',
            builder: (context, state) => const AnniversaryFormPage(),
          ),
          GoRoute(
            path: '/anniversaries/:anniversaryId/edit',
            builder: (context, state) => AnniversaryFormPage(
              anniversaryId: state.pathParameters['anniversaryId']!,
            ),
          ),
          GoRoute(
            name: _anniversaryDetailRouteName,
            path: '/anniversaries/:anniversaryId',
            builder: (context, state) => AnniversaryDetailPage(
              anniversaryId: state.pathParameters['anniversaryId']!,
            ),
          ),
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
            name: _habitDetailRouteName,
            path: '/habits/:habitId',
            builder: (context, state) =>
                HabitDetailPage(habitId: state.pathParameters['habitId']!),
          ),
          GoRoute(
            path: '/statistics/:habitId',
            redirect: (context, state) {
              final period = state.uri.queryParameters['period'];
              if (period == null || period == 'week' || period == 'month') {
                return null;
              }
              return state.uri
                  .replace(
                    queryParameters: {
                      ...state.uri.queryParameters,
                      'period': 'week',
                    },
                  )
                  .toString();
            },
            builder: (context, state) => HabitStatisticsPage(
              habitId: state.pathParameters['habitId']!,
              initialPeriod: switch (state.uri.queryParameters['period']) {
                'month' => StatisticsPeriod.month,
                _ => StatisticsPeriod.week,
              },
            ),
          ),
          StatefulShellRoute.indexedStack(
            restorationScopeId: 'dailygram-primary-shell',
            builder: (context, state, navigationShell) {
              return AppShell(navigationShell: navigationShell);
            },
            branches: [
              StatefulShellBranch(
                restorationScopeId: 'dailygram-today-branch',
                routes: [
                  GoRoute(
                    name: _todayRouteName,
                    path: '/today',
                    builder: (context, state) => const TodayPage(),
                  ),
                ],
              ),
              StatefulShellBranch(
                restorationScopeId: 'dailygram-calendar-branch',
                routes: [
                  GoRoute(
                    path: '/calendar',
                    builder: (context, state) => const CalendarPage(),
                  ),
                ],
              ),
              StatefulShellBranch(
                restorationScopeId: 'dailygram-statistics-branch',
                routes: [
                  GoRoute(
                    path: '/statistics',
                    builder: (context, state) => const StatisticsPage(),
                  ),
                ],
              ),
              StatefulShellBranch(
                restorationScopeId: 'dailygram-settings-branch',
                routes: [
                  GoRoute(
                    path: '/settings',
                    builder: (context, state) => const SettingsPage(),
                    routes: [
                      GoRoute(
                        path: 'appearance',
                        builder: (context, state) =>
                            const AppearanceSettingsPage(),
                      ),
                      GoRoute(
                        path: 'rollover',
                        builder: (context, state) =>
                            const RolloverSettingsPage(),
                      ),
                      GoRoute(
                        path: 'reminders',
                        builder: (context, state) =>
                            const ReminderSettingsPage(),
                      ),
                      GoRoute(
                        path: 'diagnostics',
                        builder: (context, state) =>
                            const ReminderDiagnosticsPage(),
                      ),
                    ],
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

class _AppLaunchCoordinator extends ConsumerStatefulWidget {
  const _AppLaunchCoordinator({required this.currentPath, required this.child});

  final String currentPath;
  final Widget child;

  @override
  ConsumerState<_AppLaunchCoordinator> createState() =>
      _AppLaunchCoordinatorState();
}

class _AppLaunchCoordinatorState extends ConsumerState<_AppLaunchCoordinator> {
  late final PendingNotificationTarget _notificationCoordinator;
  late final PendingWidgetLaunchTarget _widgetCoordinator;
  late final StreamSubscription<NotificationLaunchOutcome>
  _notificationSubscription;
  late final StreamSubscription<WidgetLaunchOutcome> _widgetSubscription;
  bool? _scheduledReadiness;

  @override
  void initState() {
    super.initState();
    _notificationCoordinator = ref.read(pendingNotificationTargetProvider);
    _widgetCoordinator = ref.read(pendingWidgetLaunchTargetProvider);
    _notificationSubscription = _notificationCoordinator.outcomes.listen(
      _handleNotificationOutcome,
    );
    _widgetSubscription = _widgetCoordinator.outcomes.listen(
      _handleWidgetOutcome,
    );
    unawaited(_notificationCoordinator.start());
    unawaited(_widgetCoordinator.start());
  }

  @override
  Widget build(BuildContext context) {
    final onboardingComplete = ref
        .watch(appPreferencesProvider)
        .maybeWhen(
          data: (preferences) => preferences.onboardingComplete,
          orElse: () => false,
        );
    final ready =
        onboardingComplete &&
        widget.currentPath != StartupGatePage.routePath &&
        widget.currentPath != '/onboarding';
    _scheduleReadiness(ready);
    return widget.child;
  }

  void _scheduleReadiness(bool ready) {
    if (_scheduledReadiness == ready) return;
    _scheduledReadiness = ready;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _scheduledReadiness != ready) return;
      _notificationCoordinator.setNavigationReady(ready);
      _widgetCoordinator.setNavigationReady(ready);
    });
  }

  void _handleNotificationOutcome(NotificationLaunchOutcome outcome) {
    if (!mounted) return;
    switch (outcome.type) {
      case NotificationLaunchOutcomeType.openHabit:
        context.goNamed(
          _habitDetailRouteName,
          pathParameters: {'habitId': outcome.habitId!},
        );
        return;
      case NotificationLaunchOutcomeType.openAnniversary:
        context.goNamed(
          _anniversaryDetailRouteName,
          pathParameters: {'anniversaryId': outcome.anniversaryId!},
        );
        return;
      case NotificationLaunchOutcomeType.todayWithWarning:
        context.goNamed(_todayRouteName);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final messenger = ScaffoldMessenger.of(context);
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  AppLocalizations.of(
                    context,
                  ).notificationLaunchUnavailableMessage,
                ),
              ),
            );
        });
        return;
    }
  }

  void _handleWidgetOutcome(WidgetLaunchOutcome outcome) {
    if (!mounted) return;
    switch (outcome.type) {
      case WidgetLaunchOutcomeType.openToday:
        context.goNamed(_todayRouteName);
        return;
      case WidgetLaunchOutcomeType.openHabit:
        context.goNamed(
          _habitDetailRouteName,
          pathParameters: {'habitId': outcome.habitId!},
        );
        return;
      case WidgetLaunchOutcomeType.todayWithWarning:
        context.goNamed(_todayRouteName);
        _showUnavailableMessage();
        return;
    }
  }

  void _showUnavailableMessage() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).notificationLaunchUnavailableMessage,
            ),
          ),
        );
    });
  }

  @override
  void dispose() {
    unawaited(_notificationSubscription.cancel());
    unawaited(_widgetSubscription.cancel());
    super.dispose();
  }
}

final appRouter = createAppRouter();
