import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'package:flutter/services.dart';

import '../services/cloud.dart';
import '../services/lesson_cloud.dart';
import '../services/majlis_cloud.dart';
import '../services/pay.dart';
import '../services/supporters.dart' show money;
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'durar_account.dart' show durarSignIn;
import 'glass_sheet.dart';
import 'majlis.dart' show askText, dateText;
import 'majlis_circle.dart';
import 'majlis_lesson.dart';
import 'majlis_live.dart';
import 'majlis_pay.dart';
import 'page_route.dart';

/// Booking at a sheikh of «المقرأة».
///
/// Two ways: «جماعي», a seat in his circle at its own times, and «فردي», alone with him at a weekly time the
/// student picks among those the sheikh offers. A booking waits until the sheikh starts with the student:
/// the card is only kept at Stripe, and the month is charged from that start, never before.

/// «احجز»: he picks the circle or a time alone, then confirms with the way he pays.
Future<void> showBooking(BuildContext context, Sheikh s) async {
  if (!Cloud.I.signedIn) {
    await durarSignIn(context);
    if (!Cloud.I.signedIn || !context.mounted) return;
  }
  final free = s.trial > 0 && await MajlisCloud.I.trialFree();
  if (!context.mounted) return;
  final ask = await showModalBottomSheet<BookAsk>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => _BookSheet(s, free: free),
  );
  if (ask == null || !context.mounted) return;
  if (ask.trial) {
    final err = await MajlisCloud.I.book(s, solo: ask.solo, slot: ask.slot, via: 'trial');
    if (context.mounted) toast(context, err != null ? tr(err) : tr('تمّ حجز التجربة المجانية. تبدأ أيامها حين يبدأ الشيخ معك.'));
    return;
  }
  await showSubscribe(context, s, book: ask);
}

/// The booking sheet itself, for where the pages are drawn to be looked at (tool/peek).
Widget bookSheetOf(Sheikh s, {bool free = false}) => _BookSheet(s, free: free);

class _BookSheet extends StatefulWidget {
  final Sheikh s;

  /// He may take his one free trial here.
  final bool free;
  const _BookSheet(this.s, {this.free = false});
  @override
  State<_BookSheet> createState() => _BookSheetState();
}

