import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart' show DocumentSnapshot;
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;

import 'package:flutter/services.dart';

import '../services/readers.dart';
import '../services/readers_book.dart';
import '../services/settings.dart';
import '../services/tr.dart';
import '../services/use_time.dart';
import 'browse_kit.dart' show SoftCard, brownOf, softInk;
import 'common.dart';
import 'durar_forum.dart' show DmScreen;
import 'fresh_line.dart';
import 'glass_sheet.dart';
import 'page_route.dart';

String _num(int n) => n < 0 ? '—' : ar(n);
String _mins(int m) => m < 0 ? '—' : m < 60 ? '${ar(m)} د' : '${ar(m ~/ 60)} س${m % 60 == 0 ? '' : ' ${ar(m % 60)} د'}';

String _when(int ms) {
  final d = DateTime.now().millisecondsSinceEpoch - ms;
  // his phone wrote an hour that has not come
  if (d < -600000) return tr('ساعة هاتفه متقدمة');
  if (d < 120000) return 'الآن';
  if (d < 3600000) return 'قبل ${ar(d ~/ 60000)} د';
  if (d < 86400000) return 'قبل ${ar(d ~/ 3600000)} س';
  return 'قبل ${ar(d ~/ 86400000)} ي';
}

String _dayName(int day) {
  final t = DateTime.fromMillisecondsSinceEpoch(day * 86400000 + 7200000, isUtc: true);
  return '${ar(t.day)}/${ar(t.month)}';
}

/// The green of those who came by the developer's own link: seen by him alone.
const Color kGuestGreen = Color(0xFF2FA85A);

/// So many days, as it is said in Arabic.
String _daysAr(int n) => n == 1 ? 'يوم' : n == 2 ? 'يومان' : n <= 10 ? '${ar(n)} أيام' : '${ar(n)} يومًا';
String _agoDays(int n) => n <= 0 ? 'اليوم' : n == 1 ? 'أمس' : n == 2 ? 'قبل يومين' : 'قبل ${_daysAr(n)}';

String readerName(ReaderUse r) => r.name.isNotEmpty ? r.name : '${tr('قارئ')} ${ar(r.no)}';

/// «من رابطك»: the little green word beside such a one.
class GuestTag extends StatelessWidget {
  /// The mark of the link he came by: a named link shows its name.
  final String mark;
  const GuestTag(this.mark, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
        decoration: BoxDecoration(color: kGuestGreen.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(10)),
        child: Text(DevLinks.I.nameOf(mark).isEmpty ? tr('من رابطك') : DevLinks.I.nameOf(mark),
            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, height: 1.6, fontWeight: FontWeight.w800, color: kGuestGreen)),
      );
}

/// One reader in a list: his name, what he read, when he began, his days and how they follow one another.
class ReaderRow extends StatelessWidget {
  final ReaderUse r;

  /// A day being looked at: his minutes of that day stand in place of all he has read.
  final int? on;
  const ReaderRow(this.r, {super.key, this.on});

