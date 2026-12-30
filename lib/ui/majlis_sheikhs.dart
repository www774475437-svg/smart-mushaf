import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'dart:math' as math;

import 'package:flutter/services.dart';
import '../services/share.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/cloud.dart';
import '../services/majlis_cloud.dart';
import '../services/majlis_store.dart';
import '../services/pay.dart';
import '../services/supporters.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'durar_account.dart' show durarSignIn;
import 'glass_sheet.dart';
import 'majlis_book.dart';
import 'majlis_circle.dart';
import 'majlis_family.dart';
import 'majlis_codes.dart';
import 'majlis_pay.dart';
import 'page_route.dart';

/// The marks a sheikh may take for his page (no picture of a person: a mark of the Quran and its people).
const Map<String, IconData> kSheikhIcons = {
  'mosque': Sf.mosque_rounded,
  'book': Sf.menu_book_rounded,
  'quran': Sf.auto_stories_rounded,
  'library': Sf.local_library_rounded,
  'school': Sf.school_rounded,
  'award': Sf.workspace_premium_rounded,
  'verified': Sf.verified_rounded,
  'mic': Sf.mic_rounded,
};

const _ink = Color(0xFF1F1B14);

/// The sheikh's mark, drawn quietly: a flat round wash of the app's brown with the mark in the brown itself,
/// no gradient, no shine and no shadow. On the dark card of his own page ([onDark]) it is a thin ring of
/// pale gold with the mark in the same gold.
class SheikhMark extends StatelessWidget {
  final Sheikh s;
  final double size;
  final bool onDark;
  const SheikhMark(this.s, {super.key, this.size = 48, this.onDark = false});
  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final dark = isDark(context);
    const gold = Color(0xFFE9CF8E);
    final ink = onDark ? gold : brown;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: onDark ? Colors.white.withValues(alpha: 0.07) : brown.withValues(alpha: dark ? 0.22 : 0.10),
        border: Border.all(color: onDark ? gold.withValues(alpha: 0.45) : brown.withValues(alpha: dark ? 0.34 : 0.20), width: onDark ? 1.2 : 1),
      ),
      child: Icon(kSheikhIcons[s.icon] ?? Sf.mosque_rounded, color: ink, size: size * 0.46),
    );
  }
}

class StarsRow extends StatelessWidget {
  final double value;
  final int count;
  final Color color;
  final double size;
  const StarsRow(this.value, this.count, {super.key, this.color = kGold, this.size = 14});
  @override
  Widget build(BuildContext context) {
    if (count == 0) {
      return Text(tr('لا تقييمات بعد'), style: TextStyle(fontSize: size - 1.5, color: color.withValues(alpha: 0.8), fontWeight: FontWeight.w600));
    }
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text(value.toStringAsFixed(1), style: TextStyle(fontSize: size + 1, fontWeight: FontWeight.w800, color: color)),
      const SizedBox(width: 5),
      for (var i = 1; i <= 5; i++)
        Icon(value >= i - 0.25 ? Sf.star_rounded : (value >= i - 0.75 ? CupertinoIcons.star_lefthalf_fill : Sf.star_border_rounded), size: size, color: color),
      const SizedBox(width: 5),
      Text('(${ar(count)})', style: TextStyle(fontSize: size - 2, color: color.withValues(alpha: 0.8))),
    ]);
  }
}

Future<bool> _signed(BuildContext context) async {
  if (Cloud.I.signedIn) return true;
  await durarSignIn(context);
  return Cloud.I.signedIn;
}

/// «الشيوخ» on the page of «المقرأة»: the sheikhs of the branch, each a card; one touch opens his page,
/// where the reader moves from one sheikh to the next by a swipe.
class SheikhsSection extends StatefulWidget {
  final int branch;
  const SheikhsSection({super.key, required this.branch});
  @override
  State<SheikhsSection> createState() => _SheikhsSectionState();
}

class _SheikhsSectionState extends State<SheikhsSection> {
  static bool _claimed = false;

  @override
  void initState() {
    super.initState();
    MajlisCloud.I.start();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([MajlisCloud.I, Cloud.I]),
      builder: (context, _) {
        final mc = MajlisCloud.I;
        final list = mc.visible(widget.branch);
        // a page tied to this phone's number becomes its owner's the first time he is signed in
        if (!_claimed && mc.loaded && Cloud.I.signedIn && mc.sheikhs.any((x) => x.email.isEmpty && x.number.isNotEmpty && x.number == MajlisStore.I.myNumber)) {
          _claimed = true;
          mc.claim();
        }
        final dark = isDark(context);
        final ink = dark ? Colors.white : _ink;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (Cloud.I.signedIn && Cloud.I.email.isNotEmpty && mc.loaded) KidsCard(key: ValueKey(Cloud.I.email)),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(6, 18, 6, 8),
            child: Row(children: [
              Text(tr(widget.branch == 1 ? 'المعلّمات' : 'الشيوخ'), style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: ink)),
              const SizedBox(width: 8),
              // one who was sent an invitation enters its six digits here: a sheikh's makes the page made
              // for him his, a student's opens his days with a sheikh. The same door in both branches.
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (mc.loaded) _InviteDoor(onTap: () => enterInvite(context)),
                      if (Cloud.I.isDev)
                        TextButton.icon(
                          onPressed: () => _addSheikh(context, widget.branch),
                          icon: const Icon(Sf.add_rounded, size: 18),
                          label: Text(tr(widget.branch == 1 ? 'أضف معلّمة' : 'أضف شيخًا'), style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
          if (!mc.loaded)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
          else if (list.isEmpty)
            _Soon(women: widget.branch == 1)
          else
            for (var i = 0; i < list.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _SheikhCard(
                  s: list[i],
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SheikhsPager(branch: widget.branch, start: i))),
                ),
              ),
          // until the circles are opened to people, it is said plainly that these are examples and that it is coming
          if (mc.loaded && list.isNotEmpty && !mc.open)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 22, 8, 10),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(tr('بإذن الله يتوفر قريبًا'), textAlign: TextAlign.center, style: TextStyle(fontFamily: AppSettings.I.lang == 'ar' ? 'Ruqaa' : null, fontSize: 38, height: 1.5, fontWeight: FontWeight.w700, color: ink)),
              ),
            ),
        ]);
      },
    );
  }
}

