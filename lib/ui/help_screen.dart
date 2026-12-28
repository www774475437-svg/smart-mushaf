import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';
import '../services/cloud.dart';
import '../services/err_log.dart';
import '../services/shake.dart';
import '../services/settings.dart';
import '../services/tr.dart';
import 'browse_kit.dart' show softInk;
import 'common.dart';

/// One question of «المساعدة» and its answer.
class _Q {
  final String q, a;
  const _Q(this.q, this.a);
}

const List<(String, List<_Q>)> _help = [
  ('طبعة المصحف', [
    _Q('ما هي طبعة مصحف التطبيق؟',
        'المصحف المعروض هو مصحف المدينة النبوية برواية حفص عن عاصم، على صفحات الطبعة المعروفة (604 صفحات)، وكل صفحة تبدأ وتنتهي كما في المصحف المطبوع.'),
    _Q('لماذا علامات الوقف مختلفة عن مصحفي؟',
        'علامات الوقف تختلف قليلًا بين الطبعات واللجان التي راجعتها. التطبيق يتبع طبعة مصحف المدينة النبوية، فإن كان مصحفك من طبعة أخرى فقد تجد بعض العلامات في مواضع مختلفة، وكلاهما صحيح.'),
    _Q('كيف أقرأ بغير رواية حفص؟',
        'اضغط اسم المصحف في أعلى الصفحة، ثم بطاقة المصحف، واختر الرواية: ورش أو قالون أو شعبة أو الدوري أو السوسي أو البزي أو قنبل. تُنزَّل الرواية أول مرة ثم تبقى في جهازك.'),
    _Q('كيف أكبّر الصفحة؟',
        'باعِد بين إصبعين على الصفحة لتكبيرها، وقارِب بينهما لتعود كما كانت. ويمكنك أيضًا ضبط التقريب من خيارات المصحف. والبسملة وأسماء السور تبقى بحجمها.'),
    _Q('ما ألوان التجويد؟',
        'تلوين أحكام التجويد في الكلمات. تختار من خيارات المصحف: بلا ألوان، أو عند التقريب فقط، أو دائمًا.'),
  ]),
  ('القراءة والعلامات', [
    _Q('كيف أحفظ مكان قراءتي؟',
        'اضغط الشريط الفارغ في رأس الصفحة بجانب الجزء فيمتلئ وتُحفظ الصفحة. والتطبيق يتذكر آخر صفحة قرأتها ويفتحها لك.'),
    _Q('كيف ألوّن آية؟',
        'اضغط ضغطًا مطوّلًا على شريط العلامة في رأس الصفحة فتظهر الألوان، واختر لونًا فتُلوَّن الآية التي لمستها آخرَ مرة، وإلا فأول آية في الصفحة.'),
    _Q('ما التمرير التلقائي؟',
        'يقلّب الصفحات أو يمرّرها وحده بالسرعة التي تختارها. وإن أردت تغيير طريقته فاضغط على زره ضغطًا مطوّلًا لتعود إليك الخيارات.'),
    _Q('أين زر التسميع؟',
        'المايكروفون في أسفل الصفحة. إن أخفيته من خيارات المصحف فاضغط مطوّلًا على مكانه ليعود، أو شغّله من الخيارات «زر التسميع».'),
  ]),
  ('التلاوات الصوتية', [
    _Q('هل من الممكن إضافة تلاوة قارئ لا أجده؟',
        'نعم إن شاء الله. راسلنا من «تواصل معنا» في أسفل هذه الصفحة باسم القارئ والرواية، ونضيفه إن وُجدت تلاوته كاملة بجودة جيدة.'),
    _Q('ما معنى (مرتل) و(معلم) بجانب اسم القارئ؟',
        'هي نوع التلاوة: المرتل تلاوة متصلة، والمعلم تلاوة بطيئة تُعين على الحفظ والتعلم، ومنها ما فيه تكرار.'),
    _Q('كيف أستمع بلا إنترنت؟',
        'نزّل السورة أو التلاوة كلها من صفحة القارئ، فتعمل بعد ذلك بلا اتصال.'),
    _Q('لماذا لا تُلوَّن الكلمات مع بعض القرّاء؟',
        'تلوين الكلمة التي يقرؤها الشيخ يحتاج توقيتًا لكل كلمة، وهو موجود لبعض القرّاء فقط. ومع غيرهم يُعلَّم على الآية كلها.'),
    _Q('كيف أوقف التلاوة بعد وقت؟',
        'من خيارات المصحف «مؤقّت النوم»: تختار ربع ساعة أو نصفها أو ساعة، فتتوقف التلاوة وحدها.'),
  ]),
  ('المشاهدة والفيديو', [
    _Q('كيف أشاهد التلاوة بملء الشاشة؟',
        'في «المشاهدة» اضغط زر التكبير، فينقلب الهاتف على جنبه ويملأ المقطع الشاشة، وتعمل الإشعارات والخروج كالمعتاد.'),
    _Q('كيف أحفظ المقطع في الصور؟',
        'من خيارات المقطع «حفظ الفيديو في الصور». ابقَ في التطبيق حتى يكتمل الحفظ، فإن خرجت قبل ذلك أُلغي ما نزل.'),
    _Q('ما الذي يظهر تحت الآية؟',
        'تختار من خيارات المقطع «تحت الآية»: ترجمة أو تفسير، أو لا شيء.'),
  ]),
  ('التسميع والحفظ', [
    _Q('كيف يعمل التسميع؟',
        'تقرأ من حفظك والتطبيق يسمعك ويتابعك كلمة كلمة، ويعلّم لك موضع الخطأ.'),
    _Q('لماذا لا يسمعني التسميع؟',
        'تأكد أنك سمحت للتطبيق باستعمال المايكروفون والتعرّف على الصوت من إعدادات الهاتف، واقرأ بصوت واضح في مكان هادئ.'),
  ]),
  ('الكتب والتفسير و«درر»', [
    _Q('من أين نصوص الكتب؟',
        'من طبعات قديمة أو مأذون بنشرها، بكلام مؤلفيها وحده بلا حواشي المحققين.'),
    _Q('ما «درر»؟',
        'فوائد يقتبسها القرّاء من كتب أهل العلم، كل درّة بمصدرها وصفحتها، تفتحها فتذهب إلى موضعها في الكتاب، وتشاركها برابط.'),
  ]),
  ('المقرأة والاشتراك', [
    _Q('ما «المقرأة»؟',
        'حلقات للحفظ مع المشايخ داخل التطبيق: تختار شيخًا، وتسمّع عليه، وتتابع تقدّمك.'),
    _Q('كيف أشترك؟',
        'من صفحة الشيخ زر «اشترك». تدفع بالبطاقة، أو بحوالة إلى حساب الكريمي وترفع صورة الإيصال فيُراجَع ثم يُفعَّل اشتراكك.'),
    _Q('كيف ألغي الاشتراك؟',
        'من «المقرأة» افتح «حسابي»، وفي «اشتراكي» اختر «إلغاء الاشتراك». يبقى اشتراكك إلى آخر الشهر الذي دفعته ثم لا يتجدد.'),
    _Q('كيف أتحقق من شهادة؟',
        'من «المقرأة» اضغط زر «تحقق من شهادة»، ثم صوّر الرمز المطبوع على الشهادة أو اكتب رقمها.'),
  ]),
  ('أوقات الصلاة', [
    _Q('لماذا تختلف الأوقات عن مسجدنا؟',
        'تُحسب الأوقات من موقعك بطريقة حساب معيّنة، وقد يعتمد مسجدك طريقة أخرى أو يزيد دقائق احتياطًا. اختر طريقة الحساب المعتمدة في بلدك من إعدادات أوقات الصلاة.'),
    _Q('لماذا لا تصلني تنبيهات الصلاة؟',
        'تأكد أنك سمحت للتطبيق بالإشعارات من إعدادات الهاتف، وأن التنبيه مفعّل للصلاة في صفحة أوقات الصلاة، وأن وضع التركيز لا يمنعها.'),
  ]),
];

