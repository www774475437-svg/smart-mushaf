import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/news.dart';
import 'cloud.dart';
import 'new_ver.dart';
import 'promo.dart';
import 'ramadan.dart';
import 'settings.dart';
import 'store.dart';
import 'tr.dart';

/// One notice as the reader sees it. [kind] says its mark and its colour, [to] where a touch leads.
class Notice {
  final String id, kind, title, text, to;
  final int at;

  /// Stands above the rest while it is new (two weeks).
  final bool pin;
  const Notice({required this.id, required this.kind, required this.title, this.text = '', this.to = '', required this.at, this.pin = false});
  bool get pinned => pin && DateTime.now().millisecondsSinceEpoch - at < 14 * 86400000;

  factory Notice.from(Map m) => Notice(
      id: '${m['id'] ?? ''}', kind: '${m['kind'] ?? 'ann'}', title: '${m['title'] ?? ''}', text: '${m['text'] ?? ''}', to: '${m['to'] ?? ''}', at: (m['at'] as num?)?.toInt() ?? 0, pin: m['pin'] == true);

  Map<String, dynamic> get map => {'id': id, 'kind': kind, 'title': title.trim(), 'text': text.trim(), 'to': to.trim(), 'at': at, if (pin) 'pin': true};

  /// Which of the page's three parts it belongs to: 1 the challenges, 2 the messages, 3 what is told to all.
  int get part => kind == 'ch' || kind == 'res' ? 1 : (kind == 'dm' || kind == 'note' ? 2 : 3);
}

/// Everything that reaches the reader, in one list: the challenges and their results, the developer's
/// answer to his message, what the developer tells everyone, a new version, and the last days of the contest.
/// What the developer writes travels in the paper of the strip (config/promo), which the app reads already,
/// so it adds no reading; his own challenges and his message are asked for once in three hours at most.
class Notices extends ChangeNotifier {
  Notices._();
  static final Notices I = Notices._();

  /// For the pictures only.
  static List<Notice>? peek;

  static const _day = 86400000;
  static int get _now => DateTime.now().millisecondsSinceEpoch;

  final ValueNotifier<int> unread = ValueNotifier(0);
  List<Notice> _list = const [];
  List<Notice> get list => _list;

  bool _on = false;
  SharedPreferences? _p;
  Set<String> _gone = {};
  int _seen = 0, _asked = 0;

  /// The versions this phone has been through, oldest first: each with when it was first opened here and the keys of
  /// what it added for this reader (lib/data/news.dart). Every one keeps its own notice: a new update's stands above
  /// the one before it and does not take its place (asked 2027-01-01).
  List<Map<String, dynamic>> _vers = [];

  /// What the version [v] added for this reader.
  List<NewsItem> newsIn(String v) {
    for (final e in _vers) {
      if (e['v'] == v) return [for (final k in (e['k'] as List? ?? const [])) if (newsOf('$k') case final n?) n];
    }
    return const [];
  }

  /// This version is written among the ones the phone has been through, the first time it is opened here.
  /// [fresh]: the app is new on this phone, which is told of nothing as new.
  Future<void> _version(SharedPreferences p, String ver, {required bool fresh}) async {
    try {
      _vers = [for (final e in jsonDecode(p.getString('notVers') ?? '[]') as List) Map<String, dynamic>.from(e as Map)];
    } catch (_) {
      _vers = [];
    }
    final had = p.getString('notMine') ?? '';
    if (ver.isEmpty || had == ver) return;
    // a phone that comes from a version before these notes is told of all of them
    final from = fresh ? kNewsLevel : (p.getInt('notLevel') ?? 0);
    final keys = [for (final n in kNews) if (n.level > from) n.key];
    // a version the phone has been through before (an older copy put back): its notice stays as it was, in its place
    final old = _vers.indexWhere((e) => e['v'] == ver);
    if (old >= 0) {
      final k = [for (final x in (_vers[old]['k'] as List? ?? const [])) '$x'];
      _vers[old]['k'] = [...k, for (final x in keys) if (!k.contains(x)) x];
    } else if (!fresh || _vers.isNotEmpty) {
      _vers.add({'v': ver, 'at': _now, 'k': keys.length > 12 ? keys.sublist(keys.length - 12) : keys});
      if (_vers.length > 8) _vers = _vers.sublist(_vers.length - 8);
    }
    await p.setString('notVers', jsonEncode(_vers));
    await p.setString('notMine', ver);
    await p.setInt('notMineAt', _now);
    await p.setInt('notLevel', kNewsLevel);
    // the number on the bell is one, for this version alone: what stood there before is in the list, not counted
    if (!fresh && old < 0) await p.setInt('notSeen', _seen = _now - 1000);
  }

