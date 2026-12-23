// PAM backend template - Dart/Shelf reference implementation.
//
// Start:  dart pub get && dart run
// Env:    PORT (default 8080), JWT_SECRET (default dev-secret-change-me)

import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';
import 'package:shelf_static/shelf_static.dart';

import 'package:server/auth.dart';
import 'package:server/db.dart';
import 'package:server/errors.dart';
import 'package:server/exercises.dart';
import 'package:server/files.dart';
import 'package:server/forecasts.dart';
import 'package:server/measurements.dart';
import 'package:server/notes.dart';
import 'package:server/password_reset.dart';
import 'package:server/planning.dart';
import 'package:server/workout_sessions.dart';

Future<void> main() async {
  final port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;

  initDb('app.db'); // creates app.db + schema on first start
  initFileStorage('uploads'); // creates uploads/ on first start

  // Веб-версия приложения, если собрана: flutter build web --no-web-resources-cdn
  final webDir = Directory(Platform.environment['WEB_DIR'] ?? '../build/web');
  final web = webDir.existsSync()
      ? createStaticHandler(webDir.path, defaultDocument: 'index.html')
      : null;
  Future<Response> site(Request r) async {
    if (web == null || r.method != 'GET') return notFound('Route not found');
    final response = await web(r);
    if (response.statusCode == 404) return notFound('Route not found');
    return response.change(headers: {'Cache-Control': 'no-cache'});
  }

  final router = Router(notFoundHandler: site)
        ..get('/health', (Request r) => jsonResponse({'status': 'ok'}))
        ..post('/auth/register', register)
        ..post('/auth/login', login)
        ..post('/auth/forgot', forgotPassword)
        ..post('/auth/reset', resetPassword)
        ..get('/me', requireAuth(me))
        // Notes: the example entity. Register your own routes the same way.
        ..get('/notes', requireAuth(listNotes))
        ..post('/notes', requireAuth(createNote))
        ..get('/notes/<id>', requireAuth(getNote))
        ..put('/notes/<id>', requireAuth(updateNote))
        ..delete('/notes/<id>', requireAuth(deleteNote))
        // FitTrack: справочник упражнений и свои упражнения
        ..get('/exercises', requireAuth(listExercises))
        ..post('/exercises', requireAuth(createExercise))
        ..get('/exercises/<id>', requireAuth(getExercise))
        ..delete('/exercises/<id>', requireAuth(deleteExercise))
        // FitTrack: тренировки пользователя (CRUD)
        ..get('/workout-sessions', requireAuth(listSessions))
        ..post('/workout-sessions', requireAuth(createSession))
        ..get('/workout-sessions/<id>', requireAuth(getSession))
        ..put('/workout-sessions/<id>', requireAuth(updateSession))
        ..delete('/workout-sessions/<id>', requireAuth(deleteSession))
        // FitTrack: данные для подбора тренировки дня
        ..get('/profile', requireAuth(getProfile))
        ..put('/profile', requireAuth(putProfile))
        ..put('/account', requireAuth(putAccount))
        ..get('/checkins', requireAuth(listCheckins))
        ..put('/checkins/<day>', requireAuth(putCheckin))
        ..get('/forecasts', requireAuth(listForecasts))
        ..put('/forecasts/<day>', requireAuth(putForecast))
        ..get('/sport-events', requireAuth(listEvents))
        ..post('/sport-events', requireAuth(createEvent))
        ..delete('/sport-events/<id>', requireAuth(deleteEvent))
        ..get('/measurements', requireAuth(listMeasurements))
        ..put('/measurements/<day>', requireAuth(putMeasurement))
        ..delete('/measurements/<day>', requireAuth(deleteMeasurement))
        ..post('/files', requireAuth(uploadFile))
        ..get('/files/<id>', downloadFile);

  final handler = const Pipeline()
      .addMiddleware(logRequests())
      .addMiddleware(_cors)
      .addHandler(router.call);

  final server = await shelf_io.serve(handler, InternetAddress.anyIPv4, port);
  print('Backend listening on http://localhost:${server.port}');
}

// Permissive CORS so a Flutter *web* build can call the API during the labs.
const _corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
  'Access-Control-Allow-Headers': 'Origin, Content-Type, Authorization',
};

Handler _cors(Handler inner) => (Request request) async {
      if (request.method == 'OPTIONS') {
        return Response.ok('', headers: _corsHeaders);
      }
      final response = await inner(request);
      return response.change(headers: _corsHeaders);
    };
