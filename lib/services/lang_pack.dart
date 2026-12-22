import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'lang_list.dart';
import 'settings.dart';

/// The interface in many languages. Arabic and English are inside the app. Every other
/// language is a small pack taken from the translation engine (the one «القرآن كروما» uses,
/// fed by tool/i18n) the first time it is chosen, then kept on the device: only the person's
/// own language is brought, so the app does not grow. A text the engine has not reached yet
/// shows in English, and the pack is asked for again until it is whole.
class LangPack {
  LangPack._();
  static final LangPack I = LangPack._();

  static const _base = 'https://quran-align.www774475437.workers.dev/i18n/tibyan/';

  /// The engine's name for a language of the app (two are written differently there).
  static String code(String lang) => const {'ku': 'ckb', 'tl': 'fil'}[lang] ?? lang;

  /// The app's name for a language of the engine.
  static String appCode(String c) => const {'ckb': 'ku', 'fil': 'tl'}[c] ?? c;

  /// Whether the interface can be shown in this language.
  static bool has(String lang) => lang == 'ar' || lang == 'en' || kPackLangs.containsKey(code(lang));

  static bool rtl(String lang) => kPackRtl.contains(code(lang));

  /// The name of a language as its people write it, when the app knows it.
  static String? nativeName(String lang) => kPackLangs[code(lang)];

  final Map<String, Map<String, String>> _t = {}; // engine code → {text id: text}
  final Map<String, bool> _whole = {};
  final Map<String, int> _asked = {};
  Timer? _again;

  /// The text in this language's pack, if the pack has it.
  String? of(String lang, String ar) {
    final m = _t[code(lang)];
    if (m == null || m.isEmpty) return null;
    return m[_id(ar)];
  }

  /// FNV-1a over the UTF-16 units, in base 36: the id tool/i18n/build.py gives every text.
  /// Written so that it gives the same number on the web, where numbers are doubles.
  static String _id(String s) {
    var h = 0x811c9dc5;
    for (final u in s.codeUnits) {
      h ^= u;
      h = ((h & 0xffff) * 0x01000193 + ((((h >> 16) & 0xffff) * 0x01000193) & 0xffff) * 0x10000) & 0xffffffff;
    }
    return h.toRadixString(36);
  }

  @visibleForTesting
  static String idOf(String s) => _id(s);

  /// Makes this language ready: what is kept on the device is read at once, and the engine is
  /// asked when the kept pack is missing, not whole, or old. The future ends when the first of
  /// the two has given something, so a caller may wait a little for it.
  Future<void> use(String lang) async {
    if (lang == 'ar') return;
    // English texts the app does not hold yet come as a pack too, and every language falls back on them
    final codes = {'en', if (lang != 'en' && has(lang)) code(lang)};
    await Future.wait([for (final c in codes) _ready(c)]);
    _again?.cancel();
    if (codes.any((c) => _whole[c] != true)) {
      // not whole yet: the engine is still translating; ask again while the app is open
      _again = Timer(const Duration(minutes: 8), () => use(AppSettings.I.lang));
    }
  }

  Future<void> _ready(String c) async {
    if (!_t.containsKey(c)) await _read(c);
    final now = DateTime.now().millisecondsSinceEpoch;
    final last = _asked[c] ?? 0;
    final old = now - last > (_whole[c] == true ? const Duration(days: 3) : const Duration(minutes: 6)).inMilliseconds;
    if (!old) return;
    _asked[c] = now;
    final f = _fetch(c);
    if ((_t[c] ?? const {}).isEmpty) {
      await f; // nothing on the device: the caller waits for the first answer
    } else {
      unawaited(f);
    }
  }

  Future<File?> _file(String c) async {
    if (kIsWeb) return null;
    try {
      final d = Directory('${(await getApplicationSupportDirectory()).path}/lang');
      if (!d.existsSync()) d.createSync(recursive: true);
      return File('${d.path}/$c.json');
    } catch (_) {
      return null;
    }
  }

  Future<void> _read(String c) async {
    _t[c] = {};
    try {
      final f = await _file(c);
      if (f == null || !f.existsSync()) return;
      final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      _t[c] = (j['t'] as Map).map((k, v) => MapEntry(k as String, v as String));
      _whole[c] = j['whole'] == true;
      _asked[c] = (j['at'] as num?)?.toInt() ?? 0;
    } catch (_) {}
  }

  Future<void> _fetch(String c) async {
    try {
      final r = await http.get(Uri.parse('$_base$c.json')).timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return;
      final list = jsonDecode(utf8.decode(r.bodyBytes)) as List;
      final m = <String, String>{};
      for (final piece in list) {
        if (piece is Map && piece['s'] == 'app' && piece['t'] is Map) {
          (piece['t'] as Map).forEach((k, v) {
            if (k is String && v is String && v.trim().isNotEmpty) m[k] = v;
          });
        }
      }
      final whole = r.headers['x-i18n-done'] == '1';
      if (m.length < (_t[c]?.length ?? 0) && !whole) return; // never go back to a smaller pack
      final changed = m.length != (_t[c]?.length ?? 0);
      _t[c] = m;
      _whole[c] = whole;
      final f = await _file(c);
      await f?.writeAsString(jsonEncode({'at': DateTime.now().millisecondsSinceEpoch, 'whole': whole, 't': m}));
      if (changed) AppSettings.I.touch(); // the pages draw again in the language that has just arrived
    } catch (_) {}
  }

  /// The phone's own language as the app names it, or null when the app has no interface in it.
  static String? device() {
    try {
      final l = PlatformDispatcher.instance.locale;
      var c = l.languageCode.toLowerCase();
      c = const {'in': 'id', 'nb': 'no', 'nn': 'no', 'iw': 'he', 'ji': 'yi', 'jw': 'jv', 'fil': 'tl', 'ckb': 'ku'}[c] ?? c;
      if (c == 'zh' && (l.scriptCode == 'Hant' || const {'TW', 'HK', 'MO'}.contains(l.countryCode))) c = 'zht';
      return has(c) ? c : null;
    } catch (_) {
      return null;
    }
  }

  /// Where a language stands in a list of translations: Arabic, then English, then the phone's
  /// own language, then the rest.
  static int rank(String lang) {
    if (lang == 'ar') return 0;
    if (lang == 'en') return 1;
    return lang == device() ? 2 : 3;
  }
}
