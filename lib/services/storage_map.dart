import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:webview_flutter/webview_flutter.dart' show WebViewController;

import '../data/kutub.dart';
import '../data/layout.dart';
import '../data/reciters.dart';
import '../data/riwaya.dart';
import '../data/riwaya_hand.dart';
import '../data/tafsir.dart';
import 'audio.dart';
import 'kids_voice.dart';
import 'offline_asr.dart';
import 'settings.dart';

/// What the app keeps on the phone, and how it is given back.
///
/// Every file of the app's own box is walked once and put under a name that says what it is («audio:afs»,
/// «book:bukhari», «temp»…). Only what can come again from the network has a way to be removed. What the app
/// cannot do without (the mushaf itself, inside the app) and what the reader made (his notes, his khatma) are
/// counted and shown, and nothing here can remove them: a file that is not known is counted with them.
const bool _storeBuild = String.fromEnvironment('STORE') == '1' || bool.fromEnvironment('STORE');

/// On the phones alone. It waits for his word before it goes to the stores: a build made for them
/// (--dart-define=STORE=1) shows no door to it and removes nothing by itself.
bool get kStorageOn =>
    StorageMap.debugOn || (!kIsWeb && !_storeBuild && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android));

/// The parts of the ring, in the order they are asked about.
enum Kept { audio, books, riwayat, kids, model, pics, temp, app, mine }

/// One thing kept: its key, its name, the part it belongs to, and how much it takes.
class KeptItem {
  final String key, name;
  final Kept kind;
  final int bytes;

  /// Why it stays, when it is being used now; null where it may be removed.
  final String? held;
  const KeptItem(this.key, this.name, this.kind, this.bytes, {this.held});
  bool get locked => kind == Kept.app || kind == Kept.mine || held != null;
}

/// Where a file belongs, by its place. [p] is its path under one of the app's folders, [root] which one.
@visibleForTesting
String keyOfFile(String root, String p) {
  final s = p.split('/');
  final f = s.last;
  String cut(String name, String from) => name.substring(from.length).split('.').first;
  if (root == 'tmp' || root == 'cache') {
    // the phone's own stores of pages and answers, open while the app runs: counted, never touched
    if (_own(p)) return 'other';
    return 'temp';
  }
  if (root == 'docs') {
    switch (s.first) {
      case 'audio':
        if (f.endsWith('.part') || f.endsWith('.tmp')) return 'temp';
        return s.length > 2 ? 'audio:${s[1]}' : 'other';
      case 'kutub':
        return 'book:${f.split('.').first}';
      case 'pdf':
        if (f.endsWith('.part')) return 'temp';
        final i = f.lastIndexOf('_');
        return 'pdf:${i > 0 ? f.substring(0, i) : f}';
      case 'riwaya_v1':
        return 'riwaya:${f.split('.').first}';
      case 'riwaya_hand_v1':
        return s.length > 2 ? 'riwaya:${s[1]}' : 'other';
      case 'qcf1405':
        return 'riwaya:1405';
      case 'tajweed':
        return 'tajweed';
      case 'watchbg':
        // his own pictures begin with m_, and what everyone was given with c_
        return f.startsWith('n_') ? 'pics:bg' : (f.startsWith('m_') ? 'mine' : 'other');
    }
    if (s.length == 1) {
      if (f.startsWith('lib_') && f.endsWith('.json.gz')) return 'tafsir:${cut(f, 'lib_')}';
      if (f.startsWith('tafsir_')) return 'tafsir:${cut(f, 'tafsir_').replaceAll(RegExp(r'_(full|part)$'), '')}';
      if (f.startsWith('mj_')) return 'mine';
    }
    return 'other';
  }
  if (root == 'support') {
    switch (s.first) {
      // the model that comes with the app is a part of it; any other was brought by him
      case 'asr_max':
        return 'app:asr';
      case 'asr':
        return 'model:base';
      case 'mistakes':
        return 'mine'; // his own voice at his mistakes: it goes from «أخطائي»
      case 'kids_voice_v1':
        return 'kids';
      case 'kalima2':
        return 'pics:kalima';
    }
    if (s.first.startsWith('asr_')) return 'model:${s.first.substring(4)}';
  }
  return 'other';
}

/// The stores the phone or a library keeps open by itself: taking a file from under them could break them.
bool _own(String p) {
  final f = p.split('/').last;
  return RegExp(r'\.(db|sqlite)(-wal|-shm|-journal)?$|\.sqlite3?|^sizeMonitor').hasMatch(f) ||
      p.contains('fsCachedData') ||
      p.contains('just_audio_cache') ||
      p.contains('WebKit') ||
      p.contains('WebView') ||
      p.contains('org.chromium') ||
      p.contains('Metal') ||
      p.contains('flutter_engine') ||
      p.contains('com.apple.');
}

void _walk(Directory d, void Function(File f, FileStat st) each) {
  List<FileSystemEntity> l;
  try {
    l = d.listSync(followLinks: false);
  } catch (_) {
    return; // a folder of the phone's own that may not be read
  }
  for (final e in l) {
    try {
      if (e is Directory) {
        _walk(e, each);
      } else if (e is File) {
        each(e, e.statSync());
      }
    } catch (_) {}
  }
}