/// «المساعدة»: questions grouped as in the app, each opening its answer, a search at the top,
/// and «تواصل معنا» at the end, which writes to the developer inside the app.
class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});
  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  String _find = '';

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final f = _find.trim();
    final groups = <Widget>[];
    for (final (title, qs) in _help) {
      if (title == 'المقرأة والاشتراك' && !kMajlisOn) continue;
      final shown = f.isEmpty ? qs : qs.where((x) => x.q.contains(f) || x.a.contains(f)).toList();
      if (shown.isEmpty) continue;
      groups.add(GroupCard(title: title, children: [
        for (final x in shown) _QRow(x),
      ]));
    }
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('المساعدة'))),
      body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(
            onChanged: (v) => setState(() => _find = v),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: tr('ابحث في المساعدة'),
              prefixIcon: const Icon(Sf.search_rounded),
            ),
          ),
        ),
        ...groups,
        if (groups.isEmpty)
          Padding(
            padding: const EdgeInsets.all(30),
            child: Text(tr('لم نجد سؤالًا بهذا. اكتب لنا من «تواصل معنا».'), textAlign: TextAlign.center, style: TextStyle(color: soft)),
          ),
        Builder(
          builder: (c) => GroupCard(children: [
            InkWell(
              onTap: () => _contact(c),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                child: Text(tr('تواصل معنا'), style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: accentOf(isDark(context)))),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _QRow extends StatelessWidget {
  final _Q x;
  const _QRow(this.x);
  @override
  Widget build(BuildContext context) {
    final muted = isDark(context) ? const Color(0xFFB9AE96) : const Color(0xFF8C8577);
    return InkWell(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _Answer(x))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(children: [
          Expanded(child: Text(tr(x.q), style: const TextStyle(fontSize: 16, height: 1.4))),
          const SizedBox(width: 8),
          FwdIcon(color: muted.withValues(alpha: 0.8), size: 22),
        ]),
      ),
    );
  }
}

class _Answer extends StatelessWidget {
  final _Q x;
  const _Answer(this.x);
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: GlassAppBar(title: Text(tr('المساعدة'))),
        body: ListView(padding: const EdgeInsets.fromLTRB(22, 14, 22, 40), children: [
          Text(tr(x.q), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.4)),
          const SizedBox(height: 14),
          Text(tr(x.a), style: const TextStyle(fontSize: 16.5, height: 1.85)),
          const SizedBox(height: 28),
          Text(tr('لم تجد جوابك؟'), style: TextStyle(color: softInk(context))),
          const SizedBox(height: 8),
          SoftButton(label: tr('تواصل معنا'), icon: Sf.mail_outline_rounded, soft: true, height: 48, onTap: () => _contact(context)),
        ]),
      );
}

