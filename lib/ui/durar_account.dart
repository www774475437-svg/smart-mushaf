import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/cloud.dart';
import '../services/durar_store.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';

/// What every reader accepts before he enters with an account and publishes in «درر».
const kDurarTerms = [
  ('ما يُنشر', 'تُنشر في «درر» اقتباسات من القرآن الكريم وكتب أهل العلم التي في التطبيق، مع ذكر مصدرها. وما يُكتب في «المنتدى» يكون في العلم والفائدة وأدب الحديث.'),
  ('ما يُمنع', 'يُمنع كل محتوى مسيء: السبّ والشتم، والتحرّش، والتهديد، والكذب على الله ورسوله، والدعوة إلى الباطل، والإعلانات، وانتحال صفة غيرك، وكل ما يخالف الشرع أو النظام. لا تسامح مع المحتوى المسيء ولا مع من يؤذي غيره.'),
  ('البلاغ والحجب', 'ترى على كل درّة ورسالة «بلّغ» و«احجب صاحبها». ما تبلّغ عنه يُخفى عنك فورًا ويصل إلى المشرفين، ومن تحجبه لا يظهر لك شيء منه.'),
  ('ما نفعله', 'يراجع المشرفون البلاغات خلال 24 ساعة: يُحذف المحتوى المخالف، ويوقَف صاحبه عن الكتابة.'),
  ('حسابك', 'يُحفظ من حسابك: اسمك الذي تختاره، وبريدك، وما تنشره، ونسختك الاحتياطية التي لا يراها غيرك. ولك أن تحذف حسابك وكل ما فيه من صفحة «الحساب والنسخ» متى شئت.'),
  ('التواصل', 'للشكوى أو الاعتراض راسل المطوّر: t.me/alhsaar4'),
];

class DurarTermsScreen extends StatelessWidget {
  /// When set, a button to accept stands at the foot of the page.
  final bool ask;
  const DurarTermsScreen({super.key, this.ask = false});
  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('شروط الاستخدام'))),
      body: Column(children: [
        Expanded(
          child: ListView(padding: EdgeInsets.fromLTRB(18, 10, 18, ask ? 16 : barRoom(context) + 20), children: [
            for (final (h, t) in kDurarTerms) ...[
              Text(tr(h), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: brown)),
              const SizedBox(height: 4),
              Text(tr(t), style: const TextStyle(fontSize: 15, height: 1.9)),
              const SizedBox(height: 16),
            ],
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => launchUrl(Uri.parse('https://www774475437-svg.github.io/smart-mushaf/privacy.html'), mode: LaunchMode.externalApplication),
                child: Text(tr('سياسة الخصوصية')),
              ),
            ),
          ]),
        ),
        if (ask)
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(18, 6, 18, barRoom(context) > 60 ? barRoom(context) - 40 : 14),
              child: Row(children: [
                Expanded(child: SoftButton(label: tr('أوافق على الشروط'), icon: Sf.check_rounded, onTap: () => Navigator.pop(context, true))),
                const SizedBox(width: 8),
                TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('إلغاء'))),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// Entry with an account: the terms once, then the choice of account.
Future<void> durarSignIn(BuildContext context, {String? line}) async {
  if (Cloud.I.signedIn) return;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (x) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 2, 18, 16),
        child: SignInPane(line: line, onDone: () => Navigator.of(x).maybePop()),
      ),
    ),
  );
}

/// Signing in by one of the two ways, after the terms are accepted (once).
Future<void> signInWith(BuildContext context, String how) async {
  final c = Cloud.I;
  final p = await SharedPreferences.getInstance();
  if (!context.mounted) return;
  if (p.getBool('durarTermsOk') != true) {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const DurarTermsScreen(ask: true)));
    if (ok != true || !context.mounted) return;
    p.setBool('durarTermsOk', true);
  }
  final err = how == 'apple' ? await c.signInApple() : await c.signIn();
  if (err != null && context.mounted) toast(context, err);
}

/// «تسجيل الدخول»: the one pane of signing in wherever the app asks for it: its name, a line that says
/// why it is asked here, the two ways in (Apple's only on Apple's devices), and what is taken from the
/// account. It stands in a sheet that may be put away (a like in «درر»), or in its place on a page that
/// is entered only with an account («المقرأة»).
class SignInPane extends StatefulWidget {
  final String? line;
  final VoidCallback? onDone;
  const SignInPane({super.key, this.line, this.onDone});
  @override
  State<SignInPane> createState() => _SignInPaneState();
}

class _SignInPaneState extends State<SignInPane> {
  bool _busy = false;

  Future<void> _go(String how) async {
    if (_busy) return;
    setState(() => _busy = true);
    await signInWith(context, how);
    if (!mounted) return;
    setState(() => _busy = false);
    if (Cloud.I.signedIn) widget.onDone?.call();
  }

