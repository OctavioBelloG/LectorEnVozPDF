import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../features/player/player_screen.dart';
import '../../providers/providers.dart';

/// Barra compacta sobre la navegación con el libro que está sonando.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  static const height = 68.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(readerStateProvider).valueOrNull;
    final book = state?.book;
    if (state == null || book == null) return const SizedBox.shrink();
    final handler = ref.read(audioHandlerProvider);

    return Material(
      color: AppColors.lavender,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => PlayerScreen.open(context),
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            book.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.onAccent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Página ${state.page + 1} de ${book.pageCount}',
                            style: TextStyle(
                              color: AppColors.onAccent.withValues(alpha: 0.7),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Párrafo anterior',
                      color: AppColors.onAccent,
                      onPressed: handler.skipToPrevious,
                      icon: const Icon(Icons.skip_previous_rounded),
                    ),
                    IconButton.filled(
                      tooltip: state.playing ? 'Pausar' : 'Reproducir',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.navPill,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: handler.togglePlay,
                      icon: Icon(state.playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: LinearProgressIndicator(
                  value: state.progress,
                  minHeight: 3,
                  color: AppColors.navPill,
                  backgroundColor: Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
