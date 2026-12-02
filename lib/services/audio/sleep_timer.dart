import 'dart:async';

/// Temporizador de apagado: por minutos o al terminar la página actual.
class SleepTimer {
  SleepTimer({required this.onFire, required this.onChanged});

  static const presets = [10, 15, 30, 45, 60];

  final void Function() onFire;
  final void Function() onChanged;

  Timer? _timer;
  DateTime? _endsAt;

  /// Página (0-based) en la que se activó "fin de página".
  int? _endOfPage;

  DateTime? get endsAt => _endsAt;
  bool get endOfPage => _endOfPage != null;
  bool get isActive => _endsAt != null || _endOfPage != null;

  void startMinutes(int minutes) {
    cancel(notify: false);
    _endsAt = DateTime.now().add(Duration(minutes: minutes));
    _timer = Timer(Duration(minutes: minutes), _fire);
    onChanged();
  }

  void startEndOfPage(int currentPage) {
    cancel(notify: false);
    _endOfPage = currentPage;
    onChanged();
  }

  /// Llamado por el reproductor antes de leer un fragmento. Devuelve `true`
  /// si hay que detenerse porque se pasó a otra página.
  bool shouldStopAtPage(int page) {
    final p = _endOfPage;
    if (p == null || page == p) return false;
    cancel();
    return true;
  }

  void _fire() {
    cancel();
    onFire();
  }

  void cancel({bool notify = true}) {
    _timer?.cancel();
    _timer = null;
    _endsAt = null;
    _endOfPage = null;
    if (notify) onChanged();
  }
}
