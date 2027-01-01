import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/quran.dart';
import 'day_store.dart';
import 'mistake_clips.dart';
import 'notify.dart';
import 'prayer_ctl.dart';
import 'store.dart';
import 'tr.dart';

/// A run of pages to be reviewed in one go: from an ayah to an ayah of what he memorizes.
class ReviewRun {
  final int from, to;
  final List<int> pages;
  const ReviewRun(this.from, this.to, this.pages);
}

/// «سمّع»: what he memorizes (by quarter and by surah), and the review that goes round the whole of it in the days he
/// chose. Each day has its share: what he is weak in first, then what he has not recited for the longest time. A page is
/// done when he recites it in the app, or marks it himself (recited in prayer, or to his sheikh). Kept on the phone,
/// and goes with his other records to his account.
class HifzStore extends ChangeNotifier {
  HifzStore._();
  static final HifzStore I = HifzStore._();

  static const String key = 'hifz2';
  static const List<int> cycles = [7, 14, 30, 60];

  SharedPreferences? _p;
  bool loaded = false;

  /// The first questions of the page were answered, or passed over.
  bool asked = false;

  /// The quarters of the hizbs he memorizes, 1 to 240. Whole surahs are kept where they always were
  /// (UserStore.memorized).
  Set<int> quarters = {};

  /// In how many days the review goes round all of it.
  int cycle = 30;

  /// When each page was last reviewed, and when before that (so that a mark pressed by mistake can be taken back).
  Map<int, int> seen = {}, _was = {};

  /// When the present round began.
  int roundAt = 0;

  /// The pages of today's share, the day it was made, and what it was made of.
  List<int> today = [];
  int _day = 0;
  String _sig = '';

  /// The days on which something was reviewed, and the daily test: day -> [right, asked].
  Set<int> days = {};
  Map<int, List<int>> tests = {};

  /// The reminder: -1 none, a minute of the day, or 2000 and the number of the prayer it follows.
  int remind = -1;

  static int get _now => DateTime.now().millisecondsSinceEpoch;
  static int dayOf(int ms) => UserStore.dayNumber(DateTime.fromMillisecondsSinceEpoch(ms));

  Future<void> load() async {
    if (loaded) return;
    _p = await SharedPreferences.getInstance();
    read(_p!.getString(key) ?? '{}');
    loaded = true;
    UserStore.I.addListener(_moved);
    plan();
    notifyListeners();
    DayStore.I.load().then((_) {
      plan();
      notifyListeners();
    });
    MistakeClips.I.keepOnly({for (final m in UserStore.I.mistakes) m.g});
  }

  void read(String text) {
    try {
      final m = jsonDecode(text) as Map<String, dynamic>;
      Map<int, int> ints(String k) => {for (final e in (m[k] as Map? ?? const {}).entries) int.parse('${e.key}'): (e.value as num).toInt()};
      asked = m['asked'] == true;
      quarters = {for (final e in (m['q'] as List? ?? const [])) (e as num).toInt()};
      cycle = ((m['c'] as num?)?.toInt() ?? 30).clamp(1, 365);
      seen = ints('s');
      roundAt = (m['r'] as num?)?.toInt() ?? 0;
      today = [for (final e in (m['t'] as List? ?? const [])) (e as num).toInt()];
      _day = (m['td'] as num?)?.toInt() ?? 0;
      _sig = '${m['ts'] ?? ''}';
      days = {for (final e in (m['d'] as List? ?? const [])) (e as num).toInt()};
      tests = {for (final e in (m['x'] as Map? ?? const {}).entries) int.parse('${e.key}'): [for (final v in e.value as List) (v as num).toInt()]};
      remind = (m['n'] as num?)?.toInt() ?? -1;
    } catch (_) {}
  }

  String write() => jsonEncode({
        'asked': asked,
        'q': quarters.toList()..sort(),
        'c': cycle,
        's': {for (final e in seen.entries) '${e.key}': e.value},
        'r': roundAt,
        't': today,
        'td': _day,
        'ts': _sig,
        'd': (days.toList()..sort()).reversed.take(400).toList(),
        'x': {for (final e in (tests.entries.toList()..sort((a, b) => b.key - a.key)).take(120)) '${e.key}': e.value},
        'n': remind,
      });

  Timer? _alarm;
  void _save() {
    _p?.setString(key, write());
    notifyListeners();
    _alarm?.cancel();
    _alarm = Timer(const Duration(seconds: 2), syncReminder);
  }

  /// A copy brought from his account takes the place of what is here.
  Future<void> bring(String text) async {
    final p = _p ??= await SharedPreferences.getInstance();
    await p.setString(key, text);
    read(text);
    plan();
    notifyListeners();
  }

  // ------------------------------------------------------------ what he memorizes

  static List<(int, int)>? _hq;

  /// The first and the last ayah of a quarter of a hizb.
  static (int, int) quarterRange(int h) {
    final l = _hq ??= () {
      final q = QuranData.I;
      final first = List<int>.filled(241, -1), last = List<int>.filled(241, -1);
      for (final a in q.ayahs) {
        if (a.hq < 1 || a.hq > 240) continue;
        if (first[a.hq] < 0) first[a.hq] = a.g;
        last[a.hq] = a.g;
      }
      return [for (var i = 0; i <= 240; i++) (first[i], last[i])];
    }();
    return l[h.clamp(1, 240)];
  }

