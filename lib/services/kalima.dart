import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../data/quran.dart';

/// «القرآن الكريم: كلمة في صورة»: the pictures of the project of that name (its channel on Telegram,
/// t.me/QKWIP), shown with their owners' leave and under their name. Each picture explains a word of the
/// Quran; the app adds, under it, the ayah and its tafsir from what it already has.
///
/// The pictures are not inside the app: each is brought when it is first looked at and kept on the phone.
/// Until they stand in their own place on Cloudflare, the section is only in the builds he tries himself
/// on the iPhone (TestFlight), as the children's mode is.
const bool _storeBuild = String.fromEnvironment('STORE') == '1' || bool.fromEnvironment('STORE');
bool get kKalimaOn => KalimaStore.debugOn || (!_storeBuild && defaultTargetPlatform == TargetPlatform.iOS);

/// Where the pictures stand, once they are on Cloudflare ('<base><id>.jpg'). Empty: each is brought from
/// the place its own line names.
const String kKalimaBase = '';

/// The project's channel.
const String kKalimaChannel = 'https://t.me/QKWIP';

class KalimaItem {
  final int id, s, a;

  /// The word, or the words, the picture explains.
  final String words;
  final String url;

  /// The faces of living beings in it, each as a part of the picture (0..1): these are veiled before the
  /// picture is shown or shared.
  final List<ui.Rect> faces;

  /// The thin strip at the foot of the picture (its link and the photo's credit) is left out where the
  /// picture is shown in the app; the picture shared or saved is whole, with it.
  final bool strip;
  const KalimaItem(this.id, this.words, this.s, this.a, this.url, this.faces, this.strip);

  int get g {
    final q = QuranData.I;
    return q.gOf(s, a.clamp(1, q.surahCount[s]));
  }
}

class KalimaStore extends ChangeNotifier {
  KalimaStore._();
  static final KalimaStore I = KalimaStore._();

  /// For the picture tests: the door shows on any phone, and nothing is asked of the network.
  static bool debugOn = false;
  static Future<Uint8List> Function(KalimaItem)? debugBytes;
  static Directory? debugDir;

  List<KalimaItem> items = const [];
  bool loaded = false;

  Future<void> load() async {
    if (loaded) return;
    try {
      final l = jsonDecode(await rootBundle.loadString('assets/kalima/index.json')) as List;
      final out = <KalimaItem>[];
      for (final e in l) {
        final m = e as Map<String, dynamic>;
        final s = (m['s'] as num).toInt();
        if (s < 1 || s > 114) continue;
        out.add(KalimaItem(
          (m['i'] as num).toInt(),
          '${m['w']}',
          s,
          (m['a'] as num).toInt(),
          '${m['u']}',
          [
            for (final f in (m['f'] as List? ?? const []))
              ui.Rect.fromLTWH(((f as List)[0] as num).toDouble(), (f[1] as num).toDouble(), (f[2] as num).toDouble(), (f[3] as num).toDouble())
          ],
          m['c'] != 0,
        ));
      }
      // in the order of the mushaf
      out.sort((a, b) => a.s != b.s ? a.s.compareTo(b.s) : (a.a != b.a ? a.a.compareTo(b.a) : a.id.compareTo(b.id)));
      items = out;
    } catch (_) {}
    loaded = true;
    notifyListeners();
  }

  Directory? _dir;
  Future<Directory> _home() async {
    final d = _dir ??= debugDir ?? Directory('${(await getApplicationSupportDirectory()).path}/kalima');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  final Map<int, Future<File?>> _busy = {};

  /// The picture as it is shown and shared: brought once, its faces veiled, and kept on the phone.
  /// Null where it could not be brought.
  Future<File?> file(KalimaItem it) => _busy[it.id] ??= _file(it).whenComplete(() {
        // (a block, and nothing returned: what is taken out is this very work, and it must not wait for itself)
        _busy.remove(it.id);
      });

  Future<File?> _file(KalimaItem it) async {
    try {
      final d = await _home();
      // a picture with faces is kept as it is after veiling them (a PNG, so nothing more is lost of it)
      final f = File('${d.path}/${it.id}${it.faces.isEmpty ? '.jpg' : '_v.png'}');
      if (f.existsSync() && f.lengthSync() > 2000) return f;
      var bytes = await (debugBytes != null ? debugBytes!(it) : _bring(it));
      if (bytes.length < 2000) return null;
      if (it.faces.isNotEmpty) bytes = await kalimaVeil(bytes, it.faces);
      final tmp = File('${f.path}.part');
      await tmp.writeAsBytes(bytes, flush: true);
      tmp.renameSync(f.path);
      return f;
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List> _bring(KalimaItem it) async {
    final from = [if (kKalimaBase.isNotEmpty) '$kKalimaBase${it.id}.jpg', it.url];
    for (final u in from) {
      try {
        final r = await http.get(Uri.parse(u)).timeout(const Duration(seconds: 30));
        final b = r.bodyBytes;
        // a picture indeed (JPEG or PNG), not a page that says it is missing
        if (r.statusCode == 200 && b.length > 2000 && ((b[0] == 0xFF && b[1] == 0xD8) || (b[0] == 0x89 && b[1] == 0x50))) return b;
      } catch (_) {}
    }
    // The address kept with the list can grow old; the post's own page always names the picture as it stands now.
    try {
      final page = await http.get(Uri.parse('$kKalimaChannel/${it.id}?embed=1')).timeout(const Duration(seconds: 20));
      final m = RegExp(r"background-image:url\('(https://cdn[^']+)'\)").firstMatch(page.body);
      if (page.statusCode == 200 && m != null) {
        final r = await http.get(Uri.parse(m.group(1)!)).timeout(const Duration(seconds: 30));
        final b = r.bodyBytes;
        if (r.statusCode == 200 && b.length > 2000 && b[0] == 0xFF && b[1] == 0xD8) return b;
      }
    } catch (_) {}
    return Uint8List(0);
  }
}

/// The picture with the faces in it veiled: each is blurred within a soft round, the rest of the picture
/// untouched and at its own size.
Future<Uint8List> kalimaVeil(Uint8List bytes, List<ui.Rect> faces) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final img = (await codec.getNextFrame()).image;
  final w = img.width.toDouble(), h = img.height.toDouble();
  final rec = ui.PictureRecorder();
  final c = ui.Canvas(rec);
  c.drawImage(img, ui.Offset.zero, ui.Paint());
  for (final f in faces) {
    final r = ui.Rect.fromLTWH(f.left * w, f.top * h, f.width * w, f.height * h);
    final sigma = (r.shortestSide * 0.22).clamp(6.0, 60.0);
    c.save();
    c.clipPath(ui.Path()..addOval(r));
    c.drawImage(img, ui.Offset.zero, ui.Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: ui.TileMode.clamp));
    c.restore();
  }
  final out = await rec.endRecording().toImage(img.width, img.height);
  final data = await out.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  out.dispose();
  return data!.buffer.asUint8List();
}
