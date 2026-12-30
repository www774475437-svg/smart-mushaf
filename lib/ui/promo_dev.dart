import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;

import '../services/err_log.dart';
import '../services/promo.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'durar_forum.dart' show DmScreen;
import 'page_route.dart';
import 'umrah.dart' show KiswahCard, UmrahPeople, UmrahStats, kUmrahPrizes, umrahNum;
import 'umrah_tree.dart';

/// «بطاقة الإعلان» in the developer's box: the card that stands first at the head of «تصفح» for
/// everyone (the Umrah offers, or any announcement). He writes its words and its link, and shows or
/// hides it; a look at it as it will stand is under the fields.
class PromoDevScreen extends StatefulWidget {
  const PromoDevScreen({super.key});
  @override
  State<PromoDevScreen> createState() => _PromoDevScreenState();
}

class _PromoDevScreenState extends State<PromoDevScreen> {
  final p = PromoStore.I;
  late final _title = TextEditingController(text: p.title);
  late final _text = TextEditingController(text: p.text);
  late final _button = TextEditingController(text: p.button);
  late final _link = TextEditingController(text: p.link);
  late final _terms = TextEditingController(text: p.terms);
  late final _ends = TextEditingController(text: p.ends);
  late final _winners = TextEditingController(text: p.winners);
  late final _drawAt = TextEditingController(text: p.drawAt);
  late final _gate = TextEditingController(text: '${p.gate}');
  bool _drawing = false;
  String _drawNote = '';
  late bool _on = p.on;
  late bool _umrah = p.umrah;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    _button.dispose();
    _link.dispose();
    _terms.dispose();
    _ends.dispose();
    _winners.dispose();
    _drawAt.dispose();
    _gate.dispose();
    super.dispose();
  }

  /// The draw is his alone: those who reached the gate, each with his chances; he sees who came out and
  /// may draw again; nothing reaches the readers until he saves, and then only at the time he set.
  Future<void> _draw() async {
    if (_drawing) return;
    setState(() => _drawing = true);
    final all = await UmrahPeople.eligible();
    if (!mounted) return;
    setState(() => _drawing = false);
    if (all == null) {
      toast(context, tr('تعذّر السحب، تأكد من الإنترنت'));
      return;
    }
    if (all.isEmpty) {
      toast(context, tr('لم يبلغ أحد درجة السحب بعد'));
      return;
    }
    final won = UmrahPeople.pick(all, kUmrahPrizes.length);
    setState(() {
      _winners.text = [for (var i = 0; i < won.length; i++) '${kUmrahPrizes[i]}: ${won[i].$1}${won[i].$2.isEmpty ? '' : ' (${won[i].$2})'}'].join('\n');
      _drawNote = '${tr('دخل السحب')} ${ar(all.length)}\n${[for (final w in won) '${w.$1}: ${tr('انضم برابطه')} ${ar(w.$5)} (${tr('منهم بحساب')} ${ar(w.$4)})، ${tr('درجات استعماله')} ${ar(w.$6)}، ${tr('فرصه')} ${ar(w.$3)}'].join('\n')}';
    });
  }

  Future<void> _save() async {
    final link = _link.text.trim();
    if (_on && _title.text.trim().isEmpty) {
      toast(context, tr('اكتب عنوان الإعلان أولًا'));
      return;
    }
    if (_umrah && _ends.text.trim().isNotEmpty && DateTime.tryParse(_ends.text.trim()) == null) {
      toast(context, tr('اكتب آخر يوم هكذا: 2027-01-31'));
      return;
    }
    if (_umrah && _drawAt.text.trim().isNotEmpty && DateTime.tryParse('${_drawAt.text.trim().replaceFirst(' ', 'T')}:00+03:00') == null) {
      toast(context, tr('اكتب وقت الإعلان هكذا: 2027-01-31 21:00'));
      return;
    }
    if (link.isNotEmpty && !link.startsWith('https://')) {
      toast(context, tr('الرابط يبدأ بـ https://'));
      return;
    }
    setState(() => _busy = true);
    final ok = await p.save(on: _on, title: _title.text, text: _text.text, button: _button.text, link: link, umrah: _umrah, terms: _terms.text, ends: _ends.text, winners: _umrah ? _winners.text : '', drawAt: _umrah ? _drawAt.text : '', gate: int.tryParse(_gate.text.trim()) ?? 25);
    if (!mounted) return;
    setState(() => _busy = false);
    toast(context, tr(ok ? 'حُفظ، ويراه الجميع الآن' : 'تعذّر الحفظ، تأكد من الإنترنت'));
  }

  Widget _field(TextEditingController c, String label, {String hint = '', int lines = 1, int max = 60}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          minLines: lines,
          maxLines: lines,
          maxLength: max,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: tr(label), hintText: hint.isEmpty ? null : tr(hint), counterText: ''),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: GlassAppBar(title: Text(tr('بطاقة الإعلان'))),
        body: ListView(padding: EdgeInsets.fromLTRB(16, 10, 16, barRoom(context) + 20), children: [
          SoftCard(
            padding: const EdgeInsets.fromLTRB(6, 2, 6, 2),
            child: SwitchListTile(
              title: Text(tr('تظهر للجميع في أعلى «تصفح»'), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(tr('أول بطاقة في الشريط العلوي')),
              value: _on,
              onChanged: (v) => setState(() => _on = v),
            ),
          ),
          const SizedBox(height: 10),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(6, 2, 6, 2),
            child: SwitchListTile(
              title: Text(tr('البطاقة لمسابقة العمرة'), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(tr('زرّها يفتح صفحة المسابقة داخل التطبيق: التسجيل، ورابط كل مشارك وعدد من جاء عن طريقه')),
              value: _umrah,
              onChanged: (v) => setState(() => _umrah = v),
            ),
          ),
          const SizedBox(height: 14),
          _field(_title, 'العنوان', hint: 'مثل: عمرة رمضان مع مكتب …', max: 40),
          _field(_text, 'السطر تحته', hint: 'سطر أو سطران عن العرض', lines: 2, max: 110),
          _field(_button, 'كلمة الزر', hint: 'مثل: التفاصيل', max: 18),
          if (!_umrah) _field(_link, 'الرابط الذي يفتحه الزر', hint: 'https://', max: 300),
          if (_umrah) _field(_ends, 'آخر يوم للمسابقة', hint: '2027-01-31', max: 10),
          if (_umrah) _field(_terms, 'شروط المسابقة', hint: 'اتركها فارغة لتظهر الشروط الجاهزة، أو اكتب شروطك', lines: 6, max: 900),
          if (_umrah) _field(_gate, 'درجة دخول السحب، بالآلاف', hint: '15', max: 4),
          if (_umrah)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SoftButton(
                  label: tr('إحصاءات المسابقة'),
                  icon: Sf.bar_chart_rounded,
                  soft: true,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const UmrahStatsScreen()))),
            ),
          if (_umrah) _field(_drawAt, 'وقت إعلان الفائزين بتوقيت مكة', hint: '2027-01-31 21:00', max: 16),
          if (_umrah)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SoftButton(label: _drawing ? tr('جارٍ السحب…') : tr('اسحب الفائزين'), icon: Sf.refresh_rounded, onTap: _drawing ? null : _draw),
            ),
          if (_umrah && _drawNote.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text(_drawNote, style: TextStyle(fontSize: 12.5, height: 1.7, color: softInk(context))),
            ),
          if (_umrah) _field(_winners, 'الفائزون (سطر لكل فائز)', hint: 'تظهر للناس بعد أن تحفظ، وفي الوقت الذي كتبته', lines: 5, max: 600),
          if (_umrah)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(tr('السحب عندك وحدك: اضغط «اسحب الفائزين» فترى من خرج، وأعده إن شئت أو عدّل الأسماء. لا يراهم أحد حتى تحفظ، ثم يظهرون للجميع في وقت الإعلان.'), style: TextStyle(fontSize: 12.5, height: 1.7, color: softInk(context))),
            ),
          if (_umrah)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(tr('من يسجّل يصلك اسمه وبلده ورمز رابطه رسالةً في «الرسائل» عندك، والفائز يرسل رقمه بعد إعلان الأسماء.'), style: TextStyle(fontSize: 12.5, height: 1.7, color: softInk(context))),
            ),
          const SizedBox(height: 4),
          Text(tr('كما ستظهر'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: softInk(context))),
          const SizedBox(height: 8),
          PromoFace(
              title: _title.text.trim().isEmpty ? tr('العنوان') : _title.text.trim(),
              text: _text.text.trim(),
              button: _button.text.trim().isEmpty ? tr('التفاصيل') : _button.text.trim(),
              kaaba: _umrah),
          const SizedBox(height: 18),
          SoftButton(label: tr(_busy ? 'جارٍ الحفظ…' : 'احفظ'), icon: Sf.check_rounded, onTap: _busy ? null : _save),
        ]),
      );
}

