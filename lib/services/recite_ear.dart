import 'package:flutter/foundation.dart';

import '../data/quran.dart';
import 'audio.dart';
import 'offline_asr.dart';
import 'recite_matcher.dart';
import 'settings.dart';

/// The whole Quran laid out once for finding a place by a few of its words.
QuranLocator quranLocator() => _loc ??= QuranLocator([for (var g = 0; g < QuranData.I.ayahs.length; g++) QuranData.I.cleanWords(g)]);
QuranLocator? _loc;

/// Which of the models on the phone listens: the one he chose, if it is there.
Future<String?> earModel() async {
  final want = AppSettings.I.tasChosen;
  final have = <String>{
    for (final k in {if (want != null) want, 'max', 'ctc'})
      if (await OfflineAsr.I.installed(k)) k
  };
  return have.isEmpty ? null : OfflineAsr.best(have);
}

/// The words of the ayahs [from] to [to], as the matcher follows them.
List<MWord> wordsOfAyahs(int from, int to) {
  final q = QuranData.I;
  final out = <MWord>[];
  for (var g = from; g <= to && g < q.ayahs.length; g++) {
    final shown = q.ayahs[g].text.split(' ').where((w) => w.isNotEmpty).toList(), clean = q.cleanWords(g);
    final same = shown.length == clean.length;
    final n = same ? shown.length : clean.length;
    for (var i = 0; i < n; i++) {
      out.add(MWord('$g:$i', g, clean[i], same ? shown[i] : clean[i]));
    }
  }
  return out;
}

/// Hears a few ayahs recited from memory and tells, word by word, what was read: the tests answered by voice and the
/// reciting of one ayah stand on it. The same listening and the same following as the page of reciting; only the
/// turning of pages and the jumping to other places are not in it.
class ReciteEar extends ChangeNotifier {
  List<MWord> words = const [];
  Map<String, int> state = {};
  final Map<String, String> said = {};
  int idx = 0;
  bool on = false;
  String heard = '';
  String? err;

  /// The last word was read.
  VoidCallback? onDone;

  /// The sound of the last stretch in which a word came out wrong.
  Uint8List? wrongPcm;

  String _done = '';
  int _from = 0, _base = 0, _junk = 0, _peak = 0;
  Map<String, int> _baseState = {};
  final Map<String, int> _seen = {};
  final SelfFix _fix = SelfFix();
  DateTime _junkAt = DateTime.now();
  String? _lead;
  bool _gone = false;

  void set(List<MWord> w) {
    words = w;
    state = {};
    said.clear();
    idx = 0;
    heard = _done = '';
    _from = _base = _junk = _peak = 0;
    _baseState = {};
    _seen.clear();
    _fix.reset();
    wrongPcm = null;
    _fired = false;
    _lead = w.isEmpty ? null : w.first.key;
    notifyListeners();
  }

  /// The first [n] words are shown to him (the opening of a question): he goes on from the word after them.
  void startAt(int n) {
    for (var k = 0; k < n && k < words.length; k++) {
      state[words[k].key] = 5;
    }
    idx = n.clamp(0, words.length);
    _base = idx;
    _baseState = Map.of(state);
    _lead = idx < words.length ? words[idx].key : null;
    notifyListeners();
  }

  int get wrong => state.values.where((v) => v == 2 || v == 3).length;
  bool get done => words.isNotEmpty && idx >= words.length;

  Future<bool> start() async {
    if (on) return true;
    err = null;
    final k = await earModel();
    if (k == null) {
      err = 'نموذج التسميع غير موجود في هذا الجهاز.';
      if (!_gone) notifyListeners();
      return false;
    }
    await AudioCtl.I.stop();
    if (_gone) return false;
    await OfflineAsr.I.use(k);
    on = true;
    if (OfflineAsr.I.running) {
      OfflineAsr.I.handTo(feed);
    } else {
      final e = await OfflineAsr.I.start(feed);
      if (e != null) {
        on = false;
        err = e;
      }
    }
    if (_gone) {
      await OfflineAsr.I.close();
      return false;
    }
    notifyListeners();
    return on;
  }