/// «معي رمز دعوة»: a small pill in the app's brown beside the section's title.
class _InviteDoor extends StatelessWidget {
  final VoidCallback onTap;
  const _InviteDoor({required this.onTap});
  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    return Pulse(
      low: 0.94,
      child: Material(
        color: brown.withValues(alpha: isDark(context) ? 0.20 : 0.10),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Sf.link_rounded, size: 16, color: brown),
              const SizedBox(width: 5),
              Text(tr('معي رمز دعوة'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: brown)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Soon extends StatelessWidget {
  final bool women;
  const _Soon({required this.women});
  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(22)),
      child: Column(children: [
        Icon(CupertinoIcons.hourglass, color: brown, size: 34),
        const SizedBox(height: 8),
        Text(tr(women ? 'تنضمّ المعلّمات قريبًا بإذن الله' : 'ينضمّ الشيوخ قريبًا بإذن الله'),
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(tr('نختار الشيوخ المتقنين بعناية، وتُفتح الحلقات حين يكتمل ذلك.'),
            textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: softInk(context), height: 1.7)),
      ]),
    );
  }
}

class _SheikhCard extends StatelessWidget {
  final Sheikh s;
  final VoidCallback onTap;
  const _SheikhCard({required this.s, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    return Pulse(
      low: 0.98,
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
            child: Row(children: [
              SheikhMark(s, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800))),
                    if (!s.shown) ...[const SizedBox(width: 6), _Chip(tr('مخفي'), softInk(context))],
                  ]),
                  // an example of a sheikh's page, not one who teaches now
                  if (s.demo || !MajlisCloud.I.open)
                    Text(tr(s.branch == 1 ? 'مثال لصفحة المعلّمة' : 'مثال لصفحة الشيخ'), style: TextStyle(fontSize: 13, height: 1.6, fontWeight: FontWeight.w700, color: softInk(context))),
                  const SizedBox(height: 3),
                  FutureBuilder<(double, int)>(
                    future: MajlisCloud.I.stars(s),
                    builder: (_, v) => StarsRow(v.data?.$1 ?? 0, v.data?.$2 ?? 0, color: brown, size: 13),
                  ),
                  const SizedBox(height: 6),
                  // his seats in a mark of their own: green while there is room, red when the list waits
                  _Fact(
                    s.full ? Sf.schedule_rounded : Sf.people_outline_rounded,
                    s.full ? tr('المقاعد ممتلئة • قائمة الانتظار مفتوحة') : '${tr('مقاعد متاحة')}: ${ar(s.left)}',
                    s.full ? const Color(0xFFC62828) : const Color(0xFF2E9E5B),
                  ),
                ]),
              ),
              Icon(Sf.chevron_left_rounded, color: softInk(context), size: 20),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A fact about a sheikh in a small mark of its own colour: its sign, then its words.
class _Fact extends StatelessWidget {
  final IconData icon;
  final String t;
  final Color c;
  const _Fact(this.icon, this.t, this.c);
  @override
  Widget build(BuildContext context) {
    final tone = isDark(context) ? Color.lerp(c, Colors.white, 0.35)! : c;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: tone.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: tone),
        const SizedBox(width: 5),
        Flexible(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: tone))),
      ]),
    );
  }
}

class _Chip extends StatelessWidget {
  final String t;
  final Color c;
  const _Chip(this.t, this.c);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(8)),
        child: Text(t, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: c)),
      );
}

/// The pages of the sheikhs of one branch, side by side: a swipe goes to the next one.
class SheikhsPager extends StatefulWidget {
  final int branch, start;
  const SheikhsPager({super.key, required this.branch, required this.start});
  @override
  State<SheikhsPager> createState() => _SheikhsPagerState();
}

class _SheikhsPagerState extends State<SheikhsPager> {
  late final PageController _pc = PageController(initialPage: widget.start);
  int _i = 0;

  @override
  void initState() {
    super.initState();
    _i = widget.start;
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: MajlisCloud.I,
      builder: (context, _) {
        final list = MajlisCloud.I.visible(widget.branch);
        if (list.isEmpty) return Scaffold(appBar: GlassAppBar(), body: const _Soon(women: false));
        final cur = list[_i.clamp(0, list.length - 1)];
        return Scaffold(
          appBar: GlassAppBar(
            title: Text(list.length > 1 ? '${ar(_i + 1)} ${tr('من')} ${ar(list.length)}' : tr(widget.branch == 1 ? 'المعلّمة' : 'الشيخ')),
            actions: [
              if (cur.mine || Cloud.I.isDev)
                BarIcon(tooltip: tr('عدّل الصفحة'), icon: const Icon(Sf.edit_rounded), onPressed: () => _edit(context, cur)),
            ],
          ),
          body: PageView.builder(
            controller: _pc,
            itemCount: list.length,
            onPageChanged: (i) {
              HapticFeedback.selectionClick();
              setState(() => _i = i);
            },
            itemBuilder: (_, i) => SheikhPage(s: list[i]),
          ),
        );
      },
    );
  }
}

/// One sheikh's page: who he is, his stars and numbers, his seats, the way to subscribe or to wait for
/// a seat, his reading and his ijaza, his times, and what he posts, with its likes.
class SheikhPage extends StatefulWidget {
  final Sheikh s;
  const SheikhPage({super.key, required this.s});
  @override
  State<SheikhPage> createState() => _SheikhPageState();
}

class _SheikhPageState extends State<SheikhPage> with AutomaticKeepAliveClientMixin {
  late Future<(double, int)> _stars = MajlisCloud.I.stars(widget.s);
  late Future<int> _fol = MajlisCloud.I.followers(widget.s);

  @override
  bool get wantKeepAlive => true;

