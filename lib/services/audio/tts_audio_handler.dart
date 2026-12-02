import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/tts/speech_rate.dart';
import '../../data/models/book.dart';
import '../../data/models/segment.dart';
import '../../data/repositories/book_repository.dart';
import '../../data/repositories/segment_repository.dart';
import '../../data/repositories/stats_repository.dart';
import 'sleep_timer.dart';

/// Estado del reproductor que consume la UI.
class ReaderState {
  const ReaderState({
    this.book,
    this.segment,
    this.segmentIndex = 0,
    this.page = 0,
    this.playing = false,
    this.speed = SpeechRate.normal,
    this.sleepEndsAt,
    this.sleepEndOfPage = false,
    this.error,
  });

  final Book? book;
  final Segment? segment;
  final int segmentIndex;
  final int page;
  final bool playing;
  final double speed;
  final DateTime? sleepEndsAt;
  final bool sleepEndOfPage;
  final String? error;

  bool get hasBook => book != null;
  bool get sleepActive => sleepEndsAt != null || sleepEndOfPage;

  double get progress {
    final total = book?.segmentCount ?? 0;
    return total == 0 ? 0 : (segmentIndex / total).clamp(0.0, 1.0);
  }
}

/// Rango de la palabra que el TTS está pronunciando dentro del fragmento.
typedef WordRange = ({int segmentIndex, int start, int end});

class TtsVoice {
  const TtsVoice(this.name, this.locale);
  final String name;
  final String locale;
}

/// Reproduce un libro fragmento a fragmento con el TTS nativo y lo expone a
/// audio_service (notificación, pantalla de bloqueo, auriculares).
class TtsAudioHandler extends BaseAudioHandler {
  TtsAudioHandler({
    required BookRepository books,
    required SegmentRepository segments,
    required StatsRepository stats,
    required SharedPreferences prefs,
  })  : _books = books,
        _segments = segments,
        _stats = stats,
        _prefs = prefs {
    _sleep = SleepTimer(onFire: () => pause(), onChanged: _emit);
    _speed = SpeechRate.clamp(prefs.getDouble(_kSpeed) ?? SpeechRate.normal);
    _broadcastPlayback();
  }

  static const _kSpeed = 'tts_speed';
  static const _kPitch = 'tts_pitch';
  static const _kVoiceName = 'tts_voice_name';
  static const _kVoiceLocale = 'tts_voice_locale';

  final BookRepository _books;
  final SegmentRepository _segments;
  final StatsRepository _stats;
  final SharedPreferences _prefs;
  late final SleepTimer _sleep;

  FlutterTts? _tts;
  Future<FlutterTts>? _ttsInit;
  bool _sessionReady = false;

  Book? _book;
  int _index = 0;
  int _page = 0;
  bool _playing = false;
  double _speed = SpeechRate.normal;
  String? _error;

  /// Cada reproducción tiene un token; al pausar/saltar se incrementa y el
  /// bucle anterior termina por sí solo.
  int _token = 0;
  Completer<bool>? _utterance;

  // Ventana de fragmentos en memoria (nunca el libro entero).
  List<Segment> _window = const [];
  int _windowStart = 0;
  Segment? _current;

  final _listen = Stopwatch();

  final _stateCtrl = StreamController<ReaderState>.broadcast();
  final _wordCtrl = StreamController<WordRange?>.broadcast();

  Stream<ReaderState> get stateStream => _stateCtrl.stream;
  Stream<WordRange?> get wordStream => _wordCtrl.stream;

  ReaderState get state => ReaderState(
        book: _book,
        segment: _current,
        segmentIndex: _index,
        page: _page,
        playing: _playing,
        speed: _speed,
        sleepEndsAt: _sleep.endsAt,
        sleepEndOfPage: _sleep.endOfPage,
        error: _error,
      );

  double get speed => _speed;
  double get pitch => _prefs.getDouble(_kPitch) ?? 1.0;
  String? get voiceName => _prefs.getString(_kVoiceName);

  // ---------------------------------------------------------------- TTS