  /// The quarters of a juz: eight of them.
  static List<int> quartersOfJuz(int j) => [for (var i = (j - 1) * 8 + 1; i <= j * 8; i++) i];

  String _knownSig = '';
  Set<int> _known = {};

  /// The ayahs he memorizes: the quarters and the surahs he chose, what he finished by the way of memorizing, and the
  /// pages the map of memorizing counts as known.
  Set<int> known() {
    final st = UserStore.I;
    final good = [for (final e in st.pageStatus.entries) if (e.value == 1 || e.value == 2) e.key];
    final sig = '${quarters.length}:${quarters.fold(0, (a, b) => a + b * b)}|${st.memorized.length}:${st.memorized.fold(0, (a, b) => a + b * b)}|${DayStore.I.hifzDone.length}|${good.length}:${good.fold(0, (a, b) => a + b * b)}';
    if (sig == _knownSig) return _known;
    final q = QuranData.I;
    final out = <int>{};
    void add(int a, int b) {
      for (var g = a; g <= b && g < q.ayahs.length; g++) {
        if (g >= 0) out.add(g);
      }
    }

    if (q.ayahs.isNotEmpty) {
      for (final h in quarters) {
        final (a, b) = quarterRange(h);
        if (a >= 0) add(a, b);
      }
      for (final s in st.memorized) {
        if (s >= 1 && s <= 114) add(q.surahStart[s], q.surahEndG(s));
      }
      for (final d in DayStore.I.hifzDone) {
        final a = (d['from'] as num?)?.toInt(), b = (d['to'] as num?)?.toInt();
        if (a != null && b != null) add(a, b);
      }
      for (final p in good) {
        if (p >= 1 && p <= 604) out.addAll(q.pageAyahs[p]);
      }
      _knownSig = sig;
    }
    return _known = out;
  }

  /// The pages that hold something of what he memorizes, in order.
  List<int> pool() => ({for (final g in known()) QuranData.I.ayahs[g].page}.toList())..sort();

  /// Keeps what he chose in the picker: quarters, and whole surahs.
  void choose(Set<int> q, Set<int> surahs) {
    quarters = {...q};
    UserStore.I.setMemorized(surahs);
    asked = true;
    plan();
    _save();
  }

  void setAsked() {
    asked = true;
    _save();
  }

  void setCycle(int d) {
    cycle = d.clamp(1, 365);
    plan();
    _save();
  }

  // ------------------------------------------------------------ the share of the day

  bool doneToday(int page) => seen[page] != null && dayOf(seen[page]!) == UserStore.dayNumber();
  List<int> get left => [for (final p in today) if (!doneToday(p)) p];

  /// How weak a page is: what the map marks red, and the mistakes kept on it.
  static Map<int, int> weakness() {
    final q = QuranData.I;
    final w = <int, int>{};
    for (final m in UserStore.I.mistakes) {
      if (m.g < 0 || m.g >= q.ayahs.length) continue;
      final p = q.ayahs[m.g].page;
      w[p] = (w[p] ?? 0) + m.count;
    }
    for (final e in UserStore.I.pageStatus.entries) {
      if (e.value == 3) w[e.key] = (w[e.key] ?? 0) + 4;
    }
    w.removeWhere((_, v) => v < 3);
    return w;
  }

  /// Makes today's share, once in a day, and again when what he memorizes or the length of the round changes: the
  /// pages already done today stay in it.
  void plan() {
    if (QuranData.I.ayahs.isEmpty) return;
    final d = UserStore.dayNumber();
    final l = pool();
    final sig = '$cycle|${l.length}|${l.isEmpty ? 0 : l.first}|${l.fold(0, (a, b) => a + b * b % 9973)}';
    if (_day == d && _sig == sig) return;
    final kept = _day == d ? [for (final p in today) if (doneToday(p)) p] : <int>[];
    _day = d;
    _sig = sig;
    if (l.isEmpty) {
      today = [];
      return;
    }
    if (roundAt == 0 || l.every((p) => (seen[p] ?? 0) >= roundAt)) roundAt = _now;
    final n = (l.length / cycle).ceil();
    final w = weakness();
    final weak = [for (final p in l) if (w[p] != null && !kept.contains(p) && (seen[p] == null || d - dayOf(seen[p]!) >= 2)) p]..sort((a, b) => w[b]! - w[a]!);
    final out = <int>{...kept};
    // a third of the share, at the most, for the weak pages; the rest goes on with the round
    out.addAll(weak.take(n ~/ 3));
    final rest = [for (final p in l) if (!out.contains(p)) p]
      ..sort((a, b) {
        final x = (seen[a] ?? 0) >= roundAt ? seen[a]! : 0, y = (seen[b] ?? 0) >= roundAt ? seen[b]! : 0;
        return x != y ? x.compareTo(y) : a - b;
      });
    out.addAll(rest.take(math.max(0, n - out.length)));
    today = out.toList()..sort();
  }

