import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/utils/format.dart';
import '../../data/models/book.dart';
import '../../data/repositories/stats_repository.dart';
import '../../providers/providers.dart';
import '../../shared/widgets/bento_card.dart';
import '../library/book_actions.dart';
import '../library/book_tile.dart';
import '../shell/app_shell.dart';

/// Dashboard Bento: continuar escuchando, estadísticas y recientes.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final books = ref.watch(booksProvider).valueOrNull ?? const <Book>[];
    final stats = ref.watch(statsProvider).valueOrNull ?? ListeningStats.empty;
    final openId = ref.watch(
        readerStateProvider.select((s) => s.valueOrNull?.book?.id));

    final featured = _featured(books, openId);
    final recent = books.where((b) => b.id != featured?.id).take(4).toList();

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 16, 20, AppShell.insetOf(context)),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _greeting(),
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text('¿Qué escuchamos?',
                        style: theme.textTheme.headlineMedium),
                  ],
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Importar PDF',
                onPressed: () => BookActions.import(context, ref),
                icon: const Icon(Icons.add_rounded),
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                tooltip:
                    isDark ? 'Cambiar a modo claro' : 'Cambiar a modo oscuro',
                onPressed: () => ref
                    .read(themeModeProvider.notifier)
                    .toggle(theme.brightness),
                icon: Icon(
                  isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            readOnly: true,
            onTap: () => ref.read(shellTabProvider.notifier).select(1),
            decoration: const InputDecoration(
              hintText: 'Buscar libros…',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 20),
          _ContinueCard(book: featured),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  color: AppColors.amber,
                  icon: Icons.headphones_rounded,
                  value: formatListening(stats.todayMs),
                  label: 'Hoy',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatTile(
                  color: AppColors.sky,
                  icon: Icons.local_fire_department_rounded,
                  value: '${stats.streakDays}',
                  label: stats.streakDays == 1 ? 'Día de racha' : 'Días de racha',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatTile(
                  color: AppColors.pink,
                  icon: Icons.emoji_events_rounded,
                  value: '${stats.finishedBooks}',
                  label: 'Terminados',
                ),
              ),
            ],
          ),
          if (recent.isNotEmpty) ...[
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text('Recientes', style: theme.textTheme.titleLarge),
                ),
                TextButton(
                  onPressed: () =>
                      ref.read(shellTabProvider.notifier).select(1),
                  child: const Text('Ver todo'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final b in recent)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: BookTile(
                    key: ValueKey(b.id), book: b, accentIndex: b.id),
              ),
          ],
        ],
      ),
    );
  }

  /// El libro abierto; si no, el último en progreso; si no, el más reciente.
  static Book? _featured(List<Book> books, int? openId) {
    final ready = books.where((b) => b.isReady).toList();
    if (ready.isEmpty) return null;
    return ready.where((b) => b.id == openId).firstOrNull ??
        ready.where((b) => b.isStarted && !b.finished).firstOrNull ??
        ready.first;
  }

  static String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Buenos días';
    if (h < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }
}

class _ContinueCard extends ConsumerWidget {
  const _ContinueCard({required this.book});
  final Book? book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final b = book;
    final playing = ref.watch(readerStateProvider
            .select((s) => s.valueOrNull?.playing ?? false)) &&
        ref.watch(readerStateProvider
                .select((s) => s.valueOrNull?.book?.id)) ==
            b?.id;

    return BentoCard(
      color: AppColors.lavender,
      padding: const EdgeInsets.all(24),
      onTap: b == null ? null : () => BookActions.open(context, ref, b),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Continuar escuchando',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          if (b == null) ...[
            Text(
              'Aún no hay libros',
              style: theme.textTheme.headlineSmall
                  ?.copyWith(color: AppColors.onAccent),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => BookActions.import(context, ref),
              icon: const Icon(Icons.upload_file_rounded),
              label: const Text('Importar un PDF'),
            ),
          ] else ...[
            Text(
              b.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.headlineSmall
                  ?.copyWith(color: AppColors.onAccent),
            ),
            const SizedBox(height: 4),
            Text(BookActions.subtitle(b)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: b.progress,
                      minHeight: 8,
                      color: AppColors.navPill,
                      backgroundColor:
                          AppColors.onAccent.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text('${(b.progress * 100).round()}%',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(width: 12),
                IconButton.filled(
                  tooltip: playing ? 'Pausar' : 'Reproducir',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.navPill,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.square(52),
                  ),
                  onPressed: () {
                    final handler = ref.read(audioHandlerProvider);
                    if (playing) {
                      handler.pause();
                    } else {
                      handler.openBook(b.id);
                    }
                  },
                  icon: Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.color,
    required this.icon,
    required this.value,
    required this.label,
  });

  final Color color;
  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return BentoCard(
      color: color,
      padding: const EdgeInsets.all(14),
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
          ),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}
