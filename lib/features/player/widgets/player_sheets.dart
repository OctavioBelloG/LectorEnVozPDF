import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/tts/speech_rate.dart';
import '../../../providers/providers.dart';
import '../../../services/audio/sleep_timer.dart';

/// Selector de velocidad 1.0x–3.0x.
Future<void> showSpeedSheet(BuildContext context) => showModalBottomSheet(
      context: context,
      builder: (_) => const _SpeedSheet(),
    );

class _SpeedSheet extends ConsumerWidget {
  const _SpeedSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final speed = ref.watch(
            readerStateProvider.select((s) => s.valueOrNull?.speed)) ??
        SpeechRate.normal;
    final handler = ref.read(audioHandlerProvider);
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Velocidad', style: theme.textTheme.titleLarge),
                const Spacer(),
                Text(SpeechRate.label(speed),
                    style: theme.textTheme.headlineSmall),
              ],
            ),
            Slider(
              value: speed,
              min: SpeechRate.min,
              max: SpeechRate.max,
              divisions: ((SpeechRate.max - SpeechRate.min) / SpeechRate.step)
                  .round(),
              label: SpeechRate.label(speed),
              onChanged: handler.setSpeed,
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in SpeechRate.presets)
                  ChoiceChip(
                    label: Text(SpeechRate.label(p)),
                    selected: (p - speed).abs() < 0.01,
                    onSelected: (_) => handler.setSpeed(p),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Temporizador de apagado.
Future<void> showSleepSheet(BuildContext context) => showModalBottomSheet(
      context: context,
      builder: (_) => const _SleepSheet(),
    );

class _SleepSheet extends ConsumerWidget {
  const _SleepSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(readerStateProvider).valueOrNull;
    final handler = ref.read(audioHandlerProvider);
    final theme = Theme.of(context);
    final endsAt = state?.sleepEndsAt;

    String? status;
    if (endsAt != null) {
      final t = TimeOfDay.fromDateTime(endsAt).format(context);
      status = 'Se detendrá a las $t';
    } else if (state?.sleepEndOfPage ?? false) {
      status = 'Se detendrá al terminar la página';
    }

    void pick(VoidCallback action) {
      action();
      Navigator.pop(context);
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('Temporizador', style: theme.textTheme.titleLarge),
            ),
            if (status != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                child: Text(status,
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
              ),
            const SizedBox(height: 8),
            for (final m in SleepTimer.presets)
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: Text('$m minutos'),
                onTap: () => pick(() => handler.setSleepMinutes(m)),
              ),
            ListTile(
              leading: const Icon(Icons.last_page_rounded),
              title: const Text('Al terminar la página'),
              onTap: () => pick(handler.setSleepEndOfPage),
            ),
            if (state?.sleepActive ?? false)
              ListTile(
                leading: Icon(Icons.timer_off_outlined,
                    color: theme.colorScheme.error),
                title: Text('Desactivar',
                    style: TextStyle(color: theme.colorScheme.error)),
                onTap: () => pick(handler.cancelSleep),
              ),
          ],
        ),
      ),
    );
  }
}

/// Lista de marcadores del libro.
Future<void> showBookmarksSheet(BuildContext context, int bookId) =>
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _BookmarksSheet(bookId),
    );

class _BookmarksSheet extends ConsumerWidget {
  const _BookmarksSheet(this.bookId);
  final int bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final marks = ref.watch(bookmarksProvider(bookId));

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      maxChildSize: 0.9,
      builder: (context, controller) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text('Marcadores', style: theme.textTheme.titleLarge),
          ),
          Expanded(
            child: marks.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (list) => list.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          'Aún no hay marcadores. Usa el botón de marcador '
                          'mientras escuchas.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ),
                    )
                  : ListView.separated(
                      controller: controller,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final b = list[i];
                        return Material(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(18),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: AppColors.amber,
                              foregroundColor: AppColors.onAccent,
                              child: Icon(Icons.bookmark_rounded),
                            ),
                            title: Text('Página ${b.page + 1}'),
                            subtitle: Text(
                              b.excerpt,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: IconButton(
                              tooltip: 'Borrar marcador',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => ref
                                  .read(bookmarkRepositoryProvider)
                                  .delete(b.id),
                            ),
                            onTap: () {
                              ref
                                  .read(audioHandlerProvider)
                                  .jumpTo(b.segmentIndex);
                              Navigator.pop(context);
                            },
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Diálogo "Ir a página". Devuelve la página 0-based o null.
Future<int?> showGoToPageDialog(BuildContext context, int pageCount) {
  final controller = TextEditingController();
  return showDialog<int>(
    context: context,
    builder: (ctx) {
      void submit() {
        final n = int.tryParse(controller.text.trim());
        if (n != null && n >= 1 && n <= pageCount) Navigator.pop(ctx, n - 1);
      }

      return AlertDialog(
        title: const Text('Ir a página'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(hintText: '1 – $pageCount'),
          onSubmitted: (_) => submit(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(onPressed: submit, child: const Text('Ir')),
        ],
      );
    },
  ).whenComplete(controller.dispose);
}