  void _refresh() => setState(() {
        _stars = MajlisCloud.I.stars(widget.s);
        _fol = MajlisCloud.I.followers(widget.s);
      });

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = widget.s;
    final mc = MajlisCloud.I;
    final brown = brownOf(context);
    final soft = softInk(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final ink = Theme.of(context).colorScheme.onSurface;
    Widget stat(String n, String t) => Expanded(
          child: Column(children: [
            Text(n, style: TextStyle(color: ink, fontSize: 20, fontWeight: FontWeight.w800, height: 1.25)),
            const SizedBox(height: 2),
            Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: soft, fontSize: 11.5, fontWeight: FontWeight.w600)),
          ]),
        );
    Widget rule() => Container(width: 1, height: 30, color: ink.withValues(alpha: 0.08));
    Widget section(String title, IconData icon, Widget child) => Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(22)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, size: 19, color: brown),
              const SizedBox(width: 8),
              Text(tr(title), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 8),
            child,
          ]),
        );
    return ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, bottom + 40), children: [
      // the head, light as every page of the app: his mark, his name and his stars on the page's own ground;
      // under them the two buttons as the app's buttons are (the one that books first), then his numbers
      // in one white strip, a hair between each
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
        child: Column(children: [
          SheikhMark(s, size: 84),
          const SizedBox(height: 12),
          Text(s.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, height: 1.4)),
          if (s.riwaya.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Text(s.riwaya, textAlign: TextAlign.center, style: TextStyle(color: soft, fontSize: 13.5, fontWeight: FontWeight.w600)),
            ),
          const SizedBox(height: 6),
          FutureBuilder<(double, int)>(future: _stars, builder: (_, v) => StarsRow(v.data?.$1 ?? 0, v.data?.$2 ?? 0, color: brown, size: 15)),
        ]),
      ),
      const SizedBox(height: 16),
      if (mc.showPay)
        Row(children: [
          Expanded(child: _JoinButton(s: s)),
          const SizedBox(width: 10),
          Expanded(child: _FollowButton(s: s, onChange: _refresh)),
        ])
      else
        _FollowButton(s: s, onChange: _refresh),
      Container(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(22)),
        child: Row(children: [
          FutureBuilder<int>(future: _fol, builder: (_, v) => stat(ar(v.data ?? 0), tr('متابع'))),
          rule(),
          stat(ar(s.used), tr('طالب')),
          rule(),
          stat(ar(s.grads), tr('ختموا')),
          rule(),
          stat(ar(s.left), tr('مقعد متاح')),
        ]),
      ),
      // the days of the subscription: said plainly before anything is paid
      Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(color: brown.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(18)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Sf.event_available_rounded, color: brown, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(tr('تحجز الآن ولا يُسحب منك شيء. يبدأ السحب وأيام اشتراكك حين يبدأ الشيخ معك فعلًا، فلا يضيع منك يوم. وتلغي متى شئت.'),
                style: TextStyle(fontSize: 13, height: 1.7, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.8))),
          ),
        ]),
      ),
      CircleStart(key: ValueKey('c${s.id}'), s: s, hideFull: true),
      // the student's own booking here, and where it stands
      if (!s.mine) MyBookingCard(s: s),
      // for the sheikh himself (and the developer): who booked with him, and the button that starts with each
      if (!s.demo && (Cloud.I.isDev || (Cloud.I.signedIn && s.email.isNotEmpty && s.email == Cloud.I.email.toLowerCase())))
        Padding(padding: const EdgeInsets.only(top: 10), child: BookingsDoor(s: s)),
      // for the sheikh himself (and the developer): his subscribers, and what reaches him of each
      if (Cloud.I.isDev || (Cloud.I.signedIn && s.email.isNotEmpty && s.email == Cloud.I.email.toLowerCase()))
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: SoftButton(
            label: tr('مشتركو حلقتي ودعمهم'),
            icon: Sf.workspace_premium_rounded,
            soft: true,
            height: 48,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SheikhIncomeScreen(s))),
          ),
        ),
      if (s.bio.isNotEmpty) section('عن الشيخ', Sf.person_outline_rounded, Text(s.bio, style: const TextStyle(fontSize: 14.5, height: 1.8))),
      if (s.ijaza.isNotEmpty) section('الإجازة والسند', Sf.workspace_premium_rounded, Text(s.ijaza, style: const TextStyle(fontSize: 14.5, height: 1.8))),
      if (s.times.isNotEmpty)
        section(
          'مواعيد الحلقات',
          Sf.schedule_rounded,
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final t in s.times)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Container(width: 6, height: 6, decoration: BoxDecoration(color: brown, shape: BoxShape.circle)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(t, style: const TextStyle(fontSize: 14.5))),
                ]),
              ),
          ]),
        ),
      // the times he offers alone with a student, each booked by one
      if (s.solo)
        section(
          tr('المواعيد الفردية'),
          Sf.person_rounded,
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final t in s.slots)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Container(width: 6, height: 6, decoration: BoxDecoration(color: brown, shape: BoxShape.circle)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(t, style: const TextStyle(fontSize: 14.5))),
                ]),
              ),
          ]),
        ),
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(4, 20, 4, 6),
        child: Row(children: [
          Text(tr('المنشورات'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          const Spacer(),
          if (s.mine || Cloud.I.isDev)
            TextButton.icon(
              onPressed: () => _compose(context, s),
              icon: const Icon(Sf.add_rounded, size: 18),
              label: Text(tr('انشر'), style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
        ]),
      ),
      StreamBuilder<List<SheikhPost>>(
        stream: mc.posts(s),
        builder: (context, snap) {
          final ps = snap.data ?? const <SheikhPost>[];
          if (ps.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(18),
              child: Text(tr('لم ينشر شيئًا بعد.'), textAlign: TextAlign.center, style: TextStyle(color: soft, fontSize: 13.5)),
            );
          }
          return Column(children: [for (final p in ps) _PostCard(s: s, p: p)]);
        },
      ),
    ]);
  }
}

class _FollowButton extends StatelessWidget {
  final Sheikh s;
  final VoidCallback onChange;
  const _FollowButton({required this.s, required this.onChange});
  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
        stream: MajlisCloud.I.following(s),
        builder: (context, v) {
          final on = v.data == true;
          return _GlowButton(
            label: tr(on ? 'تتابعه' : 'تابِع'),
            icon: on ? Sf.check_rounded : Sf.add_rounded,
            filled: false,
            onTap: () async {
              if (!await _signed(context)) return;
              HapticFeedback.selectionClick();
              await MajlisCloud.I.follow(s, !on);
              onChange();
            },
          );
        },
      );
}

