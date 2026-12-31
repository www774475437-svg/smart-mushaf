import 'dart:async';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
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
import '../services/word_timing.dart';
import '../services/tr.dart';
import 'common.dart';

/// One background of «المشاهدة»: a scene painted by the app, a picture, or a video that plays round.
class WatchBg {
  final String id;

  /// 'scene', 'img' or 'vid'.
  final String kind;
  final String name;
  final String? path, url;

  /// A small copy for the tiles of the picker, and the kind it is listed under (night, desert...).
  final String? thumb;
  final String cat;
  final int scene;

  /// A light scene carries dark letters.
  final bool light;
  const WatchBg(this.id, this.kind, this.name, {this.path, this.url, this.thumb, this.cat = '', this.scene = 0, this.light = false});
}

/// A ready look of «المشاهدة», as the ready designs of «القرآن كروما»: a background, the letters, the way of showing.
class WatchLook {
  final String id, name, bg;
  final int font, mode;
  const WatchLook(this.id, this.name, this.bg, this.font, this.mode);

  bool get on => AppSettings.I.textOf('wbg', kDefaultBg) == bg && AppSettings.I.numOf('wFont') == font && AppSettings.I.numOf('wMode') == mode;

  void apply() {
    AppSettings.I.setText('wbg', bg);
    AppSettings.I.setNum('wFont', font);
    AppSettings.I.setNum('wMode', mode);
    AppSettings.I.setNum('wDim', 0);
    WatchBgs.I.touch();
  }
}

const List<WatchLook> kLooks = [
  WatchLook('page', 'صفحة المصحف', 's5', 0, 1),
  WatchLook('dusk', 'الغروب', 's6', 1, 0),
  WatchLook('emerald', 'الزمرّد', 's3', 0, 0),
  WatchLook('sky', 'السماء', 's7', 1, 0),
  WatchLook('violet', 'البنفسجي', 's9', 0, 0),
  WatchLook('sand', 'الرمال', 's4', 1, 1),
];

/// The background a reader starts with (and falls back to when his own is gone).
const String kDefaultBg = 's6';

const List<WatchBg> kScenes = [
  WatchBg('s3', 'scene', 'زمرّد', scene: 3),
  WatchBg('s4', 'scene', 'رمال', scene: 4),
  WatchBg('s5', 'scene', 'سواد خالص', scene: 5),
  WatchBg('s6', 'scene', 'غروب', scene: 6),
  WatchBg('s7', 'scene', 'سماء', scene: 7),
  WatchBg('s9', 'scene', 'بنفسجي', scene: 9),
];

/// Where the nature pictures live: chosen from Wikimedia Commons (public domain or CC0 only), a little darkened.
/// The kinds of the real pictures, for the row of kinds (each picture has its own name besides).
const Map<String, String> kBgCatNames = {
  'night': 'ليل ونجوم',
  'sky': 'سماء وغيوم',
  'sea': 'بحر',
  'mountain': 'جبال',
  'forest': 'أشجار وضباب',
  'water': 'أنهار وشلالات',
  'desert': 'صحراء',
  'mosque': 'مساجد',
};