/// [roots]: name -> folder, the deepest first; a file belongs to the first that holds it. «home» holds the rest.
Map<String, int> _scan(Map<String, String> roots) {
  final out = <String, int>{};
  final home = roots['home']!;
  final names = [for (final e in roots.entries) if (e.key != 'home' && e.key != 'bundle') e]..sort((a, b) => b.value.length - a.value.length);
  _walk(Directory(home), (f, st) {
    var key = 'other';
    for (final r in names) {
      if (f.path.startsWith('${r.value}/')) {
        key = keyOfFile(r.key, f.path.substring(r.value.length + 1));
        break;
      }
    }
    out[key] = (out[key] ?? 0) + st.size;
  });
  final b = roots['bundle'];
  if (b != null) {
    var n = 0;
    if (b.contains('\n') || b.endsWith('.apk')) {
      for (final p in b.split('\n')) {
        try {
          n += File(p).lengthSync();
        } catch (_) {}
      }
    } else {
      _walk(Directory(b), (_, st) => n += st.size);
    }
    if (n > 0) out['app:bundle'] = n;
  }
  return out;
}

/// Removes the files under [roots] whose key is asked for. [olderMs]: only what was not touched for that long.
int _drop((Map<String, String>, Set<String>, int) a) {
  final (roots, keys, olderMs) = a;
  var freed = 0;
  final now = DateTime.now().millisecondsSinceEpoch;
  for (final r in roots.entries) {
    if (r.key == 'home' || r.key == 'bundle') continue;
    final inner = [for (final o in roots.entries) if (o.key != 'home' && o.key != 'bundle' && o.value != r.value && o.value.startsWith('${r.value}/')) o.value];
    _walk(Directory(r.value), (f, st) {
      if (inner.any((i) => f.path.startsWith('$i/'))) return;
      final p = f.path.substring(r.value.length + 1);
      if (!keys.contains(keyOfFile(r.key, p))) return;
      var least = olderMs;
      // a download cut half-way is gone on with later: it is not litter for a week
      if (olderMs > 3600000 && p.endsWith('.part') && r.key == 'docs' && least < 7 * 86400000) least = 7 * 86400000;
      if (now - st.modified.millisecondsSinceEpoch < least) return;
      try {
        f.deleteSync();
        freed += st.size;
      } catch (_) {}
    });
  }
  return freed;
}

class StorageMap extends ChangeNotifier {
  StorageMap._();
  static final StorageMap I = StorageMap._();

  /// For the tests: shown everywhere, over folders of their own.
  static bool debugOn = false;
  static Map<String, String>? debugRoots;

  List<KeptItem> items = const [];
  int? free;
  bool ready = false, busy = false;

  int get total => items.fold(0, (a, b) => a + b.bytes);
  int bytesOf(Kept k) => items.where((e) => e.kind == k).fold(0, (a, b) => a + b.bytes);

  Future<Map<String, String>> _roots() async {
    if (debugRoots != null) return debugRoots!;
    final docs = (await getApplicationDocumentsDirectory()).path;
    final support = (await getApplicationSupportDirectory()).path;
    final cache = (await getApplicationCacheDirectory()).path;
    final home = Directory(docs).parent.path;
    final r = {'home': home, 'docs': docs, 'support': support, 'cache': cache};
    if (Platform.isIOS) {
      r['tmp'] = '$home/tmp';
      r['bundle'] = File(Platform.resolvedExecutable).parent.path;
    } else {
      // the app's own packages, as the phone laid them in the memory of this very process
      try {
        final l = <String>{
          for (final x in await File('/proc/self/maps').readAsLines())
            if (x.endsWith('.apk') && x.contains('/data/app/')) x.substring(x.indexOf('/data/app/'))
        };
        final own = l.where((x) => x.contains('smart_mushaf') || x.contains('smartMushaf')).toList();
        if (own.isNotEmpty) r['bundle'] = own.join('\n');
      } catch (_) {}
    }
    return r;
  }

  /// Counts everything anew.
  Future<void> look() async {
    if (busy) return;
    busy = true;
    try {
      final got = await _count();
      items = [
        for (final e in got.entries)
          if (e.value > 0) _item(e.key, e.value)
      ]..sort((a, b) => b.bytes - a.bytes);
      free = debugRoots != null ? 30000000000 : await AudioCtl.I.freeRoom();
      ready = true;
    } catch (_) {}
    busy = false;
    notifyListeners();
  }

  Future<Map<String, int>> _count() async {
    final r = await _roots();
    return debugRoots != null ? _scan(r) : await compute(_scan, r);
  }