  Future<FlutterTts> _ensureTts() => _ttsInit ??= _initTts();

  Future<FlutterTts> _initTts() async {
    final tts = FlutterTts();
    await tts.awaitSpeakCompletion(false);
    tts.setCompletionHandler(() => _endUtterance(true));
    // onCancel no se usa: puede llegar tarde (del stop() anterior) y cortar
    // el fragmento siguiente. _silence() ya resuelve la locución en curso.
    tts.setErrorHandler((msg) {
      _error = 'Error del motor de voz: $msg';
      _endUtterance(false);
    });
    tts.setProgressHandler((text, start, end, word) {
      _wordCtrl.add((segmentIndex: _index, start: start, end: end));
    });
    await tts.setSpeechRate(SpeechRate.toPlugin(_speed));
    await tts.setPitch(pitch);
    final name = _prefs.getString(_kVoiceName);
    final locale = _prefs.getString(_kVoiceLocale);
    if (name != null && locale != null) {
      await tts.setVoice({'name': name, 'locale': locale});
    }
    _tts = tts;
    return tts;
  }

  void _endUtterance(bool ok) {
    final c = _utterance;
    _utterance = null;
    if (c != null && !c.isCompleted) c.complete(ok);
  }

  Future<bool> _speak(String text) async {
    final tts = await _ensureTts();
    final c = Completer<bool>();
    _utterance = c;
    final result = await tts.speak(text);
    if (result != 1 && !c.isCompleted) {
      _error ??= 'El motor de voz rechazó el texto.';
      _endUtterance(false);
    }
    return c.future;
  }

  Future<void> _silence() async {
    _endUtterance(false);
    _wordCtrl.add(null);
    await _tts?.stop();
  }

