import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notify.dart';

int dayKey([DateTime? d]) {
  final t = d ?? DateTime.now();
  return t.year * 10000 + t.month * 100 + t.day;
}

/// What can be put on the «اليوم» list. Only what he adds himself shows there.
const kDayKinds = <String, (String, String)>{
  'hifz': ('وِرد الحفظ الجديد', 'بطريقة الحفظ خطوة خطوة'),
  'khatma': ('وِرد الختمة', 'صفحات اليوم من ختمتك'),
  'tafsir': ('قراءة التفسير', 'آية كل يوم حتى تتمّ الكتاب'),
  'adhkarM': ('أذكار الصباح', 'تُقرأ بعد الفجر'),
  'adhkarE': ('أذكار المساء', 'تُقرأ بعد العصر'),
  'listen': ('الاستماع', 'وِرد يومي يكمل من حيث وقفت'),
};

/// The day's list and the guided memorizing, kept on the phone.
class DayStore extends ChangeNotifier {
  DayStore._();
  static final DayStore I = DayStore._();
  SharedPreferences? _p;
  bool loaded = false;

  /// The chosen kinds, in his own order.
  List<String> items = [];
  Map<String, List<String>> done = {};

  /// 1 Monday … 7 Sunday; 0 none. A rest day does not break the run of days.
  int restDay = 0;
  bool evening = true;
  // one who starts now reads the tafsir that is inside the app; one who chose another, or began before, keeps his own
  String tafsirId = 'muyassar';
  int tafsirG = 0;

  /// The page being memorized now, and the pages finished before it.
  Map<String, dynamic>? hifz;
  List<Map<String, dynamic>> hifzDone = [];

  Future<void> load() async {
    if (loaded) return;
    final p = _p = await SharedPreferences.getInstance();
    try {
      final m = jsonDecode(p.getString('day1') ?? '{}') as Map<String, dynamic>;
      items = List<String>.from(m['items'] as List? ?? const []);
      done = {for (final e in (m['done'] as Map? ?? const {}).entries) '${e.key}': List<String>.from(e.value as List)};
      restDay = (m['rest'] as num?)?.toInt() ?? 0;
      evening = m['eve'] != false;
      tafsirId = '${m['tid'] ?? (m.isEmpty ? 'muyassar' : 'saadi')}';
      tafsirG = (m['tg'] as num?)?.toInt() ?? 0;
      hifz = m['hifz'] == null ? null : Map<String, dynamic>.from(m['hifz'] as Map);
      hifzDone = [for (final e in (m['hd'] as List? ?? const [])) Map<String, dynamic>.from(e as Map)];
    } catch (_) {}
    loaded = true;
    notifyListeners();
  }

  void save() {
    // a month of days is enough to count the run
    if (done.length > 45) {
      final keys = done.keys.toList()..sort();
      for (final k in keys.take(done.length - 45)) {
        done.remove(k);
      }
    }
    _p?.setString(
        'day1',
        jsonEncode({
          'items': items,
          'done': done,
          'rest': restDay,
          'eve': evening,
          'tid': tafsirId,
          'tg': tafsirG,
          'hifz': hifz,
          'hd': hifzDone,
        }));
    notifyListeners();
    _evening();
  }

  bool isDone(String k, [int? day]) => done['${day ?? dayKey()}']?.contains(k) ?? false;

  void setDone(String k, bool v) {
    final l = done['${dayKey()}'] ??= [];
    if (v && !l.contains(k)) l.add(k);
    if (!v) l.remove(k);
    save();
  }

  int get doneToday => items.where(isDone).length;

  bool get resting => restDay != 0 && DateTime.now().weekday == restDay;

  /// Days in a row with something done; the rest day is passed over.
  int get streak {
    var d = DateTime.now();
    var c = 0;
    for (var i = 0; i < 45; i++) {
      final has = (done['${dayKey(d)}'] ?? const []).isNotEmpty;
      if (has) {
        c++;
      } else if (d.weekday != restDay && i > 0) {
        break;
      }
      d = d.subtract(const Duration(days: 1));
    }
    return c;
  }

  /// One quiet word in the evening instead of many reminders.
  void _evening() {
    const id = 320;
    if (!evening || items.isEmpty || resting) {
      Notify.drop(id);
      return;
    }
    final now = DateTime.now();
    final n = doneToday;
    Notify.once(
        id,
        DateTime(now.year, now.month, now.day, 21),
        'وِرد اليوم',
        n == items.length ? 'أتممتَ وِرد اليوم كله، تقبّل الله منك.' : 'أنجزتَ $n من ${items.length}. بقي لك قليل قبل أن ينتهي اليوم.');
  }

  /// Pages memorized with the guided way since the last Friday, oldest first.
  List<Map<String, dynamic>> get week {
    final from = DateTime.now().subtract(const Duration(days: 7)).millisecondsSinceEpoch;
    return hifzDone.where((h) => ((h['at'] as num?)?.toInt() ?? 0) >= from).toList();
  }
}
