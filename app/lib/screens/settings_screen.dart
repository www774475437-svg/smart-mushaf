import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Icon;
import 'package:share_plus/share_plus.dart';

import '../config.dart';
import '../data/api.dart';
import '../services/auth.dart';
import '../services/prefs.dart';
import '../theme.dart';
import '../ui/cards.dart';
import '../ui/kit.dart';
import '../widgets/common.dart';
import 'fatwa_screen.dart' show FontSheet;
import 'home_screen.dart';
import 'login.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: Listenable.merge([Auth.I, Prefs.I]),
      builder: (context, _) {
        final a = Auth.I, roles = {'owner': 'المدير العام', 'sheikh': 'شيخ', 'editor': 'مشرف'};
        return Scaffold(
            appBar: AppBar(title: const Text('الإعدادات')),
            body: ListView(padding: const EdgeInsets.only(bottom: 50), children: [
              if (!a.signedIn)
                const Padding(padding: EdgeInsets.fromLTRB(16, 6, 16, 8), child: LoginBox(why: 'سجّل دخولك لتصلك أجوبتك، وتجد محفوظاتك في كل أجهزتك.'))
              else
                SoftCard(
                    margin: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                    child: Column(children: [
                      Row(children: [
                        NameCircle('${a.me?['staff_name'] ?? ''}'.isNotEmpty ? '${a.me!['staff_name']}' : a.email, size: 52),
                        const SizedBox(width: 14),
                        Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${a.me?['staff_name'] ?? ''}'.isNotEmpty ? '${a.me!['staff_name']}' : '${a.me?['name'] ?? ''}'.isNotEmpty ? '${a.me!['name']}' : 'حسابي', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                          Text(a.email, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 13.5, color: Pal.muted(context))),
                          if (a.staff) Text(roles[a.role] ?? '', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Pal.accent(context))),
                        ])),
                      ]),
                      if (!a.verified) ...[
                        const SizedBox(height: 12),
                        const Text('بريدك لم يؤكَّد بعد. افتح الرسالة التي أرسلناها إليك.', style: TextStyle(height: 1.6)),
                        Row(children: [
                          TextButton(onPressed: () async { final e = await a.verifyAgain(); if (context.mounted) toast(context, e ?? 'أرسلناها', bad: e != null); }, child: const Text('أعد إرسالها')),
                          TextButton(onPressed: a.recheck, child: const Text('أكّدته')),
                        ]),
                      ],
                    ])),
              if (a.signedIn)
                GroupCard(children: [
                  GroupTile(icon: CupertinoIcons.envelope_fill, title: 'أرسلوا الجواب إلى بريدي', trailing: Switch.adaptive(value: a.me?['mail_ok'] != false, onChanged: (v) async { try { await Api.I.post('/me', {'mail_ok': v}); await a.refresh(); } catch (e) { if (context.mounted) toast(context, '$e', bad: true); } })),
                  GroupTile(icon: CupertinoIcons.bookmark_fill, title: 'المحفوظات', onTap: () => pushPage(context, IdsScreen(title: 'المحفوظات', ids: () => a.saves.toList().reversed, empty: 'اضغط علامة الحفظ في أي فتوى لتجدها هنا.'))),
                ]),
              GroupCard(title: 'المظهر', children: [
                Padding(padding: const EdgeInsets.all(12), child: LensTabs(items: const ['حسب الجهاز', 'فاتح', 'ليلي'], selected: Prefs.I.mode.index, onChanged: (i) => Prefs.I.setMode(ThemeMode.values[i]))),
                GroupTile(icon: CupertinoIcons.textformat_size, title: 'حجم خط الفتوى', onTap: () => showModalBottomSheet<void>(context: context, builder: (_) => const FontSheet())),
              ]),
              GroupCard(title: 'عن التطبيق', children: [
                GroupTile(icon: CupertinoIcons.info_circle_fill, title: 'كيف يصل السؤال إلى الشيخ؟', onTap: () => openUrl(context, '${AppConfig.api}/about')),
                GroupTile(icon: CupertinoIcons.hand_raised_fill, title: 'الخصوصية', onTap: () => openUrl(context, '${AppConfig.api}/privacy')),
                Builder(builder: (c) => GroupTile(icon: CupertinoIcons.share_up, title: 'شارك التطبيق', onTap: () { final b = c.findRenderObject() as RenderBox?; SharePlus.instance.share(ShareParams(text: '${AppConfig.name}: فتاوى المشايخ وأجوبتهم\n${AppConfig.api}', sharePositionOrigin: b == null ? null : b.localToGlobal(Offset.zero) & b.size)); })),
                GroupTile(icon: CupertinoIcons.paperplane_fill, title: 'تواصل مع المطوّر', subtitle: AppConfig.developer, onTap: () => openUrl(context, AppConfig.developerLink)),
                GroupTile(icon: CupertinoIcons.trash_fill, title: 'مسح ما حُفظ للقراءة بلا إنترنت', onTap: () async { await Api.clearKept(); if (context.mounted) toast(context, 'مُسح'); }),
              ]),
              if (a.signedIn)
                GroupCard(children: [
                  GroupTile(icon: CupertinoIcons.square_arrow_right, title: 'خروج', onTap: () async { if (await confirm(context, 'خروج', 'تبقى أسئلتك محفوظة في حسابك.', yes: 'خروج')) await a.leave(); }),
                  GroupTile(icon: CupertinoIcons.delete_solid, color: kRed, titleColor: kRed, title: 'حذف الحساب', onTap: () async {
                    if (!await confirm(context, 'حذف الحساب', 'يُحذف حسابك وأسئلتك ومحفوظاتك، ولا يمكن استرجاعها.', yes: 'احذف حسابي', danger: true)) return;
                    try { await a.drop(); if (context.mounted) toast(context, 'حُذف حسابك'); } catch (e) { if (context.mounted) toast(context, '$e', bad: true); }
                  }),
                ]),
              Padding(padding: const EdgeInsets.only(top: 14), child: Text('النسخة ${AppConfig.version}${AppConfig.buildNumber > 0 ? ' (${AppConfig.buildNumber})' : ''}', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: Pal.muted(context)))),
            ]));
      });
}

/// رابط الدعوة إذا فُتح في التطبيق.
class InviteScreen extends StatefulWidget {
  final String token;
  const InviteScreen(this.token, {super.key});
  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: Auth.I,
      builder: (context, _) => Scaffold(
          appBar: AppBar(title: const Text('قبول الدعوة')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            if (!Auth.I.signedIn)
              const LoginBox(why: 'ادخل بالبريد الذي أُرسلت إليه الدعوة.')
            else
              SoftCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('ستنضم بالبريد ${Auth.I.email}', style: const TextStyle(height: 1.7)),
                const SizedBox(height: 14),
                if (!Auth.I.verified) ...[const Text('أكّد بريدك أولًا من الرسالة التي أرسلناها إليك.'), const SizedBox(height: 10), SoftButton(label: 'أكّدته', onTap: Auth.I.recheck)] else
                  SoftButton(label: 'قبول الدعوة', onTap: _busy ? null : () async {
                    setState(() => _busy = true);
                    try {
                      await Api.I.post('/invite', {'token': widget.token});
                      await Auth.I.refresh();
                      if (context.mounted) { toast(context, 'أهلًا بك، تجد «اللوحة» في الشريط السفلي'); Navigator.pop(context); }
                    } catch (e) { if (context.mounted) toast(context, '$e', bad: true); }
                    if (mounted) setState(() => _busy = false);
                  }),
                TextButton(onPressed: Auth.I.leave, child: const Text('الدخول ببريد آخر')),
              ])),
          ])));
}
