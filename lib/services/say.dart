import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_en.dart';
import '../data/surah_names.dart';
import 'audio.dart';
import 'settings.dart';
import 'store.dart';
import 'tr.dart';

/// What the reader asks of the app without touching it: by his voice («يا سيري، شغّل سورة الملك في تبيان
/// القرآن», or Google's assistant), and from the screen of his car (Android Auto), where the surahs and the
/// reciters stand in lists.
class Say {
  static const _ch = MethodChannel('tibyan/say');

  static void init() {
    if (kIsWeb || AppSettings.shots) return;
    JustAudioBackground.children = children;
    JustAudioBackground.onMedia = (id) => run(id);
    JustAudioBackground.onSearch = (q) => run(of(q));
    if (defaultTargetPlatform != TargetPlatform.iOS && defaultTargetPlatform != TargetPlatform.android) return;
    _ch.setMethodCallHandler((c) async => c.method == 'say' ? await _asked(c.arguments) : false);
    // what was said before the app had opened
    _ch.invokeMethod<Object?>('take').then((m) {
      if (m != null) _asked(m);
    }).catchError((_) {});
  }

  /// True when it was understood and the recitation has begun (or is on its way).
  static Future<bool> _asked(Object? m) async {
    if (m is! Map) return false;
    final s = (m['s'] as num?)?.toInt();
    final id = s != null ? 's:$s' : (m['q'] != null ? of('${m['q']}') : 'go');
    await run(id);
    for (var i = 0; i < 60 && !AudioCtl.I.playing; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    return AudioCtl.I.active;
  }

  static final _latin = [for (final n in kSurahLatin) _flat(n)];
  static String _flat(String s) {
    final t = s.toLowerCase().replaceAll(RegExp("[^a-z ]"), ' ').replaceAll(RegExp(r' +'), ' ').trim();
    return t.replaceFirst(RegExp(r'^(al|an|ar|as|ash|at|ad|adh|az) '), '').replaceAll(' ', '');
  }

  /// What is meant by words said: «s:67», «s:67@tm:133» with a reciter named, or «go» to go on from where he was.
  static String of(String said) {
    final q = ' ${normalizeAr(said).toLowerCase().replaceAll(RegExp(r'[^\u0600-\u06ffa-z0-9 ]'), ' ').replaceAll(RegExp(r' +'), ' ').trim()} ';
    var surah = 0, len = 0;
    final named = RegExp(r' (?:ال)?سوره (.+)$').firstMatch(q.trimRight());
    final after = named == null ? null : '${named.group(1)} ';
    for (var i = 0; i < 114; i++) {
      final n = normalizeAr(kSurahNames[i]);
      // a name right after the word «سورة» is it; elsewhere the short names could be any word, so they are left
      if (after != null && (after.startsWith('$n ') || (n.startsWith('ال') && after.startsWith('${n.substring(2)} ')))) {
        if (n.length > len) (surah, len) = (i + 1, n.length);
      }
    }
    if (surah == 0) {
      for (var i = 0; i < 114; i++) {
        final n = normalizeAr(kSurahNames[i]);
        final whole = q.trim() == n;
        if ((whole || (n.length > 3 && n != 'محمد' && q.contains(' $n '))) && n.length > len) (surah, len) = (i + 1, n.length);
      }
    }
    if (surah == 0 && RegExp('[a-z]').hasMatch(q)) {
      final w = _flat(q.replaceAll(RegExp(r' (play|surah|surat|sura|sourate|the|quran|recite|listen|to|in|on|tibyan|by) '), ' '));
      final all = q.replaceAll(' ', '');
      for (var i = 0; i < 114; i++) {
        final n = _latin[i];
        if ((w == n || (n.length > 3 && all.contains(n))) && n.length > len) (surah, len) = (i + 1, n.length);
      }
    }
    if (surah == 0) return 'go';
    // «بصوت …»: a reciter of the app named with it
    Reciter? who;
    var best = 0;
    for (final r in Reciters.I.front) {
      final parts = normalizeAr(r.name).split(' ').where((x) => x.length > 2 && x != 'الشيخ').toList();
      if (parts.isEmpty) continue;
      final hit = parts.where((x) => q.contains(' $x ')).length;
      if (hit > best && q.contains(' ${parts.last} ')) (who, best) = (r, hit);
    }
    return who == null ? 's:$surah' : 's:$surah@${who.id}';
  }

  /// «go», «s:67» or «s:67@reciter».
  static Future<void> run(String id) async {
    final q = QuranData.I;
    if (!q.loaded) await q.load();
    final a = AudioCtl.I;
    if (id == 'go' || !id.startsWith('s:')) {
      if (a.active && !a.playing) {
        unawaited(a.player.play());
        return;
      }
      if (a.playing) return;
      final ids = q.pageAyahs[UserStore.I.lastPage.clamp(1, 604)];
      if (ids.isEmpty) return;
      a.noAsk = true;
      await a.playRange(ids.first, q.surahEndG(q.ayahs[ids.first].s), continueAfter: true);
      return;
    }
    final at = id.indexOf('@');
    final s = int.tryParse(id.substring(2, at < 0 ? id.length : at)) ?? 0;
    if (s < 1 || s > 114) return;
    final r = (at < 0 ? null : Reciters.I.byId(id.substring(at + 1))) ?? Reciters.I.current;
    a.noAsk = true;
    await a.playSurah(s, reciter: r.hasSurah(s) ? r : Reciters.I.byId(kDefaultReciter));
  }

  /// The lists on the car's screen.
  static Future<List<MediaItem>> children(String parent) async {
    MediaItem dir(String id, String t, [String? sub]) => MediaItem(id: id, title: t, displaySubtitle: sub, playable: false);
    MediaItem surah(int s, Reciter r, [bool own = false]) =>
        MediaItem(id: own ? 's:$s@${r.id}' : 's:$s', title: 'سورة ${surahName(s)}', artist: r.name, album: tr('تبيان القرآن'));
    final now = Reciters.I.current;
    if (parent == 'root') return [dir('l:s', tr('السور'), now.name), dir('l:r', tr('القرّاء')), dir('l:q', tr('استماع سريع'))];
    if (parent == 'recent' || parent == 'l:q') {
      final p = UserStore.I.lastPage.clamp(1, 604);
      return [
        MediaItem(id: 'go', title: tr('أكمل من حيث وقفت'), artist: '${tr('صفحة')} $p'),
        if (parent == 'l:q')
          for (final s in const [18, 67, 36, 55, 56, 32, 2]) if (now.hasSurah(s)) surah(s, now),
      ];
    }
    if (parent == 'l:s') return [for (var s = 1; s <= 114; s++) if (now.hasSurah(s)) surah(s, now)];
    if (parent == 'l:r') return [for (final r in Reciters.I.front) dir('r:${r.id}', r.name, r.sub)];
    if (parent.startsWith('r:')) {
      final r = Reciters.I.byId(parent.substring(2));
      if (r != null) return [for (var s = 1; s <= 114; s++) if (r.hasSurah(s)) surah(s, r, true)];
    }
    return const [];
  }
}