class _BookSheetState extends State<_BookSheet> {
  /// 0 the circle, 1 alone with the sheikh.
  int _kind = 0;
  String _slot = '';
  late bool _trial = widget.free;

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final mc = MajlisCloud.I;
    final brown = brownOf(context);
    final soft = softInk(context);
    final dark = isDark(context);
    return SafeArea(
      top: false,
      child: StreamBuilder<(Set<String>, int)>(
        stream: mc.taken(s),
        builder: (context, snap) {
          final taken = snap.data?.$1 ?? const <String>{};
          final seated = snap.data?.$2 ?? 0;
          final left = (s.cap - (seated > s.used ? seated : s.used)).clamp(0, s.cap);
          final solo = _kind == 1;
          final can = solo ? _slot.isNotEmpty : left > 0;
          Widget kind(int i, IconData icon, String title, String sub, {bool off = false}) {
            final on = _kind == i;
            return Expanded(
              child: Pulse(
                low: 0.97,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: off
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          setState(() => _kind = i);
                        },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
                    decoration: BoxDecoration(
                      color: on ? brown.withValues(alpha: dark ? 0.22 : 0.10) : Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: on ? brown : Colors.transparent, width: 1.6),
                    ),
                    child: Opacity(
                      opacity: off ? 0.45 : 1,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Icon(icon, size: 20, color: on ? brown : soft),
                          const SizedBox(width: 7),
                          Expanded(child: Text(title, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: on ? brown : null))),
                          if (on) Icon(Sf.check_circle_rounded, size: 18, color: brown),
                        ]),
                        const SizedBox(height: 6),
                        Text(sub, style: TextStyle(fontSize: 12, color: soft, height: 1.6)),
                      ]),
                    ),
                  ),
                ),
              ),
            );
          }

          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.86),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SheetHeader(title: tr('الحجز عند الشيخ'), sub: s.name, onClose: () => Navigator.pop(context)),
              Flexible(
                child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 2, 16, 8), children: [
                  Row(children: [
                    kind(0, Sf.groups_rounded, tr('جماعي'), tr('مقعد في حلقة الشيخ مع طلاب آخرين')),
                    const SizedBox(width: 10),
                    kind(1, Sf.person_rounded, tr('فردي'), s.solo ? tr('أنت والشيخ وحدكما في موعد تختاره') : tr('لم يفتح الشيخ المواعيد الفردية بعد'), off: !s.solo),
                  ]),
                  const SizedBox(height: 12),
                  if (!solo)
                    SoftCard(
                      radius: 20,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Icon(Sf.groups_rounded, size: 18, color: brown),
                          const SizedBox(width: 8),
                          Text(left > 0 ? '${tr('المقاعد المتاحة')}: ${ar(left)} ${tr('من')} ${ar(s.cap)}' : tr('اكتملت مقاعد الحلقة'),
                              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: left > 0 ? null : const Color(0xFFC62828))),
                        ]),
                        if (s.times.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(tr('مواعيد الحلقة'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft)),
                          for (final t in s.times)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(children: [
                                Container(width: 5, height: 5, decoration: BoxDecoration(color: brown, shape: BoxShape.circle)),
                                const SizedBox(width: 9),
                                Expanded(child: Text(t, style: const TextStyle(fontSize: 14))),
                              ]),
                            ),
                        ],
                        if (left <= 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(tr('اضغط «أعلمني بمقعد» في صفحة الشيخ ليصلك إشعار حين يتوفّر مقعد، أو احجز موعدًا فرديًّا.'),
                                style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
                          ),
                      ]),
                    )
                  else
                    SoftCard(
                      radius: 20,
                      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                          child: Text(tr('اختر موعدك الأسبوعي مع الشيخ'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft)),
                        ),
                        for (final t in s.slots)
                          Builder(builder: (context) {
                            final gone = taken.contains(MajlisCloud.slotKey(t));
                            final on = _slot == t;
                            return InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: gone
                                  ? null
                                  : () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _slot = t);
                                    },
                              child: Container(
                                margin: const EdgeInsets.symmetric(vertical: 2),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                decoration: BoxDecoration(color: on ? brown.withValues(alpha: dark ? 0.22 : 0.10) : null, borderRadius: BorderRadius.circular(14)),
                                child: Row(children: [
                                  Icon(on ? Sf.radio_button_checked_rounded : Sf.radio_button_unchecked_rounded, size: 20, color: gone ? soft.withValues(alpha: 0.5) : (on ? brown : soft)),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(t,
                                        style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                                            color: gone ? soft.withValues(alpha: 0.6) : null,
                                            decoration: gone ? TextDecoration.lineThrough : null)),
                                  ),
                                  if (gone)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                      decoration: BoxDecoration(color: soft.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                                      child: Text(tr('محجوز'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: soft)),
                                    ),
                                ]),
                              ),
                            );
                          }),
                      ]),
                    ),
                  if (widget.free) ...[
                    const SizedBox(height: 12),
                    SoftCard(
                      radius: 20,
                      padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
                      child: SwitchListTile(
                        value: _trial,
                        onChanged: (v) => setState(() => _trial = v),
                        title: Text('${tr('تجربة مجانية')} • ${tr(trialText(s.trial))}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                        subtitle: Text(tr('مرة واحدة، لترى كيف يعمل الدرس قبل أن تشترك'), style: TextStyle(fontSize: 12.5, color: soft)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  // what it costs and when: said plainly before the card is asked for
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
                    decoration: BoxDecoration(color: brown.withValues(alpha: dark ? 0.16 : 0.08), borderRadius: BorderRadius.circular(18)),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(Sf.event_available_rounded, color: brown, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                            _trial ? tr('مجانًا وبلا بطاقة. تبدأ أيام التجربة حين يبدأ الشيخ معك، ولا يُسحب منك شيء بعدها إلا إذا اشتركت بنفسك.') :
                            '${money(solo ? mc.soloPrice : mc.priceCents)} ${tr('في الشهر')}. ${tr('لا يُسحب منك شيء عند الحجز: يبدأ السحب حين يبدأ الشيخ معك، وتلغي متى شئت.')}',
                            style: TextStyle(fontSize: 13, height: 1.7, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.82))),
                      ),
                    ]),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Opacity(
                  opacity: can ? 1 : 0.5,
                  child: SoftButton(
                    label: solo ? (_slot.isEmpty ? tr('اختر موعدًا') : tr('أكمل الحجز')) : (left > 0 ? tr('أكمل الحجز') : tr('اكتملت المقاعد')),
                    icon: Sf.event_available_rounded,
                    onTap: can ? () => Navigator.pop(context, BookAsk(solo: solo, slot: solo ? _slot : '', trial: _trial)) : null,
                  ),
                ),
              ),
            ]),
          );
        },
      ),
    );
  }
}