/// The colour the developer's card had at first; kept for what still names it.
const kPromoTone = Color(0xFF1E6B52);

/// The developer's card as it stands at the head of «تصفح»: a pane in the app's own colour, the same
/// as the heads of its pages, with the app's own button on it. The look under the fields and the card
/// itself are this one widget, so what he sees is what everyone gets.
class PromoFace extends StatelessWidget {
  final String title, text, button;
  final VoidCallback? onTap;

  /// The card of the Umrah contest: the Kaaba stands as its mark, and the days left beside its button.
  final bool kaaba;
  final String note;

  /// The mark of another card of the strip, drawn in the same place and to the same measure.
  final Widget? art;
  final double artWidth;
  const PromoFace({super.key, required this.title, required this.text, required this.button, this.onTap, this.kaaba = false, this.note = '', this.art, this.artWidth = 84});
  @override
  Widget build(BuildContext context) {
    final tone = paneTone(context);
    final on = ThemeData.estimateBrightnessForColor(tone) == Brightness.dark ? Colors.white : const Color(0xFF1F1B14);
    return SizedBox(
      height: 148,
      child: DarkHead(
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              art != null
                  ? SizedBox(width: artWidth, child: Align(alignment: Alignment.topCenter, child: art))
                  : kaaba
                  ? Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Transform.rotate(
                        angle: -0.10,
                        child: DecoratedBox(
                          decoration: BoxDecoration(boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 10, offset: const Offset(0, 6))]),
                          child: const KiswahCard(width: 78, name: '', code: ''),
                        ),
                      ),
                    )
                  : TintSquare(Sf.mosque_rounded, tone, size: 50),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: paneInk(context), fontSize: 18, fontWeight: FontWeight.w800, height: 1.4)),
                  const SizedBox(height: 2),
                  if (text.isNotEmpty) Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: softInk(context), fontSize: 12.5, height: 1.6)),
                  const Spacer(),
                  if (button.isNotEmpty)
                    Row(children: [
                    Container(
                      padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 9, 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(tone, Colors.white, 0.10)!, tone]),
                        boxShadow: [BoxShadow(color: tone.withValues(alpha: 0.24), blurRadius: 10, offset: const Offset(0, 4))],
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(button, style: TextStyle(color: on, fontSize: 12.5, fontWeight: FontWeight.w800)),
                        const SizedBox(width: 2),
                        FwdIcon(color: on, size: 15),
                      ]),
                    ),
                    if (note.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      Flexible(
                        // a short one is made a little smaller on a narrow phone rather than cut
                        child: note.length < 26
                            ? FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(note, maxLines: 1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: softInk(context))))
                            : Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: softInk(context))),
                      ),
                    ],
                    ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}