const String kBgLib = 'https://raw.githubusercontent.com/www774475437-svg/smart-mushaf/watch-bg';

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
    _loadLib();
  }

  void touch() => notifyListeners();

  // the nature pictures: their list is read from the net now and then and kept; each picture is
  // brought when first chosen and stays on the device
  List<Map<String, dynamic>> _lib = [];
  Future<void> _loadLib() async {
    try {
      final raw = AppSettings.I.textOf('wbgLib');
      if (raw.isNotEmpty) _lib = [for (final e in (jsonDecode(raw)['items'] as List)) Map<String, dynamic>.from(e as Map)];
      notifyListeners();
      final r = await http.get(Uri.parse('$kBgLib/index.json')).timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) {
        final body = utf8.decode(r.bodyBytes);
        final items = [for (final e in (jsonDecode(body)['items'] as List)) Map<String, dynamic>.from(e as Map)];
        if (items.isNotEmpty) {
          _lib = items;
          AppSettings.I.setText('wbgLib', body);
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  List<WatchBg> get library {
    final pics = <WatchBg>[], films = <WatchBg>[];
    for (final e in _lib) {
      if (e['t'] == 'vid') {
        // a short moving scene: brought to the phone when it is first chosen, then kept
        final id = '${e['id']}';
        final f = _dir.isNotEmpty && File('$_dir/n_$id.mp4').existsSync() ? '$_dir/n_$id.mp4' : null;
        films.add(WatchBg('n:$id', 'vid', '${e['n'] ?? e['kn'] ?? ''}', path: f, url: '$kBgLib/v/$id.mp4', thumb: '$kBgLib/v/${id}_t.jpg', cat: '${e['k'] ?? ''}'));
      } else {
        pics.addAll(_picsOf(e));
      }
    }
    // a moving one first, then one after every four pictures
    final out = <WatchBg>[];
    var f = 0;
    for (var i = 0; i < pics.length; i++) {
      if (i % 4 == 0 && f < films.length) out.add(films[f++]);
      out.add(pics[i]);
    }
    while (f < films.length) {
      out.add(films[f++]);
    }
    return out;
  }

  List<WatchBg> _picsOf(Map<String, dynamic> e) => [
          WatchBg('n:${e['id']}', 'img', '${e['n'] ?? e['kn'] ?? ''}',
              path: _dir.isNotEmpty && File('$_dir/n_${e['id']}.jpg').existsSync() ? '$_dir/n_${e['id']}.jpg' : null,
              url: '$kBgLib/${e['id']}.jpg',
              thumb: '$kBgLib/${e['id']}_t.jpg',
              cat: '${e['k'] ?? ''}')
      ];

  Future<void> _keep(WatchBg b) async {
    if (_dir.isEmpty || b.url == null || !_fetching.add(b.id)) return;
    try {
      final r = await http.get(Uri.parse(b.url!)).timeout(const Duration(seconds: 90));
      if (r.statusCode == 200 && r.bodyBytes.length > 5000) {
        await File('$_dir/n_${b.id.substring(2)}.${b.kind == 'vid' ? 'mp4' : 'jpg'}').writeAsBytes(r.bodyBytes, flush: true);
        notifyListeners();
      }
    } catch (_) {}
    _fetching.remove(b.id);
  }

  /// A picture found on the net (bytes already brought), kept as one of the reader's own.
  Future<bool> addBytes(List<int> bytes, String name) async {
    await load();
    try {
      final id = '${DateTime.now().millisecondsSinceEpoch}';
      final f = '$_dir/m_$id.jpg';
      await File(f).writeAsBytes(bytes, flush: true);
      final b = WatchBg('m:$id', 'img', name, path: f);
      mine = [...mine, b];
      _saveMine();
      choose(b);
      return true;
    } catch (_) {
      return false;
    }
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

  // the real pictures first, then what the developer added for everyone and the reader's own; the drawn
  // scenes come last
  List<WatchBg> get all {
    final list = [...library, ...shared, ...mine, ...kScenes];
    final pins = pinned;
    if (pins.isEmpty) return list;
    // what the reader pinned stands at the very front, in the order he pinned it
    final front = [for (final id in pins) ...list.where((b) => b.id == id)];
    return [...front, ...list.where((b) => !pins.contains(b.id))];
  }

  /// The backgrounds pinned to the front (a long press on one pins it or lets it go).
  List<String> get pinned {
    final raw = AppSettings.I.textOf('wbgPins');
    return raw.isEmpty ? const [] : raw.split(',');
  }

  bool isPinned(WatchBg b) => pinned.contains(b.id);

  void togglePin(WatchBg b) {
    final p = [...pinned];
    if (!p.remove(b.id)) p.add(b.id);
    AppSettings.I.setText('wbgPins', p.join(','));
    notifyListeners();
  }

  WatchBg get current {
    // a reader who never chose starts on the first moving scene, once the library is known
    if (AppSettings.I.textOf('wbg').isEmpty) {
      for (final b in library) {
        if (b.kind == 'vid') return b;
      }
    }
    final id = AppSettings.I.textOf('wbg', kDefaultBg);
    for (final b in all) {
      if (b.id == id) return b;
    }
    return kScenes.first;
  }

  void choose(WatchBg b) {
    if (b.id.startsWith('n:') && b.path == null) _keep(b);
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
    if (AppSettings.I.textOf('wbg', kDefaultBg) == b.id) AppSettings.I.setText('wbg', kDefaultBg);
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
    if (bg.kind == 'img' && bg.path != null && (still ? bg.thumb == null : true)) {
      return Image.file(File(bg.path!), fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, __, ___) => const _Scene(0, still: true));
    }
    if (bg.kind == 'img' && (bg.url != null || bg.thumb != null)) {
      // not on the device yet: shown from the net over a dark ground (the small copy in the tiles)
      return Stack(fit: StackFit.expand, children: [
        const ColoredBox(color: Color(0xFF0B0B0D)),
        Image.network(still ? (bg.thumb ?? bg.url!) : bg.url!, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, __, ___) => const _Scene(5, still: true)),
      ]);
    }
    if (bg.kind == 'vid') {
      if (still) {
        return Stack(fit: StackFit.expand, children: [
          const _Scene(5, still: true),
          if (bg.thumb != null) Image.network(bg.thumb!, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          // a small mark in the corner says it moves
          PositionedDirectional(
            bottom: 5,
            end: 5,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), shape: BoxShape.circle),
              child: Icon(CupertinoIcons.play_fill, color: Colors.white.withValues(alpha: 0.9), size: 11),
            ),
          ),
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
  late final _SharedVideo _v = _SharedVideo.take(widget.bg);

  @override
  void initState() {
    super.initState();
    _v.addListener(_on);
  }

  void _on() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _v.removeListener(_on);
    _SharedVideo.give(widget.bg);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _v.c;
    if (!_v.ok || c == null) return const _Scene(5, still: true);
    final s = c.value.size;
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(width: s.width <= 0 ? 16 : s.width, height: s.height <= 0 ? 9 : s.height, child: VideoPlayer(c)),
      ),
    );
  }
}

/// One player for a moving background, shared by every stage that shows it at the same moment (the
/// page's stage and the whole screen growing out of it): the new one shows the very same moving picture at
/// once, with no dark moment while a player starts. It is let go a little after the last stage leaves it.
class _SharedVideo extends ChangeNotifier {
  final WatchBg bg;
  VideoPlayerController? c;
  bool ok = false;
  int _users = 0;
  Timer? _drop;
  _SharedVideo(this.bg) {
    _start();
  }

  static final Map<String, _SharedVideo> _all = {};

  static _SharedVideo take(WatchBg bg) {
    final v = _all.putIfAbsent(bg.id, () => _SharedVideo(bg));
    v._users++;
    v._drop?.cancel();
    return v;
  }

  static void give(WatchBg bg) {
    final v = _all[bg.id];
    if (v == null) return;
    v._users--;
    if (v._users > 0) return;
    v._drop?.cancel();
    v._drop = Timer(const Duration(seconds: 4), () {
      if (v._users > 0) return;
      _all.remove(bg.id);
      v.c?.dispose();
      v.c = null;
      v.dispose();
    });
  }

  Future<void> _start() async {
    try {
      final p = bg.path != null ? VideoPlayerController.file(File(bg.path!)) : VideoPlayerController.networkUrl(Uri.parse(bg.url!));
      c = p;
      await p.setVolume(0);
      await p.initialize();
      await p.setVolume(0);
      await p.setLooping(true);
      await p.play();
      if (c == p) {
        ok = true;
        notifyListeners();
      }
    } catch (_) {}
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
      // the scene goes by the clock, so a second stage shows the very same moment of it
      _c = AnimationController(vsync: this, duration: const Duration(seconds: 48), value: (DateTime.now().millisecondsSinceEpoch % 48000) / 48000)..repeat();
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
        _fill(c, s, const [Color(0xFF1E150B), Color(0xFF3A2A16), Color(0xFF5C452A)]);
        _glow(c, Offset(s.width * (0.75 + 0.03 * w), s.height * 0.2), s.shortestSide * 0.7, const Color(0x33E9C46A));
        _dune(c, s, 0.74, 0.03, 0.9 + w * 0.2, const [Color(0xFF6B5230), Color(0xFF2A1E10)]);
        _dune(c, s, 0.86, 0.035, 3.0 - w2 * 0.2, const [Color(0xFF8A6A3F), Color(0xFF33240F)]);
        break;
      case 6:
        _fill(c, s, const [Color(0xFF160A24), Color(0xFF3A1638), Color(0xFF7A3A2E), Color(0xFFB07A42)], stops: const [0, 0.42, 0.8, 1]);
        _glow(c, Offset(s.width * (0.5 + 0.04 * w), s.height * 1.02), s.shortestSide * 0.8, const Color(0x55FFB870));
        _dune(c, s, 0.92, 0.015, 2.0 + w * 0.1, const [Color(0xFF1A0E1C), Color(0xFF0C0610)]);
        break;
      case 7:
        _fill(c, s, const [Color(0xFF06233F), Color(0xFF0D3B66), Color(0xFF1A5A86)]);
        _glow(c, Offset(s.width * (0.3 + 0.08 * w), s.height * 0.3), s.shortestSide * 0.6, const Color(0x22FFFFFF));
        _glow(c, Offset(s.width * (0.75 - 0.06 * w2), s.height * 0.55), s.shortestSide * 0.7, const Color(0x1AFFFFFF));
        break;
      case 8:
        _fill(c, s, const [Color(0xFF050505), Color(0xFF111214), Color(0xFF1B1D21)]);
        _glow(c, Offset(s.width * 0.5, s.height * (0.5 + 0.02 * w)), s.shortestSide * 0.7, const Color(0x22D4AD5A));
        final pa = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1, s.width * 0.004)
          ..color = const Color(0x38D4AD5A);
        for (var i = 0; i < 5; i++) {
          final x = s.width * (0.1 + i * 0.2), aw = s.width * 0.14, top = s.height * 0.55;
          c.drawPath(
              Path()
                ..moveTo(x - aw / 2, s.height)
                ..lineTo(x - aw / 2, top)
                ..quadraticBezierTo(x - aw / 2, top - aw * 0.9, x, top - aw * 1.15)
                ..quadraticBezierTo(x + aw / 2, top - aw * 0.9, x + aw / 2, top)
                ..lineTo(x + aw / 2, s.height),
              pa);
        }
        break;
      case 9:
        _fill(c, s, const [Color(0xFF07040F), Color(0xFF1A1036), Color(0xFF2E1D55)]);
        _glow(c, Offset(s.width * 0.5, s.height * (0.4 + 0.03 * w)), s.shortestSide * 0.8, const Color(0x333D2A7A));
        final rnd = math.Random(11);
        for (var i = 0; i < 40; i++) {
          c.drawCircle(Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height), 0.5 + rnd.nextDouble() * 0.8,
              Paint()..color = const Color(0xFFD9D2FF).withValues(alpha: 0.2 + 0.5 * (0.5 + 0.5 * math.sin(t * math.pi * 2 * (1 + i % 3) + i))));
        }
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

/// How the word now being said is known: from the times «القرآن كروما» measured, by reckoning, or not at all.
enum WordSource { precise, reckoned, none }

/// The word now being said in the ayah now being recited, counted from 0 among its [n] words.
(int?, WordSource) wordNow(int g, List<LWord> words) {
  final a = AudioCtl.I;
  if (!a.active || a.currentG != g || words.isEmpty) return (null, WordSource.none);
  final ay = QuranData.I.ayahs[g];
  final r = a.playingReciter ?? Reciters.I.current;
  final ms = a.player.position.inMilliseconds + kSoundLead;
  final whole = a.wholeFile;
  if (WordTiming.I.has(r)) {
    final w = WordTiming.I.wordAt(r, ay.s, ay.a, ms, whole: whole);
    // before the ayah's first word (the isti'adha): known, and nothing is lit
    if (w != null && w < 0) return (null, WordSource.precise);
    if (w != null) return (w.clamp(0, words.length - 1), WordSource.precise);
  }
  // no measured times: the ayah's time shared by the length of its words
  final span = a.ayahSpan();
  if (span == null || span.$2 <= span.$1) return (null, WordSource.none);
  final p = ((ms - span.$1) / (span.$2 - span.$1)).clamp(0.0, 0.999);
  final lens = [for (final w in words) math.max(2, w.t.replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '').length)];
  final total = lens.fold<int>(0, (x, y) => x + y);
  var acc = 0.0;
  for (var i = 0; i < lens.length; i++) {
    acc += lens[i] / total;
    if (p < acc) return (i, WordSource.reckoned);
  }
  return (lens.length - 1, WordSource.reckoned);
}