  KeptItem _item(String key, int n) {
    final i = key.indexOf(':');
    final id = i < 0 ? '' : key.substring(i + 1);
    const inUse = 'تقرأ بها الآن';
    switch (i < 0 ? key : key.substring(0, i)) {
      case 'audio':
        return KeptItem(key, _reciter(id), Kept.audio, n);
      case 'book':
      case 'pdf':
        var name = 'كتاب';
        for (final b in Kutub.I.list) {
          if (b.id == id) name = b.title;
        }
        return KeptItem(key, i > 0 && key.startsWith('pdf') ? '$name (مصوّر)' : name, Kept.books, n);
      case 'tafsir':
        var name = 'كتاب تفسير';
        for (final t in [...kTafsirs, ...TafsirService.I.library]) {
          if (t.id == id) name = t.title;
        }
        return KeptItem(key, name, Kept.books, n);
      case 'riwaya':
        if (id == '1405') return KeptItem(key, 'طبعة 1405', Kept.riwayat, n, held: MushafLayout.I.edition == 1 ? inUse : null);
        return KeptItem(key, riwayaById(id).name, Kept.riwayat, n, held: AppSettings.I.riwaya == id ? inUse : null);
      case 'tajweed':
        return KeptItem(key, 'ألوان التجويد', Kept.riwayat, n);
      case 'kids':
        return KeptItem(key, 'أصوات وضع الأطفال', Kept.kids, n);
      case 'model':
        return KeptItem(key, const {'ctc': 'الفوري (الأخف)', 'pro': 'العادي', 'fc': 'القوي', 'tiny': 'المدقِّق السريع', 'base': 'المدقِّق الدقيق'}[id] ?? 'نموذج التسميع', Kept.model, n);
      case 'pics':
        return KeptItem(key, id == 'kalima' ? 'كلمة في صورة' : 'خلفيات المشاهدة', Kept.pics, n);
      case 'temp':
        return KeptItem(key, 'الملفات المؤقتة', Kept.temp, n);
      case 'app':
        return KeptItem(key, id == 'asr' ? 'نموذج التسميع «الفوري برو»' : 'المصحف الأصلي والتطبيق', Kept.app, n);
      case 'mine':
        return KeptItem(key, 'خلفياتك وتسجيلاتك', Kept.mine, n);
    }
    return KeptItem(key, 'الختمة والملاحظات والحفظ وما يلزم التطبيق', Kept.mine, n);
  }

  String _reciter(String safe) {
    for (final r in Reciters.I.everything) {
      if (r.id.replaceAll(RegExp(r'[^A-Za-z0-9_\-]'), '_') == safe) return r.name;
    }
    return 'تلاوات أخرى';
  }

  /// Gives back the room of what was chosen. What is locked is never taken, whatever is asked.
  Future<int> remove(Set<String> keys) async {
    final before = total;
    final ok = {
      for (final e in items)
        if (!e.locked && keys.contains(e.key)) e.key
    };
    if (ok.isEmpty) return 0;
    final roots = await _roots();
    // each part is told first, so nothing goes on reading what is about to leave
    for (final k in ok) {
      final i = k.indexOf(':');
      final id = i < 0 ? '' : k.substring(i + 1);
      try {
        switch (i < 0 ? k : k.substring(0, i)) {
          case 'audio':
            await AudioCtl.I.leaveFiles(id);
          case 'book':
            Kutub.I.forget(id);
          case 'tafsir':
            for (final t in [...TafsirService.I.library, ...kTafsirs]) {
              if (t.id != id) continue;
              await TafsirService.I.remove(t);
              if (t.remote && AppSettings.I.tafsirId == id) AppSettings.I.tafsirId = 'muyassar';
            }
          case 'riwaya':
            RiwayaService.I.forget(id);
            RiwayaHand.I.forget(id);
          case 'model':
            if (OfflineAsr.I.kind == id) await OfflineAsr.I.use('max');
          case 'kids':
            await KidsVoice.I.forget();
          case 'temp':
            if (debugRoots == null) await WebViewController().clearCache();
        }
      } catch (_) {}
    }
    // what is being written at this very moment stays
    final hot = ok.contains('temp') ? {'temp'} : <String>{};
    final cold = ok.difference(hot);
    Future<int> run(Set<String> s, int ms) async =>
        s.isEmpty ? 0 : (debugRoots != null ? _drop((roots, s, ms)) : await compute(_drop, (roots, s, ms)));
    await run(cold, 0);
    await run(hot, debugRoots != null ? 0 : 120000);
    await look();
    AudioCtl.I.touch();
    return (before - total).clamp(0, before);
  }

  // ---------------- by itself ----------------

  /// After how many days the temporary files leave: 1, 7 or 30.
  int get tempDays => AppSettings.I.numOf('storeTemp', 1);
  set tempDays(int v) {
    AppSettings.I.setNum('storeTemp', v);
    notifyListeners();
  }

  /// The surahs the app brought by itself while he listened: 0 once heard, 7 after a week, -1 never.
  int get autoDays => AppSettings.I.numOf('storeAuto', 0);
  set autoDays(int v) {
    AppSettings.I.setNum('storeAuto', v);
    notifyListeners();
  }

  /// A while after the app opens, when it is at rest: what is old and temporary leaves by itself.
  Future<void> sweep() async {
    if (!kStorageOn) return;
    try {
      await compute(_drop, (await _roots(), {'temp'}, tempDays * 86400000));
      await AudioCtl.I.dropHeard(opening: true);
    } catch (_) {}
  }
}