  /// How many pages of the round are behind him, of how many.
  (int, int) get round {
    final l = pool();
    return (l.where((p) => (seen[p] ?? 0) >= roundAt && roundAt > 0).length, l.length);
  }

  /// Today's share in runs: pages that follow one another within one surah are recited in one go.
  List<ReviewRun> runs() {
    final q = QuranData.I;
    final k = known();
    final out = <ReviewRun>[];
    for (final p in today) {
      final gs = [for (final g in q.pageAyahs[p]) if (k.contains(g)) g];
      if (gs.isEmpty) continue;
      // the ayahs of each surah on the page that follow one another
      var a = gs.first;
      var prev = gs.first;
      void put(int from, int to) {
        final last = out.isEmpty ? null : out.last;
        if (last != null && last.to + 1 == from && q.ayahs[last.to].s == q.ayahs[from].s && p - last.pages.last <= 1 && doneToday(last.pages.last) == doneToday(p)) {
          out[out.length - 1] = ReviewRun(last.from, to, [...last.pages, if (last.pages.last != p) p]);
        } else {
          out.add(ReviewRun(from, to, [p]));
        }
      }

      for (final g in gs.skip(1)) {
        if (g != prev + 1 || q.ayahs[g].s != q.ayahs[prev].s) {
          put(a, prev);
          a = g;
        }
        prev = g;
      }
      put(a, prev);
    }
    return out;
  }

  /// A page was recited in the app.
  void reviewed(int page) {
    if (!loaded) return;
    _mark(page);
    _save();
  }

  void _mark(int page) {
    if (!doneToday(page)) _was[page] = seen[page] ?? 0;
    seen[page] = _now;
    days.add(UserStore.dayNumber());
  }

  /// He marks pages he recited away from the app, or takes the mark back.
  void markAll(List<int> pages, bool done) {
    for (final p in pages) {
      if (done) {
        _mark(p);
      } else {
        final w = _was.remove(p) ?? 0;
        w > 0 ? seen[p] = w : seen.remove(p);
      }
    }
    if (!done && !seen.values.any((v) => dayOf(v) == UserStore.dayNumber()) && !tests.containsKey(UserStore.dayNumber())) days.remove(UserStore.dayNumber());
    _save();
  }

  /// Days in a row with a review or the daily test. One day missed in a week does not break the run.
  int get streak => streakOf(days, UserStore.dayNumber());

  static int streakOf(Set<int> days, int today) {
    var d = days.contains(today) ? today : today - 1;
    var n = 0, since = 99; // how many days were kept since the last one missed
    while (true) {
      if (days.contains(d)) {
        n++;
        since++;
        d--;
      } else if (n > 0 && since >= 6 && days.contains(d - 1)) {
        since = 0;
        d--;
      } else {
        return n;
      }
    }
  }

  // ------------------------------------------------------------ the test of the day
  List<int>? get testToday => tests[UserStore.dayNumber()];
  void testDone(int right, int all) {
    final d = UserStore.dayNumber();
    final had = tests[d];
    if (had == null || right * had[1] >= had[0] * all) tests[d] = [right, all];
    days.add(d);
    _save();
  }

  void _moved() {
    if (!loaded) return;
    final was = _sig;
    plan();
    if (_sig != was) _save();
  }

  // ------------------------------------------------------------ the reminder
  static const List<String> prayers = ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];

  /// The places of the five prayers in the day's times (the sunrise lies between the first two).
  static const List<int> _at = [0, 2, 3, 4, 5];

  void setRemind(int v) {
    remind = v;
    _save();
    syncReminder();
  }

  DateTime? _remindOn(DateTime day) {
    if (remind < 0) return null;
    if (remind < 2000) return DateTime(day.year, day.month, day.day, remind ~/ 60, remind % 60);
    final t = PrayerCtl.I.timesFor(day);
    return t?.times[_at[(remind - 2000).clamp(0, 4)]].add(const Duration(minutes: 20));
  }

  static const int _noteId = 620;

  /// The coming week's reminders, each with that day's share in its words; today's goes once all of it is done.
  Future<void> syncReminder() async {
    final n = pool().isEmpty ? 0 : (pool().length / cycle).ceil();
    final now = DateTime.now();
    for (var i = 0; i < 7; i++) {
      await Notify.drop(_noteId + i);
      if (remind < 0 || n == 0) continue;
      if (i == 0 && left.isEmpty) continue;
      final at = _remindOn(DateTime(now.year, now.month, now.day + i));
      if (at == null || !at.isAfter(now)) continue;
      final c = i == 0 ? left.length : n;
      await Notify.once(
          _noteId + i,
          at,
          tr('مراجعة اليوم من حفظك'),
          c == 1 ? tr('صفحة واحدة تنتظرك. سمِّعها الآن.') : (c == 2 ? tr('صفحتان تنتظرانك. سمِّعهما الآن.') : '$c ${tr(c <= 10 ? 'صفحات تنتظرك. سمِّعها الآن.' : 'صفحة تنتظرك. سمِّعها الآن.')}'));
    }
  }
}
