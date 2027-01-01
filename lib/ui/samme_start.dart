import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:flutter/services.dart';
import '../demo.dart' show Demo;
import '../services/hifz_store.dart';
import '../services/notify.dart';
import '../services/prayer_ctl.dart';
import '../services/settings.dart';
import '../services/store.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'hifz.dart' show HifzPickScreen, cycleName, remindName;
import 'max_gate.dart';
import 'page_route.dart';
import 'sf.dart';

/// The first time «سمّع» is opened (asked 2027-01-01): what he has memorized, when he is reminded and in how long
/// he goes round it, and how he likes to be heard; then the strongest model is brought. Every choice here is one
/// of the app's own settings, and all of them can be changed later from their places.
class SammeStart extends StatefulWidget {
  const SammeStart({super.key});

  /// For the picture tests: the step shown first.
  static int peek = 0;
  static bool _open = false;

  static Future<void> maybe(BuildContext context) async {
    if (_open || AppSettings.shots || Demo.on) return;
    _open = true;
    try {
      await HifzStore.I.load();
      if (AppSettings.I.numOf('sammeStart') == 0) {
        // one who already told the app what he has memorized is not asked again
        if (!HifzStore.I.asked && context.mounted) {
          await Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const SammeStart()));
        }
        AppSettings.I.setNum('sammeStart', 1);
      }
      if (context.mounted) await MaxGate.pass(context);
    } finally {
      _open = false;
    }
  }

  @override
  State<SammeStart> createState() => _SammeStartState();
}

class _SammeStartState extends State<SammeStart> {
  late final PageController _pc = PageController(initialPage: SammeStart.peek);
  late int _step = SammeStart.peek;
  int _know = -1; // 0 not begun, 1 juz 30, 2 juz 29 and 30, 3 the last five, 4 all of it, 5 he picks himself
  int _rem = HifzStore.I.remind, _cycle = HifzStore.I.cycle;
  late bool _prompter = AppSettings.I.tasPrompter, _next = AppSettings.I.tasAutoNext, _tk = AppSettings.I.tasTashkeel, _chime = AppSettings.I.tasChime, _buzz = AppSettings.I.tasVibrate;