/// The stage of «المشاهدة»: the ayah being recited, large, over the chosen background, the word now
/// said lit; or the whole page of the mushaf with the ayah lit.
class WatchStage extends StatefulWidget {
  /// The whole screen, turned on its side on a phone.
  final bool full;

  /// One ayah held still (and which part of it, for a long one), drawn once as a picture: the phone's own
  /// floating window shows these pictures, so it looks exactly as the stage does. [bare] leaves out the
  /// background, which the floating window draws itself (moving, if it is a moving scene).
  final int? frozenG;
  final int? frozenChunk;
  final String? frozenSub;
  final bool bare;
  /// For a video saved to the photos: the line of the page and the juz is left out.
  final bool saved;
  const WatchStage({super.key, this.full = false, this.frozenG, this.frozenChunk, this.frozenSub, this.bare = false, this.saved = false});
  @override
  State<WatchStage> createState() => _WatchStageState();
}

class _WatchStageState extends State<WatchStage> {
  Timer? _tick;
  int? _g;
  int? _word;
  WordSource _src = WordSource.none;
  String _sub = '';
  String _subFor = '';

  // a long tafsir or translation is shown in parts, one after the other, each long enough to be read
  List<String> _parts = const [];
  String _partsKey = '';
  int _part = 0;
  DateTime _partAt = DateTime.now();

  bool get _frozen => widget.frozenG != null;