  Future<void> _ensureSession() async {
    if (_sessionReady) return;
    _sessionReady = true;
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());
    session.interruptionEventStream.listen((e) {
      if (e.begin && e.type != AudioInterruptionType.duck) pause();
    });
    session.becomingNoisyEventStream.listen((_) => pause());
  }

  /// Voces instaladas que funcionan sin conexión.
  Future<List<TtsVoice>> offlineVoices() async {
    final tts = await _ensureTts();
    final raw = await tts.getVoices;
    final out = <TtsVoice>[];
    if (raw is List) {
      for (final v in raw) {
        if (v is! Map) continue;
        if ('${v['network_required'] ?? '0'}' == '1') continue;
        final name = v['name']?.toString();
        final locale = v['locale']?.toString();
        if (name == null || locale == null) continue;
        out.add(TtsVoice(name, locale));
      }
    }
    out.sort((a, b) {
      final ea = a.locale.startsWith('es') ? 0 : 1;
      final eb = b.locale.startsWith('es') ? 0 : 1;
      if (ea != eb) return ea - eb;
      final c = a.locale.compareTo(b.locale);
      return c != 0 ? c : a.name.compareTo(b.name);
    });
    return out;
  }

  Future<void> setVoice(TtsVoice? voice) async {
    if (voice == null) {
      await _prefs.remove(_kVoiceName);
      await _prefs.remove(_kVoiceLocale);
      // Volver a la voz por defecto requiere un motor nuevo.
      await _silence();
      _ttsInit = null;
      _tts = null;
    } else {
      await _prefs.setString(_kVoiceName, voice.name);
      await _prefs.setString(_kVoiceLocale, voice.locale);
      final tts = await _ensureTts();
      await tts.setVoice({'name': voice.name, 'locale': voice.locale});
    }
    await _restartIfPlaying();
  }

  /// Reproduce una frase corta para probar voz/velocidad desde Ajustes.
  Future<void> preview(String text) async {
    if (_playing) return;
    final tts = await _ensureTts();
    await tts.stop();
    await tts.speak(text);
  }

  @override
  Future<void> setSpeed(double speed) async {
    _speed = SpeechRate.clamp(speed);
    await _prefs.setDouble(_kSpeed, _speed);
    await _tts?.setSpeechRate(SpeechRate.toPlugin(_speed));
    _emit();
    await _restartIfPlaying();
  }

  Future<void> setPitchValue(double value) async {
    final v = value.clamp(0.5, 2.0).toDouble();
    await _prefs.setDouble(_kPitch, v);
    await _tts?.setPitch(v);
    await _restartIfPlaying();
  }

  // ----------------------------------------------------------- Libro

  /// Abre un libro en su posición guardada (o en [atSegment]).
  Future<void> openBook(int bookId, {int? atSegment, bool play = true}) async {
    final book = await _books.byId(bookId);
    if (book == null || !book.isReady) return;
    if (_book?.id != bookId) {
      await _halt();
      _window = const [];
      _book = book;
      _index = atSegment ??
          (book.finished || book.currentSegment >= book.segmentCount
              ? 0
              : book.currentSegment);
    } else {
      _book = book;
      if (atSegment != null) return jumpTo(atSegment, play: play);
    }
    _error = null;
    await _loadCurrent();
    await _persist();
    if (play) {
      await this.play();
    } else {
      _emit();
    }
  }

  /// Cierra el libro si es el que suena (p. ej. antes de borrarlo).
  Future<void> closeBook(int bookId) async {
    if (_book?.id != bookId) return;
    await _halt();
    _book = null;
    _current = null;
    _window = const [];
    mediaItem.add(null);
    _emit();
  }

  /// Refresca datos del libro abierto (tras reiniciar progreso, etc.).
  Future<void> reloadBook() async {
    final id = _book?.id;
    if (id == null) return;
    final b = await _books.byId(id);
    if (b == null) return closeBook(id);
    final wasPlaying = _playing;
    await _halt();
    _book = b;
    _index = b.currentSegment.clamp(0, b.segmentCount > 0 ? b.segmentCount - 1 : 0);
    await _loadCurrent();
    if (wasPlaying) await play();
    _emit();
  }

  Future<Segment?> _segmentAt(int idx) async {
    final book = _book;
    if (book == null || idx < 0 || idx >= book.segmentCount) return null;
    final rel = idx - _windowStart;
    if (rel >= 0 && rel < _window.length) return _window[rel];
    _windowStart = idx > 5 ? idx - 5 : 0;
    _window = await _segments.range(book.id, _windowStart, 60);
    final r = idx - _windowStart;
    return r >= 0 && r < _window.length ? _window[r] : null;
  }

  Future<void> _loadCurrent() async {
    _current = await _segmentAt(_index);
    if (_current != null) _page = _current!.page;
    _updateMediaItem();
  }

  Future<void> _persist({bool? finished}) async {
    final b = _book;
    if (b == null) return;
    // Volver a escuchar un libro terminado lo marca de nuevo "en progreso".
    if (finished == null && b.finished && _index < b.segmentCount - 1) {
      finished = false;
    }
    await _books.saveProgress(b.id,
        segment: _index, page: _page, finished: finished);
    if (finished != null) _book = await _books.byId(b.id) ?? b;
  }

  Future<void> _flushListening() async {
    final ms = _listen.elapsedMilliseconds;
    _listen
      ..reset()
      ..stop();
    if (_playing) _listen.start();
    final b = _book;
    if (ms < 500 || b == null) return;
    await _stats.addListening(ms);
    await _books.addListened(b.id, ms);
  }

  // -------------------------------------------------------- Controles

  @override
  Future<void> play() async {
    final book = _book;
    if (book == null || _playing) return;
    if (book.finished && _index >= book.segmentCount - 1) {
      _index = 0;
      await _loadCurrent();
    }
    await _ensureSession();
    await (await AudioSession.instance).setActive(true);
    _playing = true;
    _error = null;
    _listen
      ..reset()
      ..start();
    _emit();
    unawaited(_loop(++_token));
  }

  @override
  Future<void> pause() async {
    if (!_playing) return;
    await _halt();
    _emit();
  }

  Future<void> togglePlay() => _playing ? pause() : play();

  @override
  Future<void> stop() async {
    await _halt();
    playbackState.add(playbackState.value.copyWith(
      processingState: AudioProcessingState.idle,
      playing: false,
    ));
    _emit();
    await super.stop();
  }

  @override
  Future<void> skipToNext() => jumpTo(_index + 1);

  @override
  Future<void> skipToPrevious() => jumpTo(_index - 1);

  @override
  Future<void> fastForward() => nextPage();

  @override
  Future<void> rewind() => previousPage();

  /// Salta a un fragmento concreto (tocar un párrafo, marcador, etc.).
  Future<void> jumpTo(int idx, {bool? play}) async {
    final book = _book;
    if (book == null) return;
    final target = idx.clamp(0, book.segmentCount - 1);
    final resume = play ?? _playing;
    await _halt();
    _index = target;
    await _loadCurrent();
    await _persist();
    if (resume) {
      await this.play();
    } else {
      _emit();
    }
  }

  Future<void> nextPage() async {
    final book = _book;
    if (book == null) return;
    final s = await _segments.firstAtOrAfterPage(book.id, _page + 1);
    if (s != null) await jumpTo(s.index);
  }

  Future<void> previousPage() async {
    final book = _book;
    if (book == null || _page == 0) return;
    final s = await _segments.firstAtOrBeforePage(book.id, _page - 1);
    if (s != null) await jumpTo(s.index);
  }

  /// Ir a una página (0-based); si no tiene texto, la siguiente que tenga.
  Future<void> goToPage(int page) async {
    final book = _book;
    if (book == null) return;
    final s = await _segments.firstAtOrAfterPage(book.id, page) ??
        await _segments.firstAtOrBeforePage(book.id, page);
    if (s != null) await jumpTo(s.index);
  }

  void setSleepMinutes(int minutes) => _sleep.startMinutes(minutes);
  void setSleepEndOfPage() => _sleep.startEndOfPage(_page);
  void cancelSleep() => _sleep.cancel();

  Future<void> _restartIfPlaying() async {
    if (!_playing) return;
    await _halt();
    await play();
  }

  /// Detiene el habla sin cambiar de posición.
  Future<void> _halt() async {
    _token++;
    final was = _playing;
    _playing = false;
    await _silence();
    if (was) {
      await _flushListening();
      await _persist();
    }
    _listen.stop();
  }

  Future<void> _loop(int token) async {
    while (token == _token && _playing) {
      final seg = await _segmentAt(_index);
      if (token != _token) return;
      if (seg == null) {
        await _finishBook();
        return;
      }
      if (_sleep.shouldStopAtPage(seg.page)) {
        await pause();
        return;
      }
      final pageChanged = seg.page != _page;
      _current = seg;
      _page = seg.page;
      _emit();
      if (pageChanged) _updateMediaItem();
      unawaited(_persist());

      final ok = await _speak(seg.text);
      if (token != _token) return;
      if (!ok) {
        await pause();
        return;
      }
      _wordCtrl.add(null);
      unawaited(_flushListening());
      _index++;
    }
  }

  Future<void> _finishBook() async {
    final b = _book;
    if (b == null) return;
    _index = b.segmentCount - 1;
    await _halt();
    await _persist(finished: true);
    _book = await _books.byId(b.id);
    _emit();
  }

  // ------------------------------------------------- Estado / sistema

  void _updateMediaItem() {
    final b = _book;
    if (b == null) return;
    mediaItem.add(MediaItem(
      id: 'book-${b.id}',
      title: b.title,
      artist: 'Página ${_page + 1} de ${b.pageCount}',
      album: 'Lector',
    ));
  }

  void _emit() {
    _broadcastPlayback();
    if (!_stateCtrl.isClosed) _stateCtrl.add(state);
  }

  void _broadcastPlayback() {
    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        _playing ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
        MediaControl.stop,
      ],
      systemActions: const {
        MediaAction.play,
        MediaAction.pause,
        MediaAction.playPause,
        MediaAction.skipToNext,
        MediaAction.skipToPrevious,
        MediaAction.stop,
        MediaAction.fastForward,
        MediaAction.rewind,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: _book == null
          ? AudioProcessingState.idle
          : AudioProcessingState.ready,
      playing: _playing,
      queueIndex: _index,
    ));
  }
}
