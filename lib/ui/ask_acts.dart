import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:flutter/services.dart';

import '../data/kutub.dart';
import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../services/ask_books.dart';
import '../services/ask_do.dart';
import '../services/stage_export.dart';
import '../services/kalima.dart' show kKalimaOn;
import '../services/kids.dart' show kKidsOn;
import '../services/support.dart';
import '../services/tr.dart';
import 'account.dart';
import 'ask.dart' show kAskTone, AskWorkingLine;
import 'adhkar.dart';
import 'asma.dart';
import 'browse_kit.dart';
import 'car_mode.dart';
import 'common.dart';
import 'extras.dart';
import 'features.dart';
import 'harvest.dart';
import 'help_screen.dart';
import 'hifz.dart';
import 'hifz_extras.dart';
import 'hifz_method.dart';
import 'hifz_plan.dart';
import 'kalima.dart';
import 'khatma.dart';
import 'kids.dart';
import 'kutub.dart';
import 'more_screen.dart' show HifzMapScreen;
import 'notifications_screen.dart';
import 'page_route.dart';
import 'prayer_screen.dart';
import 'reciters_screen.dart';
import 'search.dart';
import 'settings_screen.dart';
import 'stats.dart';
import 'surah_share.dart';
import 'watch_kit.dart';
import 'support_screen.dart';
import 'tasmee_modes.dart';
import 'tools.dart';
import 'weekly_goals.dart';

/// Where each place of [kAskPlaces] is opened from «اسأل تبيان»: a page over the talk, or one of the app's main
/// sections (the talk then gives way to it).
class _Way {
  final IconData icon;
  final Widget Function()? page;
  final int? tab, sub;
  final void Function(BuildContext)? act;
  const _Way(this.icon, {this.page, this.tab, this.sub, this.act});
}

_Way _set(String title, List<String> keys) => _Way(Sf.settings_rounded, page: () => SettingsPartScreen(title: title, keys: keys));

final Map<String, _Way> _ways = {
  'set:read': _set('القراءة', const ['read', 'riwaya']),
  'set:riwaya': _set('القراءة', const ['read', 'riwaya']),
  'set:look': _set('الألوان والخط', const ['look']),
  'set:audio': _set('الصوت والتلاوة', const ['audio']),
  'set:tafsir': _set('التفسير والترجمة', const ['tafsir']),
  'set:lang': _set('اللغة والمصحف الموضوعي', const ['lang']),
  'notif': _Way(Sf.notifications_active_rounded, page: () => const NotificationsScreen()),
  'goals': _Way(Sf.event_available_rounded, page: () => const WeeklyGoalsScreen()),
  'mistakes': const _Way(Sf.cancel_rounded, tab: kTabHifz, sub: 2),
  'review': _Way(Sf.auto_graph_rounded, page: () => const SmartReviewScreen()),
  'due': _Way(Sf.today_rounded, page: () => const HifzReviewScreen()),
  'tests': const _Way(Sf.fact_check_rounded, tab: kTabHifz, sub: 1),
  'tasmee': const _Way(Sf.mic_rounded, tab: kTabHifz, sub: 0),
  'method': _Way(Sf.school_rounded, page: () => const HifzMethodScreen()),
  'plan': _Way(Sf.flag_rounded, page: () => const HifzPlanScreen()),
  'map': _Way(Sf.grid_view_rounded, page: () => const HifzMapScreen()),
  'khatma': _Way(Sf.event_available_rounded, page: () => const KhatmaScreen()),
  'stats': _Way(Sf.bar_chart_rounded, page: () => const StatsScreen()),
  'harvest': _Way(Sf.auto_graph_rounded, page: () => const HarvestScreen()),
  'medals': _Way(Sf.emoji_events_rounded, page: () => const AchievementsScreen()),
  'prayer': _Way(Sf.mosque_rounded, page: () => const PrayerScreen()),
  'adhkar': _Way(Sf.wb_twilight_rounded, page: () => const AdhkarScreen()),
  'dua': _Way(Sf.menu_book_rounded, page: () => const DuaScreen()),
  'tasbih': _Way(Sf.touch_app_rounded, page: () => const TasbihScreen()),
  'hijri': _Way(Sf.calendar_month_rounded, page: () => const HijriScreen()),
  'zakat': _Way(Sf.percent_rounded, page: () => const ZakatScreen()),
  'asma': _Way(Sf.star_rounded, page: () => const AsmaScreen()),
  'search': _Way(Sf.search_rounded, page: () => const SearchScreen()),
  'reciters': _Way(Sf.headphones_rounded, page: () => const RecitersScreen()),
  'listen': const _Way(Sf.headphones_rounded, tab: kTabListen),
  'library': const _Way(Sf.library_books_rounded, tab: kTabLibrary),
  'kalima': _Way(Sf.photo_library_outlined, page: () => const KalimaScreen()),
  if (kKidsOn) 'kids': _Way(Sf.spellcheck_rounded, act: (c) => openKids(c)),
  'car': const _Way(Sf.directions_car_rounded, act: openCarMode),
  'notes': _Way(Sf.edit_note_rounded, page: () => const NotesScreen()),
  'account': _Way(Sf.cloud_done_rounded, page: () => const AccountScreen()),
  'features': _Way(Sf.lightbulb_rounded, page: () => const FeaturesScreen()),
  'help': _Way(Sf.help_outline_rounded, page: () => const HelpScreen()),
  'mushaf': const _Way(Sf.menu_book_rounded, tab: kTabMushaf),
};

