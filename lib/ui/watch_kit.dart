import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import '../data/layout.dart';
import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import '../services/audio.dart';
import '../services/cloud.dart';
import '../services/settings.dart';
import '../services/tr.dart';
import 'common.dart';

/// One background of «المشاهدة»: a scene painted by the app, a picture, or a video that plays round.
class WatchBg {
  final String id;

  /// 'scene', 'img' or 'vid'.
  final String kind;
  final String name;
  final String? path, url;
  final int scene;

  /// A light scene carries dark letters.
  final bool light;
  const WatchBg(this.id, this.kind, this.name, {this.path, this.url, this.scene = 0, this.light = false});
}

const List<WatchBg> kScenes = [
  WatchBg('s0', 'scene', 'ليل هادئ', scene: 0),
  WatchBg('s1', 'scene', 'كثبان ذهبية', scene: 1),
  WatchBg('s2', 'scene', 'قبيل الفجر', scene: 2),
  WatchBg('s3', 'scene', 'زمرّد', scene: 3),
  WatchBg('s4', 'scene', 'رمل فاتح', scene: 4, light: true),
  WatchBg('s5', 'scene', 'سواد خالص', scene: 5),
];

/// The backgrounds at hand: the app's scenes, what the developer added for everyone, and the reader's own.
class WatchBgs extends ChangeNotifier {
  WatchBgs._();
  static final WatchBgs I = WatchBgs._();
  bool _loaded = false;
  String _dir = '';
  List<WatchBg> mine = [];
  final Map<String, String> _sharedFile = {};
  final Set<String> _fetching = {};

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      _dir = '${(await getApplicationDocumentsDirectory()).path}/watchbg';
      await Directory(_dir).create(recursive: true);
      final raw = AppSettings.I.textOf('wbgMine');
      if (raw.isNotEmpty) {
        mine = [
          for (final e in (jsonDecode(raw) as List))
            if (File('$_dir/${e['f']}').existsSync()) WatchBg('m:${e['id']}', '${e['t']}', '${e['n'] ?? ''}', path: '$_dir/${e['f']}')
        ];
      }
    } catch (_) {}
    Cloud.I.addListener(notifyListeners);
    notifyListeners();
  }

  void _saveMine() => AppSettings.I.setText(
      'wbgMine', jsonEncode([for (final b in mine) {'id': b.id.substring(2), 't': b.kind, 'n': b.name, 'f': b.path!.split('/').last}]));

  /// What everyone was given: a picture is ready once its file has been brought.
  List<WatchBg> get shared {
    final out = <WatchBg>[];
    for (final e in Cloud.I.wbg) {
      final id = '${e['id']}';
      final name = '${e['n'] ?? ''}';
      if (e['t'] == 'vid') {
        final u = '${e['u'] ?? ''}';
        if (u.startsWith('https://')) out.add(WatchBg('c:$id', 'vid', name, url: u));
        continue;
      }
      final f = _sharedFile[id] ?? (_dir.isEmpty ? null : (File('$_dir/c_$id.jpg').existsSync() ? '$_dir/c_$id.jpg' : null));
      if (f != null) {
        _sharedFile[id] = f;
        out.add(WatchBg('c:$id', 'img', name, path: f));
      } else {
        _fetch(id);
      }
    }
    return out;
  }

  Future<void> _fetch(String id) async {
    if (_dir.isEmpty || !_fetching.add(id)) return;
    final b = await Cloud.I.wbgBytes(id);
    if (b != null) {
      try {
        final f = File('$_dir/c_$id.jpg');
        await f.writeAsBytes(b, flush: true);
        _sharedFile[id] = f.path;
        notifyListeners();
      } catch (_) {}
    } else {
      // asked again another time, not at once
      Timer(const Duration(seconds: 40), () => _fetching.remove(id));
    }
  }

  List<WatchBg> get all => [...kScenes, ...shared, ...mine];

  WatchBg get current {
    final id = AppSettings.I.textOf('wbg', 's0');
    for (final b in all) {
      if (b.id == id) return b;
    }
    return kScenes.first;
  }

  void choose(WatchBg b) {
    AppSettings.I.setText('wbg', b.id);
    notifyListeners();
  }

  /// A picture or a video from the reader's own device, kept inside the app.
  Future<bool> addMine({required bool video}) async {
    await load();
    try {
      final x = video
          ? await ImagePicker().pickVideo(source: ImageSource.gallery, maxDuration: const Duration(minutes: 3))
          : await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2000, maxHeight: 2000, imageQuality: 88);
      if (x == null) return false;
      final id = '${DateTime.now().millisecondsSinceEpoch}';
      final ext = video ? (x.path.toLowerCase().endsWith('.mov') ? 'mov' : 'mp4') : 'jpg';
      final f = '$_dir/m_$id.$ext';
      await File(x.path).copy(f);
      final b = WatchBg('m:$id', video ? 'vid' : 'img', video ? 'فيديو من جهازك' : 'صورة من جهازك', path: f);
      mine = [...mine, b];
      _saveMine();
      choose(b);
      return true;
    } catch (_) {
      return false;
    }
  }

  void removeMine(WatchBg b) {
    try {
      File(b.path!).deleteSync();
    } catch (_) {}
    mine = [for (final m in mine) if (m.id != b.id) m];
    _saveMine();
    if (AppSettings.I.textOf('wbg', 's0') == b.id) AppSettings.I.setText('wbg', 's0');
    notifyListeners();
  }
}