  /// For the tests on the computer: the phone opens the version [ver].
  @visibleForTesting
  Future<void> testVersion(String ver, {bool fresh = false}) async {
    final p = _p ??= await SharedPreferences.getInstance();
    _gone = {...(p.getStringList('notGone') ?? const [])};
    await _version(p, ver, fresh: fresh);
    build();
  }
  Notice? _dm;

  /// When he last looked at the page; what came after it is new.
  int get seen => _seen;

  Future<void> start() async {
    if (_on || AppSettings.shots) return;
    _on = true;
    try {
      final p = _p = await SharedPreferences.getInstance();
      _gone = {...(p.getStringList('notGone') ?? const [])};
      // nothing of the notices was ever kept here: the app is new on this phone
      final fresh = !p.containsKey('notSeen');
      _seen = p.getInt('notSeen') ?? 0;
      // the first time: what is older than two days is not counted as new
      if (_seen == 0) await p.setInt('notSeen', _seen = _now - 2 * _day);
      _asked = p.getInt('notAsked') ?? 0;
      await _version(p, const String.fromEnvironment('VER', defaultValue: ''), fresh: fresh);
      final d = p.getString('notDm') ?? '';
      if (d.isNotEmpty) _dm = Notice.from(jsonDecode(d) as Map);
    } catch (_) {}
    PromoStore.I.addListener(build);
    Cloud.I.addListener(build);
    NewVer.has.addListener(build);
    build();
    refresh();
  }

  /// His challenges and the last word of his talk with the developer: two readings.
  Future<void> refresh({bool force = false}) async {
    if (peek != null) return build();
    if (!force && _now - _asked < 3 * 3600000) return;
    if (force && _now - _asked < 30000) return;
    try {
      await Cloud.I.init();
      final c = Cloud.I;
      if (!c.ready || c.part.isEmpty) return;
      _asked = _now;
      await _p?.setInt('notAsked', _asked);
      await c.inboxLoad(force: force);
      final d = await FirebaseFirestore.instance.collection('dm').doc(c.part).collection('msgs').orderBy('at', descending: true).limit(1).get().timeout(const Duration(seconds: 12));
      final m = d.docs.isEmpty ? null : d.docs.first.data();
      if (m != null && m['dev'] == true && !c.isDev) {
        final at = (m['at'] as num?)?.toInt() ?? 0;
        final t = '${m['text'] ?? ''}'.replaceAll('\n', ' ').trim();
        _dm = Notice(id: 'dm$at', kind: 'dm', title: tr('ردّ عليك المطوّر'), text: t.length > 120 ? '${t.substring(0, 120)}…' : t, to: 'dm', at: at);
        await _p?.setString('notDm', jsonEncode(_dm!.map));
      }
    } catch (_) {}
    build();
  }