class _JoinButton extends StatelessWidget {
  final Sheikh s;
  const _JoinButton({required this.s});
  @override
  Widget build(BuildContext context) {
    final mc = MajlisCloud.I;
    if (!mc.showPay) return const SizedBox.shrink();
    if (s.full) {
      return StreamBuilder<bool>(
        stream: mc.waiting(s),
        builder: (context, v) {
          final on = v.data == true;
          return _GlowButton(
            label: tr(on ? 'سنُعلمك بالمقعد' : 'أعلمني بمقعد'),
            icon: on ? Sf.notifications_active_rounded : Sf.notifications_none_rounded,
            filled: !on,
            onTap: () async {
              if (!await _signed(context)) return;
              await mc.wait(s, !on);
              if (context.mounted && !on) toast(context, tr('سيصلك إشعار حين يتوفّر مقعد عند الشيخ'));
            },
          );
        },
      );
    }
    return _GlowButton(
      label: tr('احجز'),
      icon: Sf.event_available_rounded,
      filled: true,
      onTap: () {
        if (s.demo) {
          toast(context, tr('هذا مثال للعرض، والاشتراك يُفتح حين ينضمّ الشيوخ بإذن الله'));
          return;
        }
        if (!mc.canBook) {
          toast(context, tr('الاشتراك يُفتح قريبًا بإذن الله'));
          return;
        }
        // he books a seat in the circle or a time alone; nothing is charged until the sheikh starts with him
        showBooking(context, s);
      },
    );
  }
}

/// The two buttons under the sheikh's name, the app's own: the dark one for what is asked of him now,
/// the clear one beside it.
class _GlowButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool filled;
  final VoidCallback onTap;
  const _GlowButton({required this.label, required this.icon, required this.filled, required this.onTap});
  @override
  Widget build(BuildContext context) => SoftButton(label: label, icon: icon, soft: !filled, height: 50, onTap: onTap);
}

class _PostCard extends StatefulWidget {
  final Sheikh s;
  final SheikhPost p;
  const _PostCard({required this.s, required this.p});
  @override
  State<_PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<_PostCard> {
  late Future<int> _n = MajlisCloud.I.likes(widget.s, widget.p);

  @override
  Widget build(BuildContext context) {
    final s = widget.s, p = widget.p;
    final soft = softInk(context);
    final d = DateTime.fromMillisecondsSinceEpoch(p.at);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 14, 10, 8),
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          SheikhMark(s, size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
              Text('${ar(d.year)}/${ar(d.month)}/${ar(d.day)}', style: TextStyle(fontSize: 11.5, color: soft)),
            ]),
          ),
          if (s.mine || Cloud.I.isDev)
            IconButton(
              tooltip: tr('احذف'),
              icon: Icon(Sf.delete_outline_rounded, color: soft, size: 20),
              onPressed: () => MajlisCloud.I.dropPost(s, p),
            ),
        ]),
        const SizedBox(height: 8),
        if (p.text.isNotEmpty) Text(p.text, style: const TextStyle(fontSize: 15, height: 1.8)),
        if (p.link.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: InkWell(
              onTap: () => launchUrl(Uri.parse(p.link), mode: LaunchMode.externalApplication),
              child: Row(children: [
                Icon(Sf.play_circle_outline_rounded, color: brownOf(context), size: 20),
                const SizedBox(width: 6),
                Text(tr('استمع إلى التلاوة'), style: TextStyle(color: brownOf(context), fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        StreamBuilder<bool>(
          stream: MajlisCloud.I.liked(s, p),
          builder: (context, v) {
            final on = v.data == true;
            return Row(children: [
              IconButton(
                icon: Icon(on ? CupertinoIcons.heart_fill : CupertinoIcons.heart, color: on ? const Color(0xFFE5484D) : soft, size: 22),
                onPressed: () async {
                  if (!await _signed(context)) return;
                  HapticFeedback.lightImpact();
                  await MajlisCloud.I.like(s, p, !on);
                  if (mounted) setState(() => _n = MajlisCloud.I.likes(s, p));
                },
              ),
              FutureBuilder<int>(future: _n, builder: (_, c) => Text(ar(c.data ?? 0), style: TextStyle(color: soft, fontWeight: FontWeight.w700))),
            ]);
          },
        ),
      ]),
    );
  }
}

Future<void> _compose(BuildContext context, Sheikh s) async {
  final t = TextEditingController(), u = TextEditingController();
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(18, 0, 18, MediaQuery.viewInsetsOf(ctx).bottom + 18),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetHeader(title: tr('منشور جديد'), onClose: () => Navigator.pop(ctx, false)),
        TextField(controller: t, maxLines: 6, minLines: 3, decoration: InputDecoration(hintText: tr('اكتب فائدة أو كلمة لطلابك ومتابعيك'))),
        const SizedBox(height: 8),
        TextField(controller: u, keyboardType: TextInputType.url, decoration: InputDecoration(hintText: tr('رابط تلاوة (اختياري)'))),
        const SizedBox(height: 14),
        SoftButton(label: tr('انشر'), icon: Sf.send_rounded, onTap: () => Navigator.pop(ctx, true)),
      ]),
    ),
  );
  if (ok != true || (t.text.trim().isEmpty && u.text.trim().isEmpty)) return;
  final e = await MajlisCloud.I.post(s, t.text, u.text);
  if (context.mounted) toast(context, e ?? tr('نُشر'));
}

