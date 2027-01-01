import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// What came of asking with the reader's own key.
class OwnAnswer {
  /// The answer, or nothing.
  final String? text;

  /// Why none came: `key` (Google no longer takes the key), `ownlimit` (its share of the day is spent),
  /// `ownwait` (its share of the minute is), `region` (Google does not serve his country without
  /// payment), `net`, `busy`, `empty`.
  final String failed;

  /// What was seen, for the developer's page of faults: a status and a model's name, never the key
  /// and never what he asked.
  final String seen;
  const OwnAnswer(this.text, [this.failed = '', this.seen = '']);
}

/// The models asked when the list Google gives cannot be read: its Flash first, then the lighter ones.
const kOwnDefault = ['gemini-3.8-flash', 'gemini-3.5-flash-lite', 'gemini-3.1-flash-lite'];

/// Said to the model before the app's own rules and guide.
const kOwnLead = 'أنت «تبيان»، المساعد الذكي في تطبيق «تبيان القرآن» للقرآن الكريم. '
    'أجب بلغة السؤال، وبالعربية الفصحى إن كان عربيًّا. '
    'التزم بالتعليمات الآتية، وبنصوص الكتب المرفقة مع السؤال، ولا تزد عليها من عندك.';

/// «مفتاحي»: the reader's own key from Google for «اسأل تبيان». With it his questions are counted on
/// his own free share at Google and not on the app's: more of them in a day, its strongest model
/// first, then the next, and the next.
///
/// The key is his. It stays on his phone, in its keychain, and goes to Google alone, in the head of
/// the request: never in an address, never to the app's own server, and no one else's question is
/// ever asked with it. Nothing here prints it or writes it to a log.
class AskKey extends ChangeNotifier {
  AskKey._();
  static final AskKey I = AskKey._();

  static const host = 'generativelanguage.googleapis.com';

  /// Where he makes the key, at Google.
  static const page = 'https://aistudio.google.com/apikey';

  /// Tests only: what is asked instead of the internet, and a box in place of the keychain.
  @visibleForTesting
  static http.Client? testClient;
  @visibleForTesting
  static Map<String, String>? testBox;

  /// The developer's own order of models, from the app's settings in the cloud; empty: as found.
  static List<String> remote = const [];