/// The buttons under an answer of «اسأل تبيان» (asked 2027-01-01: «يقول لي اضغط هنا، ينتقل تلقائيًا إلى المنطقة
/// تلك»): each goes to its place in the app, and the support is given from here itself, by the store's own sheet.
class AskActs extends StatelessWidget {
  final String act;
  const AskActs(this.act, {super.key});

  static void open(BuildContext context, String id) {
    final w = _ways[id];
    if (w == null) return;
    HapticFeedback.selectionClick();
    if (w.tab != null) {
      if (w.sub != null) hifzTab.value = w.sub!;
      Navigator.of(context).popUntil((r) => r.isFirst);
      navRequest.value = w.tab;
      return;
    }
    if (w.act != null) {
      w.act!(context);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => w.page!()));
  }

  @override
  Widget build(BuildContext context) {
    final ids = [for (final id in act.split(',')) if (id.startsWith('video|') || id.startsWith('book|') || (id == 'support' ? SupportStore.I.shown : (_ways.containsKey(id) && (id != 'kalima' || kKalimaOn)))) id];
    if (ids.isEmpty) return const SizedBox.shrink();
    if (ids.first == 'support') return const _Give();
    if (ids.first.startsWith('video|')) return _Film(ids.first, key: ValueKey(ids.first));
    final dark = isDark(context);
    final ink = dark ? Color.lerp(kAskTone, Colors.white, 0.45)! : kAskTone;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        for (final id in ids)
          if (id.startsWith('book|'))
            _BookChip(id)
          else
          Material(
            color: kAskTone.withValues(alpha: dark ? 0.24 : 0.10),
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => open(context, id),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 10, 9),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(_ways[id]!.icon, size: 18, color: ink),
                  const SizedBox(width: 8),
                  Text(tr(AskDo.nameOf(id)), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: ink)),
                  const SizedBox(width: 4),
                  FwdIcon(size: 16, color: ink),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

/// The support, in the talk itself: the first amounts as the store writes them, and the page for the rest.
class _Give extends StatefulWidget {
  const _Give();
  @override
  State<_Give> createState() => _GiveState();
}

class _GiveState extends State<_Give> {
  final pay = SupportPay.I;
  PayStep _was = PayStep.idle;
  bool _mine = false;

  @override
  void initState() {
    super.initState();
    pay.addListener(_heard);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      pay.rest();
      pay.load();
    });
  }

  @override
  void dispose() {
    pay.removeListener(_heard);
    super.dispose();
  }

  void _heard() {
    if (!mounted) return;
    final s = pay.step;
    if (s == _was) return;
    _was = s;
    if (!_mine) return;
    if (s == PayStep.done) {
      toast(context, '${tr('جزاك الله خيرًا وبارك فيك')}. ${tr('وصل دعمك')} \u2066${pay.price(pay.made)}\u2069');
      _mine = false;
      pay.rest();
    } else if (s == PayStep.failed) {
      toast(context, tr('لم يتم الدفع. حاول مرة أخرى.'));
      pay.rest();
    } else if (s == PayStep.waiting) {
      toast(context, tr('طلبك عند المتجر، ويتم حين تكتمل الموافقة عليه.'));
      pay.rest();
    }
  }

  Future<void> _give(int d) async {
    if (pay.step == PayStep.busy || !pay.has(d)) return;
    HapticFeedback.selectionClick();
    _mine = true;
    pay.give(d, await SupportPay.lastName());
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    const gold = Color(0xFFB8893A);
    final ink = dark ? const Color(0xFFF1D9A6) : const Color(0xFF7A5A1E);
    void page() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SupportScreen()));
    Widget pill(String label, VoidCallback? onTap, {bool line = false}) => Opacity(
          opacity: onTap == null ? 0.5 : 1,
          child: Material(
            color: line ? Colors.transparent : gold.withValues(alpha: dark ? 0.26 : 0.14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: line ? BorderSide(color: gold.withValues(alpha: 0.55)) : BorderSide.none),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: ink)),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: ListenableBuilder(
        listenable: pay,
        builder: (context, _) {
          // the store did not open on this phone: the page says why and tries again
          if (pay.closed) return Align(alignment: AlignmentDirectional.centerStart, child: pill(tr('ادعم التطبيق'), page, line: true));
          final busy = pay.step == PayStep.busy || !pay.ready;
          return Wrap(spacing: 8, runSpacing: 8, children: [
            for (final d in kSupportMain.take(4))
              if (!pay.ready || pay.has(d)) pill('\u2066${pay.price(d)}\u2069', busy ? null : () => _give(d)),
            pill(tr('مبلغ آخر'), page, line: true),
          ]);
        },
      ),
    );
  }
}

