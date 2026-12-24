import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/cloud.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'durar.dart' show pickFace;
import 'durar_account.dart';
import 'hifz_extras.dart' show BackupScreen;

/// «الحساب والنسخ الاحتياطي»: his records go with his account, so another phone finds them.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool auto = true, busy = false;
  final c = Cloud.I;

  @override
  void initState() {
    super.initState();
    c.init();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        auto = p.getBool('backupAuto') != false;
        c.backupAt = p.getInt('backupAt') ?? c.backupAt;
      });
    });
  }

  String _when(int ms) {
    if (ms <= 0) return tr('لم تُحفظ نسخة بعد');
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int n) => n < 10 ? '0$n' : '$n';
    return '${d.year}/${two(d.month)}/${two(d.day)} • ${two(d.hour)}:${two(d.minute)}';
  }

  Future<void> _run(Future<String?> Function() job, String done) async {
    setState(() => busy = true);
    final err = await job();
    if (!mounted) return;
    setState(() => busy = false);
    toast(context, err ?? done);
  }

  Future<void> _restore() async {
    final at = await c.remoteBackupAt();
    if (!mounted) return;
    if (at == 0) {
      toast(context, tr('لا نسخة محفوظة في حسابك بعد.'));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (x) => GlassDialog(
        title: Text(tr('استرجاع النسخة')),
        content: Text('${tr('النسخة المحفوظة في حسابك بتاريخ')} ${_when(at)}.\n${tr('ستحلّ محلّ ما في هذا الهاتف من علامات وإحصائيات وحفظ.')}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(x, false), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(x, true), child: Text(tr('استرجع'))),
        ],
      ),
    );
    if (ok == true) _run(c.restore, 'رجعت نسختك إلى هذا الهاتف');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الحساب والنسخ الاحتياطي'))),
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final soft = softInk(context);
          return ListView(padding: EdgeInsets.fromLTRB(16, 10, 16, barRoom(context) + 20), children: [
            SoftCard(
              child: c.signedIn
                  ? Row(children: [
                      Icon(Sf.cloud_done_rounded, color: brownOf(context)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(tr('حسابك مربوط'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                          Text(c.email, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12.5, color: soft)),
                        ]),
                      ),
                      TextButton(onPressed: c.signOut, child: Text(tr('خروج'))),
                    ])
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(tr('ادخل بحسابك لتُحفظ علاماتك وإحصائياتك وحفظك، فتجدها إن غيّرت الهاتف.'), style: const TextStyle(height: 1.8)),
                      const SizedBox(height: 12),
                      SoftButton(
                          label: tr(c.busy ? 'لحظة…' : 'ادخل بحسابك'),
                          icon: Sf.login_rounded,
                          onTap: c.busy ? null : () => durarSignIn(context)),
                    ]),
            ),
            if (c.signedIn) ...[
              const SizedBox(height: 14),
              SoftCard(
                padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                child: Column(children: [
                  Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('نسخ تلقائي كل يوم'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                        Text('${tr('آخر نسخة')}: ${_when(c.backupAt)}', style: TextStyle(fontSize: 12.5, color: soft)),
                      ]),
                    ),
                    Switch(
                        value: auto,
                        onChanged: (v) {
                          setState(() => auto = v);
                          SharedPreferences.getInstance().then((p) => p.setBool('backupAuto', v));
                        }),
                  ]),
                ]),
              ),
              const SizedBox(height: 14),
              SoftButton(label: tr(busy ? 'لحظة…' : 'انسخ الآن'), icon: Sf.cloud_upload_rounded, onTap: busy ? null : () => _run(c.backup, 'حُفظت نسختك في حسابك')),
              const SizedBox(height: 10),
              SoftButton(label: tr('استرجع نسختي إلى هذا الهاتف'), icon: Sf.cloud_download_rounded, soft: true, onTap: busy ? null : _restore),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 14, 6, 0),
                child: Text(tr('تشمل النسخة: آخر صفحة، العلامات والفواصل والتظليل، الملاحظات، الختمة، خريطة الحفظ والأخطاء، إحصائيات القراءة والتسميع، وبنود «اليوم». لا يراها غيرك.'),
                    style: TextStyle(fontSize: 12.5, height: 1.8, color: soft)),
              ),
              if (kDurarOn) ...[
                const SizedBox(height: 14),
                SoftCard(
                  padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                  onTap: () => pickFace(context),
                  child: Row(children: [
                    Icon(Sf.account_circle_rounded, color: brownOf(context)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('صورة الحساب'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                        Text(tr('تظهر على دررك بعد مراجعتها'), style: TextStyle(fontSize: 12.5, color: soft)),
                      ]),
                    ),
                    FwdIcon(color: soft),
                  ]),
                ),
              ],
            ],
            const SizedBox(height: 14),
            ListCard([
              RowTile(
                leading: TintSquare(Sf.gavel_rounded, brownOf(context), size: 38),
                title: tr('شروط الاستخدام'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DurarTermsScreen())),
              ),
              RowTile(
                leading: TintSquare(Sf.block_rounded, brownOf(context), size: 38),
                title: tr('المحجوبون'),
                sub: tr('من حجبتَهم في «درر»'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BlockedScreen())),
              ),
              if (c.signedIn)
                RowTile(
                  leading: const TintSquare(Sf.person_remove_outlined, Color(0xFFB3261E), size: 38),
                  title: tr('حذف الحساب'),
                  sub: tr('يُحذف حسابك وكل ما فيه نهائيًّا'),
                  onTap: c.busy ? null : () => deleteAccountFlow(context),
                ),
            ]),
            const SizedBox(height: 26),
            // the copy by hand: small, and plainly not the account's
            Center(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 16), textStyle: const TextStyle(fontFamily: 'Tajawal', fontSize: 13, fontWeight: FontWeight.w700)),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BackupScreen())),
                icon: const Icon(Sf.save_alt_rounded, size: 18),
                label: Text(tr('النسخ اليدوي')),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
              child: Text(tr('تنبيه: النسخ اليدوي لا يحفظ في حسابك. يحفظ بياناتك في ملف أو رمز تحتفظ به أنت في ملفاتك أو ملاحظاتك، وتسترجعها منه.'),
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, height: 1.8, color: Color(0xFFB3463F), fontWeight: FontWeight.w600)),
            ),
          ]);
        },
      ),
    );
  }
}