  Widget _pill(String t, Color c, bool dark) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(color: c.withValues(alpha: dark ? 0.24 : 0.12), borderRadius: BorderRadius.circular(11)),
        child: Text(t, style: TextStyle(fontSize: 11.5, height: 1.6, fontWeight: FontWeight.w700, color: dark ? Color.lerp(c, Colors.white, 0.45) : c)),
      );

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context), dark = isDark(context);
    final day = arenaDay();
    final mine = DevGuests.I.of(r);
    final (ago, more) = r.began(day);
    final run = r.streak(day);
    final off = r.last > 0 ? day - r.last : 0;
    final that = on == null ? [r.read, r.listen, r.recite] : (r.lately[on] ?? const [0, 0, 0]);
    return InkWell(
      onTap: () => openReader(context, r),
      child: Container(
        color: mine ? kGuestGreen.withValues(alpha: dark ? 0.12 : 0.07) : null,
        padding: const EdgeInsets.fromLTRB(16, 10, 14, 11),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Row(children: [
                Flexible(
                    child: Text(readerName(r),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.5, color: mine ? kGuestGreen : null))),
                if (mine) ...[const SizedBox(width: 8), Flexible(child: GuestTag(DevGuests.I.via(r)))],
              ]),
            ),
            const SizedBox(width: 8),
            Text(_when(r.at), style: TextStyle(fontSize: 12, color: soft)),
          ]),
          Text('${tr('قراءة')} ${_mins(that[0])} • ${tr('استماع')} ${_mins(that[1])} • ${tr('تسميع')} ${ar(that[2])}',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, height: 1.6, color: soft)),
          const SizedBox(height: 5),
          Wrap(spacing: 6, runSpacing: 5, children: [
            _pill('${tr('بدأ')} ${_agoDays(ago)}${more ? ' ${tr('أو أكثر')}' : ''}', const Color(0xFF2F6C8A), dark),
            _pill('${tr('فتحه')} ${r.days == 1 ? 'يومًا واحدًا' : r.days == 2 ? 'يومين' : _daysAr(r.days)}', const Color(0xFF82602E), dark),
            if (run > 1) _pill('${tr('متتابعة')} ${run >= 14 ? '${ar(14)}+' : _daysAr(run)}', const Color(0xFFC26A12), dark),
            // which version he has: green where it is the latest that is out
            if (r.ver.isNotEmpty) _pill('${tr('النسخة')} ${r.ver}', r.ver == ReadersBook.I.newest ? kGuestGreen : const Color(0xFF6B6F76), dark),
            if (off > 1) _pill('${tr('غاب')} ${off == 2 ? 'يومين' : _daysAr(off)}', const Color(0xFFC0453A), dark),
          ]),
        ]),
      ),
    );
  }
}

/// «القرّاء» in the developer's box: how many use the app each day, those with an account and those without,
/// what they read and heard, and each of them with his own days.
class ReadersScreen extends StatefulWidget {
  const ReadersScreen({super.key});
  @override
  State<ReadersScreen> createState() => _ReadersScreenState();
}

class _ReadersScreenState extends State<ReadersScreen> {
  ReadersSum? _s;
  final _l = <ReaderUse>[];
  bool _busy = true, _more = true, _bad = false, _got = false;
  int _tab = 0;

  /// The day being looked at; null is today, the page as it opens.
  int? _pick;
  DayUse? _day;
  final _dl = <ReaderUse>[];
  DocumentSnapshot<Map<String, dynamic>>? _dAfter;
  bool _dBusy = false, _dBad = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _go(int day) async {
    final today = arenaDay();
    day = day.clamp(DayUse.first(today), today);
    if (day == (_pick ?? today)) return;
    HapticFeedback.selectionClick();
    if (day == today) return setState(() => _pick = null);
    setState(() {
      _pick = day;
      if (_tab == 1) _tab = 0;
      _day = DayUse.kept[day];
      _dl.clear();
      _dAfter = null;
      _dBusy = true;
      _dBad = false;
    });
    final near = day >= today - DayUse.window;
    final a = DayUse.of(day).then<DayUse?>((v) => v).catchError((Object _) => null);
    final b = near ? DayUse.readers(day).then<(List<ReaderUse>, DocumentSnapshot<Map<String, dynamic>>?)?>((v) => v).catchError((Object _) => null) : null;
    final u = await a, l = await b;
    // he has gone on to another day meanwhile
    if (!mounted || _pick != day) return;
    setState(() {
      _day = u ?? _day;
      if (l != null) {
        _dl.addAll(l.$1);
        _dAfter = l.$2;
      }
      _dBad = near && (u == null || l == null);
      _dBusy = false;
    });
  }

  Future<void> _dNext() async {
    final day = _pick, after = _dAfter;
    if (_dBusy || day == null || after == null) return;
    setState(() => _dBusy = true);
    try {
      final l = await DayUse.readers(day, after: after);
      if (!mounted || _pick != day) return;
      _dl.addAll(l.$1);
      _dAfter = l.$2;
    } catch (_) {}
    if (mounted) setState(() => _dBusy = false);
  }

  Future<void> _calendar() async {
    DateTime d(int day) => DateTime(1970, 1, 1 + day);
    final today = arenaDay();
    final v = await showDatePicker(context: context, initialDate: d(_pick ?? today), firstDate: d(DayUse.first(today)), lastDate: d(today));
    if (v != null && mounted) _go((DateTime.utc(v.year, v.month, v.day).millisecondsSinceEpoch) ~/ 86400000);
  }

