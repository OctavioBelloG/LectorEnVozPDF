import 'dart:io';
import 'dart:isolate';

import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../../core/utils/text_segmenter.dart';

/// Mensajes que el Isolate envía al hilo principal.
sealed class ExtractMessage {
  const ExtractMessage();
}

class ExtractStarted extends ExtractMessage {
  const ExtractStarted(this.pageCount);
  final int pageCount;
}

class ExtractBatch extends ExtractMessage {
  const ExtractBatch(this.pagesDone, this.pages, this.texts);
  final int pagesDone;

  /// Listas paralelas (página, texto) para que el envío entre Isolates sea
  /// barato (solo tipos primitivos).
  final List<int> pages;
  final List<String> texts;
}

class ExtractDone extends ExtractMessage {
  const ExtractDone();
}

class ExtractFailed extends ExtractMessage {
  const ExtractFailed(this.message);
  final String message;
}

/// Punto de entrada del Isolate: abre el PDF y extrae el texto página por
/// página, enviando lotes para que el hilo principal los guarde en SQLite
/// sin acumular el libro completo en memoria.
void pdfExtractEntry((SendPort, String) args) {
  final (out, path) = args;
  PdfDocument? document;
  try {
    document = PdfDocument(inputBytes: File(path).readAsBytesSync());
    final pageCount = document.pages.count;
    out.send(ExtractStarted(pageCount));

    final extractor = PdfTextExtractor(document);
    var pages = <int>[];
    var texts = <String>[];

    for (var i = 0; i < pageCount; i++) {
      String raw;
      try {
        raw = extractor.extractText(startPageIndex: i, endPageIndex: i);
      } catch (_) {
        raw = ''; // Una página corrupta no aborta todo el libro.
      }
      for (final t in TextSegmenter.segmentPage(raw)) {
        pages.add(i);
        texts.add(t);
      }
      final last = i == pageCount - 1;
      if (last || (i + 1) % 8 == 0 || texts.length >= 200) {
        out.send(ExtractBatch(i + 1, pages, texts));
        pages = <int>[];
        texts = <String>[];
      }
    }
    out.send(const ExtractDone());
  } catch (e) {
    final msg = e.toString().toLowerCase();
    out.send(ExtractFailed(
      msg.contains('password') || msg.contains('encrypt')
          ? 'El PDF está protegido con contraseña.'
          : 'No se pudo leer el PDF: $e',
    ));
  } finally {
    document?.dispose();
  }
}