  @override
  void initState() {
    super.initState();
    if (_frozen) {
      _g = widget.frozenG;
      _sub = widget.frozenSub ?? '';
      _subFor = '${AppSettings.I.textOf('wSub')}|$_g';
      return;
    }
    WatchBgs.I.load();
    AudioCtl.I.addListener(_on);
    AppSettings.I.addListener(_on);
    WatchBgs.I.addListener(_on);
    _tick = Timer.periodic(const Duration(milliseconds: 40), (_) => _step());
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
      _word = null;
      if (g != null) _prep(g);
    }
    _loadSub();
    if (mounted) setState(() {});
  }

  int get _font => AppSettings.I.numOf('wFont', 0).clamp(0, 2).toInt();
  bool get _page => AppSettings.I.numOf('wMode', 0) == 1;
  bool get _glow => AppSettings.I.numOf('wGlow', 1) == 1;
  double get _scale => AppSettings.I.numOf('wSize', 100).clamp(70, 140) / 100.0;
  /// The page of the mushaf moving up with the reciter's voice (the default), or standing still and turning.
  bool get _flow => AppSettings.I.numOf('wFlow', 1) == 1;

  Future<void> _prep(int g) async {
    final lay = MushafLayout.I;
    if (!lay.ready || !lay.qcf) return;
    final light = WatchBgs.I.current.light;
    if (g < 0 || g >= QuranData.I.ayahs.length) return;
    final p = QuranData.I.ayahs[g].page;
    for (final pg in [p, p + 1, p - 1]) {
      if (pg > 604 || pg < 1) continue;
      await lay.ensureFont(pg);
      if (_font == 0) await lay.ensureTaj(pg, !light);
    }
    if (mounted && _g == g) setState(() {});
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
    // already fetched for another stage (the page's, the card's): shown at once, nothing blinks
    final kept = _subMem[key];
    if (kept != null) {
      _sub = kept;
      return;
    }
    _sub = '';
    try {
      final t = id == 'en' ? (await QuranData.I.translation())[g] : await TafsirService.I.get(id, g);
      _subMem[key] = t;
      if (_subMem.length > 80) _subMem.remove(_subMem.keys.first);
      if (_subFor == key && mounted) setState(() => _sub = t);
    } catch (_) {}
  }

  static final Map<String, String> _subMem = {};

  int _wFor = -1;
  List<(int, LWord)> _wCache = const [];

  List<(int, LWord)> _words(int g) {
    if (g == _wFor && _wCache.isNotEmpty) return _wCache;
    final lay = MushafLayout.I;
    final out = <(int, LWord)>[];
    if (!lay.ready) return out;
    _wFor = g;
    _wCache = out;
    final p0 = QuranData.I.ayahs[g].page;
    for (final p in [p0, p0 + 1]) {
      if (p < 1 || p > lay.hafsPages.length) continue;
      for (final l in lay.hafsPages[p - 1]) {
        if (l.kind != 'w') continue;
        for (final w in l.words) {
          if (w.g == g) out.add((p, w));
        }
      }
    }
    return out;
  }

  /// The writing cut at words into parts that each fit in the given lines.
  List<String> _split(String text, TextStyle style, double width, int lines, TextDirection dir) {
    final key = '${text.hashCode}|${width.round()}|${style.fontSize}|$lines';
    if (key == _partsKey) return _parts;
    final words = text.split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    final out = <String>[];
    var cur = '';
    bool fits(String t) {
      final tp = TextPainter(text: TextSpan(text: '$t …', style: style), textDirection: dir, textAlign: TextAlign.center, maxLines: lines)
        ..layout(maxWidth: width);
      return !tp.didExceedMaxLines;
    }

    for (final wd in words) {
      final next = cur.isEmpty ? wd : '$cur $wd';
      if (cur.isNotEmpty && !fits(next)) {
        out.add(cur);
        cur = wd;
      } else {
        cur = next;
      }
    }
    if (cur.isNotEmpty) out.add(cur);
    _partsKey = key;
    _parts = out.isEmpty ? [text] : out;
    _part = 0;
    _partAt = DateTime.now();
    // the same writing shown by another stage a moment ago (the page's, before the whole screen opened):
    // go on from where it was, so nothing starts over
    if (_shownText == text && _parts.length > 1) {
      _part = (_shownFrac * _parts.length).floor().clamp(0, _parts.length - 1);
      _partAt = _shownAt;
    }
    _keepShown(text);
    return _parts;
  }

  // what the last stage was showing of a long tafsir, shared by every stage
  static String _shownText = '';
  static double _shownFrac = 0;
  static DateTime _shownAt = DateTime.now();
  void _keepShown(String text) {
    _shownText = text;
    _shownFrac = _parts.isEmpty ? 0 : _part / _parts.length;
    _shownAt = _partAt;
  }

  void _step() {
    if (_parts.length > 1 && _part < _parts.length - 1 && AudioCtl.I.playing && mounted) {
      final stay = math.max(3.5, _parts[_part].length / 13.0);
      if (DateTime.now().difference(_partAt).inMilliseconds > stay * 1000) {
        setState(() {
          _part++;
          _partAt = DateTime.now();
          if (_parts.isNotEmpty) _keepShown(_shownText);
        });
      }
    }
    final g = _g;
    if (g == null || !mounted) return;
    final body = [for (final e in _words(g)) if (!e.$2.end) e.$2];
    final (w, src) = wordNow(g, body);
    if (w != _word || src != _src) setState(() {
          _word = w;
          _src = src;
        });
  }

  int get _per => widget.full ? 14 : 11;

  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    final q = QuranData.I;
    final bg = WatchBgs.I.current;
    final ink = bg.light ? const Color(0xFF1C1810) : Colors.white;
    final soft = ink.withValues(alpha: 0.72);
    final dim = AppSettings.I.numOf('wDim', bg.kind == 'scene' || bg.id.startsWith('n:') ? 0 : 42).clamp(0, 80) / 100.0;
    final g = _g;
    final r = a.playingReciter ?? Reciters.I.current;
    final s = g != null ? q.ayahs[g].s : a.surahPlaying;

    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth, h = c.maxHeight;
      final u = math.min(w, h * 1.5);
      Widget middle;
      if (g != null && _page) {
        middle = _wholePage(g, w * 0.92, h * 0.74, ink);
      } else if (g != null) {
        middle = _ayah(g, w, u * _scale, ink);
      } else {
        middle = Padding(
          padding: EdgeInsets.symmetric(horizontal: w * 0.08),
          child: Text(a.customTitle ?? (s != null ? 'سورة ${surahName(s)}' : ''),
              textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: u * 0.075, fontWeight: FontWeight.w700, height: 1.6)),
        );
      }
      // the flowing page is one moving strip: it is never swapped out, it slides on with the reading
      final chunkKey = _page ? (_flow ? 'flow' : 'p${g == null ? 0 : q.ayahs[g].page}') : '$g:${_chunkOf(g)}';
      return ClipRect(
        child: Stack(fit: StackFit.expand, children: [
          if (!widget.bare) BgView(bg),
          if (dim > 0) ColoredBox(color: (bg.light ? Colors.white : Colors.black).withValues(alpha: dim)),
          // a soft shade behind the lines alone, so the letters read over any picture
          if (bg.kind != 'scene')
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(radius: 0.95, colors: [(bg.light ? Colors.white : Colors.black).withValues(alpha: 0.34), Colors.transparent]),
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(w * 0.045, h * 0.045, w * 0.045, h * 0.04),
            child: Column(children: [
              if (s != null && g != null && !_page) _surahTitle(s, u * 0.062, soft),
              Expanded(
                child: Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 420),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, an) => FadeTransition(
                      opacity: an,
                      child: SlideTransition(position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(an), child: child),
                    ),
                    child: KeyedSubtree(key: ValueKey('$chunkKey:${bg.light}:$_font:$_page'), child: middle),
                  ),
                ),
              ),
              if (_sub.isNotEmpty && !_page)
                Builder(builder: (context) {
                  final lines = widget.full || h > w ? 3 : 2;
                  final style = TextStyle(
                      fontFamily: AppSettings.I.tafsirFont, color: watchSubColor(ink), fontSize: ((u * 0.034) * (AppSettings.I.bookFont / 17)).clamp(10.5, 26.0), height: 1.55);
                  final dir = AppSettings.I.textOf('wSub') == 'en' ? TextDirection.ltr : TextDirection.rtl;
                  // a long ayah shown in parts: under each part, only the words of the tafsir or the
                  // translation that belong to it (cut as «القرآن كروما» cuts them)
                  final nAll = g == null ? 0 : _words(g).where((e) => !e.$2.end).length;
                  final kAll = nAll <= _per ? 1 : (nAll / _per).ceil();
                  final shown = g == null ? _sub : SubAlign.I.part(_sub, AppSettings.I.textOf('wSub'), g, _chunkOf(g), kAll, nAll, onReady: () {
                    if (mounted) setState(() {});
                  });
                  final parts = _split(shown, style, w * 0.94, lines, dir);
                  final i = _part.clamp(0, parts.length - 1);
                  return Padding(
                    padding: EdgeInsets.only(bottom: h * 0.02, left: w * 0.03, right: w * 0.03),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      child: Text(parts[i] + (i < parts.length - 1 ? ' …' : ''),
                          key: ValueKey('$i:${parts.length}'),
                          maxLines: lines + 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          textDirection: dir,
                          style: style),
                    ),
                  );
                }),
              Row(children: [
                // the app's own icon, small, before the reciter's name: the stage is signed by the app
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular((u * 0.03).clamp(10.0, 16.0) * 0.32),
                    child: Image.asset('assets/images/icon_${a.artKey}.png',
                        width: (u * 0.03).clamp(10.0, 16.0) * 1.45,
                        height: (u * 0.03).clamp(10.0, 16.0) * 1.45,
                        cacheWidth: 96,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                  ),
                ),
                Flexible(
                  child: Text(a.customTitle == null ? r.name : (a.customSub ?? ''),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: soft, fontSize: (u * 0.03).clamp(10.0, 16.0), fontWeight: FontWeight.w600)),
                ),
                const Spacer(),
                // the page and the juz only while watching upright; a saved video goes out without them,
                // and the screen turned on its side keeps to the ayah alone, as he asked
                if (g != null && !widget.saved && !widget.full)
                  Text('${tr('ص')} ${ar(q.ayahs[g].page)} · ${tr('الجزء')} ${ar(q.ayahs[g].juz)}',
                      style: TextStyle(color: soft, fontSize: (u * 0.03).clamp(10.0, 16.0), fontWeight: FontWeight.w600)),
              ]),
            ]),
          ),
        ]),
      );
    });
  }

  /// Which part of a long ayah is shown: the one that holds the word now said.
  int _chunkOf(int? g) {
    if (g == null) return 0;
    if (_frozen) return widget.frozenChunk ?? 0;
    final n = _words(g).where((e) => !e.$2.end).length;
    if (n <= _per) return 0;
    final k = (n / _per).ceil();
    final per = (n / k).ceil();
    final w = _word;
    if (w != null) return math.min(k - 1, w ~/ per);
    return math.min(k - 1, (AudioCtl.I.ayahProgress() * k).floor());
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

  /// One word in the mushaf's own letters; the word now said is lit, the rest of the ayah quieter.
  Widget _glyph(int page, LWord wd, double fs, Color ink, bool light, {required bool lit, required bool quiet}) {
    final lay = MushafLayout.I;
    final taj = _font == 0 && lay.tajReady(page, !light);
    final mark = light ? const Color(0xFFA5803A) : const Color(0xFFE2C377);
    Widget t = Text(wd.c,
        textDirection: TextDirection.rtl,
        softWrap: false,
        style: TextStyle(
            fontFamily: taj ? lay.tajFamily(page, !light) : lay.fam(page),
            fontSize: fs,
            height: 1.42,
            color: wd.end ? mark : (lit && !taj ? (light ? const Color(0xFF7A5516) : const Color(0xFFFFE3A0)) : ink)));
    if (taj) t = Transform.translate(offset: Offset(0, fs * 0.095), child: t);
    return AnimatedOpacity(
      opacity: quiet ? (light ? 0.42 : 0.5) : 1,
      duration: const Duration(milliseconds: 180),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(horizontal: fs * 0.06),
        decoration: BoxDecoration(
          color: lit ? (light ? const Color(0x38A5803A) : const Color(0x4DC9A24A)) : Colors.transparent,
          borderRadius: BorderRadius.circular(fs * 0.3),
        ),
        child: t,
      ),
    );
  }

  Widget _ayah(int g, double w, double u, Color ink) {
    final lay = MushafLayout.I;
    final q = QuranData.I;
    final light = WatchBgs.I.current.light;
    final all = _words(g);
    final body = [for (final e in all) if (!e.$2.end) e];
    final end = [for (final e in all) if (e.$2.end) e];
    final glyphs = _font < 2 && lay.qcf && all.isNotEmpty && all.every((e) => lay.fontReady(e.$1) && e.$2.c.isNotEmpty);
    final k = body.length <= _per ? 1 : (body.length / _per).ceil();
    final per = k <= 1 ? body.length : (body.length / k).ceil();
    final ci = _chunkOf(g).clamp(0, k - 1);
    final from = ci * per, to = math.min(body.length, from + per);
    final part = [...body.sublist(math.min(from, body.length), to), if (ci == k - 1) ...end];
    final n = part.length;
    final fs = u * (n <= 4 ? 0.118 : n <= 7 ? 0.1 : n <= 10 ? 0.088 : 0.078);
    final lightOn = _glow && _word != null;

    Widget flow;
    if (glyphs) {
      flow = Wrap(
        textDirection: TextDirection.rtl,
        alignment: WrapAlignment.center,
        runSpacing: fs * 0.16,
        spacing: fs * 0.04,
        children: [
          for (var i = 0; i < part.length; i++)
            Builder(builder: (_) {
              final idx = from + i;
              final isEnd = part[i].$2.end;
              final lit = lightOn && !isEnd && idx == _word;
              return _glyph(part[i].$1, part[i].$2, fs, ink, light, lit: lit, quiet: lightOn && !isEnd && idx > _word!);
            }),
        ],
      );
    } else {
      final ws = q.ayahs[g].text.split(' ').where((x) => x.isNotEmpty).toList();
      final kk = ws.length <= _per ? 1 : (ws.length / _per).ceil();
      final pp = kk <= 1 ? ws.length : (ws.length / kk).ceil();
      final cc = ci.clamp(0, kk - 1);
      final f0 = math.min(cc * pp, ws.length), f1 = math.min(ws.length, cc * pp + pp);
      final hi = light ? const Color(0xFF7A5516) : const Color(0xFFFFE3A0);
      flow = Text.rich(
        TextSpan(children: [
          for (var i = f0; i < f1; i++)
            TextSpan(
              text: '${ws[i]} ',
              style: TextStyle(
                  color: lightOn && i == _word ? hi : (lightOn && i > _word! ? ink.withValues(alpha: 0.5) : ink),
                  backgroundColor: lightOn && i == _word ? hi.withValues(alpha: 0.16) : null),
            ),
          if (cc == kk - 1) TextSpan(text: ayahMark(q.ayahs[g].a), style: TextStyle(color: light ? const Color(0xFFA5803A) : const Color(0xFFE2C377))),
        ]),
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        style: TextStyle(fontFamily: quranFont(), fontSize: fs * 0.72, height: 1.95, color: ink),
      );
    }
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: w * 0.88, child: flow))),
      if (k > 1)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.rtl, children: [
            for (var i = 0; i < k; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: i == ci ? 14 : 5,
                height: 5,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(color: ink.withValues(alpha: i == ci ? 0.85 : 0.3), borderRadius: BorderRadius.circular(3)),
              ),
          ]),
        ),
    ]);
  }

  /// The whole page of the mushaf, line by line as printed, the ayah being recited lit and the rest quieter.
  Widget _wholePage(int g, double w, double h, Color ink) {
    final lay = MushafLayout.I;
    final q = QuranData.I;
    final light = WatchBgs.I.current.light;
    final p = q.ayahs[g].page;
    if (!lay.ready || !lay.qcf || !lay.fontReady(p)) return _ayah(g, w, math.min(w, h * 1.5), ink);
    final all = lay.hafsPages[p - 1];
    if (_flow && w > h * 1.3) return _flowPage(g, w, h, ink);
    // on a wide screen (the phone turned, or the wide stage) the whole page would come out small: there the
    // lines round the ayah being read are shown, larger, and they move on with the reading
    var lines = all;
    if (w > h * 1.3 && all.length > 8) {
      const span = 7;
      final at = all.indexWhere((l) => l.kind == 'w' && l.words.any((wd) => wd.g == g));
      final from = (math.max(0, at) - 2).clamp(0, all.length - span);
      lines = all.sublist(from, from + span);
    }
    final lineH = h / math.max(lines.length, lines == all ? 8 : 5);
    final fs = math.min(lineH * 0.6 * _scale, lineH * 0.82);
    final body = [for (final l in lines) if (l.kind == 'w') for (final wd in l.words) if (wd.g == g && !wd.end) wd];
    final rows = <Widget>[];
    for (final l in lines) {
      Widget child;
      if (l.kind == 's') {
        child = _surahTitle(l.surah, lineH * 0.62, ink.withValues(alpha: 0.85));
      } else if (l.kind == 'b') {
        child = Text(lay.basmala, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: fs * 0.9, color: ink.withValues(alpha: 0.8)));
      } else if (l.kind == 'w') {
        child = Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.rtl, children: [
          for (final wd in l.words)
            Builder(builder: (_) {
              final idx = wd.g == g && !wd.end ? body.indexOf(wd) : -1;
              final lit = _glow && _word != null && idx == _word;
              return _glyph(p, wd, fs, ink, light, lit: lit, quiet: wd.g != g);
            }),
        ]);
      } else {
        child = const SizedBox.shrink();
      }
      rows.add(SizedBox(height: lineH, width: w, child: FittedBox(fit: BoxFit.scaleDown, child: child)));
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }

  // where each page starts, counted in rows from the start of the mushaf (a page's lines and the
  // small gap after it), so the strip can move on from page to page without a jump
  static List<double>? _starts;
  static const double _gap = 0.7;

  double _startOf(int p) {
    final lay = MushafLayout.I;
    if (_starts == null || _starts!.length != lay.hafsPages.length + 1) {
      final s = <double>[0];
      for (final pg in lay.hafsPages) {
        s.add(s.last + pg.length + _gap);
      }
      _starts = s;
    }
    return _starts![(p - 1).clamp(0, _starts!.length - 1)];
  }

  /// The mushaf as one strip that rises with the voice: the line being read stays a little above the
  /// middle, the pages before and after it are there above and below, and nothing jumps.
  Widget _flowPage(int g, double w, double h, Color ink) {
    final lay = MushafLayout.I;
    final q = QuranData.I;
    final light = WatchBgs.I.current.light;
    final p = q.ayahs[g].page;
    final lineH = h / 4.6;
    final fs = math.min(lineH * 0.6 * _scale, lineH * 0.82);

    // the words of this ayah, in order, as the timing counts them
    final body = [for (final e in _words(g)) if (!e.$2.end) e.$2];

    // where the reading is now, as a row of the whole mushaf with its part of that row
    double? at;
    final word = _word;
    for (final pg in [p, p + 1]) {
      if (pg > lay.hafsPages.length) continue;
      final ls = lay.hafsPages[pg - 1];
      for (var i = 0; i < ls.length; i++) {
        final l = ls[i];
        if (l.kind != 'w') continue;
        final mine = [for (final wd in l.words) if (wd.g == g && !wd.end) wd];
        if (mine.isEmpty) continue;
        final row = _startOf(pg) + i;
        if (word != null && word < body.length && mine.contains(body[word])) {
          final k = l.words.indexOf(body[word]);
          at = row + (k + 0.5) / math.max(1, l.words.length);
        }
      }
    }
    if (at == null) {
      // no word timing: from the first line of the ayah to its last, as far through it as the voice is
      double? first, last;
      for (final pg in [p, p + 1]) {
        if (pg > lay.hafsPages.length) continue;
        final ls = lay.hafsPages[pg - 1];
        for (var i = 0; i < ls.length; i++) {
          if (ls[i].kind == 'w' && ls[i].words.any((wd) => wd.g == g)) {
            final row = _startOf(pg) + i;
            first ??= row;
            last = row + 1;
          }
        }
      }
      first ??= _startOf(p);
      last ??= first + 1;
      at = first + (last - first) * AudioCtl.I.ayahProgress().clamp(0.0, 1.0);
    }

    Widget pageRows(int pg) {
      if (pg < 1 || pg > lay.hafsPages.length) return const SizedBox.shrink();
      final ls = lay.hafsPages[pg - 1];
      final ready = lay.fontReady(pg);
      return Column(mainAxisSize: MainAxisSize.min, children: [
        for (final l in ls)
          SizedBox(
            height: lineH,
            width: w,
            child: !ready
                ? null
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: l.kind == 's'
                        ? _surahTitle(l.surah, lineH * 0.62, ink.withValues(alpha: 0.85))
                        : l.kind == 'b'
                            ? Text(lay.basmala, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: fs * 0.9, color: ink.withValues(alpha: 0.8)))
                            : l.kind == 'w'
                                ? Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.rtl, children: [
                                    for (final wd in l.words)
                                      Builder(builder: (_) {
                                        final idx = wd.g == g && !wd.end ? body.indexOf(wd) : -1;
                                        final lit = _glow && _word != null && idx >= 0 && idx == _word;
                                        return _glyph(pg, wd, fs, ink, light, lit: lit, quiet: wd.g != g);
                                      }),
                                  ])
                                : const SizedBox.shrink(),
                  ),
          ),
        // the turn of the page: a thin line with its number
        SizedBox(
          height: lineH * _gap,
          width: w,
          child: Center(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: w * 0.18, height: 0.8, color: ink.withValues(alpha: 0.22)),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: lineH * 0.18),
                child: Text(ar(pg), style: TextStyle(color: ink.withValues(alpha: 0.5), fontSize: (lineH * 0.24).clamp(9.0, 15.0), fontWeight: FontWeight.w600)),
              ),
              Container(width: w * 0.18, height: 0.8, color: ink.withValues(alpha: 0.22)),
            ]),
          ),
        ),
      ]);
    }

    final base = _startOf(math.max(1, p - 1));
    final target = at;
    return SizedBox(
      width: w,
      height: h,
      child: ClipRect(
        child: ShaderMask(
          // the strip fades out at its top and bottom edges instead of being cut
          shaderCallback: (r) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
            stops: [0, 0.16, 0.84, 1],
          ).createShader(r),
          blendMode: BlendMode.dstIn,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: target),
            duration: const Duration(milliseconds: 1100),
            curve: Curves.easeOutCubic,
            builder: (context, y, child) => OverflowBox(
              alignment: Alignment.topCenter,
              minHeight: 0,
              maxHeight: double.infinity,
              child: Transform.translate(offset: Offset(0, h * 0.42 - (y - base) * lineH), child: child),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [pageRows(p - 1), pageRows(p), pageRows(p + 1)]),
          ),
        ),
      ),
    );
  }
}