/// «بلاغات أسماء المسابقة» in the developer's box: the names readers said are unfit, one line for a
/// name with how many said so (not a line for each report), the most reported first.
class UmrahFlagsScreen extends StatefulWidget {
  const UmrahFlagsScreen({super.key});
  @override
  State<UmrahFlagsScreen> createState() => _UmrahFlagsScreenState();
}

class _UmrahFlagsScreenState extends State<UmrahFlagsScreen> {
  List<(String, String, String, int)>? _l;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = await UmrahPeople.flagged();
    if (!mounted) return;
    setState(() {
      _l = l ?? const [];
      _failed = l == null;
    });
  }

  Future<void> _settle((String, String, String, int) e, bool drop) async {
    final ok = await UmrahPeople.settleFlag(e.$1, drop: drop);
    if (!mounted) return;
    if (!ok) return toast(context, tr('تعذّر الحفظ، تأكد من الإنترنت'));
    setState(() => _l = [...?_l]..remove(e));
    toast(context, drop ? tr('حُذف الاسم من المشاركين') : tr('أُبقي الاسم ومُسحت بلاغاته'));
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final l = _l;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('بلاغات أسماء المسابقة'))),
      body: l == null
          ? const Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)))
          : ListView(padding: EdgeInsets.fromLTRB(16, 12, 16, barRoom(context) + 24), children: [
              if (l.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 60),
                  child: Text(_failed ? tr('تعذّر الجلب، تأكد من الإنترنت') : tr('لا بلاغات على الأسماء'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: soft)),
                ),
              for (final e in l)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SoftCard(
                    radius: 22,
                    padding: const EdgeInsets.fromLTRB(16, 13, 16, 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(e.$2, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.5))),
                        Text('${tr('بلّغوا عنه')} ${ar(e.$4)}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: brownOf(context))),
                      ]),
                      if (e.$3.isNotEmpty) Text(e.$3, style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(child: SoftButton(label: tr('احذف الاسم'), height: 44, onTap: () => _settle(e, true))),
                        const SizedBox(width: 10),
                        Expanded(child: SoftButton(label: tr('الاسم سليم'), soft: true, height: 44, onTap: () => _settle(e, false))),
                      ]),
                    ]),
                  ),
                ),
            ]),
    );
  }
}