Future<void> _addSheikh(BuildContext context, int branch) async {
  final n = TextEditingController(text: branch == 1 ? 'المعلّمة ' : 'الشيخ ');
  final e = TextEditingController();
  final numCtl = TextEditingController();
  // how the page reaches its owner: 0 his email, 1 his number in the app, 2 an invitation he opens himself
  var way = 0;
  final women = branch == 1;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) {
        final brown = brownOf(ctx);
        Widget chip(int i, IconData ic, String t) {
          final on = way == i;
          return Expanded(
            child: GestureDetector(
              onTap: () => setS(() => way = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                height: 62,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: on ? brown.withValues(alpha: 0.14) : Theme.of(ctx).colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: on ? brown : Colors.transparent, width: 1.4),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(ic, size: 20, color: on ? brown : softInk(ctx)),
                  const SizedBox(height: 4),
                  Text(t, style: TextStyle(fontSize: 12.5, fontWeight: on ? FontWeight.w800 : FontWeight.w600)),
                ]),
              ),
            ),
          );
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(18, 0, 18, MediaQuery.viewInsetsOf(ctx).bottom + 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SheetHeader(title: tr(women ? 'أضف معلّمة' : 'أضف شيخًا'), onClose: () => Navigator.pop(ctx, false)),
            TextField(controller: n, decoration: InputDecoration(labelText: tr('الاسم كما يظهر'))),
            const SizedBox(height: 12),
            Text(tr(women ? 'كيف تصل الصفحة إليها؟' : 'كيف تصل الصفحة إليه؟'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            const SizedBox(height: 8),
            Row(children: [
              chip(0, Sf.mail_outline_rounded, tr('بالبريد')),
              chip(1, Sf.tag_rounded, tr('برقمه في التطبيق')),
              chip(2, Sf.link_rounded, tr('بدعوة أرسلها')),
            ]),
            const SizedBox(height: 10),
            if (way == 0)
              TextField(
                  controller: e,
                  keyboardType: TextInputType.emailAddress,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                      labelText: tr(women ? 'بريدها في جوجل أو آبل' : 'بريده في جوجل أو آبل'),
                      helperText: tr('حين يسجّل الدخول بهذا البريد تصير الصفحة له يعدّلها')))
            else if (way == 1)
              TextField(
                  controller: numCtl,
                  keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                      labelText: tr('الرقم الظاهر في صفحة «مقرأة الحفاظ» عنده'),
                      helperText: tr('هو «رقمك» في أعلى المقرأة على جواله. حين يسجّل الدخول تُربط الصفحة به')))
            else
              Text(tr('تُنشأ الصفحة برمز دعوة، وتُفتح لك المشاركة لترسل له الدعوة: رابط التطبيق ومعه الرمز. حين يدخل الرمز من «معي رمز دعوة» في المقرأة تصير الصفحة له.'),
                  style: TextStyle(fontSize: 13, height: 1.7, color: softInk(ctx))),
            const SizedBox(height: 16),
            SoftButton(label: tr(way == 2 ? 'أضف وأرسل الدعوة' : 'أضف'), icon: Sf.person_add_alt_1_rounded, onTap: () => Navigator.pop(ctx, true)),
          ]),
        );
      },
    ),
  );
  if (ok != true || n.text.trim().isEmpty) return;
  if (way == 0 && !e.text.contains('@')) {
    if (context.mounted) toast(context, tr('اكتب البريد كاملًا'));
    return;
  }
  if (way == 1 && numCtl.text.trim().length < 5) {
    if (context.mounted) toast(context, tr('اكتب الرقم كما يظهر عنده'));
    return;
  }
  final code = way == 2 ? '${100000 + math.Random.secure().nextInt(900000)}' : '';
  final err = await MajlisCloud.I.addSheikh(n.text, way == 0 ? e.text : '', branch, number: way == 1 ? numCtl.text : '', inv: code);
  if (!context.mounted) return;
  toast(context, err ?? tr('أُضيف، وهو مخفي حتى تُظهره'));
  if (err == null && way == 2) {
    await Share.share(sheikhInvite(n.text.trim(), code));
  }
}

/// The words of an invitation: where the app is, and the code that makes the page his.
String sheikhInvite(String name, String code) => 'السلام عليكم ورحمة الله وبركاته\n'
    '$name، هذه دعوة للانضمام إلى «مقرأة الحفاظ» في تطبيق تبيان القرآن.\n\n'
    '1. نزّل التطبيق: https://tibyanalquran.com\n'
    '2. افتح «المقرأة» وسجّل الدخول بحسابك.\n'
    '3. اضغط «معي رمز دعوة» أعلى قائمة الشيوخ، وأدخل هذا الرمز: $code\n\n'
    'بعدها تصير صفحتك لك: تكتب نبذتك ومواعيد حلقتك وتعدّلها متى شئت.';

/// The one who was sent an invitation enters its code, and the page made for him becomes his.
/// The six boxes of an invitation code: one unseen field takes the typing, and the boxes show its digits.
class _CodeBoxes extends StatefulWidget {
  final TextEditingController controller;
  const _CodeBoxes({required this.controller});
  @override
  State<_CodeBoxes> createState() => _CodeBoxesState();
}

class _CodeBoxesState extends State<_CodeBoxes> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.controller.text;
    final dark = isDark(context);
    final brown = accentOf(dark);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _focus.requestFocus(),
      child: Stack(alignment: Alignment.center, children: [
        Opacity(
          opacity: 0,
          child: SizedBox(
            height: 58,
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              autofocus: true,
              showCursor: false,
              enableInteractiveSelection: false,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              decoration: const InputDecoration(border: InputBorder.none),
            ),
          ),
        ),
        IgnorePointer(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < 6; i++)
                  Container(
                    width: 46,
                    height: 58,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: dark ? Colors.white.withValues(alpha: 0.06) : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: i == t.length ? brown : (i < t.length ? brown.withValues(alpha: 0.45) : (dark ? Colors.white24 : const Color(0x24000000))),
                          width: i == t.length ? 1.8 : 1.2),
                    ),
                    child: Text(i < t.length ? t[i] : '',
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: dark ? Colors.white : const Color(0xFF2A241C))),
                  ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// The words of a student's invitation: where the app is, and the six digits that open his days.
String studentInvite(String code, {String sheikh = '', int days = 30}) => 'السلام عليكم ورحمة الله وبركاته\n'
    'هذه دعوتك إلى «المقرأة» في تطبيق «تبيان القرآن»${sheikh.isEmpty ? '' : ' عند $sheikh'}، ومدتها ${daysText(days)}.\n\n'
    '1. نزّل التطبيق: https://apps.apple.com/app/id6840276566\n'
    '2. افتح «المقرأة» وسجّل الدخول بحسابك.\n'
    '3. اضغط «معي رمز دعوة» أعلى قائمة الشيوخ، وأدخل هذا الرمز: $code\n\n'
    'تبدأ أيامك من لحظة إدخال الرمز، والرمز يُستعمل مرة واحدة.';

/// «شهر»، «3 أشهر»، «سنة»، or the days themselves.
String daysText(int d) => switch (d) {
      30 => 'شهر',
      90 => '3 أشهر',
      180 => '6 أشهر',
      365 => 'سنة',
      _ => '$d يومًا',
    };