  static const _knows = [
    ('لم أبدأ الحفظ بعد', 'نبدأ معك بطريقة الحفظ خطوة خطوة', Sf.flag_rounded),
    ('جزء عمّ', 'الجزء 30', Sf.menu_book_rounded),
    ('جزء عمّ وتبارك', 'الجزءان 29 و30', Sf.menu_book_rounded),
    ('الأجزاء الخمسة الأخيرة', 'من الجزء 26 إلى 30', Sf.auto_stories_rounded),
    ('القرآن كاملًا', 'الأجزاء الثلاثون', Sf.auto_stories_rounded),
    ('أختار بنفسي', 'أجزاء وأرباع وسور بعينها', Sf.rule_rounded),
  ];

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _to(int i) {
    HapticFeedback.selectionClick();
    setState(() => _step = i);
    _pc.animateToPage(i, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  Future<void> _done() async {
    final h = HifzStore.I, a = AppSettings.I;
    a.tasPrompter = _prompter;
    a.tasAutoNext = _next;
    a.tasTashkeel = _tk;
    a.tasChime = _chime;
    a.tasVibrate = _buzz;
    if (_know >= 0 && _know < 5) {
      final js = switch (_know) { 1 => [30], 2 => [29, 30], 3 => [26, 27, 28, 29, 30], 4 => [for (var j = 1; j <= 30; j++) j], _ => <int>[] };
      h.choose({for (final j in js) ...HifzStore.quartersOfJuz(j)}, UserStore.I.memorized);
    }
    h.setCycle(_cycle);
    if (_rem >= 0) await Notify.ask();
    h.setRemind(_rem);
    if (!mounted) return;
    if (_know == 5) await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HifzPickScreen()));
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _pickTime() async {
    final was = _rem >= 0 && _rem < 2000 ? TimeOfDay(hour: _rem ~/ 60, minute: _rem % 60) : const TimeOfDay(hour: 17, minute: 0);
    final t = await showTimePicker(context: context, initialTime: was);
    if (t != null && mounted) setState(() => _rem = t.hour * 60 + t.minute);
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context), soft = softInk(context);
    final dark = isDark(context);
    final ink = dark ? Colors.white : const Color(0xFF1B1B1D);

    Widget head(String t, String sub) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(t), style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: ink, height: 1.45)),
            const SizedBox(height: 4),
            Text(tr(sub), style: TextStyle(fontSize: 14.5, color: soft, height: 1.75)),
          ]),
        );

    Widget pick({required bool on, required String title, String? sub, IconData? icon, required VoidCallback onTap}) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 9),
          child: GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
              decoration: BoxDecoration(
                color: on ? brown.withValues(alpha: dark ? 0.24 : 0.1) : Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: on ? brown : ink.withValues(alpha: 0.07), width: on ? 1.6 : 1),
              ),
              child: Row(children: [
                if (icon != null) ...[Icon(icon, size: 24, color: on ? brown : soft), const SizedBox(width: 14)],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr(title), style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: ink, height: 1.5)),
                    if (sub != null) Text(tr(sub), style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
                  ]),
                ),
                Icon(on ? Sf.check_circle_rounded : Sf.chevron_left_rounded, size: on ? 24 : 20, color: on ? brown : soft.withValues(alpha: 0.5)),
              ]),
            ),
          ),
        );

    Widget sw(String title, String sub, bool v, ValueChanged<bool> f, {bool last = false}) => Column(children: [
          SwitchListTile.adaptive(
            contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 2, 10, 2),
            title: Text(tr(title), style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: ink, height: 1.5)),
            subtitle: Text(tr(sub), style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
            value: v,
            activeTrackColor: Pills.green(context),
            onChanged: (x) => setState(() => f(x)),
          ),
          if (!last) Divider(height: 1, indent: 16, endIndent: 16, color: ink.withValues(alpha: 0.07)),
        ]);

    final pages = <Widget>[
      // ---- what he has memorized
      ListView(padding: const EdgeInsets.only(bottom: 16), children: [
        head('ماذا تحفظ من القرآن؟', 'نرتّب لك منه مراجعة كل يوم، ونختبرك فيه، ونذكّرك بما طال عهدك به.'),
        for (final (i, k) in _knows.indexed) pick(on: _know == i, title: k.$1, sub: k.$2, icon: k.$3, onTap: () => setState(() => _know = i)),
      ]),
      // ---- when he is reminded, and in how long he goes round it
      ListView(padding: const EdgeInsets.only(bottom: 16), children: [
        head('متى نذكّرك بمراجعتك؟', 'تذكير واحد في اليوم بما عليك مراجعته، في الوقت الذي يناسبك.'),
        for (final (i, p) in HifzStore.prayers.indexed)
          pick(
            on: _rem == 2000 + i,
            title: '${tr('بعد صلاة')} ${tr(p)}',
            icon: i == 0 ? Sf.wb_twilight_rounded : (i < 3 ? Sf.wb_sunny_rounded : (i == 3 ? Sf.wb_twilight_rounded : Sf.nights_stay_rounded)),
            onTap: () => setState(() => _rem = 2000 + i),
          ),
        pick(on: _rem >= 0 && _rem < 2000, title: _rem >= 0 && _rem < 2000 ? remindName(_rem) : 'وقت أحدده', icon: Sf.schedule_rounded, onTap: _pickTime),
        pick(on: _rem < 0, title: 'بلا تذكير', onTap: () => setState(() => _rem = -1)),
        if (_rem >= 2000 && !PrayerCtl.I.ready)
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 0, 26, 8),
            child: Text(tr('حدّد موقعك في «أوقات الصلاة» ليُعرف وقت كل صلاة، وإلا لم يصلك التذكير.'), style: TextStyle(fontSize: 12.5, color: Colors.orange.shade800, height: 1.7)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 8),
          child: Text(tr('تختم مراجعة محفوظك كل'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: ink)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Pills<int>(values: HifzStore.cycles, selected: _cycle, label: cycleName, onChanged: (v) => setState(() => _cycle = v)),
        ),
      ]),
      // ---- how he likes to be heard
      ListView(padding: const EdgeInsets.only(bottom: 16), children: [
        head('كيف تحب التسميع؟', 'اضبطه مرة واحدة، وغيّره متى شئت من خيارات التسميع.'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SoftCard(
            radius: 24,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              sw('حاسبني على التشكيل', 'يلوّن الكلمة إذا أخطأت في حركتها', _tk, (x) => _tk = x),
              sw('لقّنّي إذا توقفت', 'يقرأ لك القارئ الآية حين يطول سكوتك', _prompter, (x) => _prompter = x),
              sw('انتقل إلى الصفحة التالية وحدك', 'تسمّع صفحة بعد صفحة بلا لمس', _next, (x) => _next = x),
              sw('صوت عند البدء والانتهاء', 'نغمة قصيرة حين يُفتح الميكروفون ويُغلق', _chime, (x) => _chime = x),
              sw('اهتزاز عند الخطأ', 'تنبيه خفيف في يدك', _buzz, (x) => _buzz = x, last: true),
            ]),
          ),
        ),
      ]),
    ];
    final last = _step == pages.length - 1;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(24, 10, 10, 6),
              child: Row(children: [
                for (var i = 0; i < pages.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsetsDirectional.only(end: 6),
                    width: i == _step ? 26 : 8,
                    height: 8,
                    decoration: BoxDecoration(color: i <= _step ? brown : brown.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(4)),
                  ),
                const Spacer(),
                TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('تخطَّ'), style: TextStyle(color: soft, fontWeight: FontWeight.w800))),
              ]),
            ),
            Expanded(child: PageView(controller: _pc, physics: const NeverScrollableScrollPhysics(), children: pages)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
              child: Row(children: [
                if (_step > 0)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 10),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(shape: const StadiumBorder(), minimumSize: const Size(96, 54)),
                      onPressed: () => _to(_step - 1),
                      child: Text(tr('السابق'), style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(shape: const StadiumBorder(), minimumSize: const Size.fromHeight(54)),
                    onPressed: last ? _done : () => _to(_step + 1),
                    child: Text(tr(last ? 'ابدأ' : 'التالي'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5)),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