/// «أعطال التطبيق»: for the developer alone. Every fault the app caught at its readers, one line for each
/// kind: what failed, where, on which phone and version it was last seen, and how many times.
class ErrsScreen extends StatefulWidget {
  const ErrsScreen({super.key});

  /// For the pictures only.
  static List<ErrRow>? peek;
  @override
  State<ErrsScreen> createState() => _ErrsScreenState();
}

class _ErrsScreenState extends State<ErrsScreen> {
  List<ErrRow>? _l;
  bool _failed = false, _busy = false;

  /// The section in sight: 0 the grave faults, 1 the middling, 2 the light. None chosen yet: the gravest that has any.
  int? _tab;

  static const _tones = [Color(0xFFB3261E), Color(0xFFE0790B), Color(0xFFC79A00)];
  static const _names = ['شديد', 'متوسط', 'خفيف'];
  static const _says = [
    'يوقف التطبيق أو يكسر شيئًا فيه: يُصلح أولًا.',
    'ميزة لم تعمل مرة والتطبيق باقٍ يعمل.',
    'تأخر في الرسم (تقطيع) على هاتف ضعيف، ولا يتعطل معه شيء.',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = ErrsScreen.peek ?? await ErrLog.list();
    if (!mounted) return;
    setState(() {
      _l = l ?? const [];
      _failed = l == null;
    });
  }

