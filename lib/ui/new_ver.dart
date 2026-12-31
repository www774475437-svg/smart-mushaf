import 'dart:async';

import 'package:flutter/material.dart' hide Icon;

import 'package:shared_preferences/shared_preferences.dart';

import '../services/audio.dart';
import '../services/lite.dart';
import '../services/new_ver.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'hints.dart';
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
                        Text(tr('إصلاح لمعظم الأخطاء، وإضافات متعددة ومفيدة'), maxLines: 2, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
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
      content: Text(tr('حدّث «تبيان القرآن» الآن: في النسخة الجديدة إصلاح لمعظم الأخطاء، وإضافات متعددة ومفيدة.')),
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

/// A phone with almost no room left grows slow, and the app with it. Its owner is told so by a small quiet
/// card over the bar, a little after the app opens and only while its first page is in sight: once in five
/// days at most, and never on a phone that has room. The page behind stays as it was, and the card goes by itself.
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
    if (!context.mounted) return;
    final mb = free ~/ (1024 * 1024);
    // a full phone can at least be drawn the light way
    final light = Lite.canChoose && !Lite.on.value;
    Hints.card(
      context,
      'low_room',
      (close) => QuietCard(
        icon: Sf.error_outline_rounded,
        title: tr('مساحة هاتفك منخفضة'),
        text: '${tr('بقي في هاتفك')} ${ar(mb)} ${tr('ميغابايت. احذف ما لا تحتاجه.')}',
        act: light ? tr('شغّل الوضع الخفيف') : null,
        onAct: () {
          Lite.choose(true);
          if (context.mounted) toast(context, tr('شُغّل الوضع الخفيف. تستطيع تغييره من الإعدادات.'));
        },
        stay: const Duration(seconds: 9),
        onGone: close,
      ),
    );
  } catch (_) {}
}

/// The drawing lagged on this phone: the reader is asked, by the same quiet card, whether to turn the
/// light way on. Whatever he answers can be changed in the settings; left alone, it goes as «ليس الآن».
bool _liteAsking = false;
Future<void> askLite(BuildContext context) async {
  if (_liteAsking || !context.mounted) return;
  _liteAsking = true;
  var yes = false;
  Hints.card(
    context,
    'lite_ask',
    (close) => QuietCard(
      icon: Sf.speed_rounded,
      title: tr('هل تريد تشغيل الوضع الخفيف؟'),
      text: tr('يجعل التطبيق أسرع على هاتفك.'),
      act: tr('شغّله'),
      onAct: () => yes = true,
      stay: const Duration(seconds: 16),
      onGone: () {
        close();
        _liteAsking = false;
        yes ? Lite.choose(true) : Lite.notNow();
      },
    ),
  );
}

/// A small word of the app about the phone itself: one line and a half on a little pane of glass, with a small ✕.
/// It dims nothing, stops nothing, and fades by itself after [stay].
class QuietCard extends StatefulWidget {
  final IconData icon;
  final String title, text;
  final String? act;
  final VoidCallback? onAct;
  final Duration stay;
  final VoidCallback onGone;
  const QuietCard({super.key, required this.icon, required this.title, required this.text, this.act, this.onAct, required this.stay, required this.onGone});

  @override
  State<QuietCard> createState() => _QuietCardState();
}

class _QuietCardState extends State<QuietCard> {
  Timer? _t;
  bool _out = false;

  @override
  void initState() {
    super.initState();
    _t = Timer(widget.stay, _go);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _go() {
    _t?.cancel();
    if (mounted && !_out) setState(() => _out = true);
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final ink = dark ? Colors.white : const Color(0xFF1C1810);
    final soft = ink.withValues(alpha: 0.62);
    return IgnorePointer(
      ignoring: _out,
      child: AnimatedOpacity(
        opacity: _out ? 0 : 1,
        duration: const Duration(milliseconds: 240),
        onEnd: () {
          if (_out) widget.onGone();
        },
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Glass(
              dark: dark,
              radius: 20,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 4, 6),
                child: Row(children: [
                  Icon(widget.icon, size: 18, color: soft),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(widget.title, style: TextStyle(fontSize: 13, height: 1.5, fontWeight: FontWeight.w700, color: ink)),
                      Text(widget.text, style: TextStyle(fontSize: 12, height: 1.5, color: soft)),
                      if (widget.act != null)
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            widget.onAct?.call();
                            _go();
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Text(widget.act!, style: TextStyle(fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w700, color: brownOf(context))),
                          ),
                        ),
                    ]),
                  ),
                  Tooltip(
                    message: tr('إغلاق'),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _go,
                      child: SizedBox(width: 40, height: 40, child: Icon(Sf.close_rounded, size: 16, color: soft)),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