  /// The day at the head of the page: a day back, a day on, and the calendar under its name.
  Widget _dayBar(int today) {
    const week = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    final day = _pick ?? today;
    final t = DateTime.fromMillisecondsSinceEpoch(day * 86400000, isUtc: true);
    Widget arrow(IconData i, String tip, int to, bool on) => IconButton(
        tooltip: tr(tip), icon: Icon(i, size: 22, color: on ? null : softInk(context).withValues(alpha: 0.35)), onPressed: on ? () => _go(to) : null);
    return SoftCard(
      radius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(children: [
        // the days go from right to left, as the bars under them
        arrow(Sf.chevron_left_rounded, 'اليوم السابق', day - 1, day > DayUse.first(today)),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _calendar,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Sf.calendar_month_rounded, size: 18, color: brownOf(context)),
                  const SizedBox(width: 7),
                  Flexible(
                      child: Text('${tr(week[t.weekday - 1])} ${ar(t.day)}/${ar(t.month)}/${ar(t.year)}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, height: 1.4, fontWeight: FontWeight.w800))),
                ]),
                Text(_agoDays(today - day), style: TextStyle(fontSize: 12, height: 1.4, fontWeight: FontWeight.w600, color: softInk(context))),
              ]),
            ),
          ),
        ),
        arrow(Sf.chevron_right_rounded, 'اليوم التالي', day + 1, day < today),
      ]),
    );
  }

  /// The numbers of a day that has passed, each with those of the day before it where they are known.
  List<Widget> _dayTiles(int day) {
    final u = _day ?? const DayUse(), b = DayUse.kept[day - 1] ?? const DayUse();
    String n(int v) => v < 0 ? '—' : ar(v);
    String? was(String v) => v == '—' ? null : '${tr('قبله بيوم')} $v';
    return [
      _row3([
        _tile(n(u.count), 'استعملوه', sub: was(n(b.count))),
        _tile(n(u.fresh), 'جدد', sub: tr('أول يوم لهم')),
        _tile(u.count < 0 || u.fresh < 0 ? '—' : ar(math.max(0, u.count - u.fresh)), 'قدامى عادوا', sub: tr('كان عندهم قبله')),
      ]),
      const SizedBox(height: 10),
      _row3([
        _tile(n(u.left), 'لم يفتحوه بعد هذا اليوم', sub: tr('إلى الآن')),
      ]),
      const SizedBox(height: 10),
      _row3([
        _tile(_mins(u.read), 'قراءة', sub: was(_mins(b.read))),
        _tile(_mins(u.listen), 'استماع', sub: was(_mins(b.listen))),
        _tile(n(u.recite), 'تسميع', sub: was(n(b.recite))),
      ]),
      const SizedBox(height: 10),
    ];
  }

  Widget _bars(int today, List<int> days) => SoftCard(
        radius: 22,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('من استعمله في كل يوم'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          UseBars([for (final (i, n) in days.indexed) (today - days.length + 1 + i, math.max(0, n))], sel: _pick ?? today, onTap: _go),
        ]),
      );

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _bad = false;
    });
    // the numbers and the names are brought apart, so one that fails does not hide the other
    ReadersBook.I.load().ignore();
    // today's last numbers stand until the new ones come
    if (_s == null) {
      final k = await ReadersSum.kept();
      if (!mounted) return;
      if (k != null && _s == null) setState(() => _s = k);
    }
    await DayUse.load();
    final a = ReadersSum.read().then<ReadersSum?>((v) => v).catchError((Object _) => null);
    await DevGuests.I.load();
    final b = ReadersSum.page().then<List<ReaderUse>?>((v) => v).catchError((Object _) => null);
    final s = await a, l = await b;
    if (!mounted) return;
    if (s != null) _s = s;
    if (l != null) {
      _l
        ..clear()
        ..addAll(l);
      _more = _l.length >= 40;
      _got = true;
    }
    _bad = s == null || l == null;
    setState(() => _busy = false);
    if (s != null) {
      // the past days are put by on this phone, quietly, before the server can no longer tell them
      await DayUse.counts(s.days, arenaDay());
      if (mounted) setState(() {});
      DayUse.fill().ignore();
    }
  }

  Future<void> _next() async {
    if (_busy || _l.isEmpty) return;
    setState(() => _busy = true);
    try {
      final n = await ReadersSum.page(after: _l.last);
      _l.addAll(n);
      _more = n.length >= 40;
    } catch (_) {}
    if (mounted) setState(() => _busy = false);
  }

  Widget _tile(String num, String label, {String? sub, VoidCallback? onTap}) => SoftCard(
        radius: 22,
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(10, 13, 10, 11),
        child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(num, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, height: 1.25))),
          Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: softInk(context))),
          if (sub != null) Text(sub, maxLines: 1, style: TextStyle(fontSize: 11, color: softInk(context))),
        ]),
      );

  Widget _row3(List<Widget> l) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, w) in l.indexed) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: w)],
        ]),
      );

  void _who(String title, List<ReaderUse> l) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReaderListScreen(title: title, list: l)));

  /// What is counted from the papers themselves, at the head of the page: who has the app now, who is new to it
  /// today and who came back to it; then the versions in people's hands. Each number opens those behind it.
  List<Widget> _book(ReadersSum s, int day) {
    final b = ReadersBook.I;
    final soft = softInk(context);
    if (!b.ready) {
      return [
        SoftCard(
          radius: 22,
          child: b.failed
              ? Text(tr('تعذّر إحضار تفاصيل القرّاء. تأكد من الإنترنت ثم اضغط «تحديث».'), textAlign: TextAlign.center, style: TextStyle(height: 1.7, color: soft))
              : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4)),
                  const SizedBox(width: 12),
                  Text(tr('يُحضر تفاصيل القرّاء…'), style: TextStyle(color: soft, fontWeight: FontWeight.w600)),
                ]),
        ),
        const SizedBox(height: 10),
      ];
    }
    final have = b.having(day), fresh = b.fresh(day), back = b.back(day);
    return [
      SoftCard(
        radius: 24,
        tint: brownOf(context),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 15),
        onTap: () => _who('التطبيق في هواتفهم', have),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('التطبيق في هواتفهم'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.5)),
              Text(tr('نزّلوه وفتحوه في آخر 30 يومًا'), style: TextStyle(fontSize: 12.5, height: 1.6, color: soft)),
            ]),
          ),
          Text(ar(have.length), style: const TextStyle(fontSize: 31, fontWeight: FontWeight.w800, height: 1.2)),
          const SizedBox(width: 6),
          FwdIcon(size: 18, color: soft),
        ]),
      ),
      const SizedBox(height: 10),
      _row3([
        _tile(ar(fresh.length), 'جدد اليوم', sub: tr('أول يوم لهم'), onTap: () => _who('جدد اليوم', fresh)),
        _tile(ar(back.length), 'قدامى عادوا اليوم', sub: tr('كان عندهم قبله'), onTap: () => _who('قدامى عادوا اليوم', back)),
      ]),
      const SizedBox(height: 10),
    ];
  }

  Widget _versions() {
    final l = ReadersBook.I.versions();
    final last = ReadersBook.latest(l);
    if (last == null) return const SizedBox.shrink();
    final soft = softInk(context);
    final all = l.fold<int>(0, (n, v) => n + v.who.length);
    final most = l.fold<int>(1, (n, v) => math.max(n, v.who.length));
    final moved = ReadersBook.moved(last);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _row3([
        _tile(ar(last.who.length), 'معهم آخر نسخة', sub: '${last.ver} • ${ar((last.who.length * 100 / math.max(1, all)).round())}%', onTap: () => _who('${tr('آخر نسخة')} ${last.ver}', last.who)),
        _tile(ar(moved.length), 'حدّثوا إليها', sub: tr('كانت معهم نسخة قبلها'), onTap: () => _who('حدّثوا إلى آخر نسخة', moved)),
        _tile(ar(math.max(0, all - last.who.length)), 'على غيرها', sub: tr('لم يحدّثوا بعد'),
            onTap: () => _who('على نسخ أخرى', [for (final r in ReadersBook.I.all) if (r.ver != last.ver) r])),
      ]),
      const SizedBox(height: 10),
      SoftCard(
        radius: 22,
        padding: const EdgeInsets.fromLTRB(0, 14, 0, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(tr('النسخ في أيدي الناس'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800))),
          const SizedBox(height: 6),
          for (final v in _allVers ? l : l.take(6))
            InkWell(
              onTap: () => _who(v.ver.isEmpty ? 'نسخة غير معروفة' : '${tr('النسخة')} ${v.ver}', v.who),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 9, 12, 9),
                child: Row(children: [
                  SizedBox(
                      width: 96,
                      child: Text(v.ver.isEmpty ? tr('غير معروفة') : v.ver, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: v == last ? kGuestGreen : null))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(value: v.who.length / most, minHeight: 9, color: v == last ? kGuestGreen : brownOf(context).withValues(alpha: 0.75), backgroundColor: brownOf(context).withValues(alpha: 0.10)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(width: 84, child: Text(countAr(v.who.length, 'شخص', 'شخصان', 'أشخاص', 'شخصًا'), maxLines: 1, textAlign: TextAlign.end, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: soft))),
                  FwdIcon(size: 16, color: soft.withValues(alpha: 0.7)),
                ]),
              ),
            ),
          if (l.length > 6)
            TextButton(
              onPressed: () => setState(() => _allVers = !_allVers),
              child: Text(tr(_allVers ? 'أقل' : 'كل النسخ'), style: TextStyle(fontWeight: FontWeight.w800, color: brownOf(context))),
            ),
        ]),
      ),
      const SizedBox(height: 10),
    ]);
  }

  bool _allVers = false;

  /// The page of a day that has passed: its numbers, the bars, and those who used the app on it.
  List<Widget> _dayView(ReadersSum s, int today, Color soft) {
    final on = _pick!;
    final near = on >= today - DayUse.window;
    final list = [for (final r in _dl) if (_tab == 0 || (_tab == 2 ? r.uid.isNotEmpty : r.uid.isEmpty)) r];
    Widget say(String t) => Padding(padding: const EdgeInsets.all(26), child: Text(tr(t), textAlign: TextAlign.center, style: TextStyle(height: 1.8, color: soft)));
    return [
      ..._dayTiles(on),
      _bars(today, s.days),
      const SizedBox(height: 14),
      if (!near)
        say('أسماء القرّاء تُعرف لآخر 14 يومًا وحدها، وما قبلها تبقى أرقامه المحفوظة في هاتفك.')
      else ...[
        Seg<int>(values: const [0, 2, 3], selected: _tab, label: (i) => const ['الكل', '', 'بحساب', 'بلا حساب'][i], onChanged: (i) => setState(() => _tab = i)),
        const SizedBox(height: 12),
        if (list.isNotEmpty)
          SoftCard(
            radius: 24,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              for (final (i, r) in list.indexed) ...[
                if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.07)),
                ReaderRow(r, on: on),
              ],
            ]),
          )
        else if (_dBusy)
          const Padding(padding: EdgeInsets.all(34), child: Center(child: CircularProgressIndicator()))
        else
          say(_dBad ? 'تعذّر إحضار أرقام هذا اليوم. تأكد من الإنترنت ثم أعد المحاولة.' : 'لا أحد هنا في هذا اليوم.'),
        if (_dAfter != null) Padding(padding: const EdgeInsets.only(top: 12), child: SoftButton(label: tr(_dBusy ? 'لحظة…' : 'المزيد'), soft: true, height: 44, onTap: _dBusy ? null : _dNext)),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final s = _s;
    final day = arenaDay();
    final list = [for (final r in _l) if (_tab == 0 || (_tab == 1 ? r.last == day : (_tab == 2 ? r.uid.isNotEmpty : r.uid.isEmpty))) r];
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('القرّاء')), actions: [IconButton(tooltip: tr('تحديث'), icon: const Icon(Sf.refresh_rounded), onPressed: _busy ? null : _load)]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
        if (s != null) ...[
          _dayBar(day),
          const SizedBox(height: 10),
          ListenableBuilder(
              listenable: ReadersBook.I,
              builder: (context, _) {
                final b = ReadersBook.I;
                // where the readers' own papers did not come, what is counted from them is of an older hour
                final old = b.failed && b.ready && b.at > 0 && b.at < s.at;
                return FreshLine(old ? b.at : s.at, part: _bad || s.part || b.failed, busy: _busy || b.busy);
              }),
        ],
        if (s != null && _pick != null) ..._dayView(s, day, soft),
        if (s != null && _pick == null) ...[
          ListenableBuilder(listenable: ReadersBook.I, builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _book(s, day))),
          _row3([
            _tile(_num(s.today), 'استعملوه اليوم', sub: '${tr('أمس')} ${_num(s.yesterday)}'),
            _tile(_num(s.known), 'منهم بحساب', sub: '${tr('بلا تسجيل')} ${s.today < 0 || s.known < 0 ? '—' : ar(math.max(0, s.today - s.known))}'),
            _tile(_num(s.all), 'كل القرّاء'),
          ]),
          const SizedBox(height: 10),
          // the copies that have opened the app, the iPhone's apart from Android's
          _row3([
            _tile(s.ios < 0 ? '—' : ar(s.ios), 'على الآيفون', sub: tr('نسخة فتحت التطبيق')),
            _tile(s.android < 0 ? '—' : ar(s.android), 'على أندرويد', sub: tr('نسخة فتحت التطبيق')),
          ]),
          const SizedBox(height: 10),
          // who stayed and who went: by the last day each copy of the app was opened
          _row3([
            _tile(s.gone30 < 0 || s.all < 0 ? '—' : ar(math.max(0, s.all - s.gone30)), 'نشطون', sub: tr('في آخر 30 يومًا')),
            _tile(s.gone7 < 0 ? '—' : ar(s.gone7), 'غابوا أسبوعًا', sub: tr('7 أيام أو أكثر')),
            _tile(s.gone30 < 0 ? '—' : ar(s.gone30), 'غابوا شهرًا', sub: tr('30 يومًا أو أكثر')),
          ]),
          const SizedBox(height: 10),
          _row3([
            _tile(_mins(s.now[0]), 'قراءة اليوم', sub: '${tr('أمس')} ${_mins(s.before[0])}'),
            _tile(_mins(s.now[1]), 'استماع اليوم', sub: '${tr('أمس')} ${_mins(s.before[1])}'),
            _tile(s.now[2] < 0 ? '—' : ar(s.now[2]), 'تسميع اليوم', sub: '${tr('أمس')} ${s.before[2] < 0 ? '—' : ar(s.before[2])}'),
          ]),
          const SizedBox(height: 10),
          ListenableBuilder(listenable: ReadersBook.I, builder: (context, _) => ReadersBook.I.ready ? _versions() : const SizedBox.shrink()),
          _bars(day, s.days),
          const SizedBox(height: 14),
        ],
        if (_bad)
          Padding(padding: const EdgeInsets.all(24), child: Text(tr('تعذّر إحضار الأرقام. تأكد من الإنترنت، ومن نشر قاعدة «القرّاء» في Firebase.'), textAlign: TextAlign.center, style: TextStyle(height: 1.8, color: soft))),
        if (_got && _pick == null) ...[
          Seg<int>(values: const [0, 1, 2, 3], selected: _tab, label: (i) => const ['الكل', 'اليوم', 'بحساب', 'بلا حساب'][i], onChanged: (i) => setState(() => _tab = i)),
          const SizedBox(height: 12),
          if (list.isNotEmpty)
            SoftCard(
              radius: 24,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                for (final (i, r) in list.indexed) ...[
                  if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.07)),
                  ReaderRow(r),
                ],
              ]),
            )
          else if (!_busy)
            Padding(padding: const EdgeInsets.all(30), child: Text(tr('لا أحد هنا بعد.'), textAlign: TextAlign.center, style: TextStyle(color: soft))),
          if (_more) Padding(padding: const EdgeInsets.only(top: 12), child: SoftButton(label: tr(_busy ? 'لحظة…' : 'المزيد'), soft: true, height: 44, onTap: _busy ? null : _next)),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 0),
            child: Text(tr('من لا حساب له يظهر برقم. لا يصل إليك ما قرأه أحد ولا مكانه، بل المدة والعدد وحدهما. ومن حذف التطبيق ثم أعاده يُعدّ قارئًا جديدًا إلا أن يدخل بحسابه.'), style: TextStyle(fontSize: 12, height: 1.7, color: soft)),
          ),
        ],
        if (_busy && s == null && !_got) const Padding(padding: EdgeInsets.all(50), child: Center(child: CircularProgressIndicator())),
      ]),
    );
  }
}

