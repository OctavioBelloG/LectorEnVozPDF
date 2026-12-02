# Lector — Plan de archivos

App Flutter Android-only (minSdk 24, targetSdk 35), 100% offline, lectura de PDFs con el TTS nativo.

**Decisiones de stack**
- Estado: **Riverpod** (`flutter_riverpod` 2.x, `Notifier`/`AsyncNotifier`, sin codegen).
- BD: **sqflite** — datos relacionales (libros → páginas → párrafos, marcadores, sesiones de escucha) y consultas paginadas por página, ideal para no cargar el libro entero en RAM.
- PDF: **syncfusion_flutter_pdf** — Dart puro, funciona dentro de un `Isolate` y permite extraer texto página por página.
- Audio: `flutter_tts` + `audio_service` + `audio_session`.
- Fuente: Plus Jakarta Sans **incluida en el APK** (`assets/fonts`, licencia OFL). No se usa `google_fonts` porque descarga en tiempo de ejecución.
- Preferencias simples (tema, voz, velocidad, pitch): `shared_preferences`.

## Estructura

```
lib/
  main.dart                         Bootstrap: prefs, AudioService.init, ProviderScope
  app.dart                          MaterialApp + temas
  core/
    theme/app_colors.dart           Paleta (pastel, claro, oscuro)               [F1 ✅]
    theme/app_theme.dart            ThemeData claro/oscuro, radios 28/18         [F1 ✅]
    theme/theme_controller.dart     ThemeMode persistente (Claro/Oscuro/Sistema) [F1 ✅]
    tts/speech_rate.dart            Mapeo 1.0x–3.0x → setSpeechRate             [F3 ✅]
    utils/text_segmenter.dart       Limpieza + división en párrafos/oraciones ≤ ~1000 chars [F2 ✅]
  data/
    db/app_database.dart            sqflite: esquema y migraciones              [F2 ✅]
    models/book.dart                Libro (título, ruta interna, páginas, progreso, estado)
    models/segment.dart             Fragmento de texto (book, page, index, text)
    models/bookmark.dart            Marcador (página, segmento, nota)
    repositories/book_repository.dart        CRUD libros + progreso exacto
    repositories/segment_repository.dart     Carga paginada de fragmentos por página
    repositories/bookmark_repository.dart
    repositories/stats_repository.dart       Tiempo escuchado / racha
  services/
    pdf/pdf_import_service.dart     file_picker → copia a app docs → lanza isolate [F2 ✅]
    pdf/pdf_extract_isolate.dart    Isolate: extrae página a página, envía lotes  [F2 ✅]
    audio/tts_audio_handler.dart    BaseAudioHandler: cola de fragmentos, play/pause,
                                    prev/next párrafo, stop, notificación          [F3 ✅]
    audio/sleep_timer.dart          10/15/30/45/60 min o "fin de página"           [F3 ✅]
  providers/                        Providers Riverpod que exponen repos/servicios [F2–F3]
  features/
    shell/app_shell.dart            3 pestañas + barra píldora + mini-reproductor [F1 ✅ / F4]
    home/home_screen.dart           Dashboard Bento                                [F1 esqueleto / F4]
    library/library_screen.dart     Lista, filtros, buscador, eliminar/reiniciar   [F4 ✅]
    settings/settings_screen.dart   Tema, voces offline, pitch, velocidad, stats   [F1 parcial / F4]
    player/player_screen.dart       Texto sincronizado + resaltado + auto-scroll   [F4 ✅]
    player/widgets/…                Controles, selector de velocidad, timer, marcadores
  shared/widgets/
    bento_card.dart                 Tarjeta base                                   [F1 ✅]
    floating_nav_bar.dart           Barra píldora oscura                           [F1 ✅]
    mini_player.dart                Barra compacta sobre la navegación             [F4 ✅]
    progress_ring.dart              Progreso circular                              [F4 ✅]
android/
  app/src/main/AndroidManifest.xml  Permisos + AudioService + MediaButtonReceiver + query TTS [F1 ✅]
  app/src/main/kotlin/.../MainActivity.kt   extiende AudioServiceActivity       [F1 ✅]
```

## Fases
1. **F1** — Estructura, dependencias, manifest, tema claro/oscuro, shell de navegación. ✅
2. **F2** — Importación de PDF en Isolate + BD (libros, fragmentos por página, progreso exacto). ✅
3. **F3** — Servicio TTS + audio_service (notificación, pantalla de bloqueo), velocidad, temporizador. ✅
4. **F4** — Pantallas Bento completas, reproductor con resaltado, `flutter analyze` + `flutter build apk --debug`. ✅
