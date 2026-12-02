import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/theme_controller.dart';
import 'data/db/app_database.dart';
import 'data/repositories/book_repository.dart';
import 'data/repositories/segment_repository.dart';
import 'data/repositories/stats_repository.dart';
import 'providers/providers.dart';
import 'services/audio/tts_audio_handler.dart';
import 'services/pdf/pdf_import_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  // Las instancias se crean aquí porque el AudioHandler debe existir antes
  // de runApp y compartir los mismos repositorios que la UI.
  final database = AppDatabase();
  final books = BookRepository(database);
  final segments = SegmentRepository(database);
  final stats = StatsRepository(database);

  final handler = await AudioService.init(
    builder: () => TtsAudioHandler(
      books: books,
      segments: segments,
      stats: stats,
      prefs: prefs,
    ),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.lector.audio',
      androidNotificationChannelName: 'Reproducción',
      androidNotificationChannelDescription: 'Controles de lectura en voz alta',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
      notificationColor: AppColors.lavender,
    ),
  );

  final importer = PdfImportService(books, segments);
  // Reanuda importaciones que quedaron a medias si la app se cerró.
  importer.resumePending();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        databaseProvider.overrideWithValue(database),
        bookRepositoryProvider.overrideWithValue(books),
        segmentRepositoryProvider.overrideWithValue(segments),
        statsRepositoryProvider.overrideWithValue(stats),
        importServiceProvider.overrideWithValue(importer),
        audioHandlerProvider.overrideWithValue(handler),
      ],
      child: const LectorApp(),
    ),
  );
}