/// What the words of a booking's state are, for the student and for the sheikh.
String trialText(int n) => switch (n) { 1 => 'يوم واحد', 2 => 'يومان', >= 3 => '$n أيام', _ => 'بلا تجربة' };

String bookingState(Booking b) => b.trialOver ? tr('انتهت التجربة') : b.on ? tr('جارٍ') : (b.state == 'ended' ? tr('انتهى') : tr('بانتظار بدء الشيخ'));

String _how(Booking b) => b.solo ? '${tr('فردي')} • ${b.slot}' : tr('جماعي');

/// On a sheikh's page, for the student: his booking there and where it stands, and the way to withdraw
/// it before it starts. Nothing shows when he has none.
class MyBookingCard extends StatelessWidget {
  final Sheikh s;
  const MyBookingCard({super.key, required this.s});

  @override
  Widget build(BuildContext context) {
    if (s.demo || !Cloud.I.signedIn) return const SizedBox.shrink();
    final soft = softInk(context);
    return StreamBuilder<Booking?>(
      stream: MajlisCloud.I.myBooking(s),
      builder: (context, snap) {
        final b = snap.data;
        if (b == null || b.state == 'ended') return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SubCard(s: s, b: b),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (b.waiting)
                Text(b.via == 'stripe' ? tr('بطاقتك محفوظة ولم يُسحب منها شيء. يبدأ السحب حين يبدأ الشيخ معك.') : tr('يبدأ حين يبدأ الشيخ معك.'),
                    style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
              if (b.waiting)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    style: TextButton.styleFrom(foregroundColor: const Color(0xFFC62828), padding: const EdgeInsets.symmetric(horizontal: 4)),
                    onPressed: () async {
                      final sure = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text(tr('إلغاء الحجز؟')),
                          content: Text(tr('يعود موعدك أو مقعدك متاحًا لغيرك، ولم يُسحب منك شيء.')),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('تراجع'))),
                            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('ألغِ الحجز'))),
                          ],
                        ),
                      );
                      if (sure != true) return;
                      final ok = await MajlisCloud.I.cancelBooking(s);
                      if (ok && b.via == 'stripe') await Pay.I.unhold();
                      if (context.mounted) toast(context, ok ? tr('أُلغي الحجز') : tr('تعذّر الإلغاء الآن، أعد المحاولة'));
                    },
                    child: Text(tr('إلغاء الحجز'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ]),
            ),
            StudentDoors(s: s, b: b),
          ]),
        );
      },
    );
  }
}

/// For the sheikh himself and the developer: who booked with him, and the button that starts with each.
class BookingsScreen extends StatefulWidget {
  final Sheikh s;
  const BookingsScreen(this.s, {super.key});
  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  String _busy = '';
  final Set<String> _closed = {};

