import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/book.dart';
import '../../providers/providers.dart';
import '../player/player_screen.dart';

/// Acciones sobre libros compartidas por Inicio y Biblioteca.
abstract final class BookActions {
  static Future<void> import(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final id = await ref.read(importServiceProvider).pickAndImport();
      if (id != null) {
        messenger.showSnackBar(const SnackBar(
          content: Text('Importando el PDF… puedes seguir usando la app.'),
        ));
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se pudo abrir el archivo: $e')),
      );
    }
  }

  static Future<void> open(
    BuildContext context,
    WidgetRef ref,
    Book book, {
    int? atSegment,
  }) async {
    switch (book.status) {
      case BookStatus.importing:
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
            'Aún se está importando (${(book.importProgress * 100).round()}%).',
          ),
        ));
      case BookStatus.error:
        await _showError(context, ref, book);
      case BookStatus.ready:
        final handler = ref.read(audioHandlerProvider);
        await handler.openBook(book.id, atSegment: atSegment);
        if (context.mounted) await PlayerScreen.open(context);
    }
  }

  static Future<void> _showError(
      BuildContext context, WidgetRef ref, Book book) async {
    final retry = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('No se pudo importar'),
        content: Text(book.error ?? 'Error desconocido.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cerrar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reintentar'),
          ),
        ],
      ),
    );
    if (retry == true) ref.read(importServiceProvider).retry(book);
  }

  static Future<void> showMenu(
      BuildContext context, WidgetRef ref, Book book) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Text(
                  book.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
              ),
              if (book.isReady)
                ListTile(
                  leading: const Icon(Icons.restart_alt_rounded),
                  title: const Text('Reiniciar progreso'),
                  onTap: () => Navigator.pop(ctx, 'reset'),
                ),
              ListTile(
                leading: Icon(Icons.delete_outline_rounded,
                    color: Theme.of(ctx).colorScheme.error),
                title: Text('Eliminar',
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                onTap: () => Navigator.pop(ctx, 'delete'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    switch (action) {
      case 'reset':
        await ref.read(bookRepositoryProvider).resetProgress(book.id);
        await ref.read(audioHandlerProvider).reloadBook();
      case 'delete':
        await confirmDelete(context, ref, book);
    }
  }

  static Future<bool> confirmDelete(
      BuildContext context, WidgetRef ref, Book book) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar libro?'),
        content: Text(
          '“${book.title}” se borrará junto con su progreso y marcadores.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    await ref.read(audioHandlerProvider).closeBook(book.id);
    await ref.read(importServiceProvider).deleteBook(book);
    return true;
  }

  static String subtitle(Book book) => switch (book.status) {
        BookStatus.importing => book.pageCount == 0
            ? 'Preparando…'
            : 'Importando · ${(book.importProgress * 100).round()}%',
        BookStatus.error => 'Error al importar · toca para ver',
        BookStatus.ready => book.finished
            ? 'Terminado · ${book.pageCount} págs.'
            : !book.isStarted
                ? 'Sin empezar · ${book.pageCount} págs.'
                : 'Página ${book.currentPage + 1} de ${book.pageCount}',
      };
}
