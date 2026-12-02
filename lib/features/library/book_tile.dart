import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/book.dart';
import '../../shared/widgets/bento_card.dart';
import '../../shared/widgets/progress_ring.dart';
import 'book_actions.dart';

/// Fila de libro para Inicio y Biblioteca.
class BookTile extends ConsumerWidget {
  const BookTile({super.key, required this.book, required this.accentIndex});

  final Book book;
  final int accentIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final accent = AppColors.accentFor(accentIndex);

    final Widget leading = switch (book.status) {
      BookStatus.importing => ProgressRing(
          value: book.importProgress,
          color: accent,
          child: const Icon(Icons.downloading_rounded, size: 22),
        ),
      BookStatus.error => CircleAvatar(
          radius: 26,
          backgroundColor: theme.colorScheme.error.withValues(alpha: 0.15),
          foregroundColor: theme.colorScheme.error,
          child: const Icon(Icons.error_outline_rounded),
        ),
      BookStatus.ready => book.finished
          ? CircleAvatar(
              radius: 26,
              backgroundColor: accent,
              foregroundColor: AppColors.onAccent,
              child: const Icon(Icons.check_rounded),
            )
          : ProgressRing(value: book.progress, color: accent),
    };

    return BentoCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 4, 14),
      radius: 24,
      onTap: () => BookActions.open(context, ref, book),
      onLongPress: () => BookActions.showMenu(context, ref, book),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  book.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  BookActions.subtitle(book),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: book.status == BookStatus.error
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Opciones de ${book.title}',
            icon: const Icon(Icons.more_vert_rounded),
            onPressed: () => BookActions.showMenu(context, ref, book),
          ),
        ],
      ),
    );
  }
}