/// A background drawn where it is asked for. A scene moves very slowly; a video plays round without sound.
class BgView extends StatelessWidget {
  final WatchBg bg;

  /// Small tiles of the picker stay still.
  final bool still;
  const BgView(this.bg, {super.key, this.still = false});
  @override
  Widget build(BuildContext context) {
    if (bg.kind == 'img' && bg.path != null) {
      return Image.file(File(bg.path!), fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, __, ___) => const _Scene(0, still: true));
    }
    if (bg.kind == 'vid') {
      if (still) {
        return Stack(fit: StackFit.expand, children: [
          const _Scene(5, still: true),
          Center(child: Icon(Sf.movie_creation_rounded, color: Colors.white.withValues(alpha: 0.8), size: 26)),
        ]);
      }
      return _VideoBg(key: ValueKey(bg.id), bg: bg);
    }
    return _Scene(bg.scene, still: still);
  }
}

class _VideoBg extends StatefulWidget {
  final WatchBg bg;
  const _VideoBg({super.key, required this.bg});
  @override
  State<_VideoBg> createState() => _VideoBgState();
}

class _VideoBgState extends State<_VideoBg> {
  VideoPlayerController? _c;
  bool _ok = false;
  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final c = widget.bg.path != null ? VideoPlayerController.file(File(widget.bg.path!)) : VideoPlayerController.networkUrl(Uri.parse(widget.bg.url!));
      _c = c;
      await c.setVolume(0);
      await c.initialize();
      await c.setVolume(0);
      await c.setLooping(true);
      await c.play();
      if (mounted) setState(() => _ok = true);
    } catch (_) {}
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (!_ok || c == null) return const _Scene(5, still: true);
    final s = c.value.size;
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(width: s.width <= 0 ? 16 : s.width, height: s.height <= 0 ? 9 : s.height, child: VideoPlayer(c)),
      ),
    );
  }
}

class _Scene extends StatefulWidget {
  final int kind;
  final bool still;
  const _Scene(this.kind, {this.still = false});
  @override
  State<_Scene> createState() => _SceneState();
}

class _SceneState extends State<_Scene> with SingleTickerProviderStateMixin {
  AnimationController? _c;
  @override
  void initState() {
    super.initState();
    if (!widget.still && widget.kind != 5) {
      _c = AnimationController(vsync: this, duration: const Duration(seconds: 48))..repeat();
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return CustomPaint(painter: _ScenePainter(widget.kind, 0.2), size: Size.infinite);
    return RepaintBoundary(
      child: AnimatedBuilder(animation: c, builder: (_, __) => CustomPaint(painter: _ScenePainter(widget.kind, c.value), size: Size.infinite)),
    );
  }
}

/// The app's own scenes: light and colour only, nothing that lives.
class _ScenePainter extends CustomPainter {
  final int kind;
  final double t;
  _ScenePainter(this.kind, this.t);