/// How many parts a long ayah is shown in on the stage, and which part the voice is in now (the same
/// cutting as the stage's own, so the floating window shows the same part).
int watchChunks(int g) {
  final lay = MushafLayout.I;
  if (!lay.ready) return 1;
  var n = 0;
  final p0 = QuranData.I.ayahs[g].page;
  for (final p in [p0, p0 + 1]) {
    if (p < 1 || p > lay.hafsPages.length) continue;
    for (final l in lay.hafsPages[p - 1]) {
      if (l.kind != 'w') continue;
      for (final w in l.words) {
        if (w.g == g && !w.end) n++;
      }
    }
  }
  const per = 11;
  return n <= per ? 1 : (n / per).ceil();
}

int watchChunkNow(int g) {
  final k = watchChunks(g);
  if (k <= 1) return 0;
  return math.min(k - 1, (AudioCtl.I.ayahProgress() * k).floor());
}

/// The colours the reader may give the writing under the ayah (tafsir or translation).
const List<(String, int)> kWatchSubColors = [
  ('كالآية', 0),
  ('ذهبي', 0xFFF2D58A),
  ('أصفر فاتح', 0xFFFFF1A8),
  ('أخضر فاتح', 0xFFB8E6B0),
  ('سماوي', 0xFFA9DCF5),
  ('وردي فاتح', 0xFFF6C3CF),
];

