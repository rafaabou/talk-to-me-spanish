import 'package:flutter/material.dart';

import '../services/playlist_audio_controller.dart';
import '../services/ui_text.dart';

/// VLC-style control bar for street-kit phrase playback.
class VlcPlayerBar extends StatelessWidget {
  final PlaylistAudioController controller;
  final String lang;

  const VlcPlayerBar({super.key, required this.controller, required this.lang});

  static const Color _vlcOrange = Color(0xFFFF8800);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final track = controller.currentTrack;
        return Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            border: Border(top: BorderSide(color: scheme.outlineVariant)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          track?.title ?? '—',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
                      _compactIcon(
                        icon:
                            controller.repeat == RepeatMode.one
                                ? Icons.repeat_one
                                : Icons.repeat,
                        color:
                            controller.repeat == RepeatMode.off
                                ? scheme.onSurfaceVariant
                                : scheme.primary,
                        tooltip: switch (controller.repeat) {
                          RepeatMode.off => uiText(
                            lang,
                            ar: 'تكرار متوقف',
                            es: 'Repetición apagada',
                            other: 'Repeat off',
                          ),
                          RepeatMode.all => uiText(
                            lang,
                            ar: 'تكرار القائمة',
                            es: 'Repetir la lista',
                            other: 'Repeat deck',
                          ),
                          RepeatMode.one => uiText(
                            lang,
                            ar: 'تكرار هذه العبارة',
                            es: 'Repetir esta frase',
                            other: 'Repeat this phrase',
                          ),
                        },
                        onPressed: controller.cycleRepeat,
                      ),
                      _compactIcon(
                        icon: Icons.shuffle,
                        color:
                            controller.shuffle
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                        tooltip: uiText(
                          lang,
                          ar: 'ترتيب عشوائي',
                          es: 'Aleatorio',
                          other: 'Shuffle',
                        ),
                        onPressed: controller.toggleShuffle,
                      ),
                      IconButton(
                        icon: Text(
                          controller.playbackSpeed == 1.0
                              ? '1×'
                              : '${controller.playbackSpeed}×',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        color:
                            controller.playbackSpeed == 1.0
                                ? scheme.onSurfaceVariant
                                : scheme.primary,
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(
                          width: 40,
                          height: 36,
                        ),
                        padding: EdgeInsets.zero,
                        tooltip: uiText(
                          lang,
                          ar: 'السرعة',
                          es: 'Velocidad',
                          other: 'Speed',
                        ),
                        onPressed: controller.cycleSpeed,
                      ),
                      _compactIcon(
                        icon:
                            controller.sleepMode == SleepMode.off
                                ? Icons.bedtime_outlined
                                : Icons.bedtime,
                        color:
                            controller.sleepMode == SleepMode.off
                                ? scheme.onSurfaceVariant
                                : scheme.primary,
                        tooltip: switch (controller.sleepMode) {
                          SleepMode.off => uiText(
                            lang,
                            ar: 'مؤقت النوم متوقف',
                            es: 'Temporizador apagado',
                            other: 'Sleep timer off',
                          ),
                          SleepMode.minutes => uiText(
                            lang,
                            ar: 'النوم بعد ${controller.sleepMinutes} دقيقة',
                            es: 'Dormir en ${controller.sleepMinutes} min',
                            other: 'Sleep in ${controller.sleepMinutes} min',
                          ),
                          SleepMode.endOfSentence => uiText(
                            lang,
                            ar: 'النوم نهاية الجملة',
                            es: 'Parar al final de la frase',
                            other: 'Stop at end of sentence',
                          ),
                        },
                        onPressed: controller.cycleSleepTimer,
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Text(
                        formatPlayerTime(controller.position),
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      Expanded(
                        child: _SeekSlider(
                          position: controller.position,
                          duration: controller.duration,
                          onSeek: controller.seek,
                        ),
                      ),
                      Text(
                        formatPlayerTime(controller.duration),
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      _compactIcon(
                        icon: Icons.skip_previous,
                        tooltip: uiText(
                          lang,
                          ar: 'السابق',
                          es: 'Anterior',
                          other: 'Previous',
                        ),
                        onPressed: controller.previous,
                      ),
                      IconButton(
                        tooltip:
                            controller.isPlaying
                                ? uiText(
                                  lang,
                                  ar: 'إيقاف مؤقت',
                                  es: 'Pausar',
                                  other: 'Pause',
                                )
                                : uiText(
                                  lang,
                                  ar: 'تشغيل',
                                  es: 'Reproducir',
                                  other: 'Play',
                                ),
                        onPressed: controller.playPause,
                        style: IconButton.styleFrom(
                          backgroundColor: _vlcOrange,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(40, 40),
                          padding: EdgeInsets.zero,
                        ),
                        iconSize: 24,
                        icon: Icon(
                          controller.isPlaying ? Icons.pause : Icons.play_arrow,
                        ),
                      ),
                      _compactIcon(
                        icon: Icons.stop,
                        tooltip: uiText(
                          lang,
                          ar: 'إيقاف وإعادة إلى البداية',
                          es: 'Parar y volver al inicio',
                          other: 'Stop and rewind',
                        ),
                        onPressed: controller.stop,
                      ),
                      _compactIcon(
                        icon: Icons.skip_next,
                        tooltip: uiText(
                          lang,
                          ar: 'التالي',
                          es: 'Siguiente',
                          other: 'Next',
                        ),
                        onPressed: controller.next,
                      ),
                      const Spacer(),
                      _compactIcon(
                        icon:
                            controller.muted
                                ? Icons.volume_off
                                : Icons.volume_up,
                        tooltip: uiText(
                          lang,
                          ar: 'كتم الصوت',
                          es: 'Silenciar',
                          other: 'Mute',
                        ),
                        onPressed: controller.toggleMute,
                      ),
                      SizedBox(
                        width: 68,
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 2,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 5,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 10,
                            ),
                          ),
                          child: Slider(
                            value: controller.volume,
                            onChanged: controller.setVolume,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _compactIcon({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    Color? color,
  }) {
    return IconButton(
      icon: Icon(icon),
      iconSize: 20,
      color: color,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 36, height: 36),
      padding: EdgeInsets.zero,
      tooltip: tooltip,
      onPressed: onPressed,
    );
  }
}

class _SeekSlider extends StatefulWidget {
  final Duration position;
  final Duration duration;
  final Future<void> Function(Duration) onSeek;

  const _SeekSlider({
    required this.position,
    required this.duration,
    required this.onSeek,
  });

  @override
  State<_SeekSlider> createState() => _SeekSliderState();
}

class _SeekSliderState extends State<_SeekSlider> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final maxMs = widget.duration.inMilliseconds;
    final max = maxMs <= 0 ? 1.0 : maxMs.toDouble();
    final current = _dragging ?? widget.position.inMilliseconds.toDouble();
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 2,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
      ),
      child: Slider(
        value: current.clamp(0, max),
        max: max,
        onChanged:
            maxMs <= 0 ? null : (value) => setState(() => _dragging = value),
        onChangeEnd:
            maxMs <= 0
                ? null
                : (value) {
                  setState(() => _dragging = null);
                  widget.onSeek(Duration(milliseconds: value.round()));
                },
      ),
    );
  }
}
