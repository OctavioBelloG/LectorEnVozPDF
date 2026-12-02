import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/tts/speech_rate.dart';
import '../../data/models/segment.dart';
import '../../providers/providers.dart';
import '../../services/audio/tts_audio_handler.dart';
import 'widgets/player_sheets.dart';

/// Reproductor: texto de la página actual con el párrafo y la palabra que se
/// están leyendo resaltados, auto-scroll y controles.
class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const PlayerScreen()),
      );

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  final _keys = <int, GlobalKey>{};
  List<Segment> _shown = const [];
  int? _scrolledTo;

  GlobalKey _keyFor(int idx) => _keys.putIfAbsent(idx, GlobalKey.new);

  void _scrollToCurrent(int idx) {
    if (_scrolledTo == idx) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[idx]?.currentContext;
      if (ctx == null || !mounted) return;
      _scrolledTo = idx;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.25,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _addBookmark(ReaderState state) async {
    final seg = state.segment;
    final book = state.book;
    if (seg == null || book == null) return;
    await ref.read(bookmarkRepositoryProvider).add(
          bookId: book.id,
          segmentIndex: seg.index,
          page: seg.page,
          text: seg.text,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Marcador guardado en la página ${seg.page + 1}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(readerStateProvider).valueOrNull;
    final book = state?.book;

    if (state == null || book == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('No hay ningún libro abierto.')),
      );
    }

    final handler = ref.read(audioHandlerProvider);
    final segments = ref.watch(
      pageSegmentsProvider((bookId: book.id, page: state.page)),
    );
    // Mientras carga la página nueva se mantiene la anterior (sin parpadeo).
    final list = segments.valueOrNull;
    if (list != null && (list.isEmpty || list.first.page == state.page)) {
      if (!identical(list, _shown)) {
        _shown = list;
        _keys.removeWhere((k, _) => !list.any((s) => s.index == k));
        _scrolledTo = null;
      }
    }
    _scrollToCurrent(state.segmentIndex);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Cerrar',
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Escuchando',
              style: theme.textTheme.labelMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Añadir marcador',
            icon: const Icon(Icons.bookmark_add_outlined),
            onPressed: () => _addBookmark(state),
          ),
          IconButton(
            tooltip: 'Marcadores',
            icon: const Icon(Icons.bookmarks_outlined),
            onPressed: () => showBookmarksSheet(context, book.id),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          _PageBar(
            page: state.page,
            pageCount: book.pageCount,
            onPrev: handler.previousPage,
            onNext: handler.nextPage,
            onPick: () async {
              final p = await showGoToPageDialog(context, book.pageCount);
              if (p != null) await handler.goToPage(p);
            },
          ),
          if (state.error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                state.error!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          Expanded(
            child: _shown.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: _shown.length,
                    itemBuilder: (context, i) {
                      final seg = _shown[i];
                      return _Paragraph(
                        key: _keyFor(seg.index),
                        segment: seg,
                        current: seg.index == state.segmentIndex,
                        onTap: () => handler.jumpTo(seg.index, play: true),
                      );
                    },
                  ),
          ),
          _ControlPanel(state: state, handler: handler),
        ],
      ),
    );
  }
}

class _PageBar extends StatelessWidget {
  const _PageBar({
    required this.page,
    required this.pageCount,
    required this.onPrev,
    required this.onNext,
    required this.onPick,
  });

  final int page;
  final int pageCount;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Página anterior',
            onPressed: page > 0 ? onPrev : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: Center(
              child: ActionChip(
                avatar: const Icon(Icons.description_outlined, size: 18),
                label: Text('Página ${page + 1} de $pageCount'),
                onPressed: onPick,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Página siguiente',
            onPressed: page < pageCount - 1 ? onNext : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

class _Paragraph extends StatelessWidget {
  const _Paragraph({
    super.key,
    required this.segment,
    required this.current,
    required this.onTap,
  });

  final Segment segment;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = theme.textTheme.bodyLarge!.copyWith(
      fontSize: 18,
      height: 1.6,
      color: current ? AppColors.onAccent : theme.colorScheme.onSurface,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: current
            ? AppColors.lavender.withValues(alpha: 0.85)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: current
                ? _SpokenText(segment: segment, style: base)
                : Text(segment.text, style: base),
          ),
        ),
      ),
    );
  }
}

/// Texto del párrafo actual con la palabra en curso resaltada. Es el único
/// widget que se reconstruye con cada palabra.
class _SpokenText extends ConsumerWidget {
  const _SpokenText({required this.segment, required this.style});

  final Segment segment;
  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final word = ref.watch(wordRangeProvider).valueOrNull;
    final text = segment.text;
    if (word == null ||
        word.segmentIndex != segment.index ||
        word.start < 0 ||
        word.end > text.length ||
        word.start >= word.end) {
      return Text(text, style: style);
    }
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: text.substring(0, word.start)),
          TextSpan(
            text: text.substring(word.start, word.end),
            style: const TextStyle(
              backgroundColor: AppColors.amber,
              fontWeight: FontWeight.w700,
            ),
          ),
          TextSpan(text: text.substring(word.end)),
        ],
      ),
    );
  }
}

class _ControlPanel extends StatelessWidget {
  const _ControlPanel({required this.state, required this.handler});

  final ReaderState state;
  final TtsAudioHandler handler;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final book = state.book!;
    final muted = theme.colorScheme.onSurfaceVariant;

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text('${(state.progress * 100).round()}%',
                      style: theme.textTheme.labelLarge),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: state.progress,
                        minHeight: 6,
                        color: AppColors.lavender,
                        backgroundColor: muted.withValues(alpha: 0.18),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${state.segmentIndex + 1}/${book.segmentCount}',
                    style: theme.textTheme.labelMedium?.copyWith(color: muted),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _PillButton(
                    tooltip: 'Velocidad',
                    color: AppColors.sky,
                    onTap: () => showSpeedSheet(context),
                    child: Text(
                      SpeechRate.label(state.speed),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.onAccent,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Párrafo anterior',
                    iconSize: 34,
                    onPressed: handler.skipToPrevious,
                    icon: const Icon(Icons.skip_previous_rounded),
                  ),
                  SizedBox.square(
                    dimension: 76,
                    child: IconButton.filled(
                      tooltip: state.playing ? 'Pausar' : 'Reproducir',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.navPill,
                        foregroundColor: Colors.white,
                      ),
                      iconSize: 40,
                      onPressed: handler.togglePlay,
                      icon: Icon(state.playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Párrafo siguiente',
                    iconSize: 34,
                    onPressed: handler.skipToNext,
                    icon: const Icon(Icons.skip_next_rounded),
                  ),
                  _PillButton(
                    tooltip: 'Temporizador',
                    color: state.sleepActive
                        ? AppColors.pink
                        : theme.colorScheme.surfaceContainerHighest,
                    onTap: () => showSleepSheet(context),
                    child: Icon(
                      state.sleepActive
                          ? Icons.bedtime_rounded
                          : Icons.bedtime_outlined,
                      color: state.sleepActive ? AppColors.onAccent : null,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.tooltip,
    required this.color,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final Color color;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 60,
            height: 44,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}
