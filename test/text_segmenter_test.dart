import 'package:flutter_test/flutter_test.dart';
import 'package:lector/core/tts/speech_rate.dart';
import 'package:lector/core/utils/text_segmenter.dart';

void main() {
  group('TextSegmenter', () {
    test('une líneas de un párrafo y separa párrafos por línea vacía', () {
      const raw = 'Esta es la primera línea de un párrafo que\n'
          'continúa en la segunda línea.\n'
          '\n'
          'Segundo párrafo.';
      expect(TextSegmenter.segmentPage(raw), [
        'Esta es la primera línea de un párrafo que continúa en la segunda línea.',
        'Segundo párrafo.',
      ]);
    });

    test('reconstruye palabras cortadas con guion y quita números de página',
        () {
      const raw = 'La lectura en voz al-\nta es muy cómoda para todos.\n12\n';
      expect(TextSegmenter.segmentPage(raw),
          ['La lectura en voz alta es muy cómoda para todos.']);
    });

    test('corta párrafos largos por oraciones sin pasar el máximo', () {
      final sentence = 'Esta es una oración de prueba bastante normal. ';
      final raw = sentence * 60; // ~2900 caracteres
      final out = TextSegmenter.segmentPage(raw, max: 500);
      expect(out.length, greaterThan(1));
      expect(out.every((s) => s.length <= 500), isTrue);
      expect(out.join(' ').replaceAll(' ', ''),
          raw.trim().replaceAll(' ', ''));
    });

    test('corta oraciones sin puntos sin perder caracteres', () {
      final raw = List.generate(300, (i) => 'palabra$i').join(' ');
      final out = TextSegmenter.segmentPage(raw, max: 200);
      expect(out.every((s) => s.length <= 200), isTrue);
      expect(out.join(' '), raw);
    });

    test('ignora páginas sin texto útil', () {
      expect(TextSegmenter.segmentPage('  \n 3 \n\n'), isEmpty);
    });
  });

  group('SpeechRate', () {
    test('mapea 1.0x–3.0x al valor del plugin (x / 2)', () {
      expect(SpeechRate.toPlugin(1.0), 0.5);
      expect(SpeechRate.toPlugin(3.0), 1.5);
      expect(SpeechRate.toPlugin(5.0), 1.5);
      expect(SpeechRate.clamp(1.3), 1.25);
    });

    test('etiquetas', () {
      expect(SpeechRate.label(1.0), '1x');
      expect(SpeechRate.label(1.25), '1.25x');
      expect(SpeechRate.label(1.5), '1.5x');
      expect(SpeechRate.label(3.0), '3x');
    });
  });
}