  /// The list made anew from what is known; nothing is read here.
  void build() {
    final out = <Notice>[];
    if (peek != null) {
      out.addAll(peek!);
    } else {
      final c = Cloud.I, p = PromoStore.I;
      for (final n in p.notes) {
        if (n.title.trim().isNotEmpty && _now - n.at < 45 * _day) out.add(n);
      }
      if (c.signedIn) {
        for (final e in c.inbox) {
          // a word for him alone (a picture of his that was not accepted, and why)
          if (e['k'] == 'note' && '${e['t'] ?? ''}'.trim().isNotEmpty) out.add(Notice(id: 'i${e['id']}', kind: 'note', title: '${e['t']}', text: '${e['x'] ?? ''}', at: (e['at'] as num?)?.toInt() ?? 0));
          if (e['k'] == 'ch') out.add(Notice(id: 'c${e['id']}', kind: 'ch', title: '${tr('تحدّاك')} ${e['fn']}', text: '${(e['r'] as Map?)?['t'] ?? ''}', to: 'ch', at: (e['at'] as num?)?.toInt() ?? 0));
        }
        for (final h in c.chHist) {
          final t = (h['oat'] as num?)?.toInt() ?? 0;
          if (h['out'] != true || h['op'] == null || t == 0 || _now - t > 30 * _day) continue;
          final a = (h['p'] as num?)?.toInt() ?? 0, b = (h['op'] as num?)?.toInt() ?? 0;
          out.add(Notice(id: 'r${h['id']}', kind: 'res', title: tr(a == b ? 'تعادلتما' : (a > b ? 'فزت بالتحدي' : 'فاز صاحبك هذه المرة')), text: '${h['n']} • ${h['r'] ?? ''}', to: 'ch', at: t));
        }
      }
      final d = _dm;
      if (d != null && c.part.isNotEmpty) out.add(d);
      if (NewVer.has.value) {
        var t = _p?.getInt('notVer') ?? 0;
        if (t == 0) _p?.setInt('notVer', t = _now);
        // with its number where the store tells it (the iPhone's does)
        final v = NewVer.store;
        out.add(Notice(id: 'v$t', kind: 'upd', title: v.isEmpty ? tr('صدر تحديث جديد') : '${tr('صدر الإصدار')} $v', text: tr('في المتجر إصدار أحدث. حدّث لتصلك آخر الإضافات والإصلاحات.'), to: 'store', at: t, pin: true));
      } else if ((_p?.getInt('notVer') ?? 0) != 0 && NewVer.asked) {
        _p?.remove('notVer');
      }
      // every version this phone has been through, each with its number and what it added: the newest above
      var told = 0;
      final once = <String>{};
      for (final e in _vers.reversed) {
        final v = '${e['v']}', at = (e['at'] as num?)?.toInt() ?? 0;
        if (at == 0 || _now - at > 60 * _day) continue;
        final items = newsIn(v);
        final text = items.isEmpty
            ? tr('إصلاحات وتحسينات.')
            : '${[for (final n in items.reversed.take(3)) tr(n.title)].join('، ')}${items.length > 3 ? '، ${tr('وغيرها')}' : ''}.';
        out.add(Notice(id: 'ver$v', kind: 'ver', title: '${tr('الجديد في الإصدار')} $v', text: text, to: items.isEmpty ? '' : 'ver:$v', at: at));
        // and each thing it added, under it, with the way to its place: once, and the newest six of them
        if (_now - at > 30 * _day) continue;
        var i = 0;
        for (final n in items.reversed) {
          if (told >= 6 || !once.add(n.key)) continue;
          told++;
          out.add(Notice(id: 'f:${n.key}', kind: 'new', title: tr(n.title), text: tr(n.text), to: n.to, at: at - 2000 - (i++)));
        }
      }
      // Ramadan is near, and he has not made his khatma for it yet
      final r = ramadanNear(DateTime.now(), AppSettings.I.numOf('hijriShift', 0));
      if (r != null && r.away <= 30 && !UserStore.I.hasRamadanKhatma) {
        out.add(Notice(
            id: 'ram${r.first.year}',
            kind: 'khatma',
            title: tr(r.away <= 0 ? 'رمضان مبارك، ابدأ ختمتك' : 'اقترب رمضان، جهّز ختمتك'),
            text: tr('اختر كل كم يوم تختم، ويقسم لك التطبيق وردك.'),
            to: 'khatma',
            at: DateTime(r.first.year, r.first.month, r.first.day - 30).millisecondsSinceEpoch));
      }
      if (p.shown && p.umrah) {
        final end = DateTime.tryParse(p.ends.trim()), left = p.daysLeft;
        if (p.winnersShown) {
          final at = p.drawTime?.millisecondsSinceEpoch ?? 0;
          if (at > 0 && _now - at < 30 * _day) out.add(Notice(id: 'w$at', kind: 'win', title: tr('أُعلنت أسماء الفائزين بالعمرة'), text: tr('افتح صفحة المسابقة لتراها.'), to: 'umrah', at: at));
        } else if (end != null && left != null && left > 0 && left <= 3) {
          out.add(Notice(id: 'u${p.ends.trim()}$left', kind: 'umrah', title: tr(left == 1 ? 'اليوم آخر يوم في مسابقة العمرة' : 'اقترب آخر يوم في مسابقة العمرة'), text: tr('شارك رابطك قبل أن تنتهي.'), to: 'umrah', at: DateTime(end.year, end.month, end.day - left + 1).millisecondsSinceEpoch));
        }
      }
    }
    out.removeWhere((n) => _gone.contains(n.id));
    out.sort((a, b) => b.at.compareTo(a.at));
    final n = out.where((x) => x.at > _seen).length;
    final same = out.length == _list.length && [for (var i = 0; i < out.length; i++) out[i].id == _list[i].id && out[i].title == _list[i].title && out[i].text == _list[i].text].every((x) => x);
    _list = out;
    if (unread.value != n) unread.value = n;
    if (!same) notifyListeners();
  }

  /// He opened the page: the mark on the bell goes.
  void look() {
    _seen = _now;
    _p?.setInt('notSeen', _seen);
    unread.value = 0;
  }

  void drop(Notice n) => _drop([n]);
  void clear(Iterable<Notice> l) => _drop(l.toList());
  void _drop(List<Notice> l) {
    _gone.addAll([for (final n in l) n.id]);
    // the last three hundred are enough: what is older is not brought any more
    final keep = _gone.toList();
    _gone = {...keep.skip(keep.length > 300 ? keep.length - 300 : 0)};
    _p?.setStringList('notGone', _gone.toList());
    build();
  }

  void undo(Notice n) {
    _gone.remove(n.id);
    _p?.setStringList('notGone', _gone.toList());
    build();
  }
}