Color watchSubColor(Color ink) {
  final v = AppSettings.I.numOf('wSubC').toInt();
  return v == 0 ? ink.withValues(alpha: 0.9) : Color(v);
}


/// Which words of a tafsir or a translation belong to each part of a long ayah. One source with
/// «القرآن كروما»: the server of the cutting, which cuts them word for word, text after text; for an
/// ayah not cut yet, or a text that is not the same, the words are shared out in the measure of the ayah.
class SubAlign {
  SubAlign._();
  static final SubAlign I = SubAlign._();
  /// The server of the cutting, as in «القرآن كروما»: every surah, bettered day by day. Asked first.
  static const _server = 'https://quran-align.www774475437.workers.dev/align-ai/';

  /// The older store (some surahs only): asked when the server cannot be reached.
  static const _chroma = 'https://chromaquran.com/align-ai/';

  /// The names the server of the cutting knows the texts by, against the app's own ids. Its texts are
  /// taken from this app's own library, so the words count the same.
  static const Map<String, String> _names = {
    'muyassar': 'ar.muyassar',
    'en': 'en.sahih',
    'jalalayn': 'ar.jalalayn',
    'mukhtasar': 'ar.mukhtasar',
    'saadi': 'ar.saadi',
    'zamanin': 'ar.zamanin',
    'samani': 'ar.samani',
    'baghawi': 'ar.baghawi',
    'ik_tr': 'tr.ibnkathir',
  };

