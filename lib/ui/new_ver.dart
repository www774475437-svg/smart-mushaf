import '../services/lite.dart';
import 'package:flutter/material.dart' hide Icon;

import 'package:shared_preferences/shared_preferences.dart';

import '../services/audio.dart';
import '../services/new_ver.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'sf.dart';

/// At the head of «تصفح», only on a phone whose version is older than the store's: a word that a new
/// version is out, and a press that opens the store on the app's own page.
class UpdateCard extends StatelessWidget {
  const UpdateCard({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: NewVer.has,
        builder: (context, has, _) => !has
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                child: SoftCard(
                  padding: const EdgeInsets.fromLTRB(16, 14, 13, 14),
                  onTap: NewVer.open,
                  child: Row(children: [
                    TintSquare(Sf.arrow_downward_rounded, const Color(0xFF34C759), size: 46, full: true),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('صدر تحديث جديد'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
                        Text(tr('حدّث التطبيق لتصلك آخر الإصلاحات والإضافات'), maxLines: 2, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
                      ]),
                    ),
                    FwdIcon(color: softInk(context)),
                  ]),
                ),
              ),
      );
}

/// Once in three days, a little after the app opens and only while its first page is in sight: the same
/// word in the middle of the screen, with «حدّث الآن» and «لاحقًا».
Future<void> remindNewVer(BuildContext context) async {
  if (!NewVer.has.value) return;
  await Future.delayed(const Duration(seconds: 5));
  if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
  if (!await NewVer.due()) return;
  if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => GlassDialog(
      title: Text(tr('صدر تحديث جديد')),
      content: Text(tr('حدّث «تبيان القرآن» لتصلك آخر الإصلاحات والإضافات.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('لاحقًا'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('حدّث الآن'))),
      ],
    ),
  );
  if (go == true) NewVer.open();
}

/// For the pictures only: the room left on the phone, in bytes.
int? peekLowRoom;

/// A phone with almost no room left grows slow, and the app with it. Its owner is told so in the middle
/// of the screen, a little after the app opens and only while its first page is in sight: once in five
/// days at most, and never on a phone that has room.
Future<void> remindLowRoom(BuildContext context) async {
  try {
    const low = 600 * 1024 * 1024;
    final free = peekLowRoom ?? await AudioCtl.I.freeRoom();
    if (free == null || free >= low) return;
    final p = await SharedPreferences.getInstance();
    final day = DateTime.now().millisecondsSinceEpoch ~/ 86400000;
    if (peekLowRoom == null) {
      if (day - (p.getInt('lowRoomDay') ?? 0) < 5) return;
      await Future.delayed(const Duration(seconds: 7));
    }
    if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
    await p.setInt('lowRoomDay', day);
    final mb = free ~/ (1024 * 1024);
    await showDialog<void>(
      context: context,
      builder: (ctx) => GlassDialog(
        icon: const Icon(Sf.error_outline_rounded, size: 40),
        title: Text(tr('مساحة هاتفك منخفضة')),
        content: Text('${tr('بقي في هاتفك')} ${ar(mb)} ${tr('ميغابايت فقط. قد يُبطئ ذلك التطبيق والهاتف كله، ويمنع تنزيل التلاوات. احذف ما لا تحتاجه من الصور والمقاطع والتطبيقات.')}'),
        actions: [
          // a full phone can at least be drawn the light way
          if (Lite.canChoose && !Lite.on.value)
            TextButton(
              onPressed: () {
                Lite.choose(true);
                Navigator.pop(ctx);
                toast(context, tr('شُغّل الوضع الخفيف. تستطيع تغييره من الإعدادات.'));
              },
              child: Text(tr('شغّل الوضع الخفيف')),
            ),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('فهمت'))),
        ],
      ),
    );
  } catch (_) {}
}

/// The drawing lagged on this phone: the reader is asked, in the app's own window, whether to turn the
/// light way on. Whatever he answers can be changed in the settings.
bool _liteAsking = false;
Future<void> askLite(BuildContext context) async {
  if (_liteAsking || !context.mounted) return;
  _liteAsking = true;
  try {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => GlassDialog(
        icon: const Icon(Sf.speed_rounded, size: 40),
        title: Text(tr('هل تريد تشغيل الوضع الخفيف؟')),
        content: Text(tr('يبدو أن التطبيق يتأخر على هاتفك. الوضع الخفيف يجعله أسرع: الزجاج الشفاف يصير لونًا ثابتًا، والحركة الزخرفية تسكن، ولا يتغيّر غير ذلك. تستطيع تغييره متى شئت من الإعدادات.'), textAlign: TextAlign.center),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('ليس الآن'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('شغّله'))),
        ],
      ),
    );
    if (yes == true) {
      await Lite.choose(true);
    } else {
      await Lite.notNow();
    }
  } catch (_) {
  } finally {
    _liteAsking = false;
  }
}
