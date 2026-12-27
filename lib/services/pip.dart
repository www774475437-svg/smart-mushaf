import 'dart:async';
import 'dart:io' show Directory, File, Platform;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../data/layout.dart';
import '../data/tafsir.dart';

import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../ui/watch_kit.dart';
import 'audio.dart';
import 'settings.dart';

/// «المشاهدة» in the phone's own floating window, like a video: it plays inside the app and over other
/// apps, has its own close and return buttons, and its return button opens «المشاهدة» again.
class NativePip {
  NativePip._();
  static const _ch = MethodChannel('tibyan/pip');
  static bool? _ok;
  static bool _wired = false;
  static bool active = false;

  /// «المشاهدة» is open and may go to the floating window when the app is left. Only then, or while the window
  /// itself is open, are its pictures drawn: they are drawn on the screen's own thread, and in the mushaf they
  /// would hold the pages each time the sound begins or stops.
  static bool _armed = false;
  static bool get _wanted => active || _armed;

  /// What to do when its return button is pressed (set by the app: open «المشاهدة»).
  static VoidCallback? onRestore;

  static bool get _ios => !kIsWeb && Platform.isIOS;

  static Future<bool> supported() async {
    if (!_ios) return false;
    try {
      return _ok ??= (await _ch.invokeMethod<bool>('supported')) ?? false;
    } catch (_) {
      return _ok = false;
    }
  }