  /// [id] as the server names it; «المختصر» in another tongue goes by its tongue (mk_en → en.mukhtasar).
  /// Null: a text the server does not cut.
  static String? nameOf(String id) {
    final n = _names[id];
    if (n != null) return n;
    final m = RegExp(r'^mk_([a-z]{2,3})$').firstMatch(id);
    return m == null ? null : '${m[1]}.mukhtasar';
  }

  /// The texts whose cutting has begun, as the server's own list says (index.json). The first two are
  /// known before the list is read; every other joins by itself the day the server begins it.
  static Set<String> _live = {'ar.muyassar', 'en.sahih'};
  static bool _listAsked = false;

  /// Whether the server cuts [id] now.
  static bool has(String id) {
    _list();
    final n = nameOf(id);
    return n != null && _live.contains(n);
  }

  /// The list is kept on the phone and asked for again after six hours.
  static void _list() {
    if (_listAsked) return;
    _listAsked = true;
    final st = AppSettings.I;
    final kept = st.textOf('alignLive');
    if (kept.isNotEmpty) _live = {..._live, ...kept.split(',')};
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (now - st.numOf('alignLiveAt') < 6 * 3600) return;
    () async {
      try {
        final r = await http.get(Uri.parse('${_server}index.json')).timeout(const Duration(seconds: 20));
        final j = r.statusCode == 200 ? jsonDecode(utf8.decode(r.bodyBytes)) : null;
        final e = j is Map ? j['editions'] : null;
        if (e is Map && e.isNotEmpty) {
          _live = {for (final k in e.keys) '$k'};
          st.putNum('alignLiveAt', now);
          st.setText('alignLive', _live.join(','));
          return;
        }
      } catch (_) {}
      // not reached: asked again in a while
      Future.delayed(const Duration(minutes: 10), () => _listAsked = false);
    }();
  }

