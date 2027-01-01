import 'dart:async';
import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import '../demo.dart' show Demo;
import '../services/offline_asr.dart';
import '../services/promo.dart' show PromoStore;
import '../services/settings.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'page_route.dart';
import 'sf.dart';

/// The strongest model is brought before the first recitation (asked 2027-01-01): with the internet there it is not
/// a choice, and its page cannot be left until it has come; with none he recites with the model inside the app and
/// is asked again the next time. If the internet goes in the middle he is told it will come later and goes on with
/// the model he has, while it is still brought behind.
class MaxGate {
  /// For the picture tests: the page with this much brought (0..1), or -1 for the internet away.
  static double? peek;

  static Future<bool> due() async {
    final a = OfflineAsr.I;
    // not on a phone with little room, where the small model is the one that runs well; and our site can turn
    // the obligation off for everyone with no update
    if (!OfflineAsr.supported || OfflineAsr.tight || AppSettings.shots || Demo.on) return false;
    if (PromoStore.I.hidden.contains('maxGate')) return false;
    if (await a.installed('max') && !await a.maxStale()) return false;
    if (!await a.online()) return false;
    if (!a.maxThere) await a.askMax(now: true);
    return a.maxThere;
  }

  /// True when the model came and is the one he recites with now.
  static Future<bool> pass(BuildContext context) async {
    if (!await due()) return false;
    if (!context.mounted) return false;
    final got = await Navigator.of(context).push<bool>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const MaxGatePage()));
    return got == true;
  }
}

class MaxGatePage extends StatefulWidget {
  const MaxGatePage({super.key});
  @override
  State<MaxGatePage> createState() => _MaxGatePageState();
}

class _MaxGatePageState extends State<MaxGatePage> {
  bool _newer = false, _left = false;

  @override
  void initState() {
    super.initState();
    final a = OfflineAsr.I;
    a.maxTick.addListener(_look);
    if (MaxGate.peek != null) return;
    a.installed('max').then((v) {
      if (mounted && v) setState(() => _newer = true);
    });
    unawaited(a.bringMax());
  }

  @override
  void dispose() {
    OfflineAsr.I.maxTick.removeListener(_look);
    super.dispose();
  }

  Future<void> _look() async {
    final a = OfflineAsr.I;
    if (_left || !await a.installed('max') || await a.maxStale()) return;
    if (!mounted || _left) return;
    _left = true;
    AppSettings.I.tasModel = 'max';
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final a = OfflineAsr.I;
    final green = Pills.green(context), soft = softInk(context);
    final ink = isDark(context) ? Colors.white : const Color(0xFF1B1B1D);
    final name = tr(a.maxName);
    final mb = a.maxBytes > 0 ? (a.maxBytes / 1000000).round() : 36;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([a.maxDl, a.maxWaits]),
            builder: (context, _) {
              final pk = MaxGate.peek;
              final away = pk != null ? pk < 0 : a.maxWaits.value;
              final p = (pk != null ? (pk < 0 ? 0.37 : pk) : (a.maxDl.value ?? 0)).clamp(0.0, 1.0);
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(children: [
                  const Spacer(flex: 3),
                  Text(tr(_newer ? 'نسخة أقوى من نموذج التسميع' : 'نجهّز لك أقوى سماع لتلاوتك'),
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: ink, height: 1.5)),
                  const SizedBox(height: 10),
                  Text('${tr(_newer ? 'ننزّل النسخة الجديدة من نموذج' : 'هذه أول مرة: ننزّل نموذج')} «$name» ${tr('مرة واحدة، ثم يسمعك بلا إنترنت.')}',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, color: soft, height: 1.8)),
                  const Spacer(flex: 2),
                  SizedBox(
                    width: 200,
                    height: 200,
                    child: Stack(alignment: Alignment.center, children: [
                      SizedBox(
                        width: 200,
                        height: 200,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: p),
                          duration: const Duration(milliseconds: 350),
                          builder: (context, v, _) => CircularProgressIndicator(value: v, strokeWidth: 13, strokeCap: StrokeCap.round, color: away ? soft : green, backgroundColor: green.withValues(alpha: 0.14)),
                        ),
                      ),
                      Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('${ar((p * 100).round())}٪', style: TextStyle(fontSize: 46, fontWeight: FontWeight.w800, color: away ? soft : green, height: 1.2)),
                        Text('${ar((mb * p).round())} / ${ar(mb)} ${tr('م.ب')}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: soft)),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 22),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(value: p, minHeight: 6, color: away ? soft : green, backgroundColor: green.withValues(alpha: 0.14)),
                  ),
                  const SizedBox(height: 12),
                  Text(tr(away ? 'انقطع الإنترنت. يكمل من حيث توقف حين يعود.' : 'جارٍ التنزيل، لا تغلق التطبيق'),
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: away ? Colors.orange.shade800 : soft)),
                  const Spacer(flex: 2),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    child: !away
                        ? const SizedBox(width: double.infinity)
                        : SoftCard(
                            radius: 24,
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              Row(children: [
                                Icon(Sf.wifi_off_rounded, color: Colors.orange.shade800, size: 24),
                                const SizedBox(width: 10),
                                Expanded(child: Text(tr('سيُنزَّل النموذج لاحقًا إن شاء الله'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ink, height: 1.5))),
                              ]),
                              const SizedBox(height: 4),
                              Text(tr('يكمل وحده في الخلفية حين يعود الإنترنت، ثم يصير هو نموذجك. سمِّع الآن بالنموذج الحالي.'), style: TextStyle(fontSize: 13, color: soft, height: 1.7)),
                              const SizedBox(height: 10),
                              FilledButton(
                                style: FilledButton.styleFrom(shape: const StadiumBorder(), minimumSize: const Size.fromHeight(48)),
                                onPressed: () {
                                  _left = true;
                                  Navigator.of(context).pop(false);
                                },
                                child: Text(tr('استخدم النموذج الحالي'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                              ),
                            ]),
                          ),
                  ),
                  const Spacer(),
                ]),
              );
            },
          ),
        ),
      ),
    );
  }
}