/// The sheikhs a student may be led to by an open invitation: the real ones the readers see.
Future<Sheikh?> _pickSheikh(BuildContext context) {
  final list = [for (final s in MajlisCloud.I.sheikhs) if (s.shown && !s.demo) s];
  if (list.isEmpty) {
    toast(context, tr('لا شيوخ في المقرأة بعد، احتفظ برمزك وأدخله حين ينضمّون'));
    return Future.value(null);
  }
  if (list.length == 1) return Future.value(list.first);
  return showModalBottomSheet<Sheikh>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.7),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SheetHeader(title: tr('اختر شيخك'), sub: tr('دعوتك تصلح عند أي شيخ، فاختر من تقرأ عليه'), onClose: () => Navigator.pop(ctx)),
          Flexible(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(12, 0, 12, 14), children: [
              for (final s in list)
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  leading: SheikhMark(s, size: 40),
                  title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(s.full ? tr('اكتملت مقاعده') : (s.riwaya.isEmpty ? tr(s.women ? 'معلّمة' : 'شيخ') : s.riwaya), style: const TextStyle(fontSize: 12.5)),
                  enabled: !s.full,
                  onTap: () => Navigator.pop(ctx, s),
                ),
            ]),
          ),
        ]),
      ),
    ),
  );
}

/// «معي رمز دعوة»: the six digits of an invitation. A sheikh's makes the page made for him his; a
/// student's opens his days with the sheikh written on it, or with the one he picks ([at]: the sheikh
/// whose page he is on, taken when the invitation is open to any).
Future<void> enterInvite(BuildContext context, {Sheikh? at}) async {
  if (!Cloud.I.signedIn) {
    await durarSignIn(context);
    if (!context.mounted || !Cloud.I.signedIn) return;
  }
  final c = TextEditingController();
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(18, 0, 18, MediaQuery.viewInsetsOf(ctx).bottom + 18),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetHeader(title: tr('رمز الدعوة'), onClose: () => Navigator.pop(ctx, false)),
        _CodeBoxes(controller: c),
        const SizedBox(height: 10),
        Text(tr('الأرقام الستة التي وصلتك في الدعوة، للشيخ أو للطالب'),
            textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: Theme.of(ctx).colorScheme.onSurface.withValues(alpha: 0.6))),
        const SizedBox(height: 16),
        SoftButton(label: tr('تأكيد الرمز'), icon: Sf.check_rounded, onTap: () => Navigator.pop(ctx, true)),
      ]),
    ),
  );
  if (ok != true || !context.mounted) return;
  final code = c.text.trim();
  if (code.length != 6) {
    toast(context, tr('الرمز ستة أرقام'));
    return;
  }
  final mc = MajlisCloud.I;
  final m = await mc.peekCode(code);
  if (!context.mounted) return;
  // a sheikh's own invitation: the page made for him becomes his
  if ((m != null && m['kind'] == 'sheikh') || mc.sheikhs.any((x) => x.email.isEmpty && x.inv == code)) {
    final err = await mc.claim(code: code);
    if (context.mounted) toast(context, err != null ? tr(err) : tr('صارت الصفحة لك، تجدها في قائمة الشيوخ'));
    return;
  }
  // a student's invitation: his days with a sheikh, without a payment here
  if (m == null) {
    toast(context, tr('الرمز غير صحيح أو استُعمل من قبل'));
    return;
  }
  var s = mc.sheikhs.where((x) => x.id == '${m['sheikh'] ?? ''}').firstOrNull;
  s ??= at != null && !at.demo ? at : await _pickSheikh(context);
  if (s == null || !context.mounted) return;
  final days = ((m['days'] as num?)?.toInt() ?? 30).clamp(1, 3660);
  if (!await mc.useCode(code)) {
    if (context.mounted) toast(context, tr('تعذّر تفعيل الرمز الآن، تأكد من الإنترنت ثم أعد المحاولة'));
    return;
  }
  await Pay.I.join(sheikhId: s.id, via: 'invite', sub: code, days: days);
  if (context.mounted) toast(context, '${tr('تمّ، وانضممتَ إلى')} ${s.name}. ${tr('تبدأ أيامك من الآن.')}');
}