  /// A file kept on the phone is asked for again after these days, for the server goes on bettering it.
  static const _freshDays = 3;

  final Map<String, Map<int, List<int>>> _cut = {};
  final Map<String, Future<void>> _loading = {};
  final Set<String> _none = {};

  /// Whether the parts of this tafsir or translation are cut by «القرآن كروما» for surah [s].
  bool weighed(String id, int s) => _cut.containsKey('${nameOf(id)}|$s');

  String part(String text, String id, int g, int chunk, int chunks, int nWords, {VoidCallback? onReady}) {
    if (chunks <= 1 || nWords <= 1 || text.isEmpty) return text;
    final words = text.split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    if (words.length < chunks * 3) return text;
    final per = (nWords / chunks).ceil();
    final from = (chunk * per).clamp(0, nWords), to = math.min(nWords, (chunk + 1) * per);
    final ay = QuranData.I.ayahs[g];
    final ed = has(id) ? nameOf(id) : null;
    List<int>? cut;
    if (ed != null) {
      final key = '$ed|${ay.s}';
      final m = _cut[key];
      if (m == null) {
        _bring(ed, ay.s, onReady);
      } else {
        final c = m[ay.a];
        // the cut is used only when it was made for these very words
        if (c != null && c.length == nWords && c[0] == words.length) cut = c;
      }
    }
    int at(int k) {
      if (k <= 0) return 0;
      if (k >= nWords) return words.length;
      if (cut != null) return cut[k].clamp(0, words.length);
      return (words.length * k / nWords).round();
    }

    final a = at(from), b = at(to);
    if (b <= a) return text;
    return words.sublist(a, b).join(' ');
  }

  void _bring(String ed, int s, VoidCallback? onReady) {
    final key = '$ed|$s';
    if (_none.contains(key) || _loading.containsKey(key)) return;
    _loading[key] = () async {
      try {
        Map<String, dynamic>? m, kept;
        File? f;
        if (!kIsWeb) {
          final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/subalign/$ed');
          await dir.create(recursive: true);
          f = File('${dir.path}/$s.json');
          if (await f.exists()) {
            try {
              kept = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
              if (DateTime.now().difference(await f.lastModified()).inDays < _freshDays) m = kept;
            } catch (_) {}
          }
        }
        if (m == null) {
          var failed = false;
          for (final base in const [_server, _chroma]) {
            try {
              final r = await http.get(Uri.parse('$base$ed/$s.json')).timeout(const Duration(seconds: 20));
              if (r.statusCode != 200) continue;
              final j = jsonDecode(utf8.decode(r.bodyBytes));
              if (j is Map<String, dynamic>) {
                m = j;
                break;
              }
            } catch (_) {
              failed = true;
            }
          }
          if (m != null) {
            await f?.writeAsString(jsonEncode(m));
          } else if (kept != null) {
            // nothing newer could be brought: what is on the phone still serves
            m = kept;
          } else {
            _none.add(key);
            // the net failed (not «no such file»): tried again later
            if (failed) Future.delayed(const Duration(minutes: 2), () => _none.remove(key));
            return;
          }
        }
        // each ayah by its number; the server's notes beside them (_weak, _best, _l3, _b3) are passed over
        _cut[key] = {
          for (final e in m.entries)
            if (int.tryParse(e.key) != null && e.value is List && (e.value as List).every((x) => x is num))
              int.parse(e.key): [for (final x in e.value as List) (x as num).toInt()]
        };
        onReady?.call();
      } catch (_) {
        // tried again later
        Future.delayed(const Duration(minutes: 2), () => _none.remove(key));
        _none.add(key);
      } finally {
        _loading.remove(key);
      }
    }();
  }
}

/// Two small dots beside a reciter, as in «القرآن كروما»: on the left, green when each of his words is
/// timed from his own voice; beside it on the right, gold when the tafsir or translation under the ayah
/// is cut with him part by part (his words are timed, and the text is one «القرآن كروما» has cut).
class ReciterDots extends StatelessWidget {
  final Reciter r;
  const ReciterDots(this.r, {super.key});

  static bool timed(Reciter r) => WordTiming.I.has(r);
  static bool weighed(Reciter r) => timed(r) && SubAlign.has(AppSettings.I.textOf('wSub'));

  @override
  Widget build(BuildContext context) {
    final off = Theme.of(context).hintColor.withValues(alpha: 0.35);
    Widget dot(bool on, Color c, String tip) => Tooltip(
          message: tr(tip),
          child: Container(
            width: 9,
            height: 9,
            margin: const EdgeInsets.symmetric(horizontal: 2.5),
            decoration: BoxDecoration(
              color: on ? c : Colors.transparent,
              shape: BoxShape.circle,
              border: on ? null : Border.all(color: off, width: 1.2),
            ),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      dot(weighed(r), const Color(0xFFD4A63A), weighed(r) ? 'التفسير والترجمة موزونان معه' : 'التفسير والترجمة بالتقدير'),
      dot(timed(r), const Color(0xFF2E9E5B), timed(r) ? 'موزون كلمة كلمة' : 'بلا توقيت للكلمات'),
    ]);
  }
}

/// What the two dots mean, in one line over a list of reciters.
class ReciterDotsKey extends StatelessWidget {
  const ReciterDotsKey({super.key});
  @override
  Widget build(BuildContext context) {
    final soft = Theme.of(context).hintColor;
    Widget one(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 9, height: 9, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(tr(t), style: TextStyle(fontSize: 12, color: soft)),
        ]);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
      child: Wrap(spacing: 16, runSpacing: 4, children: [
        one(const Color(0xFF2E9E5B), 'موزون كلمة كلمة'),
        one(const Color(0xFFD4A63A), 'التفسير والترجمة موزونان'),
      ]),
    );
  }
}