/// «إنشاء الآن»: the video of the ayahs he asked for, made here in the talk by the app's own maker (the one of
/// «مشاهدة») and kept in the phone's photos; or taken with the same choices to «القرآن كروما».
class _Film extends StatefulWidget {
  final String act;
  const _Film(this.act, {super.key});
  @override
  State<_Film> createState() => _FilmState();
}

class _FilmState extends State<_Film> {
  late final List<String> _p = widget.act.split('|');
  late final int s = int.tryParse(_p.length > 2 ? _p[2] : '') ?? 1;
  late final int a = int.tryParse(_p.length > 3 ? _p[3] : '') ?? 1;
  late final int b = int.tryParse(_p.length > 4 ? _p[4] : '') ?? a;
  late Reciter who = Reciters.I.byId(_p.length > 1 ? _p[1] : '') ?? Reciters.I.current;
  final ex = StageExport.I;
  bool _mine = false;
  String? _end;
  bool _ok = false;
  int _began = 0;

  bool get _whole => a == 1 && b == QuranData.I.surahCount[s];

  @override
  void initState() {
    super.initState();
    WatchBgs.I.load().then((_) => mounted ? setState(() {}) : null);
    ex.addListener(_tell);
  }

  @override
  void dispose() {
    ex.removeListener(_tell);
    super.dispose();
  }

  void _tell() {
    if (mounted && _mine) setState(() {});
  }

  Future<void> _make() async {
    if (ex.busy) {
      toast(context, tr('يُصنع فيديو الآن؛ انتظر حتى يتم.'));
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _mine = true;
      _end = null;
      _began = DateTime.now().millisecondsSinceEpoch;
    });
    String? err;
    try {
      err = await ex.run(s, who, keep: true, from: a, to: b);
    } catch (_) {
      err = 'تعذّر التجهيز. تأكد من اتصال الشبكة ثم أعد المحاولة.';
    }
    if (!mounted) return;
    setState(() {
      _mine = false;
      _ok = err == null;
      _end = err == null ? tr('حُفظ الفيديو في تطبيق الصور، وتجده في آخر صورك وفي ألبوم «الفيديوهات».') : tr(err).replaceAll('{n}', '${ex.needMb}');
    });
  }

  Future<void> _reciter() async {
    final r = await pickReciterFor(context, surah: s, now: who);
    if (r != null && mounted) setState(() => who = r);
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final soft = softInk(context);
    final ink = dark ? Color.lerp(kAskTone, Colors.white, 0.45)! : kAskTone;
    final busy = _mine && ex.busy;
    Widget chip(IconData icon, String label, VoidCallback? onTap, {bool strong = false}) => Opacity(
          opacity: onTap == null ? 0.45 : 1,
          child: Material(
            color: strong ? (dark ? const Color(0xFFF1EEE7) : const Color(0xFF1F1B14)) : kAskTone.withValues(alpha: dark ? 0.24 : 0.10),
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 14, 9),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icon, size: 18, color: strong ? (dark ? Colors.black : Colors.white) : ink),
                  const SizedBox(width: 8),
                  Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: strong ? (dark ? Colors.black : Colors.white) : ink)),
                ]),
              ),
            ),
          ),
        );
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 64, child: Text(tr(k), style: TextStyle(fontSize: 12.5, color: soft))),
            Expanded(child: Text(v, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.5))),
          ]),
        );
    final here = StageExport.supported;
    final can = _whole || who.perAyah;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SoftCard(
        radius: 22,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          row('السورة', surahName(s)),
          row('الآيات', _whole ? tr('السورة كلها') : (a == b ? '${tr('الآية')} ${ar(a)}' : '${ar(a)} - ${ar(b)}')),
          row('القارئ', who.name),
          row('الخلفية', tr(WatchBgs.I.current.name)),
          if (here && !can)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 4),
              child: Text(tr('مقطع من آيات يُصنع بقارئ مرتَّب آيةً بآية. غيّر القارئ، أو اطلب السورة كلها.'), style: TextStyle(fontSize: 12.5, height: 1.6, color: soft)),
            ),
          if (!here)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 4),
              child: Text(tr('صنع الفيديو هنا على الآيفون الآن. وعلى هذا الهاتف يُصنع في «القرآن كروما» بما اخترت.'), style: TextStyle(fontSize: 12.5, height: 1.6, color: soft)),
            ),
          const SizedBox(height: 8),
          if (busy) ...[
            ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: ex.progress, minHeight: 6, color: kAskTone, backgroundColor: kAskTone.withValues(alpha: 0.16))),
            const SizedBox(height: 8),
            Row(children: [
              // what is being done now, in the same moving line as an answer on its way
              Expanded(child: AskWorkingLine(step: tr(ex.what.isEmpty ? 'يبدأ' : ex.what), since: _began)),
              TextButton(onPressed: ex.cancel, child: Text(tr('إيقاف'), style: const TextStyle(fontWeight: FontWeight.w800))),
            ]),
          ] else
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (here) chip(Sf.movie_creation_rounded, tr('إنشاء الآن'), can ? _make : null, strong: true),
              chip(Sf.headphones_rounded, tr('غيّر القارئ'), _reciter),
              chip(Sf.palette_rounded, tr('الخلفية والخط'), () async {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ShareSurahScreen(s: s, tab: 1)));
                if (mounted) setState(() {});
              }),
              chip(Sf.ios_share_rounded, tr('افتح في القرآن كروما'), () => openChroma(context, surah: s, ayah: a, to: b), strong: !here),
            ]),
          if (_end != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(_ok ? Sf.check_circle_rounded : Sf.info_outline_rounded, size: 18, color: _ok ? kEmerald : soft),
                const SizedBox(width: 8),
                Expanded(child: Text(_end!, style: const TextStyle(fontSize: 13.5, height: 1.6, fontWeight: FontWeight.w600))),
              ]),
            ),
        ]),
      ),
    );
  }
}