Future<void> _edit(BuildContext context, Sheikh s) async {
  final dev = Cloud.I.isDev;
  final name = TextEditingController(text: s.name);
  final bio = TextEditingController(text: s.bio);
  final ij = TextEditingController(text: s.ijaza);
  final rw = TextEditingController(text: s.riwaya);
  final times = TextEditingController(text: s.times.join('\n'));
  final slots = TextEditingController(text: (s.d['slots'] as List? ?? const []).join('\n'));
  var solo = s.d['solo'] == true;
  var cap = s.cap;
  var trial = s.trial;
  var min = s.min;
  final meet = TextEditingController(text: s.meet);
  var icon = s.icon;
  var shown = s.shown;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(18, 0, 18, 22), children: [
          SheetHeader(title: tr('صفحة الشيخ'), onClose: () => Navigator.pop(ctx, false)),
          Text(tr('العلامة'), style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final e in kSheikhIcons.entries)
              GestureDetector(
                onTap: () => setS(() => icon = e.key),
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: icon == e.key ? const Color(0xFFE9CF8E) : Theme.of(ctx).colorScheme.surface,
                    border: Border.all(color: icon == e.key ? const Color(0xFFB98A2E) : Colors.transparent, width: 2),
                  ),
                  child: Icon(e.value, color: const Color(0xFF2A2318), size: 24),
                ),
              ),
          ]),
          const SizedBox(height: 14),
          if (dev) TextField(controller: name, decoration: InputDecoration(labelText: tr('الاسم'))),
          TextField(controller: rw, decoration: InputDecoration(labelText: tr('الرواية التي يُقرئ بها (مثل: حفص عن عاصم)'))),
          TextField(controller: bio, maxLines: 5, minLines: 2, decoration: InputDecoration(labelText: tr('نبذة عنه'))),
          TextField(controller: ij, maxLines: 5, minLines: 2, decoration: InputDecoration(labelText: tr('الإجازة والسند'))),
          TextField(controller: times, maxLines: 5, minLines: 2, decoration: InputDecoration(labelText: tr('مواعيد الحلقات (كل موعد في سطر)'))),
          const SizedBox(height: 14),
          // the seats of the circle: the sheikh sets them himself
          Row(children: [
            Expanded(child: Text('${tr('مقاعد الحلقة الجماعية')}: ${ar(cap)}', style: const TextStyle(fontWeight: FontWeight.w700))),
            IconButton(onPressed: () => setS(() => cap = (cap - (cap > 10 ? 5 : 1)).clamp(1, 500)), icon: const Icon(Sf.remove_circle_outline_rounded)),
            IconButton(onPressed: () => setS(() => cap = (cap + (cap >= 10 ? 5 : 1)).clamp(1, 500)), icon: const Icon(Sf.add_circle_outline_rounded)),
          ]),
          // the circle may wait for a number of students, and they meet once before it
          Row(children: [
            Expanded(child: Text(min == 0 ? tr('الحلقة لا تنتظر عددًا') : '${tr('تنتظر الحلقة اكتمال')}: ${ar(min)}', style: const TextStyle(fontWeight: FontWeight.w700))),
            IconButton(onPressed: () => setS(() => min = (min - 1).clamp(0, cap)), icon: const Icon(Sf.remove_circle_outline_rounded)),
            IconButton(onPressed: () => setS(() => min = (min + 1).clamp(0, cap)), icon: const Icon(Sf.add_circle_outline_rounded)),
          ]),
          TextField(controller: meet, decoration: InputDecoration(labelText: tr('لقاء التعارف قبل البدء (اختياري)'), hintText: tr('مثل: السبت 8:00 مساءً'))),
          const SizedBox(height: 14),
          // the free days for a new student, once for each: the sheikh chooses how many
          Text(tr('التجربة المجانية للطالب الجديد (مرة واحدة)'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 6, children: [
            for (final n in const [0, 1, 2, 3])
              ChoiceChip(label: Text(tr(trialText(n))), selected: trial == n, showCheckmark: false, onSelected: (_) => setS(() => trial = n)),
          ]),
          // alone with a student: on or off, and the weekly times offered for it
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: solo,
            onChanged: (v) => setS(() => solo = v),
            title: Text(tr('أقبل الحجز الفردي'), style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(tr('طالب واحد في كل موعد'), style: const TextStyle(fontSize: 12.5)),
          ),
          if (solo)
            TextField(
                controller: slots,
                maxLines: 8,
                minLines: 2,
                decoration: InputDecoration(
                    labelText: tr('المواعيد الفردية (كل موعد في سطر)'),
                    hintText: tr('مثل: السبت 8:00 مساءً'),
                    helperText: tr('كل سطر موعد يحجزه طالب واحد، فإذا حُجز ظهر لغيره «محجوز»'))),
          const SizedBox(height: 8),
          if (dev) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: shown,
              onChanged: (v) => setS(() => shown = v),
              title: Text(tr('ظاهر للجميع'), style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(ctx, false);
                await MajlisCloud.I.remove(s);
              },
              child: Text(tr('احذف الشيخ من المقرأة'), style: const TextStyle(color: Color(0xFFC62828), fontWeight: FontWeight.w700)),
            ),
          ],
          const SizedBox(height: 8),
          SoftButton(label: tr('احفظ'), icon: Sf.check_rounded, onTap: () => Navigator.pop(ctx, true)),
        ]),
      ),
    ),
  );
  if (ok != true) return;
  final newSlots = [for (final l in slots.text.split('\n')) if (l.trim().isNotEmpty) l.trim()];
  final m = <String, dynamic>{
    'icon': icon,
    'riwaya': rw.text.trim(),
    'bio': bio.text.trim(),
    'ijaza': ij.text.trim(),
    'times': [for (final l in times.text.split('\n')) if (l.trim().isNotEmpty) l.trim()],
    // only what he changed of these is written, so the rest of his page saves as it always did
    if (cap != s.cap) 'cap': cap,
    if (trial != s.trial) 'trial': trial,
    if (min != s.min) 'min': min,
    if (meet.text.trim() != s.meet) 'meet': meet.text.trim(),
    if (solo != (s.d['solo'] == true)) 'solo': solo,
    if (newSlots.join('\n') != (s.d['slots'] as List? ?? const []).join('\n')) 'slots': newSlots,
    if (dev) 'name': name.text.trim(),
    if (dev) 'shown': shown,
  };
  final e = await MajlisCloud.I.save(s, m);
  if (context.mounted) toast(context, e ?? tr('حُفظت الصفحة'));
}

