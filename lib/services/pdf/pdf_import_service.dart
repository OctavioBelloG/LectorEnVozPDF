import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../data/models/book.dart';
import '../../data/repositories/book_repository.dart';
import '../../data/repositories/segment_repository.dart';
import 'pdf_extract_isolate.dart';

/// Selecciona un PDF, lo copia al almacenamiento interno de la app y lanza
/// la extracción en un Isolate. El progreso se refleja en la tabla `books`.
class PdfImportService {
  PdfImportService(this._books, this._segments);

  final BookRepository _books;
  final SegmentRepository _segments;
  final _running = <int, Isolate>{};

  bool isImporting(int bookId) => _running.containsKey(bookId);

  /// Devuelve el id del libro creado, o `null` si el usuario canceló.
  Future<int?> pickAndImport() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    if (files.isEmpty) return null;
    final picked = files.first;

    final dir = Directory(
      p.join((await getApplicationDocumentsDirectory()).path, 'books'),
    );
    await dir.create(recursive: true);
    final dest = File(
      p.join(dir.path, '${DateTime.now().millisecondsSinceEpoch}.pdf'),
    );
    final sink = dest.openWrite();
    try {
      await sink.addStream(picked.readAsByteStream());
    } finally {
      await sink.close();
    }

    final id = await _books.insertImporting(
      title: _titleFrom(picked.name),
      filePath: dest.path,
    );
    unawaited(_run(id, dest.path));
    return id;
  }

  /// Reanuda importaciones interrumpidas (p. ej. la app se cerró a medias).
  Future<void> resumePending() async {
    for (final book in await _books.all()) {
      if (book.status == BookStatus.importing && !isImporting(book.id)) {
        unawaited(_run(book.id, book.filePath));
      }
    }
  }

  /// Reintenta un libro cuya importación falló.
  void retry(Book book) {
    if (!isImporting(book.id)) unawaited(_run(book.id, book.filePath));
  }

  void cancel(int bookId) {
    _running.remove(bookId)?.kill(priority: Isolate.immediate);
  }

  /// Borra el libro, sus datos y el PDF copiado.
  Future<void> deleteBook(Book book) async {
    cancel(book.id);
    await _books.delete(book.id);
    final f = File(book.filePath);
    if (await f.exists()) await f.delete();
  }

  Future<void> _run(int bookId, String path) async {
    await _segments.deleteForBook(bookId);
    await _books.update(bookId, {
      'status': BookStatus.importing.name,
      'imported_pages': 0,
      'segment_count': 0,
      'error': null,
    });

    final port = ReceivePort();
    final exitPort = ReceivePort();
    final Isolate isolate;
    try {
      isolate = await Isolate.spawn(
        pdfExtractEntry,
        (port.sendPort, path),
        onExit: exitPort.sendPort,
        onError: exitPort.sendPort,
      );
    } catch (e) {
      port.close();
      exitPort.close();
      await _fail(bookId, 'No se pudo iniciar la importación: $e');
      return;
    }
    _running[bookId] = isolate;

    // Si el Isolate muere sin mandar Done/Failed (o se cancela), cerramos.
    exitPort.listen((_) {
      // Da tiempo a que lleguen los últimos mensajes antes de cerrar.
      Timer(const Duration(milliseconds: 300), port.close);
      exitPort.close();
    });

    var count = 0;
    var finished = false;
    await for (final msg in port) {
      if (!_running.containsKey(bookId)) break; // cancelado / borrado
      switch (msg) {
        case ExtractStarted(:final pageCount):
          await _books.update(bookId, {'page_count': pageCount});
        case ExtractBatch(:final pagesDone, :final pages, :final texts):
          await _segments.insertBatch(bookId, count, [
            for (var i = 0; i < texts.length; i++)
              (page: pages[i], text: texts[i]),
          ]);
          count += texts.length;
          await _books.update(bookId, {
            'imported_pages': pagesDone,
            'segment_count': count,
          });
        case ExtractDone():
          finished = true;
          if (count == 0) {
            await _fail(
              bookId,
              'El PDF no tiene texto seleccionable (¿es un escaneo?).',
            );
          } else {
            await _books.update(bookId, {'status': BookStatus.ready.name});
          }
          port.close();
        case ExtractFailed(:final message):
          finished = true;
          await _fail(bookId, message);
          port.close();
      }
    }

    final wasCancelled = _running.remove(bookId) == null;
    if (!finished && !wasCancelled) {
      await _fail(bookId, 'La importación se interrumpió.');
    }
  }

  Future<void> _fail(int bookId, String message) => _books.update(bookId, {
        'status': BookStatus.error.name,
        'error': message,
      });

  static String _titleFrom(String fileName) {
    final base = p.basenameWithoutExtension(fileName)
        .replaceAll(RegExp(r'[_]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return base.isEmpty ? 'Sin título' : base;
  }
}