  static const _slot = 'askOwnKey';
  static const _box = FlutterSecureStorage(iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device));

  SharedPreferences? _p;
  String? _key;
  List<String> _models = const [];
  bool _loaded = false;

  /// His key is in use.
  bool get on => _key != null;

  /// The key that was here is no longer taken by Google, and the app went back to its own questions.
  bool lost = false;

  http.Client get _c => testClient ?? _own;
  static final http.Client _own = http.Client();

  int get _day => DateTime.now().difference(DateTime(2026)).inDays;

  /// The models asked, in order.
  List<String> get order => remote.isNotEmpty ? remote : (_models.isNotEmpty ? _models : kOwnDefault);

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final p = _p = await SharedPreferences.getInstance();
    if (p.getBool('askOwnSeen') != true) {
      // the app was just installed: a key an earlier install left in the keychain is not taken up again
      await _erase();
      await p.setBool('askOwnSeen', true);
    } else if (p.getBool('askOwnHere') == true) {
      _key = await _read();
      _models = p.getStringList('askOwnModels') ?? const [];
    }
    lost = p.getBool('askOwnLost') ?? false;
    notifyListeners();
  }

  Future<String?> _read() async {
    if (testBox != null) return testBox![_slot];
    try {
      final v = await _box.read(key: _slot);
      if (v != null && v.isNotEmpty) return v;
    } catch (_) {}
    // where the keychain could not be written, it was kept with the app's own settings
    final v = _p?.getString(_slot);
    return v == null || v.isEmpty ? null : v;
  }

  Future<void> _write(String v) async {
    if (testBox != null) {
      testBox![_slot] = v;
      return;
    }
    try {
      await _box.write(key: _slot, value: v);
      await _p?.remove(_slot);
      return;
    } catch (_) {}
    await _p?.setString(_slot, v);
  }

  Future<void> _erase() async {
    if (testBox != null) {
      testBox!.remove(_slot);
      return;
    }
    try {
      await _box.delete(key: _slot);
    } catch (_) {}
    await _p?.remove(_slot);
  }

  /// What he pasted, if it can be a key: one word of a key's letters and length. Quotes and spaces
  /// around it are taken off. Whether it is a key at all is for Google to say.
  static String? clean(String raw) {
    var t = raw.trim();
    t = t.replaceAll(RegExp('^["\'«“]+|["\'»”]+\$'), '').trim();
    if (t.length < 20 || t.length > 200) return null;
    if (!RegExp(r'^[A-Za-z0-9_\-.]+$').hasMatch(t)) return null;
    return t;
  }

  /// Takes the key he pasted. Google is asked once with it, and it is kept only if Google knows it.
  /// Returns nothing when it was kept, or why it was not: `shape` (not a key at all), `key` (Google
  /// does not take it), `region`, `net`.
  Future<String> take(String raw) async {
    await load();
    final k = clean(raw);
    if (k == null) return 'shape';
    final r = await _list(k);
    if (r.$1.isNotEmpty) return r.$1;
    _key = k;
    _models = r.$2;
    lost = false;
    await _write(k);
    final p = _p;
    if (p != null) {
      await p.setBool('askOwnHere', true);
      await p.setStringList('askOwnModels', _models);
      await p.setInt('askOwnModelsDay', _day);
      await p.remove('askOwnLost');
    }
    notifyListeners();
    return '';
  }

  /// He has read that his key stopped: the word about it is not shown again.
  Future<void> sawLost() async {
    if (!lost) return;
    lost = false;
    await _p?.remove('askOwnLost');
    notifyListeners();
  }

  /// Google no longer takes the key: it is taken off the phone, and the app's own questions return.
  Future<void> _lose() async {
    _key = null;
    _models = const [];
    lost = true;
    await _erase();
    final p = _p;
    if (p != null) {
      await p.remove('askOwnHere');
      await p.remove('askOwnModels');
      await p.setBool('askOwnLost', true);
    }
    notifyListeners();
  }

  /// The models this key may ask, as Google lists them, in the order they are asked.
  Future<(String, List<String>)> _list(String k) async {
    http.Response r;
    try {
      r = await _c.get(Uri.https(host, '/v1beta/models', {'pageSize': '1000'}), headers: {'x-goog-api-key': k}).timeout(const Duration(seconds: 25));
    } catch (_) {
      return ('net', const <String>[]);
    }
    if (r.statusCode == 200) {
      final names = <String>[];
      try {
        final j = jsonDecode(utf8.decode(r.bodyBytes));
        for (final m in ((j as Map)['models'] as List? ?? const [])) {
          if (m is! Map) continue;
          final can = m['supportedGenerationMethods'];
          if (can is List && !can.contains('generateContent')) continue;
          names.add('${m['name']}'.replaceFirst('models/', ''));
        }
      } catch (_) {}
      return ('', pick(names));
    }
    final why = _why(r);
    // the key is known, and its share of the minute is spent: it is taken
    if (why == 'ownlimit') return ('', kOwnDefault);
    return (why == 'key' || why == 'region' ? why : 'net', const <String>[]);
  }

  /// The order of asking, out of the names Google lists: its newest Flash, then the Flash before it,
  /// then the lighter ones, then the largest open model. Names it does not know are left out.
  static List<String> pick(Iterable<String> names) {
    double ver(String n) => double.tryParse(RegExp(r'^gemini-(\d+(?:\.\d+)?)-').firstMatch(n)?.group(1) ?? '') ?? 0;
    List<String> of(RegExp re) => [for (final n in names) if (re.hasMatch(n)) n]..sort((a, b) => ver(b).compareTo(ver(a)));
    final flash = of(RegExp(r'^gemini-\d+(?:\.\d+)?-flash$'));
    final lite = of(RegExp(r'^gemini-\d+(?:\.\d+)?-flash-lite$'));
    int size(String n) => int.tryParse(RegExp(r'-(\d+)b-').firstMatch(n)?.group(1) ?? '') ?? 0;
    int gen(String n) => int.tryParse(RegExp(r'^gemma-(\d+)').firstMatch(n)?.group(1) ?? '') ?? 0;
    final gemma = [for (final n in names) if (RegExp(r'^gemma-\d+[a-z]?-\d+b-it$').hasMatch(n)) n]
      ..sort((a, b) => gen(b) != gen(a) ? gen(b).compareTo(gen(a)) : size(b).compareTo(size(a)));
    final out = [...flash.take(2), ...lite.take(2), ...gemma.take(1)];
    return out.isEmpty ? kOwnDefault : out;
  }

  /// Why Google refused, by what it answered.
  static String _why(http.Response r) {
    final s = r.statusCode;
    final b = r.body;
    if (s == 429) return 'ownlimit';
    if (b.contains('location is not supported') || b.contains('FAILED_PRECONDITION')) return 'region';
    if (s == 401 || s == 403 || b.contains('API_KEY_INVALID') || b.contains('API key not valid') || b.contains('API key expired') || b.contains('PERMISSION_DENIED') || b.contains('UNAUTHENTICATED')) {
      return 'key';
    }
    if (s == 404) return 'nomodel';
    return 'busy';
  }

  /// What is sent to Google for one question: the app's rules and guide, what was said before, and
  /// the question with the texts of the books the phone found for it.
  @visibleForTesting
  static Map<String, dynamic> body(String model, {required String q, required String name, required List<(bool, String)> hist, required String guide, required String ctx}) {
    final sys = '$kOwnLead\n\n$guide';
    final ask = [if (name.isNotEmpty) 'اسم القارئ: $name', if (ctx.isNotEmpty) 'نصوص الكتب المرفقة مع السؤال:\n$ctx', 'السؤال: $q'].join('\n\n');
    // the talk begins with him, and no two lines in a row are of one side
    final said = <(bool, String)>[];
    for (final h in [...hist, (true, ask)]) {
      if (h.$2.trim().isEmpty) continue;
      if (said.isEmpty && !h.$1) continue;
      if (said.isNotEmpty && said.last.$1 == h.$1) {
        said[said.length - 1] = (h.$1, '${said.last.$2}\n\n${h.$2}');
      } else {
        said.add(h);
      }
    }
    // the open models take no word apart from the talk: it is put before the first thing he said
    final open = model.startsWith('gemma');
    if (open) said[0] = (true, '$sys\n\n———\n\n${said[0].$2}');
    return {
      if (!open) 'systemInstruction': {
        'parts': [
          {'text': sys}
        ]
      },
      'contents': [
        for (final h in said)
          {
            'role': h.$1 ? 'user' : 'model',
            'parts': [
              {'text': h.$2}
            ]
          }
      ],
    };
  }

  /// The words of the answer, without what the model thought on its way to them.
  static String? _text(http.Response r) {
    try {
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
      final c = (j['candidates'] as List?)?.firstOrNull;
      final parts = ((c as Map?)?['content'] as Map?)?['parts'] as List? ?? const [];
      final t = [for (final p in parts) if (p is Map && p['thought'] != true && p['text'] is String) p['text'] as String].join().trim();
      return t.isEmpty ? null : t;
    } catch (_) {
      return null;
    }
  }

  /// The list of models is looked at anew once a day, so that a newer one is taken up when it comes.
  Future<void> _renew(String k) async {
    final p = _p;
    if (p == null || p.getInt('askOwnModelsDay') == _day) return;
    await p.setInt('askOwnModelsDay', _day);
    final r = await _list(k);
    if (r.$1.isEmpty && r.$2.isNotEmpty) {
      _models = r.$2;
      await p.setStringList('askOwnModels', _models);
    }
  }

  /// Asks Google with his key. The strongest model first; when its share of the day is spent, or it
  /// is busy, the next is asked, and the next. When all are spent he is told so: the app's own
  /// questions are not drawn on while his key is here.
  Future<OwnAnswer> ask({required String q, required String name, required List<(bool, String)> hist, required String guide, required String ctx}) async {
    await load();
    final k = _key;
    if (k == null) return const OwnAnswer(null, 'key');
    await _renew(k);
    final models = order;
    var spent = 0, day = 0, busy = 0, seen = '', empty = false;
    for (final m in models) {
      http.Response r;
      try {
        r = await _c
            .post(Uri.https(host, '/v1beta/models/$m:generateContent'),
                headers: {'content-type': 'application/json', 'x-goog-api-key': k}, body: jsonEncode(body(m, q: q, name: name, hist: hist, guide: guide, ctx: ctx)))
            .timeout(const Duration(seconds: 50));
      } catch (e) {
        return OwnAnswer(null, 'net', e.runtimeType.toString());
      }
      if (r.statusCode == 200) {
        final t = _text(r);
        if (t != null) return OwnAnswer(t);
        // it answered with nothing (it would not say, or said nothing): the next is asked
        empty = true;
        seen = 'empty $m';
        continue;
      }
      final why = _why(r);
      seen = 'http ${r.statusCode} $m';
      if (why == 'region') return OwnAnswer(null, 'region', seen);
      if (why == 'key') {
        // one model may be closed to a key that is still good: the key itself is asked about
        final again = await _list(k);
        if (again.$1 == 'key') {
          await _lose();
          return OwnAnswer(null, 'key', seen);
        }
        if (again.$1 == 'net') return OwnAnswer(null, 'net', seen);
        busy++;
        continue;
      }
      if (why == 'ownlimit') {
        spent++;
        // Google names the share that ran out: the day's, or the minute's
        if (r.body.contains('PerDay')) day++;
      } else {
        busy++;
      }
    }
    // every model's share is spent: the day's (till tomorrow), or the minute's (a short wait)
    if (spent == models.length) return OwnAnswer(null, day == spent ? 'ownlimit' : 'ownwait', seen);
    return OwnAnswer(null, busy > 0 ? 'busy' : 'empty', seen);
  }

  /// Tests only: as if the app had just been opened.
  @visibleForTesting
  void reset() {
    _loaded = false;
    _key = null;
    _models = const [];
    lost = false;
  }
}
