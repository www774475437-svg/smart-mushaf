import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../data/quran.dart';

/// «القرآن الكريم: كلمة في صورة»: the pictures of the project of that name (its channel on Telegram,
/// t.me/QKWIP), shown with their owners' leave and under their name. Each picture explains a word of the
/// Quran; the app adds, under it, the ayah and its tafsir from what it already has.
///
/// The pictures are not inside the app: they stand on the app's own store at Cloudflare, with the faces of
/// living beings in them veiled before they were put there, and each is brought when it is first looked at
/// and kept on the phone. The list of their words is inside the app, so a word is found with no internet.
/// The section is for now only in the builds he tries himself on the iPhone (TestFlight).
const bool _storeBuild = String.fromEnvironment('STORE') == '1' || bool.fromEnvironment('STORE');
bool get kKalimaOn => KalimaStore.debugOn || (!_storeBuild && defaultTargetPlatform == TargetPlatform.iOS);

/// Where the pictures stand ('<base><id>.jpg').
const String kKalimaBase = 'https://kalima.tibyanalquran.com/';

/// The project's channel.
const String kKalimaChannel = 'https://t.me/QKWIP';

class KalimaItem {
  final int id, s, a;

  /// The word, or the words, the picture explains.
  final String words;

  /// How many times its picture was changed on the store: a phone that kept the older one brings the new.
  final int ver;

  /// The thin strip at the foot of the picture (its link and the photo's credit) is left out where the
  /// picture is shown in the app; the picture shared or saved is whole, with it.
  final bool strip;
  const KalimaItem(this.id, this.words, this.s, this.a, {this.ver = 0, this.strip = true});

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

  /// The words that have a picture, in the order of the mushaf.
  List<KalimaItem> items = const [];

  /// The project's other words, whose pictures are not shown: known by their place alone.
  List<KalimaItem> plain = const [];
  bool loaded = false;

  Future<void> load() async {
    if (loaded) return;
    try {
      final l = jsonDecode(await rootBundle.loadString('assets/kalima/index.json')) as List;
      final out = <KalimaItem>[], rest = <KalimaItem>[];
      for (final e in l) {
        final m = e as Map<String, dynamic>;
        final s = (m['s'] as num).toInt();
        if (s < 1 || s > 114) continue;
        (m['n'] == 1 ? rest : out)
            .add(KalimaItem((m['i'] as num).toInt(), '${m['w']}', s, (m['a'] as num).toInt(), ver: (m['v'] as num? ?? 0).toInt(), strip: m['c'] != 0));
      }
      // in the order of the mushaf
      out.sort((a, b) => a.s != b.s ? a.s.compareTo(b.s) : (a.a != b.a ? a.a.compareTo(b.a) : a.id.compareTo(b.id)));
      items = out;
      plain = rest;
    } catch (_) {}
    loaded = true;
    notifyListeners();
  }