/// The developer's switches of «المقرأة» between the phones: subscribing open or closed, and the seats.
class MajlisDevSwitches extends StatelessWidget {
  const MajlisDevSwitches({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: MajlisCloud.I,
        builder: (context, _) {
          final mc = MajlisCloud.I;
          Future<String?> ask(String title, String now, {TextInputType? type, String hint = ''}) {
            final c = TextEditingController(text: now);
            return showDialog<String>(
              context: context,
              builder: (ctx) => GlassDialog(
                title: Text(tr(title)),
                content: TextField(controller: c, keyboardType: type, maxLines: type == null ? 3 : 1, minLines: 1, decoration: InputDecoration(hintText: tr(hint))),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء'))),
                  FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: Text(tr('حفظ'))),
                ],
              ),
            );
          }

          return Column(children: [
            ListTile(
              leading: const Icon(Sf.payments_rounded),
              title: Text(tr('الدفعات'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
              subtitle: Text(tr('إيصالات الكريمي للقبول، ومدفوعات Stripe لكل شخص ولكل شهر'), style: const TextStyle(fontSize: 12.5)),
              trailing: const Icon(Sf.chevron_left_rounded),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PaymentsScreen())),
            ),
            ListTile(
              leading: const Icon(Sf.link_rounded),
              title: Text(tr('رموز دعوة الطلاب'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
              subtitle: Text(tr('دعوة مجانية، أو لمن دفع بحوالة: ستة أرقام تفتح أيامه عند الشيخ'), style: const TextStyle(fontSize: 12.5)),
              trailing: const FwdIcon(),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StudentCodesScreen())),
            ),
            ListTile(
              title: Text(tr('سعر الشهر'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
              subtitle: Text(mc.priceText, style: const TextStyle(fontSize: 12.5)),
              trailing: const Icon(Sf.edit_rounded, size: 20),
              onTap: () async {
                final v = await ask('سعر الشهر بالدولار (مثل 5.99)', (mc.priceCents / 100).toStringAsFixed(mc.priceCents % 100 == 0 ? 0 : 2), type: const TextInputType.numberWithOptions(decimal: true));
                final n = double.tryParse((v ?? '').trim().replaceAll(',', '.').replaceAll('٫', '.'));
                if (n != null && n >= 1 && n < 1000) mc.setPrice((n * 100).round() / 100);
              },
            ),
            ListTile(
              title: Text(tr('سعر الشهر الفردي'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
              subtitle: Text(mc.soloCents > 0 ? money(mc.soloCents) : '${tr('كسعر الجماعي')} (${mc.priceText})', style: const TextStyle(fontSize: 12.5)),
              trailing: const Icon(Sf.edit_rounded, size: 20),
              onTap: () async {
                final v = await ask('سعر الشهر الفردي بالدولار (اتركه فارغًا ليكون كسعر الجماعي)', mc.soloCents > 0 ? (mc.soloCents / 100).toStringAsFixed(mc.soloCents % 100 == 0 ? 0 : 2) : '',
                    type: const TextInputType.numberWithOptions(decimal: true));
                if (v == null) return;
                final n = double.tryParse(v.trim().replaceAll(',', '.').replaceAll('٫', '.'));
                if (v.trim().isEmpty) {
                  mc.setSoloPrice(0);
                } else if (n != null && n >= 1 && n < 1000) {
                  mc.setSoloPrice((n * 100).round() / 100);
                }
              },
            ),
            ListTile(
              title: Text(tr('شهور دعم الشيخ'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
              subtitle: Text([for (final t in mc.tiers) money(t)].join(' • '), style: const TextStyle(fontSize: 12.5)),
              trailing: const Icon(Sf.edit_rounded, size: 20),
              onTap: () async {
                final v = await ask('شهور الدعم بالدولار، بينها مسافة', [for (final t in mc.tiers) (t / 100).toStringAsFixed(2)].join(' '), hint: '10.99 20.99 49.99 99.99');
                if (v == null) return;
                final l = [
                  for (final x in v.replaceAll(',', ' ').replaceAll('٫', '.').split(RegExp(r'\s+')))
                    if ((double.tryParse(x) ?? 0) >= 1) (double.parse(x) * 100).round() / 100
                ];
                if (l.isNotEmpty) mc.setTiers(l);
              },
            ),
            ListTile(
              title: Text(tr('ما يُخصم قبل أن يصل الشيخ'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
              subtitle: Text('${tr('الضريبة')} ${mc.taxPct}% • ${tr('تشغيل التطبيق')} ${mc.appPct}% • ${tr('ورسوم Stripe كما هي')}', style: const TextStyle(fontSize: 12.5)),
              trailing: const Icon(Sf.edit_rounded, size: 20),
              onTap: () async {
                final v = await ask('نسبة الضريبة ثم نسبة تشغيل التطبيق، بينهما مسافة', '${mc.taxPct} ${mc.appPct}', hint: '6 0');
                if (v == null) return;
                final l = [for (final x in v.replaceAll(',', ' ').replaceAll('%', ' ').trim().split(RegExp(r'\s+'))) double.tryParse(x)];
                if (l.isNotEmpty && l[0] != null) mc.setCuts(tax: l[0], app: l.length > 1 ? l[1] : null);
              },
            ),
            ListTile(
              title: Text(tr('حساب الكريمي'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
              subtitle: Text(mc.kuraimi.isEmpty ? tr('لم يُكتب، فيظهر للناس «قريبًا»') : mc.kuraimi, style: const TextStyle(fontSize: 12.5)),
              trailing: const Icon(Sf.edit_rounded, size: 20),
              onTap: () async {
                final v = await ask('حساب الكريمي', mc.kuraimi, hint: 'الاسم ورقم الحساب كما يظهر للناس');
                if (v != null) mc.setKuraimi(v);
              },
            ),
            SwitchListTile(
              value: mc.demoAll,
              title: Text(tr('الشيوخ الأمثلة ظاهرون للجميع'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
              subtitle: Text(tr('أنت تراهم دائمًا لترى شكل الصفحة. إذا فتحته رآهم الناس أيضًا، ولا يستطيع أحد الاشتراك عندهم'), style: const TextStyle(fontSize: 12.5)),
              onChanged: (v) => mc.setDemo(v),
            ),
            SwitchListTile(
              value: !mc.hidePay,
              title: Text(tr('الاشتراك والأسعار ظاهرة للناس'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
              subtitle: Text(tr('إذا أغلقته لم يرَ أحد غيرك زرّ الحجز ولا الأسعار، وبقي ما سواها ظاهرًا'), style: const TextStyle(fontSize: 12.5)),
              onChanged: (v) => mc.setHidePay(!v),
            ),
            SwitchListTile(
              value: mc.open,
              title: Text(tr('الاشتراك مفتوح للجميع'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
              subtitle: Text(tr('إذا أغلقته ظهر للناس «الاشتراك يُفتح قريبًا»'), style: const TextStyle(fontSize: 12.5)),
              onChanged: (v) => mc.setOpen(v),
            ),
            ListTile(
              title: Text(tr('حدّ المقاعد في المقرأة كلها'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
              subtitle: Text(mc.seatsCap == 0 ? tr('بلا حدّ: حدّ كل شيخ وحده') : '${ar(mc.seatsCap)} ${tr('مقعدًا، ثم يُغلق ويُفتح الانتظار')}', style: const TextStyle(fontSize: 12.5)),
              trailing: const Icon(Sf.edit_rounded, size: 20),
              onTap: () async {
                final c = TextEditingController(text: mc.seatsCap == 0 ? '' : '${mc.seatsCap}');
                final v = await showDialog<String>(
                  context: context,
                  builder: (ctx) => GlassDialog(
                    title: Text(tr('حدّ المقاعد')),
                    content: TextField(controller: c, keyboardType: TextInputType.number, decoration: InputDecoration(hintText: tr('اتركه فارغًا لبلا حدّ'))),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء'))),
                      FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: Text(tr('حفظ'))),
                    ],
                  ),
                );
                if (v != null) mc.setSeats(int.tryParse(v) ?? 0);
              },
            ),
          ]);
        },
      );
}
