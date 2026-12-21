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
Future<void> durarSignIn(BuildContext context) async {
  final c = Cloud.I;
  final p = await SharedPreferences.getInstance();
  if (!context.mounted) return;
  if (p.getBool('durarTermsOk') != true) {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const DurarTermsScreen(ask: true)));
    if (ok != true || !context.mounted) return;
    p.setBool('durarTermsOk', true);
  }
  var how = 'google';
  if (Cloud.onApple) {
    final v = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (x) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('ادخل بحسابك'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: isDark(x) ? Colors.white : Colors.black,
                  foregroundColor: isDark(x) ? Colors.black : Colors.white,
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () => Navigator.pop(x, 'apple'),
              icon: const Icon(Sf.apple, size: 24),
              label: Text(tr('المتابعة بحساب أبل'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () => Navigator.pop(x, 'google'),
              icon: const Icon(Sf.g_mobiledata_rounded, size: 28),
              label: Text(tr('المتابعة بحساب جوجل'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
      ),
    );
    if (v == null || !context.mounted) return;
    how = v;
  }
  final err = how == 'apple' ? await c.signInApple() : await c.signIn();
  if (err != null && context.mounted) toast(context, err);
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