  Future<void> _start(Booking b) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${tr('تبدأ مع')} ${b.name.isEmpty ? tr('الطالب') : b.name}؟'),
        content: Text(b.via == 'stripe'
            ? tr('من الآن يُحسب شهره ويُسحب اشتراكه من بطاقته المحفوظة، ثم يتجدّد كل شهر حتى يلغي.')
            : b.trial
                ? '${tr('من الآن تبدأ تجربته المجانية')}: ${tr(trialText(b.trialDays))}'
                : tr('من الآن يُحسب بدء الطالب معك.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('ليس الآن'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('بدأتُ معه'))),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _busy = b.uid);
    String? err;
    if (b.via == 'stripe') err = await Pay.I.start(sheikhId: widget.s.id, uid: b.uid);
    if (err == null) {
      final ok = await MajlisCloud.I.setBooking(widget.s, b, 'on');
      if (!ok) err = 'تعذّر الحفظ، تأكد من الإنترنت';
    }
    if (!mounted) return;
    setState(() => _busy = '');
    toast(context, err != null ? tr(err) : tr(b.trial ? 'بدأت تجربة الطالب من الآن' : 'بدأ اشتراك الطالب من الآن'));
  }

  /// He begins the circle with all who booked in it, whether the number was reached or not.
  Future<void> _startAll(List<Booking> l, int seats) async {
    final s = widget.s, cards = l.where((b) => b.via == 'stripe').length;
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${tr('تبدأ الحلقة مع الجميع')} (${ar(l.length)})؟'),
        content: Text([
          if (seats < s.min) '${tr('لم يكتمل العدد بعد')}: ${ar(seats)} ${tr('من')} ${ar(s.min)}.',
          tr('من الآن يُحسب بدء كل طالب معك.'),
          if (cards > 0) '${tr('ويُسحب الاشتراك من بطاقات')} ${ar(cards)}.',
        ].join('\n')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('ليس الآن'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('ابدأ الحلقة'))),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    var n = 0;
    for (final b in l) {
      if (!mounted) return;
      setState(() => _busy = b.uid);
      String? err;
      if (b.via == 'stripe') err = await Pay.I.start(sheikhId: s.id, uid: b.uid);
      if (err == null && await MajlisCloud.I.setBooking(s, b, 'on')) n++;
    }
    if (!mounted) return;
    setState(() => _busy = '');
    toast(context, n == l.length ? tr('بدأت الحلقة مع الجميع') : '${tr('بدأتَ مع')} ${ar(n)} ${tr('من')} ${ar(l.length)}. ${tr('ومن بقي تجده في قائمة الانتظار')}');
  }

  Future<void> _other(Booking b, String state, String ask, String done) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ask),
        content: state == 'ended' && b.on && b.via == 'stripe' ? Text(tr('يتوقّف تجديد اشتراكه، فلا يُسحب منه بعد الشهر الذي دفعه.')) : null,
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('تراجع'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('نعم'))),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    // ending with one who pays by card: his renewal is stopped first, so he is not charged for a
    // month the sheikh is no longer with him
    if (state == 'ended' && b.on && b.via == 'stripe') {
      final err = await Pay.I.end(sheikhId: widget.s.id, uid: b.uid);
      if (err != null) {
        if (mounted) toast(context, tr(err));
        return;
      }
    }
    final ok = await MajlisCloud.I.setBooking(widget.s, b, state);
    if (mounted) toast(context, ok ? done : tr('تعذّر الحفظ، تأكد من الإنترنت'));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final brown = brownOf(context);
    final soft = softInk(context);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الحجوزات'))),
      body: StreamBuilder<List<Booking>>(
        stream: MajlisCloud.I.bookings(s),
        builder: (context, snap) {
          final all = snap.data ?? const <Booking>[];
          // a trial whose days are over closes by itself, so the student can subscribe
          for (final b in all) {
            if (b.trialOver && !s.demo && _closed.add(b.uid)) MajlisCloud.I.setBooking(s, b, 'ended');
          }
          final wait = [for (final b in all) if (b.waiting) b];
          final on = [for (final b in all) if (b.on) b];
          final circle = [for (final b in wait) if (!b.solo) b];
          if (s.mine) remindSlots([for (final b in on) if (b.solo) (b.slot, b.name)]);
          Widget pill(String t, Color c) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(color: c.withValues(alpha: isDark(context) ? 0.22 : 0.11), borderRadius: BorderRadius.circular(10)),
                child: Text(t, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: c)),
              );
          Widget card(Booking b) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SoftCard(
                  radius: 20,
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(child: Text(b.name.isEmpty ? tr('طالب') : b.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                      pill(b.solo ? tr('فردي') : tr('جماعي'), brown),
                      const SizedBox(width: 6),
                      pill(b.trial ? tr(b.trialOver ? 'انتهت التجربة' : 'تجربة مجانية') : b.via == 'stripe' ? tr('بطاقة') : (b.via == 'invite' ? tr('دعوة') : tr('الكريمي')), soft),
                    ]),
                    if (b.solo && b.slot.isNotEmpty)
                      Padding(padding: const EdgeInsets.only(top: 4), child: Text(b.slot, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                          b.on
                              ? '${tr('بدأ في')} ${dateText(b.startAt)}${b.amt > 0 ? ' • ${money(b.amt)} ${tr('في الشهر')}' : ''}'
                              : '${tr('حجز في')} ${dateText(b.at)}${b.amt > 0 ? ' • ${money(b.amt)} ${tr('في الشهر')}' : ''}',
                          style: TextStyle(fontSize: 12.5, color: soft)),
                    ),
                    const SizedBox(height: 8),
                    if (b.waiting)
                      Row(children: [
                        Expanded(
                          child: SoftButton(
                            label: _busy == b.uid ? tr('جارٍ البدء…') : tr('بدأتُ معه'),
                            icon: Sf.play_arrow_rounded,
                            height: 44,
                            onTap: _busy.isEmpty ? () => _start(b) : null,
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          style: TextButton.styleFrom(foregroundColor: const Color(0xFFC62828)),
                          onPressed: _busy.isEmpty ? () => _other(b, 'no', tr('ترفض هذا الحجز؟'), tr('رُفض الحجز وعاد الموعد متاحًا')) : null,
                          child: Text(tr('رفض'), style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ])
                    else
                      Row(children: [
                        Expanded(
                          child: SoftButton(
                              label: tr('ملف الطالب والتسميع'),
                              icon: Sf.menu_book_rounded,
                              height: 44,
                              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudentFileScreen(s: s, b: b, sheikh: true)))),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () => _other(b, 'ended', tr('أنهيتَ مع هذا الطالب؟'), tr('أُغلق الحجز وعاد الموعد متاحًا')),
                          child: Text(tr('أنهيتُ معه'), style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ]),
                  ]),
                ),
              );
          Widget head(String t, int n) => Padding(
                padding: const EdgeInsets.fromLTRB(6, 14, 6, 8),
                child: Row(children: [
                  Text(tr(t), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 8),
                  pill(ar(n), brown),
                ]),
              );
          return ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 8, 16, 40)), children: [
            SoftCard(
              tint: brown,
              radius: 22,
              child: Text(tr('من حجز عندك يظهر هنا. اضغط «بدأتُ معه» حين تبدأ فعلًا مع الطالب: من تلك اللحظة يُحسب شهره ويُسحب اشتراكه، لا قبلها.'),
                  style: TextStyle(fontSize: 13.5, height: 1.75, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.85))),
            ),
            if (snap.hasError)
              Padding(padding: const EdgeInsets.all(24), child: Text(tr('تعذّر فتح الحجوزات، تأكد من الإنترنت.'), textAlign: TextAlign.center, style: TextStyle(color: soft)))
            else if (!snap.hasData)
              const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()))
            else ...[
              if (!s.demo) RoomDoor(s: s, name: s.name, sheikh: true),
              QueueCard(s),
              const SizedBox(height: 10),
              SoftButton(
                label: tr('خطة الأسبوع لجميع الطلاب'),
                icon: Sf.edit_rounded,
                soft: true,
                height: 46,
                onTap: () async {
                  final v = await askText(context, 'خطة الأسبوع لجميع الطلاب', initial: '${s.d['plan'] ?? ''}', lines: 6);
                  if (v == null) return;
                  final ok = await LessonCloud.I.setPlanAll(s, v.trim());
                  if (context.mounted) toast(context, tr(ok ? 'حُفظت الخطة' : 'تعذّر الحفظ، تأكد من الإنترنت'));
                },
              ),
              CircleStart(
                key: const ValueKey('circle'),
                s: s,
                below: circle.length < 2
                    ? null
                    : SoftButton(label: tr(_busy.isEmpty ? 'ابدأ الحلقة مع الجميع' : 'جارٍ البدء…'), icon: Sf.play_arrow_rounded, height: 46, onTap: _busy.isEmpty ? () => _startAll(circle, circle.length + on.where((b) => !b.solo).length) : null),
              ),
              head('بانتظار أن تبدأ معهم', wait.length),
              if (wait.isEmpty) Padding(padding: const EdgeInsets.all(14), child: Text(tr('لا حجوزات جديدة.'), textAlign: TextAlign.center, style: TextStyle(color: soft, fontSize: 13.5))),
              for (final b in wait) card(b),
              head('طلابك الآن', on.length),
              if (on.isEmpty) Padding(padding: const EdgeInsets.all(14), child: Text(tr('لم تبدأ مع أحد بعد.'), textAlign: TextAlign.center, style: TextStyle(color: soft, fontSize: 13.5))),
              for (final b in on) card(b),
            ],
          ]);
        },
      ),
    );
  }
}

/// The door to [BookingsScreen] on the sheikh's own page, with how many wait for him.
class BookingsDoor extends StatelessWidget {
  final Sheikh s;
  const BookingsDoor({super.key, required this.s});
  @override
  Widget build(BuildContext context) => StreamBuilder<List<Booking>>(
        stream: MajlisCloud.I.bookings(s),
        builder: (context, snap) {
          final n = (snap.data ?? const <Booking>[]).where((b) => b.waiting).length;
          return SoftButton(
            label: n > 0 ? '${tr('الحجوزات')} • ${ar(n)} ${tr('بانتظارك')}' : tr('الحجوزات'),
            icon: Sf.event_available_rounded,
            soft: n == 0,
            height: 48,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BookingsScreen(s))),
          );
        },
      );
}