  Directory? _dir;
  Future<Directory> _home() async {
    final d = _dir ??= debugDir ?? Directory('${(await getApplicationSupportDirectory()).path}/kalima2');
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
      final f = File('${d.path}/${it.id}${it.ver > 0 ? '_${it.ver}' : ''}.jpg');
      if (f.existsSync() && f.lengthSync() > 2000) return f;
      final bytes = await (debugBytes != null ? debugBytes!(it) : _bring(it));
      if (bytes.length < 2000) return null;
      final tmp = File('${f.path}.part');
      await tmp.writeAsBytes(bytes, flush: true);
      tmp.renameSync(f.path);
      return f;
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List> _bring(KalimaItem it) async {
    for (var n = 0; n < 2; n++) {
      try {
        final r = await http.get(Uri.parse('$kKalimaBase${it.id}.jpg${it.ver > 0 ? '?v=${it.ver}' : ''}')).timeout(const Duration(seconds: 30));
        final b = r.bodyBytes;
        // a picture indeed, not a page that says it is missing
        if (r.statusCode == 200 && b.length > 2000 && b[0] == 0xFF && b[1] == 0xD8) return b;
        if (r.statusCode == 404) break;
      } catch (_) {}
    }
    return Uint8List(0);
  }

  // ---- a word he asks of ----

  static final _asks = RegExp(r'(^| )(ما|ماذا|وش|ايش|شو|معني|معنا|تعني|يعني|كلمه|كلمة|لفظ|لفظه|غريب|تفسير|اشرح|شرح|فسر|صوره|ارني|اريد)( |$)');
  static const _small = {
    'ما', 'ماذا', 'وش', 'ايش', 'شو', 'معني', 'معنا', 'معناها', 'معناه', 'تعني', 'يعني', 'كلمه', 'لفظ', 'لفظه', 'غريب', 'تفسير', 'اشرح', 'شرح', 'فسر', 'لي', 'هو', 'هي', 'في', 'من',
    'القران', 'الكريم', 'قوله', 'تعالي', 'صوره', 'ارني', 'اريد', 'المقصود', 'المراد', 'ب', 'بكلمه', 'عن', 'هذه', 'الكلمه', 'اعطني', 'توضيح', 'توضيحيه', 'لو', 'سمحت', 'فضلك'
  };

  /// A word as it is compared: its letters alone, with none of what stands before it and with its end made
  /// one («ضيزى» و«ضيزة» و«ضيزا»). [deep]: with «ال» and the letters joined before it taken off as well.
  static String _key(String w, {bool deep = false}) {
    var t = normalizeAr(w).replaceAll(RegExp(r'[^\u0621-\u064A]'), '');
    if (deep) {
      final x = RegExp(r'^(?:[وفبكل]?ال|لل)(.{3,})$').firstMatch(t);
      if (x != null) t = x.group(1)!;
    }
    if (t.length > 3) t = t.replaceFirst(RegExp(r'[اهي]$'), '');
    return t;
  }

  /// The word (or the two) whose meaning a question asks («ما معنى كلمة غشاوة؟»), or nothing where it asks of
  /// anything more. [plainly]: only where it says that it asks a meaning; else a word written alone is one too.
  static List<String>? wordsAsked(String q, {bool plainly = false}) {
    final n = normalizeAr(q.replaceAll(RegExp(r'[.،,!؟?~:«»"()\[\]]+'), ' ')).replaceAll(RegExp(r'\s+'), ' ').trim();
    if (n.isEmpty || n.length > 70) return null;
    final all = n.split(' ');
    final left = [for (final w in all) if (!_small.contains(w)) w];
    if (left.isEmpty || left.length > 2) return null;
    final word = n.contains('كلمه') || n.contains('لفظ');
    // «تفسير سورة…» و«معنى الآية» are asked of more than a word
    if (!word && RegExp(r'(سوره|ايه|الايه|ايات|صفحه|جزء)').hasMatch(n)) return null;
    if (all.length > 1 && !_asks.hasMatch(n)) return null;
    if (plainly && !word && !RegExp(r'(معني|معنا|تعني|يعني|غريب|المقصود|المراد)').hasMatch(n)) return null;
    return left;
  }

  /// How near two words are: 3 the same, 2 the same but for «ال» and the letters joined before it, 0 not.
  static int near(String a, String b) => _key(a) == _key(b) ? 3 : (_key(a, deep: true) == _key(b, deep: true) ? 2 : 0);

  /// The picture's word that a question asks the meaning of, or nothing. [g]: the ayah it was asked from.
  KalimaItem? find(String q, {int? g}) {
    final left = wordsAsked(q);
    if (left == null) return null;
    KalimaItem? best;
    var top = 0;
    for (final it in [...items, ...plain]) {
      final own = [for (final w in it.words.split(RegExp(r'[\s،,]+'))) if (_key(w).length > 1) w];
      if (own.isEmpty) continue;
      var score = 0;
      for (final w in left) {
        var s = 0;
        for (final o in own) {
          final x = near(o, w);
          if (x > s) s = x;
        }
        if (s == 0) {
          score = 0;
          break;
        }
        score += s * 10;
      }
      if (score == 0) continue;
      // of the same word in several places: that of the ayah he asks from, then one with a picture, then
      // the picture that is of this word alone
      if (g != null && it.g == g) score += 8;
      if (items.contains(it)) score += 4;
      if (own.length == left.length) score += 2;
      if (score > top) {
        top = score;
        best = it;
      }
    }
    return best;
  }

  KalimaItem? byId(int id) {
    for (final it in items) {
      if (it.id == id) return it;
    }
    return null;
  }

  bool shown(KalimaItem it) => items.contains(it);
}
