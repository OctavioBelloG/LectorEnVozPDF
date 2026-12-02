import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lector/services/pdf/pdf_extract_isolate.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

void main() {
  test('el Isolate extrae el texto página por página', () async {
    final dir = await Directory.systemTemp.createTemp('lector_test');
    addTearDown(() => dir.delete(recursive: true));

    final doc = PdfDocument();
    final font = PdfStandardFont(PdfFontFamily.helvetica, 12);
    for (final text in ['Primera pagina del libro.', 'Segunda pagina.']) {
      doc.pages.add().graphics.drawString(text, font,
          bounds: const Rect.fromLTWH(20, 20, 400, 40));
    }
    doc.pages.add(); // página en blanco
    final file = File('${dir.path}/libro.pdf')
      ..writeAsBytesSync(await doc.save());
    doc.dispose();

    final port = ReceivePort();
    await Isolate.spawn(pdfExtractEntry, (port.sendPort, file.path));

    final pages = <int>[];
    final texts = <String>[];
    int? pageCount;
    await for (final msg in port) {
      switch (msg) {
        case ExtractStarted(pageCount: final n):
          pageCount = n;
        case ExtractBatch(pages: final p, texts: final t):
          pages.addAll(p);
          texts.addAll(t);
        case ExtractDone():
          port.close();
        case ExtractFailed(:final message):
          fail(message);
      }
    }

    expect(pageCount, 3);
    expect(pages, [0, 1]);
    expect(texts[0], contains('Primera pagina'));
    expect(texts[1], contains('Segunda pagina'));
  });

  test('un archivo inválido produce ExtractFailed', () async {
    final dir = await Directory.systemTemp.createTemp('lector_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/roto.pdf')..writeAsStringSync('no es pdf');

    final port = ReceivePort();
    await Isolate.spawn(pdfExtractEntry, (port.sendPort, file.path));
    final msg = await port.first;
    expect(msg, isA<ExtractFailed>());
  });
}
