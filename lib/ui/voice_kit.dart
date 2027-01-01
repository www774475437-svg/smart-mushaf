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

/// The line of his voice while he recites (asked 2027-01-01, «تطلع وتنزل الأصوات»): thin bars that rise and fall
/// with what the microphone hears, the newest at the line's start and the older ones sliding away and fading, as in
/// the phone's own recorder. It moves even in silence, so he sees that he is being heard.
class VoiceLine extends StatefulWidget {
  final double height;
  final Color color;

  /// For the pictures alone: the line as it stands in the middle of a recitation.
  static bool peek = false;
  const VoiceLine({super.key, required this.color, this.height = 34});
  @override
  State<VoiceLine> createState() => _VoiceLineState();
}

class _VoiceLineState extends State<VoiceLine> {
  static const _n = 64;
  final List<double> _v = List<double>.filled(_n, 0, growable: true);
  Timer? _t;
  double _ease = 0;
  int _k = 0;

  void _push(double x) {
    _ease += (x - _ease) * 0.6;
    _k++;
    // no two bars alike, as no two sounds of a voice are
    final j = ((_k * 7919) % 97) / 97;
    _v
      ..removeAt(0)
      ..add((_ease * (0.55 + 0.45 * j)).clamp(0.0, 1.0));
  }

  @override
  void initState() {
    super.initState();
    if (VoiceLine.peek) {
      for (var i = 0; i < _n; i++) {
        _push(0.25 + 0.55 * (0.5 + 0.5 * math.sin(i / 3.1)) * (i % 11 < 8 ? 1 : 0.25));
      }
      return;
    }
    _t = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted) return;
      setState(() => _push(OfflineAsr.I.level.value));
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: SizedBox(
          height: widget.height,
          width: double.infinity,
          child: CustomPaint(painter: _VoiceLinePainter(List<double>.of(_v), widget.color, Directionality.of(context) == TextDirection.rtl)),
        ),
      );
}

class _VoiceLinePainter extends CustomPainter {
  final List<double> v;
  final Color color;
  final bool rtl;
  const _VoiceLinePainter(this.v, this.color, this.rtl);
  @override
  void paint(Canvas canvas, Size s) {
    final n = v.length;
    final step = s.width / n;
    final bw = math.min(3.2, step * 0.5);
    final mid = s.height / 2;
    final p = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < n; i++) {
      // the newest stands at the start of the line (the right, in Arabic), the oldest at its end
      final age = n - 1 - i;
      final x = rtl ? s.width - (age + 0.5) * step : (age + 0.5) * step;
      final h = math.max(bw, (0.06 + 0.94 * math.pow(v[i], 0.75)) * s.height);
      final fade = (1 - age / n);
      p
        ..color = color.withValues(alpha: 0.18 + 0.82 * fade * fade)
        ..strokeWidth = bw;
      canvas.drawLine(Offset(x, mid - h / 2 + bw / 2), Offset(x, mid + h / 2 - bw / 2), p);
    }
  }

  @override
  bool shouldRepaint(_VoiceLinePainter o) => true;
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
              // a soft glow round it (asked 2027-01-01): quiet at rest, and while it hears him it grows with his voice
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: face.withValues(alpha: on ? 0.16 : 0.07),
                boxShadow: [BoxShadow(color: (on ? face : (dark ? Colors.white : const Color(0xFF8A5E24))).withValues(alpha: on ? 0.30 + 0.30 * v : 0.16), blurRadius: on ? 22 + 30 * v : 20, spreadRadius: on ? 1 + 7 * v : 0)],
              ),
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