/// One reader opened: his fourteen days and all that is known of him.
Future<void> openReader(BuildContext context, ReaderUse r) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (c) {
          final day = arenaDay();
          Widget line(String a, String b) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(a), style: TextStyle(fontSize: 14, color: softInk(c))),
                  const SizedBox(width: 14),
                  Expanded(child: Text(b, textAlign: TextAlign.end, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700))),
                ]),
              );
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(readerName(r), textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                Text(tr('دقائق القراءة والاستماع في 14 يومًا'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: softInk(c))),
                const SizedBox(height: 10),
                UseBars([for (var d = day - 13; d <= day; d++) (d, (r.lately[d]?[0] ?? 0) + (r.lately[d]?[1] ?? 0))]),
                const SizedBox(height: 10),
                line('قراءة', _mins(r.read)),
                line('استماع', _mins(r.listen)),
                line('تسميع', ar(r.recite)),
                if (DevGuests.I.of(r)) line('جاء من', DevLinks.I.nameOf(DevGuests.I.via(r)).isEmpty ? tr('رابطك أنت') : DevLinks.I.nameOf(DevGuests.I.via(r))),
                line('أيام الاستعمال', ar(r.days)),
                line('الأيام المتتابعة', r.streak(day) >= 14 ? '${ar(14)}+' : ar(r.streak(day))),
                line('أول يوم', _dayName(r.first)),
                line('آخر دخول', _when(r.at)),
                if (r.phone.isNotEmpty) line('الهاتف', r.phone),
                if (r.ver.isNotEmpty) line('الإصدار', r.ver),
                if (r.uid.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SoftButton(
                      label: tr('راسله'),
                      icon: Sf.send_rounded,
                      onTap: () {
                        Navigator.pop(c);
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => DmScreen(who: r.uid, name: readerName(r))));
                      }),
                ],
              ]),
            ),
          );
        },
      );

