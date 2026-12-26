import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/promo.dart';
import '../services/refs.dart';
import '../services/settings.dart';
import '../services/umrah_pts.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'umrah.dart';

/// «دعاك فلان»: the first time the app is opened by one who came through someone's link, a pane of crystal
/// says who invited him and what to, with one button that puts him in and takes him to «الجوائز». It comes
/// once, after the welcome and the asking of the permissions, and never over another page.
Future<void> maybeInvite(BuildContext? Function() where) async {
  if (AppSettings.shots) return;
  try {
    final p = await SharedPreferences.getInstance();
    if (p.getBool('umrahInvSeen') == true || Refs.joined(p) || !await Refs.fresh()) return;
    if ((await Refs.from()).isEmpty) return;
    final by = await Refs.inviter();
    // the welcome, then what the phone asks of him, are let pass first
    var calm = 0;
    for (var i = 0; i < 400; i++) {
      final c = where();
      if (AppSettings.I.seenWelcome && AppSettings.I.numOf('permAsked') == 1 && c != null && c.mounted && WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        final nav = Navigator.maybeOf(c);
        final top = Navigator.maybeOf(c, rootNavigator: true);
        // nothing open over the page, twice in a row
        calm = nav != null && !nav.canPop() && !(top?.canPop() ?? false) && umrahShown == 0 ? calm + 1 : 0;
        if (calm > 1) break;
      } else {
        calm = 0;
      }
      if (umrahShown > 0 || i == 399) return;
      await Future<void>.delayed(const Duration(seconds: 3));
    }
    if (!PromoStore.I.on || !PromoStore.I.umrah || (PromoStore.I.daysLeft ?? 1) <= 0 || Refs.joined(p)) return;
    final c = where();
    if (c == null || !c.mounted) return;
    await p.setBool('umrahInvSeen', true);
    if (!c.mounted) return;
    final go = await showInvite(c, by);
    if (go) onUmrahTab?.call();
  } catch (_) {}
}

/// True when he joined.
Future<bool> showInvite(BuildContext context, String by) async => await showDialog<bool>(context: context, builder: (_) => _Invite(by)) == true;

class _Invite extends StatefulWidget {
  final String by;
  const _Invite(this.by);
  @override
  State<_Invite> createState() => _InviteState();
}

class _InviteState extends State<_Invite> {
  bool _busy = false;

  Future<void> _go() async {
    if (_busy) return;
    setState(() => _busy = true);
    final err = await Refs.join();
    if (!mounted) return;
    if (err != null) {
      setState(() => _busy = false);
      return toast(context, tr(err));
    }
    umrahJustJoined = true;
    UmrahPeople.stale();
    Refs.settle();
    UmrahPts.watchUse();
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context), brown = brownOf(context);
    return GlassDialog(
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Image.asset('assets/images/kaaba.webp', height: 150, fit: BoxFit.cover, alignment: const Alignment(0, -0.2), errorBuilder: (_, __, ___) => const SizedBox(height: 20)),
        ),
        const SizedBox(height: 16),
        Text(widget.by.isEmpty ? tr('وصلتك دعوة') : '${tr('دعاك')} ${widget.by}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.5)),
        Text(tr('إلى مسابقة العمرة'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.6, color: soft)),
        const SizedBox(height: 10),
        Wrap(alignment: WrapAlignment.center, spacing: 7, runSpacing: 7, children: [
          for (final t in kUmrahPrizes)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
              decoration: BoxDecoration(color: brown.withValues(alpha: isDark(context) ? 0.24 : 0.12), borderRadius: BorderRadius.circular(13)),
              child: Text(tr(t), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: brown, height: 1.5)),
            ),
        ]),
        const SizedBox(height: 16),
        GoldButton(label: tr(_busy ? 'جارٍ الانضمام…' : 'انضم الآن'), icon: Sf.check_rounded, onTap: _go),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 9, 6, 0),
          child: Text(tr('بضغطة واحدة، بلا اسم ولا حساب. لا نطلب رقمك ولا بريدك.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.7, color: soft)),
        ),
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: Text(tr('لاحقًا'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: soft))),
      ]),
    );
  }
}