/// «تواصل معنا»: a suggestion or a problem, written and answered inside the app.
Future<void> _contact(BuildContext context) async {
  final kind = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SoftButton(label: tr('تقديم اقتراح'), icon: Sf.lightbulb_outline_rounded, soft: true, height: 52, onTap: () => Navigator.pop(c, 'اقتراح')),
          const SizedBox(height: 10),
          SoftButton(label: tr('إبلاغ عن مشكلة'), icon: Sf.flag_outlined, soft: true, height: 52, onTap: () => Navigator.pop(c, 'مشكلة')),
        ]),
      ),
    ),
  );
  if (kind == null || !context.mounted) return;
  final cl = Cloud.I;
  await cl.init();
  if (!cl.signedIn) {
    if (!context.mounted) return;
    final ok = await _signIn(context);
    if (!ok || !context.mounted) return;
  }
  if (!context.mounted) return;
  await showModalBottomSheet<void>(context: context, showDragHandle: true, isScrollControlled: true, builder: (_) => _TellPane(kind: kind));
}

bool _shaken = false;

/// The phone was shaken: the pane of the faults opens over whatever page he is on.
Future<void> tellByShake(BuildContext context) async {
  if (_shaken) return;
  _shaken = true;
  final at = ErrLog.where;
  try {
    await showModalBottomSheet<void>(context: context, showDragHandle: true, isScrollControlled: true, builder: (_) => _TellPane(kind: 'مشكلة', at: at));
  } finally {
    _shaken = false;
  }
}

/// A fault (or a suggestion) written and sent here, with no other page: the faults readers meet most, each
/// chosen by a press, and a place at the foot for what is not among them.
class _TellPane extends StatefulWidget {
  final String kind;

  /// Opened by shaking the phone: the page he was on goes with what he writes, and he needs no account.
  final String? at;
  const _TellPane({required this.kind, this.at});
  @override
  State<_TellPane> createState() => _TellPaneState();
}

