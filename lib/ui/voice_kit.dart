import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/services.dart';

import '../data/reciters.dart';
import '../services/audio.dart';
import '../services/mistake_clips.dart';
import '../services/offline_asr.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';

/// Five small bars that rise and fall with his voice: he sees that he is heard. Still when he is silent.
class VoiceWave extends StatelessWidget {
  final Color color;
  final double height, width;
  final int bars;
  const VoiceWave({super.key, required this.color, this.height = 22, this.width = 26, this.bars = 5});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
        valueListenable: OfflineAsr.I.level,
        builder: (_, v, __) => SizedBox(
          width: width,
          height: height,
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (var i = 0; i < bars; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 90),
                width: math.max(2.5, width / bars * 0.55),
                // the middle ones rise higher than the ends
                height: (height * (0.18 + 0.82 * v * (1 - (i - (bars - 1) / 2).abs() / bars * 1.1))).clamp(3.0, height),
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
              ),
          ]),
        ),
      );
}

/// The round button that hears him: the app's own dark face, a quiet ring that grows with his voice while it listens.
class MicButton extends StatelessWidget {
  final bool on;
  final VoidCallback onTap;
  final double size;
  const MicButton({super.key, required this.on, required this.onTap, this.size = 92});

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final face = on ? const Color(0xFFD0483F) : (dark ? const Color(0xFFF2F2F2) : const Color(0xFF1F1B14));
    final ink = on || !dark ? Colors.white : Colors.black;
    return Semantics(
      button: true,
      label: tr(on ? 'إيقاف' : 'ابدأ التسميع'),
      child: SizedBox(
        width: size * 1.5,
        height: size * 1.5,
        child: Stack(alignment: Alignment.center, children: [
          ValueListenableBuilder<double>(
            valueListenable: OfflineAsr.I.level,
            builder: (_, v, __) => AnimatedContainer(
              duration: const Duration(milliseconds: 110),
              width: size * (1.06 + (on ? 0.40 * v : 0)),
              height: size * (1.06 + (on ? 0.40 * v : 0)),
              decoration: BoxDecoration(shape: BoxShape.circle, color: face.withValues(alpha: on ? 0.16 : 0.07)),
            ),
          ),
          Pulse(
            low: 0.93,
            child: Material(
              color: face,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () {
                  HapticFeedback.selectionClick();
                  onTap();
                },
                child: SizedBox(width: size, height: size, child: Icon(on ? Sf.stop_rounded : Sf.mic_rounded, color: ink, size: size * 0.42)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// His own voice at a mistake, with a line to go along it by the finger, and beside it the ayah by the reciter to
/// compare with.
class ClipBar extends StatefulWidget {
  final int g;
  const ClipBar(this.g, {super.key});
  @override
  State<ClipBar> createState() => _ClipBarState();
}

class _ClipBarState extends State<ClipBar> {
  double? _drag;

  @override
  void dispose() {
    // the page goes, and his voice with it
    if (!AudioCtl.I.active && AudioCtl.I.mine.value == MistakeClips.I.pathOf(widget.g)) AudioCtl.I.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    final brown = brownOf(context), soft = softInk(context);
    final path = MistakeClips.I.pathOf(widget.g);
    String time(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
    return ValueListenableBuilder<String?>(
      valueListenable: a.mine,
      builder: (context, now, _) {
        final me = now == path && !a.active;
        return StreamBuilder<Duration>(
          stream: me ? a.player.positionStream : const Stream<Duration>.empty(),
          builder: (context, snap) {
            final all = me ? (a.player.duration ?? Duration.zero) : Duration.zero;
            final at = me ? (snap.data ?? Duration.zero) : Duration.zero;
            final t = all.inMilliseconds == 0 ? 0.0 : (at.inMilliseconds / all.inMilliseconds).clamp(0.0, 1.0);
            final playing = me && a.player.playing;
            return Container(
              padding: const EdgeInsetsDirectional.fromSTEB(4, 2, 12, 2),
              decoration: BoxDecoration(color: brown.withValues(alpha: isDark(context) ? 0.16 : 0.08), borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                IconButton(
                  tooltip: tr(playing ? 'إيقاف مؤقت' : 'اسمع صوتك'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => me ? (playing ? a.player.pause() : unawaited(a.player.play())) : a.playMine(path),
                  icon: Icon(playing ? Sf.pause_rounded : Sf.play_arrow_rounded, color: brown, size: 24),
                ),
                Expanded(
                  // time runs the way the language is read
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3.5,
                      activeTrackColor: brown,
                      inactiveTrackColor: brown.withValues(alpha: 0.22),
                      thumbColor: brown,
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                    ),
                    child: Slider(
                      value: _drag ?? t,
                      onChanged: me && all > Duration.zero ? (v) => setState(() => _drag = v) : null,
                      onChangeEnd: (v) {
                        a.player.seek(Duration(milliseconds: (all.inMilliseconds * v).round()));
                        setState(() => _drag = null);
                      },
                    ),
                  ),
                ),
                Text(me && all > Duration.zero ? time(all - at) : tr('صوتك'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft)),
              ]),
            );
          },
        );
      },
    );
  }
}

/// The ayah by the reciter of the prompter, to compare his own reading with.
Future<void> hearAyah(BuildContext context, int g) async {
  final r = Reciters.I.byId(AppSettings.I.tasPromptReciter) ?? Reciters.I.perAyah.first;
  await AudioCtl.I.playRange(g, g, reciter: r);
}
