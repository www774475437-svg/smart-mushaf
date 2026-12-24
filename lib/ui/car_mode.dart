import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/services.dart';

import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'common.dart';

bool _carOpen = false;
bool get carModeOpen => _carOpen;

/// Listening while driving: three large buttons and the surah's name, nothing small to look for.
Future<void> openCarMode(BuildContext context) async {
  if (_carOpen) return;
  _carOpen = true;
  try {
    await Navigator.of(context).push(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, __, ___) => const CarScreen(),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  } finally {
    _carOpen = false;
  }
}

/// Begins the recitation from the page the reader stopped at, to the end of its surah and on.
Future<void> _playFromLast() async {
  final q = QuranData.I;
  final ids = q.pageAyahs[UserStore.I.lastPage.clamp(1, 604)];
  if (ids.isEmpty) return;
  final g = ids.first;
  await AudioCtl.I.playRange(g, q.surahEndG(q.ayahs[g].s), continueAfter: true);
}

class CarScreen extends StatelessWidget {
  const CarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const bg = Color(0xFF0B0B0C);
    const gold = Color(0xFFE2C078);
    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: AudioCtl.I,
          builder: (context, _) {
            final a = AudioCtl.I;
            final g = a.active ? a.currentG : null;
            final ay = g == null ? null : QuranData.I.ayahs[g];
            final s = ay?.s ?? a.surahPlaying;
            Widget big(IconData icon, String label, VoidCallback? f, {double size = 92, bool main = false}) => Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Pulse(
                      low: 0.92,
                      child: Material(
                        color: main ? gold : Colors.white.withValues(alpha: 0.10),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: f == null
                              ? null
                              : () {
                                  HapticFeedback.mediumImpact();
                                  f();
                                },
                          child: SizedBox(width: size, height: size, child: Icon(icon, size: size * 0.56, color: main ? bg : Colors.white)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(tr(label), style: const TextStyle(color: Colors.white70, fontSize: 17, fontWeight: FontWeight.w700)),
                  ]),
                );
            return Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 22),
              child: Column(children: [
                Row(children: [
                  Material(
                    color: Colors.white.withValues(alpha: 0.10),
                    shape: const StadiumBorder(),
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Sf.close_rounded, color: Colors.white, size: 26),
                          const SizedBox(width: 8),
                          Text(tr('خروج'), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                        ]),
                      ),
                    ),
                  ),
                  const Spacer(),
                  const Icon(Sf.directions_car_rounded, color: gold, size: 30),
                  const SizedBox(width: 8),
                  Text(tr('وضع السيارة'), style: const TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.w800)),
                ]),
                const Spacer(),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(s == null ? tr('تبيان القرآن') : 'سورة ${surahName(s)}',
                      maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 52, fontWeight: FontWeight.w800, height: 1.2)),
                ),
                const SizedBox(height: 10),
                Text(
                    ay != null
                        ? 'الآية ${ay.a} • صفحة ${ay.page}'
                        : (a.active ? '' : tr('اضغط التشغيل لتسمع من حيث وقفت')),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 24, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Text(Reciters.I.current.name, textAlign: TextAlign.center, style: const TextStyle(color: gold, fontSize: 21, fontWeight: FontWeight.w700)),
                const Spacer(),
                // the mushaf reads from right to left: what comes next lies to the left
                Row(textDirection: TextDirection.rtl, crossAxisAlignment: CrossAxisAlignment.center, children: [
                  big(Sf.skip_next_rounded, 'السابقة', a.active ? a.previous : null),
                  big(a.active && a.playing ? Sf.pause_rounded : Sf.play_arrow_rounded, a.active && a.playing ? 'إيقاف مؤقت' : 'تشغيل',
                      a.active ? a.toggle : _playFromLast,
                      size: 132, main: true),
                  big(Sf.skip_previous_rounded, 'التالية', a.active ? a.next : null),
                ]),
                const Spacer(),
              ]),
            );
          },
        ),
      ),
    );
  }
}

/// Opens the car screen by itself when the phone joins a car (never for earphones or speakers).
class CarWatch {
  static const _ch = MethodChannel('tibyan/icon');
  static Timer? _t;
  static bool _was = false;

  static void start() {
    if (kIsWeb || _t != null) return;
    if (defaultTargetPlatform != TargetPlatform.iOS && defaultTargetPlatform != TargetPlatform.android) return;
    _t = Timer.periodic(const Duration(seconds: 5), (_) => _check());
  }

  static Future<void> _check() async {
    bool car = false;
    try {
      car = await _ch.invokeMethod<bool>('car') ?? false;
    } catch (_) {
      return;
    }
    if (car && !_was) {
      final ctx = BarRoutes.navKey.currentContext;
      if (ctx != null && ctx.mounted && QuranData.I.loaded) openCarMode(ctx);
    }
    _was = car;
  }
}