  Future<void> stop() async {
    if (!on) return;
    on = false;
    await OfflineAsr.I.pause();
    if (!_gone) notifyListeners();
  }

  /// The word expected now is shown, and counted as one he was told.
  void tell() {
    if (idx >= words.length) return;
    state[words[idx].key] = 3;
    idx++;
    _settle();
    _after();
  }

  /// All that is left is shown.
  void reveal() {
    while (idx < words.length) {
      state[words[idx].key] = 3;
      idx++;
    }
    _settle();
    _after();
  }

  void _settle() {
    _from = _count(heard);
    _base = idx;
    _baseState = Map.of(state);
  }

  int _count(String t) => t.split(' ').where((w) => normAr(w).isNotEmpty).length;

  @visibleForTesting
  void feed(String t, bool fin, bool faint) {
    if (!on || _gone || _fired) return;
    final now = [for (final w in t.split(' ')) if (normAr(w).isNotEmpty) normAr(w)];
    if (faint && !whisperFits(words, now, idx)) return;
    heard = '$_done $t'.trim();
    if (fin) _done = heard;
    final raw = heard.split(' ').where((w) => normAr(w).isNotEmpty).toList();
    final h = raw.map(normAr).toList();
    if (h.length < _from) _from = 0;
    if (DateTime.now().difference(_junkAt).inSeconds > 12) _junk = _peak = 0;
    final open = idx < words.length && words[idx].norm != 'بسم' && words[idx].norm != 'اعوذ' ? openerLen(h, _from) : 0;
    final junk = fin && _peak > _junk ? _peak : _junk;
    var out = matchRecitation(
        words: words, heard: h, raw: raw, from: _from + open, baseIdx: _base, baseState: _baseState, quiet: !fin,
        strict: AppSettings.I.tasStrict, tashkeel: AppSettings.I.tasTashkeel, junk: junk, seen: _seen, fresh: idx == 0, lead: _lead);
    final two = fin ? OfflineAsr.I.second : null;
    if (two != null && two.trim().isNotEmpty) {
      final r2 = two.split(' ').where((w) => normAr(w).isNotEmpty).toList();
      final h2 = r2.map(normAr).toList();
      out = secondOpinion(
          out,
          matchRecitation(
              words: words, heard: h2, raw: r2, from: open == 0 ? 0 : openerLen(h2, 0), baseIdx: _base, baseState: _baseState,
              strict: AppSettings.I.tasStrict, tashkeel: AppSettings.I.tasTashkeel, junk: junk, seen: _seen, fresh: idx == 0, lead: _lead),
          _base,
          words);
    }
    if (fin) {
      if (out.junk > _junk) _junkAt = DateTime.now();
      _junk = out.junk;
      _peak = 0;
    } else if (out.idx == _base) {
      if (out.junk > _peak) _peak = out.junk;
    } else if (out.idx >= idx) {
      out.state.forEach((k, v) {
        if (v == 1) _seen[k] = (_seen[k] ?? 0) + 1;
      });
    }
    if (out.idx >= idx) {
      idx = out.idx;
      state = Map.of(out.state);
      said.addAll(out.said);
      _fix.apply(words, state, h, idx);
    }
    if (fin) {
      if (state.entries.any((e) => e.value == 2 && _baseState[e.key] != 2)) wrongPcm = OfflineAsr.I.pcm;
      _settle();
    }
    _after(settled: fin);
  }

  /// The end of these words was told; nothing more is followed until other words are set.
  bool _fired = false;
  void _after({bool settled = true}) {
    notifyListeners();
    if (done && settled && !_fired) {
      _fired = true;
      Future.microtask(() {
        if (!_gone) onDone?.call();
      });
    }
  }

  @override
  void dispose() {
    _gone = true;
    if (on) {
      on = false;
      OfflineAsr.I.close();
    }
    super.dispose();
  }
}