  static void _wire() {
    if (_wired) return;
    _wired = true;
    _ch.setMethodCallHandler((c) async {
      final a = AudioCtl.I;
      switch (c.method) {
        case 'toggle':
          final play = c.arguments == true;
          if (play != a.playing) a.toggle();
        case 'skip':
          final s = (c.arguments as num?)?.toDouble() ?? 0;
          s >= 0 ? a.next() : a.previous();
        case 'restore':
          onRestore?.call();
        case 'state':
          active = c.arguments == true;
      }
      return null;
    });
    AudioCtl.I.addListener(push);
    WatchBgs.I.addListener(push);
    AudioCtl.I.addListener(_ahead);
    // the part of a long ayah moves on within the ayah too
    Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (active) push();
    });
  }

  /// Opens the floating window now. False if this phone has none.
  static Future<bool> start() async {
    if (!await supported()) return false;
    _wire();
    final was = _armed;
    _armed = true;
    unawaited(_make());
    await push();
    try {
      await _ch.invokeMethod('start');
      return true;
    } catch (_) {
      return false;
    } finally {
      // from here on the window tells of itself, whether it is open
      if (!was) Timer(const Duration(seconds: 4), () => _armed = false);
    }
  }

  /// Ready to open by itself when the app is left while «المشاهدة» is open.
  static Future<void> arm(bool on) async {
    _armed = on;
    // nothing was ever armed: there is nothing to take down
    if (!on && !_wired) return;
    if (!await supported()) return;
    _wire();
    if (on) {
      unawaited(_make());
      await push();
    }
    try {
      await _ch.invokeMethod('arm', {'on': on});
    } catch (_) {}
  }

  /// The page of «المشاهدة» was left; its window, if it is open, goes on by itself.
  static void left() {
    if (active) {
      _armed = false;
    } else {
      arm(false);
    }
  }

  static Future<void> stop() async {
    if (!_ios || _ok != true) return;
    try {
      await _ch.invokeMethod('stop');
    } catch (_) {}
  }

  static String _last = '';

  /// Tells the window what to show: the ayah now, the surah, the reciter and page, the background.
  static Future<void> push() async {
    if (!_ios || _ok != true || !_wanted) return;
    final a = AudioCtl.I;
    final q = QuranData.I;
    final g = a.currentG;
    final r = a.playingReciter ?? Reciters.I.current;
    final s = g != null ? q.ayahs[g].s : a.surahPlaying;
    final bg = WatchBgs.I.current;
    final m = <String, Object?>{
      'ayah': g != null ? '${q.ayahs[g].text} ${ayahMark(q.ayahs[g].a)}' : (a.customTitle ?? (s != null ? 'سورة ${surahName(s)}' : '')),
      'title': s != null ? 'سورة ${surahName(s)}' : (a.customTitle ?? ''),
      'foot': [if (a.customTitle == null) r.name, if (g != null) 'ص ${q.ayahs[g].page} · الجزء ${q.ayahs[g].juz}'].join('   ·   '),
      'light': bg.light,
      'paused': !a.playing,
      'bg': bg.path ?? '',
      'url': bg.url ?? '',
      'grad': bg.light ? [0xF7F1E3, 0xE9DFC8] : [0x123026, 0x05090A],
      // the very picture of the stage for this ayah (and part), when it is ready
      'over': g == null ? '' : (_made['${_style()}|$g:${watchChunkNow(g)}'] ?? ''),
    };
    final key = m.toString();
    if (key == _last) return;
    _last = key;
    try {
      await _ch.invokeMethod('update', m);
    } catch (_) {}
    if (!a.active && active) stop();
  }

  static String ayahMark(int n) => '﴿$n﴾';

  // ---- the stage drawn as pictures, one for each ayah (and each part of a long one), so the floating
  // window shows the ayah exactly as the stage does: the mushaf's letters, the tajweed colours, the
  // tafsir under it. They are drawn while the app is open, the ayah now first and then those after it.

  static final Map<String, String> _made = {};
  static bool _making = false;
  static String _dir = '';

  /// What the pictures depend on: when any of it changes they are drawn again.
  static String _style() {
    final st = AppSettings.I;
    return [st.numOf('wMode'), st.numOf('wFont'), st.numOf('wSize', 100), st.textOf('wSub'), st.numOf('wSubC'), st.numOf('wFlow', 1), WatchBgs.I.current.light].join(',');
  }

  static void _ahead() {
    if (_ok != true || _making || !_wanted) return;
    _make();
  }

  static Future<void> _make() async {
    if (_making) return;
    _making = true;
    try {
      if (_dir.isEmpty) {
        final d = Directory('${(await getTemporaryDirectory()).path}/pip');
        if (!d.existsSync()) d.createSync(recursive: true);
        _dir = d.path;
      }
      final q = QuranData.I;
      final g0 = AudioCtl.I.currentG;
      if (g0 == null) return;
      final end = q.surahEndG(q.ayahs[g0].s);
      var done = 0;
      var stop = false;
      for (var g = g0; g <= end && done < 60 && !stop; g++) {
        // only while the app is in front: away, it cannot draw
        if (!_wanted || WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) break;
        final k = watchChunks(g);
        for (var c = 0; c < k; c++) {
          final style = _style();
          final key = '$style|$g:$c';
          if (_made.containsKey(key)) continue;
          // the ayah now and the next at once; the rest with a breath between them, so nothing on the screen waits
          if (done > 1) await Future<void>.delayed(const Duration(milliseconds: 180));
          if (!_wanted) return;
          final path = await _draw(g, c, key);
          if (path == null) {
            stop = true;
            break;
          }
          _made[key] = path;
          done++;
          if (g == AudioCtl.I.currentG) push();
        }
      }
    } catch (_) {
    } finally {
      _making = false;
    }
  }

  static Future<String?> _draw(int g, int c, String key) async {
    final lay = MushafLayout.I;
    final p = QuranData.I.ayahs[g].page;
    final light = WatchBgs.I.current.light;
    for (final pg in [p, p + 1, p - 1]) {
      if (pg < 1 || pg > 604) continue;
      await lay.ensureFont(pg);
      if (AppSettings.I.numOf('wFont') == 0) await lay.ensureTaj(pg, !light);
    }
    var sub = '';
    final id = AppSettings.I.textOf('wSub');
    if (id.isNotEmpty) {
      try {
        sub = id == 'en' ? (await QuranData.I.translation())[g] : await TafsirService.I.get(id, g);
      } catch (_) {}
    }
    final png = await _shot(WatchStage(frozenG: g, frozenChunk: c, frozenSub: sub, bare: true), const Size(480, 270), 2);
    if (png == null) return null;
    final f = File('$_dir/${key.hashCode.toUnsigned(32)}.png');
    await f.writeAsBytes(png, flush: true);
    return f.path;
  }

  /// Draws a widget away from the screen and gives its picture.
  static Future<Uint8List?> shot(Widget w, Size size, double ratio) => _shot(w, size, ratio);

  static Future<Uint8List?> _shot(Widget w, Size size, double ratio) async {
    try {
      final view = WidgetsBinding.instance.platformDispatcher.views.first;
      final rb = RenderRepaintBoundary();
      final rv = RenderView(
        view: view,
        child: RenderPositionedBox(alignment: Alignment.center, child: rb),
        configuration: ViewConfiguration(
          logicalConstraints: BoxConstraints.tight(size),
          physicalConstraints: BoxConstraints.tight(size * ratio),
          devicePixelRatio: ratio,
        ),
      );
      final po = PipelineOwner();
      final bo = BuildOwner(focusManager: FocusManager());
      po.rootNode = rv;
      rv.prepareInitialFrame();
      final root = RenderObjectToWidgetAdapter<RenderBox>(
        container: rb,
        child: MediaQuery(
          data: MediaQueryData(size: size, devicePixelRatio: ratio),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Material(type: MaterialType.transparency, child: SizedBox.fromSize(size: size, child: w)),
          ),
        ),
      ).attachToRenderTree(bo);
      bo.buildScope(root);
      bo.finalizeTree();
      po.flushLayout();
      po.flushCompositingBits();
      po.flushPaint();
      final img = await rb.toImage(pixelRatio: ratio).timeout(const Duration(seconds: 3));
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      // take the drawing down again
      RenderObjectToWidgetAdapter<RenderBox>(container: rb, child: const SizedBox()).attachToRenderTree(bo, root);
      bo.buildScope(root);
      bo.finalizeTree();
      return data?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }
}

/// Kept here so the setting reads the same everywhere.
bool get pipAuto => AppSettings.I.numOf('pipAuto', 1) == 1;