  Future<void> _dropAll(List<ErrRow> rows) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (x) => GlassDialog(
        title: Text('${tr('حذف كل ما في خانة')} «${tr(_names[_tab ?? 0])}»؟'),
        content: Text('${tr('عددها')} ${ar(rows.length)}. ${tr('تُحذف من هذه القائمة ولا ترجع. وما يتكرر بعد ذلك عند القرّاء يظهر من جديد.')}', textAlign: TextAlign.center),
        actions: [
          TextButton(onPressed: () => Navigator.pop(x, false), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(x, true), child: Text(tr('احذف'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final gone = <ErrRow>[];
    for (var i = 0; i < rows.length; i += 8) {
      final part = rows.sublist(i, i + 8 > rows.length ? rows.length : i + 8);
      final r = await Future.wait([for (final e in part) ErrLog.drop(e.$1)]);
      for (var k = 0; k < part.length; k++) {
        if (r[k]) gone.add(part[k]);
      }
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _l = [...?_l]..removeWhere(gone.contains);
    });
    if (gone.length < rows.length) toast(context, tr('تعذّر حذف بعضها، تأكد من الإنترنت'));
  }

  static String _day(int ms) {
    if (ms <= 0) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final l = _l;
    if (l == null) {
      return Scaffold(
        appBar: GlassAppBar(title: Text(tr('أعطال التطبيق'))),
        body: const Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    final parts = [for (var k = 0; k < 3; k++) [for (final e in l) if (errGrade(e.$2) == k) e]];
    final tab = _tab ?? (parts[0].isNotEmpty ? 0 : (parts[1].isNotEmpty ? 1 : (parts[2].isNotEmpty ? 2 : 0)));
    final rows = parts[tab];
    final tone = _tones[tab];
    Widget box(int k) {
      final on = k == tab;
      final times = parts[k].fold(0, (a, e) => a + e.$6);
      return Expanded(
        child: SoftCard(
          radius: 22,
          onTap: () => setState(() => _tab = k),
          padding: EdgeInsets.zero,
          child: Container(
            padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: on ? _tones[k] : Colors.transparent, width: 2), color: on ? _tones[k].withValues(alpha: 0.08) : null),
            child: Column(children: [
              Container(width: 12, height: 12, decoration: BoxDecoration(color: _tones[k], shape: BoxShape.circle)),
              const SizedBox(height: 6),
              Text(ar(parts[k].length), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.2, color: _tones[k])),
              Text(tr(_names[k]), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, height: 1.5)),
              Text('${ar(times)} ${tr('مرة')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: soft, height: 1.5)),
            ]),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('أعطال التطبيق'))),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 12, 16, barRoom(context) + 24), children: [
        Row(children: [box(0), const SizedBox(width: 10), box(1), const SizedBox(width: 10), box(2)]),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
          child: Text('${tr(_says[tab])} ${tr('العدد الكبير عدد الأعطال المختلفة، و«مرة» عدد الهواتف والأيام التي وقع فيها. لا يُرسل شيء مما يقرؤه القارئ أو يكتبه.')}', style: TextStyle(fontSize: 12.5, height: 1.7, color: soft)),
        ),
        if (rows.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: SoftButton(label: _busy ? tr('جارٍ الحذف…') : '${tr('أُصلحت كلها، احذف الخانة')} (${ar(rows.length)})', soft: true, height: 44, onTap: _busy ? () {} : () => _dropAll(rows)),
          ),
        const SizedBox(height: 10),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 40),
            child: Text(_failed ? tr('تعذّر الجلب، تأكد من الإنترنت') : (l.isEmpty ? tr('لا أعطال مسجّلة') : tr('لا شيء في هذه الخانة')), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: soft)),
          ),
        for (final e in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftCard(
              radius: 22,
              padding: const EdgeInsets.fromLTRB(16, 13, 16, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(tr(e.$2), maxLines: 4, overflow: TextOverflow.ellipsis, textDirection: RegExp('[\u0600-\u06FF]').hasMatch(e.$2) ? TextDirection.rtl : TextDirection.ltr, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, height: 1.5))),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: tone.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(12)),
                    child: Text('${ar(e.$6)} ${tr('مرة')}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: tone, height: 1.3)),
                  ),
                ]),
                const SizedBox(height: 6),
                if (e.$3.isNotEmpty) Text('${tr('أين')}: ${e.$3}', textDirection: TextDirection.rtl, style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
                if (e.$4.isNotEmpty) Text('${tr('الهاتف')}: ${e.$4}', style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
                Text([if (e.$5.isNotEmpty) '${tr('الإصدار')} ${e.$5}', if (e.$7 > 0) '${tr('آخر مرة')} ${_day(e.$7)}'].join(' • '), style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
                const SizedBox(height: 10),
                // the reader it last came from, where he has an account: a word to him inside the app
                if ((ErrLog.who[e.$1] ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SoftButton(
                        label: tr('راسل صاحب العطل'),
                        icon: Sf.mail_outline_rounded,
                        height: 44,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DmScreen(who: ErrLog.who[e.$1]!, name: tr('صاحب العطل'))))),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(tr('صاحبه لم يدخل بحساب، فلا تصله رسالة'), style: TextStyle(fontSize: 12, color: soft, height: 1.6)),
                  ),
                SoftButton(
                    label: tr('أُصلح، احذفه من القائمة'),
                    soft: true,
                    height: 44,
                    onTap: () async {
                      final ok = await ErrLog.drop(e.$1);
                      if (!mounted) return;
                      if (!ok) return toast(context, tr('تعذّر الحفظ، تأكد من الإنترنت'));
                      setState(() => _l = [...?_l]..remove(e));
                    }),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// How grave a fault is, by what it says: 0 grave (the app stopped, or its code failed), 1 middling (a
/// feature did not work once and the app went on), 2 light (the drawing lagged).
int errGrade(String m) {
  if (m.startsWith('تأخر الرسم')) return 2;
  if (m.startsWith('توقف التطبيق')) return 0;
  if (m.startsWith('تجمّد التطبيق')) return 1;
  if (m.startsWith('توقفت صفحة المحرر') || m.startsWith('اسأل تبيان لم يُجب') || m.startsWith('chroma pick')) return 1;
  return 0;
}

/// «إحصاءات المسابقة», for the developer alone: how many joined, how far they have come toward the draw,
/// what came of their links and where they are from, so he can tell whether the gate is too high for them.
class UmrahStatsScreen extends StatefulWidget {
  const UmrahStatsScreen({super.key});

  /// For the pictures only: the tab it opens on.
  static int peekTab = 0;
  @override
  State<UmrahStatsScreen> createState() => _UmrahStatsScreenState();
}

class _UmrahStatsScreenState extends State<UmrahStatsScreen> {
  /// 0 the numbers, 1 who invited whom.
  int _tab = UmrahStatsScreen.peekTab;
  UmrahStats? _s;
  bool _busy = true, _failed = false;

  @override
  void initState() {
    super.initState();
    _load(false);
  }

  Future<void> _load(bool fresh) async {
    setState(() => _busy = true);
    final v = await UmrahPeople.stats(fresh: fresh);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = v == null;
      if (v != null) _s = v;
    });
  }

  static const _green = Color(0xFF2FA85A);

  /// How long ago, in plain words.
  static String _when(int at) {
    if (at <= 0) return tr('الآن');
    final m = (DateTime.now().millisecondsSinceEpoch - at) ~/ 60000;
    if (m < 2) return tr('الآن');
    if (m < 60) return '${tr('قبل')} ${ar(m)} ${tr('دقيقة')}';
    return '${tr('قبل')} ${ar(m ~/ 60)} ${tr('ساعة')}';
  }

  Widget _title(String t) => Row(children: [
        Container(width: 4, height: 16, decoration: BoxDecoration(color: brownOf(context), borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 8),
        Expanded(child: Text(t, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, height: 1.4))),
      ]);

  /// One line of a count: its name, a bar of its share, the number and the share in a hundred.
  Widget _bar(String label, int n, int of, {Color? tone}) {
    final soft = softInk(context);
    final c = tone ?? brownOf(context);
    final f = of <= 0 ? 0.0 : (n / of).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(top: 11),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.4))),
          Text(umrahNum(n), textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, height: 1.4)),
          const SizedBox(width: 8),
          SizedBox(width: 40, child: Text('${(f * 100).round()}%', textDirection: TextDirection.ltr, textAlign: TextAlign.end, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: soft, height: 1.4))),
        ]),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            height: 6,
            child: Stack(children: [
              Positioned.fill(child: ColoredBox(color: c.withValues(alpha: isDark(context) ? 0.20 : 0.11))),
              FractionallySizedBox(widthFactor: f == 0 ? 0 : f.clamp(0.015, 1.0), heightFactor: 1, alignment: AlignmentDirectional.centerStart, child: ColoredBox(color: c)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _pair(String label, String value) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.5))),
          Text(value, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.5)),
        ]),
      );

  Widget _chip(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(color: brownOf(context).withValues(alpha: isDark(context) ? 0.22 : 0.10), borderRadius: BorderRadius.circular(13)),
        child: Text(t, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: brownOf(context), height: 1.3)),
      );

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final s = _s;
    const gap = SizedBox(height: 12);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('إحصاءات المسابقة'))),
      body: s == null
          ? Center(
              child: _busy
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(tr('تعذّر حساب الإحصاءات'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.6)),
                        const SizedBox(height: 12),
                        SoftButton(label: tr('حاول مرة أخرى'), soft: true, height: 46, onTap: () => _load(true)),
                      ]),
                    ))
          : ListView(padding: EdgeInsets.fromLTRB(16, 10, 16, barRoom(context) + 24), children: [
              Seg<int>(values: const [0, 1], selected: _tab, label: (i) => const ['الأرقام', 'من دعا من'][i], onChanged: (i) => setState(() => _tab = i)),
              gap,
              if (_tab == 1) const UmrahTreeTab(),
              if (_tab == 0) ...[
              // how many, first and large
              SoftCard(
                radius: 24,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('المسجّلون في المسابقة'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: soft, height: 1.4)),
                  Text(umrahNum(s.all), textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, height: 1.25)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    _chip('${tr('اليوم')} +${umrahNum(s.today)}'),
                    _chip('${tr('آخر 7 أيام')} +${umrahNum(s.week)}'),
                    _chip('${tr('دخلوا السحب')} ${umrahNum(s.inDraw)}'),
                  ]),
                ]),
              ),
              gap,
              // how far they have come toward the draw
              SoftCard(
                radius: 24,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _title(tr('الطريق إلى السحب')),
                  _bar(tr('أقل من 10%'), s.steps[0], s.all),
                  _bar(tr('من 10% إلى 30%'), s.steps[1], s.all),
                  _bar(tr('من 30% إلى 60%'), s.steps[2], s.all),
                  _bar(tr('من 60% إلى 100%'), s.steps[3], s.all),
                  _bar(tr('دخلوا السحب'), s.steps[4], s.all, tone: _green),
                  const SizedBox(height: 12),
                  Text('${tr('درجة دخول السحب الآن')} ${umrahNum(s.gate * 1000)}. ${tr('نصف المشاركين عند')} ${umrahNum(s.median)} ${tr('درجة أو أقل')}.', style: TextStyle(fontSize: 12.5, height: 1.7, color: soft)),
                  if (s.all >= 10 && s.steps[0] * 10 >= s.all * 6)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(tr('أكثرهم ما زالوا في أول الطريق. إن أردت التخفيف عنهم فصغّر «درجة دخول السحب» في صفحة بطاقة الإعلان.'), style: TextStyle(fontSize: 12.5, height: 1.7, fontWeight: FontWeight.w700, color: brownOf(context))),
                    ),
                ]),
              ),
              gap,
              // what came of their links
              SoftCard(
                radius: 24,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _title(tr('النشر')),
                  _pair(tr('مرات فتح الروابط'), umrahNum(s.opens)),
                  _pair(tr('انضمّوا بالروابط'), umrahNum(s.joins)),
                  _bar(tr('مشاركون انضمّ برابطهم أحد'), s.sharers, s.all, tone: _green),
                  _bar(tr('مشاركون لم يُفتح رابطهم'), s.unopened, s.all),
                  _bar(tr('مشاركون درجتهم 0'), s.zero, s.all),
                ]),
              ),
              gap,
              if (s.lands.isNotEmpty) ...[
                SoftCard(
                  radius: 24,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _title(tr('البلدان')),
                    for (final e in s.lands) _bar(e.$1.isEmpty ? tr('بلا بلد') : e.$1, e.$2, s.all),
                  ]),
                ),
                gap,
              ],
              SoftButton(label: _busy ? tr('جارٍ الحساب…') : tr('احسب من جديد'), icon: Sf.refresh_rounded, soft: true, height: 48, onTap: _busy ? null : () => _load(true)),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                child: Text(_failed ? tr('تعذّر الحساب الآن، وهذه آخر أرقام حُسبت.') : '${tr('آخر حساب:')} ${_when(UmrahPeople.statsAt)}. ${tr('الأرقام تبقى على هاتفك ولا تُحسب من جديد إلا إذا ضغطت «احسب من جديد» أو مرّت عليها 6 ساعات، لأن كل حساب يقرأ نحو 3 قراءات عن كل مشارك من حصة Firebase اليومية.')}', style: TextStyle(fontSize: 12, height: 1.7, color: soft)),
              ),
              ],
            ]),
    );
  }
}
