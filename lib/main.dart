import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'app_loader.dart';
import 'router.dart';
import 'theme.dart';
import 'data/api_client.dart';
import 'data/api_config.dart';
import 'data/auth_api.dart';
import 'data/http_exercise_repository.dart';
import 'data/http_session_repository.dart';
import 'data/local_store.dart';
import 'data/profile_repository.dart';
import 'data/reminders.dart';
import 'data/sleep_source.dart';
import 'data/token_store.dart';
import 'models/app_settings.dart';
import 'models/catalog_model.dart';
import 'models/diary_model.dart';
import 'models/profile_model.dart';
import 'models/today_model.dart';
import 'models/workout_model.dart';

// Корень композиции: ЗДЕСЬ (и только здесь) выбирается источник данных.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // лицензии шрифтов: видны в стандартном окне лицензий
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in const [
      ('Sofia Sans Extra Condensed', 'sofiasansextracondensed-OFL'),
      ('Sofia Sans', 'sofiasans-OFL'),
    ]) {
      yield LicenseEntryWithLineBreaks(
          [name], await rootBundle.loadString('assets/licenses/$file.txt'));
    }
  });
  final tokens = TokenStore();
  final loggedIn = await tokens.read() != null; // запуск решает по token-у

  router = GoRouter(
    initialLocation: loggedIn ? '/today' : '/login',
    routes: buildRoutes(),
  );

  final api = ApiClient(apiBase, tokens, onUnauthorized: () => router.go('/login'));
  final store = LocalStore(tokens);
  final catalog = CatalogModel(HttpExerciseRepository(api, store));
  final diary = DiaryModel(HttpSessionRepository(api, store));
  final profiles = ProfileRepository(api, store);
  final profile = ProfileModel(profiles);
  final today = TodayModel(catalog: catalog, diary: diary, profile: profile, store: store);
  final workout = WorkoutModel(store);
  final settings = AppSettings();
  await settings.load();
  final sleep = SleepSource();
  await sleep.load();
  final reminders = Reminders();
  await reminders.init();
  final loader = AppLoader(
    catalog: catalog,
    diary: diary,
    profile: profile,
    today: today,
    workout: workout,
    reminders: reminders,
  );
  if (loggedIn) loader.enter(); // без await: экран показывает загрузку сам

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        Provider.value(value: AuthApi(api)),
        Provider.value(value: loader),
        Provider.value(value: profiles),
        ChangeNotifierProvider.value(value: sleep),
        ChangeNotifierProvider.value(value: catalog),
        ChangeNotifierProvider.value(value: diary),
        ChangeNotifierProvider.value(value: profile),
        ChangeNotifierProvider.value(value: today),
        ChangeNotifierProvider.value(value: workout),
        ChangeNotifierProvider.value(value: reminders),
      ],
      child: const FitTrackApp(),
    ),
  );
}

class FitTrackApp extends StatelessWidget {
  const FitTrackApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'FitTrack',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: context.watch<AppSettings?>()?.themeMode ?? ThemeMode.dark,
      // Сразу, без перехода: плавная смена перекрашивала все вкладки на каждом кадре.
      themeAnimationDuration: Duration.zero,
      // русская локализация — красивый календарь и даты на русском
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
    );
  }
}
