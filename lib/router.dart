import 'package:go_router/go_router.dart';
import 'screens/login_screen.dart';
import 'screens/today_screen.dart';
import 'screens/readiness_screen.dart';
import 'screens/account_screen.dart';
import 'screens/learning_screen.dart';
import 'screens/week_screen.dart';
import 'screens/workout_screen.dart';
import 'screens/session_detail_screen.dart';
import 'screens/edit_profile_screen.dart';
import 'screens/sport_calendar_screen.dart';
import 'screens/catalog_screen.dart';
import 'screens/exercise_detail_screen.dart';
import 'screens/diary_screen.dart';
import 'screens/measurements_screen.dart';
import 'screens/new_exercise_screen.dart';
import 'screens/new_session_screen.dart';
import 'screens/reset_password_screen.dart';
import 'screens/stats_screen.dart';
import 'screens/profile_screen.dart';
import 'widgets/app_shell.dart';

// router создаётся в main() — initialLocation решает по наличию token-а (L5)
late GoRouter router;

// маршруты L3 без изменений; login снаружи shell-а, разделы внутри
List<RouteBase> buildRoutes() => [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/reset',
        builder: (context, state) => ResetPasswordScreen(email: state.extra as String? ?? ''),
      ),
      // тренировка идёт на весь экран, без нижнего меню
      GoRoute(
        path: '/workout',
        builder: (context, state) => const WorkoutScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/today',
                builder: (context, state) => const TodayScreen(),
                routes: [
                  GoRoute(
                    path: 'readiness',
                    builder: (context, state) => const ReadinessScreen(),
                  ),
                  GoRoute(
                    path: 'learning',
                    builder: (context, state) => const LearningScreen(),
                  ),
                  GoRoute(
                    path: 'week',
                    builder: (context, state) => const WeekScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/catalog',
                builder: (context, state) => const CatalogScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (context, state) => const NewExerciseScreen(),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (context, state) {
                      final id = int.parse(state.pathParameters['id']!);
                      return ExerciseDetailScreen(id: id);
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/diary',
                builder: (context, state) => const DiaryScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (context, state) => const NewSessionScreen(),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => SessionDetailScreen(
                        id: int.parse(state.pathParameters['id']!)),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/stats',
                builder: (context, state) => const StatsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => const EditProfileScreen(),
                  ),
                  GoRoute(
                    path: 'account',
                    builder: (context, state) => const AccountScreen(),
                  ),
                  GoRoute(
                    path: 'measurements',
                    builder: (context, state) => const MeasurementsScreen(),
                  ),
                  GoRoute(
                    path: 'calendar',
                    builder: (context, state) => const SportCalendarScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ];