/// Those behind one of the numbers of «القرّاء», the last seen first, each opening his own days.
class ReaderListScreen extends StatelessWidget {
  final String title;
  final List<ReaderUse> list;
  const ReaderListScreen({super.key, required this.title, required this.list});

  @override
  Widget build(BuildContext context) {
    final ios = list.where((r) => r.os == 'ios').length;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr(title))),
      body: ListView.builder(
        padding: barPad(context, const EdgeInsets.fromLTRB(16, 8, 16, 40)),
        itemCount: list.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
              child: Text(
                  list.isEmpty
                      ? tr('لا أحد هنا الآن.')
                      : '${countAr(list.length, 'شخص', 'شخصان', 'أشخاص', 'شخصًا')}${ios > 0 ? ' • ${tr('منهم على الآيفون')} ${ar(ios)}' : ''}',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: softInk(context))),
            );
          }
          // one long white pane, drawn row by row as it comes into sight
          final first = i == 1, end = i == list.length;
          return Material(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(first ? 24 : 0), bottom: Radius.circular(end ? 24 : 0)),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              if (!first) Divider(height: 1, indent: 16, endIndent: 16, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.07)),
              ReaderRow(list[i - 1]),
            ]),
          );
        },
      ),
    );
  }
}

/// Fourteen days as bars, each with its number over it and its date under it.
class UseBars extends StatelessWidget {
  final List<(int, int)> days;

  /// The day that stands out (the last one when none is given), and what a touch on a bar does.
  final int? sel;
  final ValueChanged<int>? onTap;
  const UseBars(this.days, {super.key, this.sel, this.onTap});
  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final top = days.fold<int>(1, (a, d) => math.max(a, d.$2));
    return SizedBox(
      height: 122,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final (i, d) in days.indexed)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap == null ? null : () => onTap!(d.$1),
              child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text(d.$2 == 0 ? ' ' : ar(d.$2), style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: soft))),
                const SizedBox(height: 2),
                Container(
                  height: 4 + 80 * d.$2 / top,
                  decoration: BoxDecoration(color: brownOf(context).withValues(alpha: (sel == null ? i == days.length - 1 : d.$1 == sel) ? 1 : 0.35), borderRadius: BorderRadius.circular(6)),
                ),
                const SizedBox(height: 4),
                SizedBox(height: 14, child: i.isOdd ? FittedBox(fit: BoxFit.scaleDown, child: Text(_dayName(d.$1), style: TextStyle(fontSize: 9.5, color: soft))) : null),
              ]),
              ),
            ),
          ),
      ]),
    );
  }
}