  void _fill(Canvas c, Size s, List<Color> colors, {List<double>? stops}) {
    c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors, stops: stops).createShader(Offset.zero & s));
  }

  void _glow(Canvas c, Offset at, double r, Color col) {
    c.drawCircle(at, r, Paint()..shader = RadialGradient(colors: [col, col.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: at, radius: r)));
  }

  void _dune(Canvas c, Size s, double y, double amp, double phase, List<Color> colors) {
    final p = Path()..moveTo(0, s.height);
    for (var i = 0; i <= 40; i++) {
      final x = s.width * i / 40;
      final k = i / 40;
      p.lineTo(x, s.height * y + math.sin(k * math.pi * 1.6 + phase) * amp * s.height + math.sin(k * math.pi * 3.7 + phase * 1.7) * amp * 0.35 * s.height);
    }
    p
      ..lineTo(s.width, s.height)
      ..close();
    final r = Rect.fromLTRB(0, s.height * (y - amp * 1.4), s.width, s.height);
    c.drawPath(p, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors).createShader(r));
  }

  @override
  void paint(Canvas c, Size s) {
    final w = math.sin(t * math.pi * 2);
    final w2 = math.cos(t * math.pi * 2);
    switch (kind) {
      case 0:
        _fill(c, s, const [Color(0xFF05070F), Color(0xFF0B1226), Color(0xFF131A30)]);
        _glow(c, Offset(s.width * (0.72 + 0.05 * w), s.height * 0.22), s.shortestSide * 0.75, const Color(0x333A5BA8));
        _glow(c, Offset(s.width * (0.2 - 0.04 * w2), s.height * 0.9), s.shortestSide * 0.7, const Color(0x2EC9A24A));
        final rnd = math.Random(7);
        for (var i = 0; i < 46; i++) {
          final o = Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height * 0.7);
          final a = 0.25 + 0.55 * (0.5 + 0.5 * math.sin(t * math.pi * 2 * (1 + i % 3) + i));
          c.drawCircle(o, 0.6 + rnd.nextDouble() * 0.9, Paint()..color = Colors.white.withValues(alpha: a * 0.7));
        }
        break;
      case 1:
        _fill(c, s, const [Color(0xFF050403), Color(0xFF120C05), Color(0xFF1E1407)]);
        _glow(c, Offset(s.width * 0.5, s.height * (0.34 + 0.02 * w)), s.shortestSide * 0.8, const Color(0x38C9A24A));
        _dune(c, s, 0.66, 0.035, 0.6 + w * 0.25, const [Color(0xFF6E5220), Color(0xFF1C1408)]);
        _dune(c, s, 0.76, 0.045, 2.4 - w2 * 0.2, const [Color(0xFF9A7530), Color(0xFF241A0A)]);
        _dune(c, s, 0.87, 0.04, 4.1 + w * 0.3, const [Color(0xFFC9A24A), Color(0xFF3A2A10)]);
        break;
      case 2:
        _fill(c, s, const [Color(0xFF0A1030), Color(0xFF2A2A5C), Color(0xFF8A4F6A), Color(0xFFE0975A)], stops: const [0, 0.45, 0.78, 1]);
        _glow(c, Offset(s.width * 0.5, s.height * (1.02 - 0.02 * w)), s.shortestSide * 0.9, const Color(0x66FFD08A));
        _dune(c, s, 0.9, 0.02, 1.2 + w * 0.15, const [Color(0xFF1A1630), Color(0xFF0B0A18)]);
        break;
      case 3:
        _fill(c, s, const [Color(0xFF02110F), Color(0xFF05231F), Color(0xFF0A332C)]);
        final rnd = math.Random(3);
        for (var i = 0; i < 9; i++) {
          final o = Offset(s.width * (rnd.nextDouble() + 0.04 * math.sin(t * math.pi * 2 + i)), s.height * (rnd.nextDouble() + 0.03 * math.cos(t * math.pi * 2 + i * 2)));
          _glow(c, o, s.shortestSide * (0.18 + rnd.nextDouble() * 0.3), Color.fromRGBO(i.isEven ? 60 : 201, i.isEven ? 200 : 162, i.isEven ? 160 : 74, 0.10));
        }
        break;
      case 4:
        _fill(c, s, const [Color(0xFFFBF6EA), Color(0xFFF3E9D2), Color(0xFFE9DAB8)]);
        _glow(c, Offset(s.width * (0.75 + 0.03 * w), s.height * 0.18), s.shortestSide * 0.7, const Color(0x66FFFFFF));
        _dune(c, s, 0.74, 0.03, 0.9 + w * 0.2, const [Color(0xFFE6D3A8), Color(0xFFEFE2C4)]);
        _dune(c, s, 0.86, 0.035, 3.0 - w2 * 0.2, const [Color(0xFFD9C08A), Color(0xFFE8D7B0)]);
        break;
      default:
        c.drawRect(Offset.zero & s, Paint()..color = Colors.black);
    }
  }

  @override
  bool shouldRepaint(covariant _ScenePainter o) => o.t != t || o.kind != kind;
}