  Widget _way({required bool darkFace, required IconData icon, required double iconSize, required String label, required VoidCallback onTap}) {
    final dark = isDark(context);
    // Apple's button is black on a light page and white on a dark one; Google's is the page's own face with a fine edge
    final face = darkFace ? (dark ? Colors.white : Colors.black) : Theme.of(context).colorScheme.surface;
    final ink = darkFace ? (dark ? Colors.black : Colors.white) : (dark ? Colors.white : const Color(0xFF1F1B14));
    return Pulse(
      low: 0.97,
      child: Material(
        color: face,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(27),
          side: darkFace ? BorderSide.none : BorderSide(color: (dark ? Colors.white : Colors.black).withValues(alpha: 0.14)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _busy ? null : onTap,
          child: SizedBox(
            height: 54,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: iconSize, color: ink),
              const SizedBox(width: 8),
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink))),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(tr('تسجيل الدخول'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.4)),
      if (widget.line != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
          child: Text(widget.line!, textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: soft, height: 1.7)),
        ),
      const SizedBox(height: 16),
      if (Cloud.onApple) ...[
        _way(darkFace: true, icon: Sf.apple, iconSize: 23, label: tr('المتابعة بحساب أبل'), onTap: () => _go('apple')),
        const SizedBox(height: 10),
      ],
      _way(darkFace: false, icon: Sf.g_mobiledata_rounded, iconSize: 28, label: tr('المتابعة بحساب جوجل'), onTap: () => _go('google')),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Sf.lock_outline_rounded, size: 14, color: soft),
        const SizedBox(width: 6),
        Flexible(child: Text(tr('لا نأخذ من حسابك غير الاسم والبريد'), style: TextStyle(fontSize: 12, color: soft, fontWeight: FontWeight.w600))),
      ]),
      if (_busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator(minHeight: 3)),
    ]);
  }
}

/// «بلّغ عن الدرّة»: the reason, then it leaves his pages and goes to the moderators.
Future<void> reportDurraSheet(BuildContext context, Durra d) async {
  const whys = ['محتوى مسيء أو مخالف للشرع', 'كذب أو نسبة غير صحيحة', 'إعلان أو كلام خارج الموضوع', 'سبب آخر'];
  final why = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (x) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(tr('لماذا تبلّغ عن هذه الدرّة؟'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
        ),
        for (final w in whys) ListTile(leading: const Icon(Sf.flag_outlined), title: Text(tr(w)), onTap: () => Navigator.pop(x, w)),
      ]),
    ),
  );
  if (why == null || !context.mounted) return;
  await Cloud.I.reportDurra(d, why);
  DurarStore.I.hide(d);
  if (context.mounted) toast(context, tr(Cloud.I.signedIn ? 'وصل بلاغك إلى المشرفين، وأُخفيت الدرّة عنك' : 'أُخفيت الدرّة عنك. ادخل بحسابك ليصل بلاغك إلى المشرفين.'));
}

/// «احجب صاحبها»: nothing of his is shown again, until the block is lifted.
Future<void> blockReader(BuildContext context, String uid, String by) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (x) => AlertDialog(
      title: Text('${tr('حجب')} $by'),
      content: Text(tr('لن يظهر لك شيء مما ينشره أو يكتبه. ترفع الحجب متى شئت من «الحساب والنسخ».')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(x, false), child: Text(tr('إلغاء'))),
        FilledButton(onPressed: () => Navigator.pop(x, true), child: Text(tr('احجبه'))),
      ],
    ),
  );
  if (ok != true) return;
  DurarStore.I.block(uid, by);
  if (context.mounted) toast(context, tr('حُجب، ولن ترى ما ينشره'));
}

class BlockedScreen extends StatelessWidget {
  const BlockedScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = DurarStore.I;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('المحجوبون'))),
      body: ListenableBuilder(
        listenable: s,
        builder: (context, _) => s.blocked.isEmpty
            ? Center(child: Padding(padding: const EdgeInsets.all(34), child: Text(tr('لم تحجب أحدًا.'), style: TextStyle(color: softInk(context)))))
            : ListView(padding: EdgeInsets.fromLTRB(16, 10, 16, barRoom(context) + 20), children: [
                ListCard([
                  for (final e in s.blocked.entries)
                    RowTile(
                      leading: TintSquare(Sf.block_rounded, brownOf(context), size: 38),
                      title: e.value,
                      trailing: TextButton(onPressed: () => s.unblock(e.key), child: Text(tr('ارفع الحجب'))),
                    ),
                ]),
              ]),
      ),
    );
  }
}

/// «حذف الحساب»: said plainly what goes, then asked once more.
Future<void> deleteAccountFlow(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (x) => AlertDialog(
      title: Text(tr('حذف الحساب نهائيًّا')),
      content: Text(tr('يُحذف حسابك وكل ما فيه: دررك المنشورة، واسمك وصورتك، ونسختك الاحتياطية. لا يمكن التراجع بعد الحذف. ما على هذا الهاتف من علامات وحفظ يبقى كما هو.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(x, false), child: Text(tr('إلغاء'))),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB3261E), foregroundColor: Colors.white),
          onPressed: () => Navigator.pop(x, true),
          child: Text(tr('احذف حسابي')),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  toast(context, tr('سيُطلب منك تأكيد حسابك ثم يُحذف…'));
  final err = await Cloud.I.deleteAccount();
  if (context.mounted) toast(context, err ?? tr('حُذف حسابك وكل ما فيه'));
}
