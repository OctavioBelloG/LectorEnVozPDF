import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/tts/speech_rate.dart';
import '../../core/utils/format.dart';
import '../../data/repositories/stats_repository.dart';
import '../../providers/providers.dart';
import '../../services/audio/tts_audio_handler.dart';
import '../../shared/widgets/bento_card.dart';
import '../shell/app_shell.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  double? _pitch;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mode = ref.watch(themeModeProvider);
    final handler = ref.watch(audioHandlerProvider);
    final speed = ref.watch(
            readerStateProvider.select((s) => s.valueOrNull?.speed)) ??
        handler.speed;
    final pitch = _pitch ?? handler.pitch;
    final stats = ref.watch(statsProvider).valueOrNull ?? ListeningStats.empty;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 16, 20, AppShell.insetOf(context)),
        children: [
          Text('Ajustes', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 20),
          BentoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tema', style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_rounded),
                        label: Text('Claro'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_rounded),
                        label: Text('Oscuro'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto_rounded),
                        label: Text('Sistema'),
                      ),
                    ],
                    selected: {mode},
                    onSelectionChanged: (s) =>
                        ref.read(themeModeProvider.notifier).setMode(s.first),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          BentoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Voz', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'Solo voces instaladas en el dispositivo (sin internet).',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.lavender,
                    foregroundColor: AppColors.onAccent,
                    child: Icon(Icons.record_voice_over_rounded),
                  ),
                  title: Text(handler.voiceName ?? 'Predeterminada del sistema'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    await _pickVoice(context, handler);
                    if (mounted) setState(() {});
                  },
                ),
                const SizedBox(height: 8),
                _SliderRow(
                  label: 'Velocidad',
                  valueLabel: SpeechRate.label(speed),
                  child: Slider(
                    value: speed,
                    min: SpeechRate.min,
                    max: SpeechRate.max,
                    divisions:
                        ((SpeechRate.max - SpeechRate.min) / SpeechRate.step)
                            .round(),
                    label: SpeechRate.label(speed),
                    onChanged: handler.setSpeed,
                  ),
                ),
                _SliderRow(
                  label: 'Tono',
                  valueLabel: pitch.toStringAsFixed(1),
                  child: Slider(
                    value: pitch,
                    min: 0.5,
                    max: 2.0,
                    divisions: 15,
                    label: pitch.toStringAsFixed(1),
                    onChanged: (v) => setState(() => _pitch = v),
                    onChangeEnd: handler.setPitchValue,
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => handler.preview(
                      'Hola. Así sonará la lectura de tus libros.',
                    ),
                    icon: const Icon(Icons.volume_up_rounded),
                    label: const Text('Probar voz'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          BentoCard(
            color: AppColors.amber,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Estadísticas',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 12),
                _StatLine('Tiempo total escuchado',
                    formatListening(stats.totalMs)),
                _StatLine('Hoy', formatListening(stats.todayMs)),
                _StatLine('Racha actual',
                    '${stats.streakDays} ${stats.streakDays == 1 ? 'día' : 'días'}'),
                _StatLine('Libros terminados', '${stats.finishedBooks}'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickVoice(BuildContext context, TtsAudioHandler handler) async {
    final voices = handler.offlineVoices();
    final current = handler.voiceName;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (ctx, controller) => FutureBuilder<List<TtsVoice>>(
          future: voices,
          builder: (ctx, snap) {
            if (snap.hasError) {
              return Center(child: Text('No se pudieron leer las voces.\n${snap.error}'));
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final list = snap.data!;
            return ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Text('Elegir voz',
                      style: Theme.of(ctx).textTheme.titleLarge),
                ),
                ListTile(
                  leading: Icon(current == null
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off),
                  title: const Text('Predeterminada del sistema'),
                  onTap: () {
                    handler.setVoice(null);
                    Navigator.pop(ctx);
                  },
                ),
                if (list.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'No hay voces offline instaladas. Descárgalas en '
                      'Ajustes de Android › Texto a voz.',
                    ),
                  ),
                for (final v in list)
                  ListTile(
                    leading: Icon(v.name == current
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off),
                    title: Text(v.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(v.locale),
                    onTap: () {
                      handler.setVoice(v);
                      Navigator.pop(ctx);
                    },
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.valueLabel,
    required this.child,
  });

  final String label;
  final String valueLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            Text(valueLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
        child,
      ],
    );
  }
}

class _StatLine extends StatelessWidget {
  const _StatLine(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