/// The source under an answer taken from a book: a press opens the book at that very page (asked 2027-01-01). A book
/// that is not on the phone yet is brought first, as the library brings it.
class _BookChip extends StatefulWidget {
  final String act;
  const _BookChip(this.act);
  @override
  State<_BookChip> createState() => _BookChipState();
}

class _BookChipState extends State<_BookChip> {
  late final List<String> _p = widget.act.split('|');
  String get _id => _p.length > 1 ? _p[1] : '';
  int get _page => int.tryParse(_p.length > 2 ? _p[2] : '') ?? 0;
  String get _printed => _p.length > 3 ? _p[3] : '';
  bool _busy = false;

  String get _title {
    for (final b in AskBooks.I.books) {
      if (b['id'] == _id) return '${b['t']}';
    }
    return Kutub.I.info(_id)?.title ?? tr('الكتاب');
  }

  Future<void> _open() async {
    if (_busy) return;
    HapticFeedback.selectionClick();
    setState(() => _busy = true);
    final k = Kutub.I;
    try {
      var b = await k.open(_id);
      if (b == null) {
        if (k.list.isEmpty) await k.load();
        final info = k.info(_id);
        if (!mounted) return;
        if (info == null) {
          toast(context, tr('تعذّر فتح الكتاب. تأكد من الاتصال.'));
          return;
        }
        toast(context, tr('يُحمَّل الكتاب…'));
        final ok = await k.download(info);
        if (!mounted) return;
        if (!ok) {
          toast(context, tr('تعذّر التحميل. تأكد من الاتصال ثم أعد المحاولة'));
          return;
        }
        b = await k.open(_id);
      }
      if (b == null || !mounted) return;
      final book = b;
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => KitabPageScreen(id: _id, book: book, start: _page.clamp(0, book.pages.length - 1))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final ink = dark ? Color.lerp(kAskTone, Colors.white, 0.45)! : kAskTone;
    return Material(
      color: kAskTone.withValues(alpha: dark ? 0.24 : 0.10),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: _open,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 10, 9),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _busy ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: ink)) : Icon(Sf.menu_book_rounded, size: 18, color: ink),
            const SizedBox(width: 8),
            Flexible(child: Text('$_title${_printed.isEmpty ? '' : '، ${tr('ص')} $_printed'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: ink))),
            const SizedBox(width: 4),
            FwdIcon(size: 16, color: ink),
          ]),
        ),
      ),
    );
  }
}