/// What «المشاهدة» shows under the ayah: nothing, a tafsir, or a translation.
String watchSubTitle(String id) {
  if (id.isEmpty) return tr('بلا شيء');
  if (id == 'en') return tr('الترجمة الإنجليزية');
  return TafsirService.I.byId(id).title;
}

List<String> watchSubIds() => ['', 'muyassar', 'en', for (final t in TafsirService.I.active) if (t.id != 'muyassar') t.id];

const List<String> kWatchFonts = ['مصحف المدينة بألوان التجويد', 'مصحف المدينة', 'الخط العثماني'];

/// The same, short, for the little buttons.
const List<String> kWatchFontsShort = ['ملوّن بالتجويد', 'مصحف المدينة', 'عثماني'];

/// The stage of «المشاهدة»: the ayah being recited, large, over the chosen background.
class WatchStage extends StatefulWidget {
  /// The whole screen, turned on its side on a phone.
  final bool full;
  const WatchStage({super.key, this.full = false});
  @override
  State<WatchStage> createState() => _WatchStageState();
}

class _WatchStageState extends State<WatchStage> {
  Timer? _tick;
  int _chunk = 0;
  int? _g;
  String _sub = '';
  String _subFor = '';

  @override
  void initState() {
    super.initState();
    WatchBgs.I.load();
    AudioCtl.I.addListener(_on);
    AppSettings.I.addListener(_on);
    WatchBgs.I.addListener(_on);
    _tick = Timer.periodic(const Duration(milliseconds: 350), (_) => _step());
    _g = AudioCtl.I.currentG;
    if (_g != null) _prep(_g!);
    _loadSub();
  }

  @override
  void dispose() {
    _tick?.cancel();
    AudioCtl.I.removeListener(_on);
    AppSettings.I.removeListener(_on);
    WatchBgs.I.removeListener(_on);
    super.dispose();
  }

  void _on() {
    final g = AudioCtl.I.currentG;
    if (g != _g) {
      _g = g;
      _chunk = 0;
      if (g != null) _prep(g);
    }
    _loadSub();
    if (mounted) setState(() {});
  }

  int get _font => AppSettings.I.numOf('wFont', 0).clamp(0, 2).toInt();

  Future<void> _prep(int g) async {
    final lay = MushafLayout.I;
    if (!lay.ready || !lay.qcf) return;
    final light = WatchBgs.I.current.light;
    final p = QuranData.I.ayahs[g].page;
    for (final pg in [p, p + 1]) {
      await lay.ensureFont(pg);
      if (_font == 0) await lay.ensureTaj(pg, !light);
    }
    if (mounted && _g == g) setState(() {});
    // the next ayah's page is made ready ahead of it
    if (g + 1 < QuranData.I.ayahs.length) {
      final np = QuranData.I.ayahs[g + 1].page;
      if (np != p) {
        await lay.ensureFont(np);
        if (_font == 0) await lay.ensureTaj(np, !light);
      }
    }
  }

