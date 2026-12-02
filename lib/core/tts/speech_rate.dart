/// Velocidades que ve el usuario (1.0x–3.0x) y su conversión al valor de
/// `FlutterTts.setSpeechRate`.
///
/// En Android, flutter_tts multiplica el valor por 2 antes de pasarlo a
/// `TextToSpeech.setSpeechRate` (donde 1.0 = velocidad normal). Por eso
/// 1.0x → 0.5 y 3.0x → 1.5.
abstract final class SpeechRate {
  static const min = 1.0;
  static const max = 3.0;
  static const step = 0.25;
  static const normal = 1.0;

  static const presets = [1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0];

  static double clamp(double x) {
    final snapped = (x / step).round() * step;
    return snapped.clamp(min, max).toDouble();
  }

  static double toPlugin(double multiplier) => clamp(multiplier) / 2.0;

  static String label(double x) {
    final s = x.toStringAsFixed(2);
    final trimmed = s.endsWith('0') ? s.substring(0, s.length - 1) : s;
    return '${trimmed.endsWith('.0') ? trimmed.substring(0, trimmed.length - 2) : trimmed}x';
  }
}