class _TellPaneState extends State<_TellPane> {
  static const _faults = [
    'التطبيق يتوقف أو يخرج وحده',
    'الصوت لا يعمل أو يتقطع',
    'التسميع لا يسمعني أو يخطئ',
    'التحميل لا يكتمل',
    'تنبيهات الصلاة لا تصل',
    'أوقات الصلاة أو القبلة غير دقيقة',
    'خطأ في كلمة أو صفحة',
    'زر لا يعمل',
  ];
  final _on = <String>{};
  final _c = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final own = _c.text.trim();
    if (_on.isEmpty && own.isEmpty) return toast(context, tr(widget.kind == 'مشكلة' ? 'اختر مشكلة أو اكتبها' : 'اكتب اقتراحك أولًا'));
    setState(() => _busy = true);
    final quick = widget.at != null;
    var tail = '';
    if (quick) {
      const ver = String.fromEnvironment('VER');
      tail = [if (widget.at!.isNotEmpty) widget.at!, await ErrLog.phone(), if (ver.isNotEmpty) ver].join(' • ');
      if (!Cloud.I.signedIn && !await Cloud.I.asGuest()) {
        if (!mounted) return;
        setState(() => _busy = false);
        return toast(context, tr('تعذّر الإرسال. تحقّق من الإنترنت.'));
      }
    }
    final e = await Cloud.I.dmSend(quick ? Cloud.I.part : Cloud.I.uid, ['«${widget.kind}»', for (final f in _on) '• $f', if (own.isNotEmpty) own, if (tail.isNotEmpty) '($tail)'].join('\n'));
    if (!mounted) return;
    setState(() => _busy = false);
    if (e != null) return toast(context, tr(e));
    toast(context, tr(Cloud.I.signedIn ? 'وصلت رسالتك، وتجد الردّ في «راسل المطوّر»' : 'وصلت رسالتك إلى المطوّر، شكرًا لك'));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final fault = widget.kind == 'مشكلة';
    final ink = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr(fault ? 'ما المشكلة؟' : 'ما اقتراحك؟'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            if (fault)
              Material(
                color: ink.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(20),
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  for (final (i, f) in _faults.indexed) ...[
                    if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: ink.withValues(alpha: 0.07)),
                    InkWell(
                      onTap: () => setState(() => _on.contains(f) ? _on.remove(f) : _on.add(f)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(children: [
                          Expanded(child: Text(tr(f), style: TextStyle(fontSize: 15.5, height: 1.4, fontWeight: _on.contains(f) ? FontWeight.w800 : FontWeight.w500))),
                          Icon(_on.contains(f) ? Sf.check_circle_rounded : Sf.radio_button_unchecked_rounded, size: 21, color: _on.contains(f) ? ink : ink.withValues(alpha: 0.25)),
                        ]),
                      ),
                    ),
                  ],
                ]),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _c,
              minLines: fault ? 1 : 3,
              maxLines: 5,
              maxLength: 1200,
              autofocus: !fault,
              decoration: InputDecoration(labelText: tr(fault ? 'مشكلة أخرى؟ اكتبها هنا' : 'اكتب اقتراحك'), counterText: '', alignLabelWithHint: true),
            ),
            const SizedBox(height: 14),
            SoftButton(label: tr(_busy ? 'جارٍ الإرسال…' : 'أرسل'), icon: Sf.send_rounded, onTap: _busy ? null : _send),
            if (widget.at != null) ...[
              const SizedBox(height: 10),
              Text(tr('فُتحت لأنك هززت الهاتف. يصل مع رسالتك نوع هاتفك ورقم الإصدار والصفحة.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.6, color: softInk(context))),
              TextButton(
                  onPressed: () {
                    Shake.on = false;
                    toast(context, tr('لن تُفتح بالهز. تعيدها من الإعدادات.'));
                    Navigator.pop(context);
                  },
                  child: Text(tr('لا تفتحها بالهز'))),
            ],
          ]),
        ),
      ),
    );
  }
}

/// The message reaches the developer under the reader's own account, so his answer comes back to him.
Future<bool> _signIn(BuildContext context) async {
  final apple = !kIsWeb && Platform.isIOS;
  final r = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('ادخل بحسابك لتصلك إجابتنا هنا في التطبيق'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          if (apple) ...[
            SoftButton(label: tr('الدخول بحساب أبل'), icon: Sf.account_circle_outlined, height: 50, onTap: () async {
              final e = await Cloud.I.signInApple();
              if (c.mounted) {
                if (e != null) toast(c, e);
                Navigator.pop(c, e == null);
              }
            }),
            const SizedBox(height: 10),
          ],
          SoftButton(label: tr('الدخول بحساب جوجل'), icon: Sf.account_circle_outlined, soft: apple, height: 50, onTap: () async {
            final e = await Cloud.I.signIn();
            if (c.mounted) {
              if (e != null) toast(c, e);
              Navigator.pop(c, e == null);
            }
          }),
        ]),
      ),
    ),
  );
  return r == true && Cloud.I.signedIn;
}