  Future<void> _loadSub() async {
    final g = _g;
    final id = AppSettings.I.textOf('wSub');
    final key = '$id|$g';
    if (key == _subFor) return;
    _subFor = key;
    if (g == null || id.isEmpty) {
      _sub = '';
      return;
    }
    _sub = '';
    try {
      final t = id == 'en' ? (await QuranData.I.translation())[g] : await TafsirService.I.get(id, g);
      if (_subFor == key && mounted) setState(() => _sub = t);
    } catch (_) {}
  }

  List<(int, LWord)> _words(int g) {
    final lay = MushafLayout.I;
    final out = <(int, LWord)>[];
    if (!lay.ready) return out;
    final p0 = QuranData.I.ayahs[g].page;
    for (final p in [p0, p0 + 1]) {
      if (p < 1 || p > lay.pages.length) continue;
      for (final l in lay.pages[p - 1]) {
        if (l.kind != 'w') continue;
        for (final w in l.words) {
          if (w.g == g) out.add((p, w));
        }
      }
    }
    return out;
  }

  int get _per => widget.full ? 14 : 10;

  int _chunksOf(int n) => n <= _per ? 1 : (n / _per).ceil();

  void _step() {
    final g = _g;
    if (g == null || !mounted) return;
    final n = _words(g).where((e) => !e.$2.end).length;
    final k = _chunksOf(n);
    final c = k <= 1 ? 0 : math.min(k - 1, (AudioCtl.I.ayahProgress() * k).floor());
    if (c != _chunk) setState(() => _chunk = c);
  }

  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    final q = QuranData.I;
    final bg = WatchBgs.I.current;
    final ink = bg.light ? const Color(0xFF1C1810) : Colors.white;
    final soft = ink.withValues(alpha: 0.72);
    final dim = AppSettings.I.numOf('wDim', bg.kind == 'scene' ? 0 : 38).clamp(0, 80) / 100.0;
    final g = _g;
    final r = a.playingReciter ?? Reciters.I.current;
    final s = g != null ? q.ayahs[g].s : a.surahPlaying;

    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth, h = c.maxHeight;
      final u = math.min(w, h * 1.5);
      Widget middle;
      if (g != null) {
        middle = _ayah(g, w, u, ink);
      } else {
        middle = Padding(
          padding: EdgeInsets.symmetric(horizontal: w * 0.08),
          child: Text(a.customTitle ?? (s != null ? 'سورة ${surahName(s)}' : ''),
              textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: u * 0.075, fontWeight: FontWeight.w700, height: 1.6)),
        );
      }
      return ClipRect(
        child: Stack(fit: StackFit.expand, children: [
          BgView(bg),
          if (dim > 0) ColoredBox(color: (bg.light ? Colors.white : Colors.black).withValues(alpha: dim)),
          // a soft shade behind the lines alone, so the letters read over any picture
          if (bg.kind != 'scene')
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(radius: 0.95, colors: [(bg.light ? Colors.white : Colors.black).withValues(alpha: 0.34), Colors.transparent]),
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(w * 0.045, h * 0.05, w * 0.045, h * 0.045),
            child: Column(children: [
              if (s != null && g != null) _surahTitle(s, u * 0.062, soft),
              Expanded(
                child: Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 420),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    child: KeyedSubtree(key: ValueKey('$g:$_chunk:${bg.light}:$_font'), child: middle),
                  ),
                ),
              ),
              if (_sub.isNotEmpty)
                Padding(
                  padding: EdgeInsets.only(bottom: h * 0.02, left: w * 0.03, right: w * 0.03),
                  child: Text(_sub,
                      maxLines: widget.full ? 3 : 4,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      textDirection: AppSettings.I.textOf('wSub') == 'en' ? TextDirection.ltr : null,
                      style: TextStyle(color: ink.withValues(alpha: 0.9), fontSize: (u * 0.036).clamp(11.0, 22.0), height: 1.65)),
                ),
              Row(children: [
                Flexible(
                  child: Text(a.customTitle == null ? r.name : (a.customSub ?? ''),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: soft, fontSize: (u * 0.03).clamp(10.0, 16.0), fontWeight: FontWeight.w600)),
                ),
                const Spacer(),
                if (g != null)
                  Text('${tr('ص')} ${ar(q.ayahs[g].page)} · ${tr('الجزء')} ${ar(q.ayahs[g].juz)}',
                      style: TextStyle(color: soft, fontSize: (u * 0.03).clamp(10.0, 16.0), fontWeight: FontWeight.w600)),
              ]),
            ]),
          ),
        ]),
      );
    });
  }

  Widget _surahTitle(int s, double size, Color ink) {
    if (!AppFonts.surahNames) {
      return Text('سورة ${surahName(s)}', style: TextStyle(color: ink, fontSize: size * 0.8, fontWeight: FontWeight.w700));
    }
    return Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.rtl, children: [
      Text(String.fromCharCode(0xE000), textDirection: TextDirection.ltr, style: TextStyle(fontFamily: 'SurahNames', fontSize: size, color: ink, height: 1.1)),
      Text(String.fromCharCode(0xE000 + int.parse(s.toString(), radix: 16)),
          textDirection: TextDirection.ltr, style: TextStyle(fontFamily: 'SurahNames', fontSize: size, color: ink, height: 1.1)),
    ]);
  }

  Widget _ayah(int g, double w, double u, Color ink) {
    final lay = MushafLayout.I;
    final q = QuranData.I;
    final light = WatchBgs.I.current.light;
    final all = _words(g);
    final body = [for (final e in all) if (!e.$2.end) e];
    final end = [for (final e in all) if (e.$2.end) e];
    final glyphs = _font < 2 && lay.qcf && all.isNotEmpty && all.every((e) => lay.fontReady(e.$1) && e.$2.c.isNotEmpty);
    final k = _chunksOf(body.length);
    final per = k <= 1 ? body.length : (body.length / k).ceil();
    final ci = _chunk.clamp(0, k - 1);
    final from = ci * per, to = math.min(body.length, from + per);
    final part = [...body.sublist(math.min(from, body.length), to), if (ci == k - 1) ...end];
    final n = part.length;
    final fs = u * (n <= 4 ? 0.118 : n <= 7 ? 0.1 : n <= 10 ? 0.088 : 0.078);

    Widget flow;
    if (glyphs) {
      flow = Wrap(
        textDirection: TextDirection.rtl,
        alignment: WrapAlignment.center,
        runSpacing: fs * 0.18,
        spacing: fs * 0.09,
        children: [
          for (final e in part)
            Builder(builder: (_) {
              final taj = _font == 0 && lay.tajReady(e.$1, !light);
              return Text(e.$2.c,
                  textDirection: TextDirection.rtl,
                  softWrap: false,
                  style: TextStyle(
                      fontFamily: taj ? lay.tajFamily(e.$1, !light) : 'QCF${e.$1}',
                      fontSize: fs,
                      height: 1.42,
                      color: e.$2.end ? (light ? const Color(0xFFA5803A) : const Color(0xFFE2C377)) : ink));
            }),
        ],
      );
    } else {
      final ws = q.ayahs[g].text.split(' ').where((x) => x.isNotEmpty).toList();
      final kk = _chunksOf(ws.length);
      final pp = kk <= 1 ? ws.length : (ws.length / kk).ceil();
      final cc = _chunk.clamp(0, kk - 1);
      final seg = ws.sublist(math.min(cc * pp, ws.length), math.min(ws.length, cc * pp + pp)).join(' ');
      flow = Text(cc == kk - 1 ? '$seg ${ayahMark(q.ayahs[g].a)}' : seg,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(fontFamily: quranFont(), fontSize: fs * 0.72, height: 1.95, color: ink));
    }
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: w * 0.88, child: flow))),
      if (k > 1)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.rtl, children: [
            for (var i = 0; i < k; i++)
              Container(
                width: i == ci ? 14 : 5,
                height: 5,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(color: ink.withValues(alpha: i == ci ? 0.85 : 0.3), borderRadius: BorderRadius.circular(3)),
              ),
          ]),
        ),
    ]);
  }
}
