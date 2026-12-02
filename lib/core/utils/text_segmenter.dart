/// Limpia el texto extraído de una página PDF y lo divide en fragmentos
/// aptos para TTS: párrafos completos cuando caben, y si no, grupos de
/// oraciones de como máximo [maxChars] caracteres.
///
/// Es Dart puro (sin Flutter) para poder ejecutarse dentro del Isolate de
/// importación y probarse con tests unitarios.
abstract final class TextSegmenter {
  static const maxChars = 1000;

  static final _sentenceEnd = RegExp(r'[.!?…:;»"”)\]]$');
  static final _sentenceSplit = RegExp(r'(?<=[.!?…])\s+');
  static final _letter = RegExp(r'[A-Za-zÀ-ÖØ-öø-ÿ0-9]');
  static final _lowerStart = RegExp(r'^[a-zà-öø-ÿ]');
  static final _pageNumber =
      RegExp(r'^[\-–—\s]*(p[áa]g(ina)?\.?\s*)?\d{1,4}[\-–—\s]*$', caseSensitive: false);
  static final _spaces = RegExp(r'[ \t ]+');
  static final _control = RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F­]');

  static List<String> segmentPage(String raw, {int max = maxChars}) {
    final paragraphs = _paragraphs(raw);
    final out = <String>[];
    for (final p in paragraphs) {
      if (!_letter.hasMatch(p)) continue;
      if (p.length <= max) {
        out.add(p);
      } else {
        out.addAll(_splitLong(p, max));
      }
    }
    return out;
  }

  static List<String> _paragraphs(String raw) {
    final text = raw
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll(_control, '');
    final lines = text
        .split('\n')
        .map((l) => l.replaceAll(_spaces, ' ').trim())
        .toList();

    // Longitud "típica" de una línea llena (percentil 80): sirve para
    // detectar el final de un párrafo (línea corta terminada en punto).
    final lengths = lines.where((l) => l.isNotEmpty).map((l) => l.length).toList()
      ..sort();
    final typical =
        lengths.isEmpty ? 0 : lengths[((lengths.length - 1) * 0.8).round()];

    final paragraphs = <String>[];
    final buf = StringBuffer();
    String? prevLine;

    void flush() {
      final s = buf.toString().trim();
      if (s.isNotEmpty) paragraphs.add(s);
      buf.clear();
      prevLine = null;
    }

    for (final line in lines) {
      if (line.isEmpty) {
        flush();
        continue;
      }
      // Números de página / encabezados vacíos de contenido.
      if (_pageNumber.hasMatch(line)) continue;

      final prev = prevLine;
      if (prev == null) {
        buf.write(line);
      } else if (prev.endsWith('-') &&
          prev.length > 1 &&
          _letter.hasMatch(prev[prev.length - 2]) &&
          _lowerStart.hasMatch(line)) {
        // Palabra cortada con guion al final de línea: "pala-\nbra".
        final current = buf.toString();
        buf
          ..clear()
          ..write(current.substring(0, current.length - 1))
          ..write(line);
      } else if (_sentenceEnd.hasMatch(prev) &&
          typical > 0 &&
          prev.length < typical * 0.7) {
        flush();
        buf.write(line);
      } else {
        buf
          ..write(' ')
          ..write(line);
      }
      prevLine = line;
    }
    flush();
    return paragraphs;
  }

  static List<String> _splitLong(String paragraph, int max) {
    final out = <String>[];
    final buf = StringBuffer();
    for (final sentence in paragraph.split(_sentenceSplit)) {
      final pieces = sentence.length <= max ? [sentence] : _hardSplit(sentence, max);
      for (final piece in pieces) {
        if (buf.isNotEmpty && buf.length + 1 + piece.length > max) {
          out.add(buf.toString());
          buf.clear();
        }
        if (buf.isNotEmpty) buf.write(' ');
        buf.write(piece);
      }
    }
    if (buf.isNotEmpty) out.add(buf.toString());
    return out;
  }

  /// Oración sin puntos más larga que [max]: corta en comas o espacios.
  static List<String> _hardSplit(String s, int max) {
    final out = <String>[];
    var rest = s;
    while (rest.length > max) {
      // `end` = fin del trozo (exclusivo); `next` = inicio del resto.
      var end = rest.lastIndexOf(', ', max - 1);
      int next;
      if (end >= max ~/ 2) {
        end += 1; // conserva la coma
        next = end;
      } else {
        end = rest.lastIndexOf(' ', max);
        if (end <= 0) end = max;
        next = end;
      }
      out.add(rest.substring(0, end).trim());
      rest = rest.substring(next).trim();
    }
    if (rest.isNotEmpty) out.add(rest);
    return out;
  }
}
