import 'dart:async';

import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import '../services/share.dart';
import 'page_route.dart';
import 'glass_sheet.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/cloud.dart';
import '../services/durar_store.dart';
import '../services/settings.dart';
import '../services/use_time.dart';
import 'account.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'durar.dart' show DurarAvatar, DurarProfileScreen;
import 'durar_more.dart';
import 'reader.dart';
import 'tasmee.dart';

/// The share of right words a page needs to count as mastered.
const int kArenaPass = 90;

const _gold = Color(0xFFC9A24A), _silver = Color(0xFF9AA3AD), _bronze = Color(0xFFB07A4A), _green = Color(0xFF2E8B63);

/// What this reader did in the arena today, kept on the phone.
class ArenaMine {
  static AppSettings get _s => AppSettings.I;
  // (a day of an earlier beginning of the arena is not today: its page was another)
  static bool get _today => _s.numOf('arD', 0) == arenaDay() && _s.numOf('arG', 0) == arenaGen;

  /// His name stands among the best of the day; when he turns it off his result is written as «قارئ».
  static bool get named => _s.numOf('arName', 1) == 1;
  static set named(bool v) => _s.setNum('arName', v ? 1 : 0);

  /// A new day begins from nothing (called only when he recites, never while drawing).
  static void _roll() {
    if (_today) return;
    _s.setNum('arTry', 0);
    _s.setNum('arBest', 0);
    _s.setNum('arIn', 0);
    _s.setNum('arD', arenaDay());
    _s.setNum('arG', arenaGen);
  }

  static int get tries => _today ? _s.numOf('arTry', 0) : 0;
  static int get best => _today ? _s.numOf('arBest', 0) : 0;
  static bool get entered => _today && _s.numOf('arIn', 0) == 1;

  static int get wins => _s.numOf('arWins', 0);
  static int get streak {
    final last = _s.numOf('arLastWin', 0);
    return arenaDay() - last <= 1 ? _s.numOf('arStreak', 0) : 0;
  }

  static void tried() {
    _roll();
    _s.setNum('arTry', _s.numOf('arTry', 0) + 1);
  }

  static void setBest(int p) {
    _s.setNum('arBest', p);
    _note(p);
  }

  /// The best of each of his last days in the arena, to show his week: «day:share» joined by commas.
  static Map<int, int> get history {
    final out = <int, int>{};
    for (final e in _s.textOf('arHist').split(',')) {
      final p = e.split(':');
      if (p.length != 2) continue;
      final d = int.tryParse(p[0]), v = int.tryParse(p[1]);
      if (d != null && v != null) out[d] = v;
    }
    return out;
  }

  static void _note(int pct) {
    final h = history, d = arenaDay();
    if ((h[d] ?? 0) >= pct) return;
    h[d] = pct;
    final keys = h.keys.toList()..sort();
    final keep = keys.length > 30 ? keys.sublist(keys.length - 30) : keys;
    _s.setText('arHist', [for (final k in keep) '$k:${h[k]}'].join(','));
  }
  static void setEntered() => _s.setNum('arIn', 1);

  /// The first time he masters the day's page: one more day won, and the days in a row go on.
  static void won() {
    final d = arenaDay(), last = _s.numOf('arLastWin', 0);
    if (last == d) return;
    _s.setNum('arWins', wins + 1);
    _s.setNum('arStreak', d - last == 1 ? _s.numOf('arStreak', 0) + 1 : 1);
    _s.setNum('arLastWin', d);
  }
}

String _triesText(int a) => a <= 1 ? 'من المحاولة الأولى' : (a == 2 ? 'من محاولتين' : 'من ${ar(a)} محاولات');

/// «ابدأ التحدي»: straight to reciting today's page with the app's own recitation; when he is done
/// the result is shown, and a mastered page is written among the best.
Future<void> startArena(BuildContext context) async {
  final page = arenaPage();
  final before = DateTime.now().millisecondsSinceEpoch;
  // «أعد المحاولة» is pressed on a sheet that may outlive what opened it (a card of the strip that has turned
  // away; a fault told of it on 2027-01-02): then the way is the app's own, so the press still begins
  final nav = context.mounted ? Navigator.of(context) : BarRoutes.navKey.currentState;
  if (nav == null) return;
  await nav.push(MaterialPageRoute(builder: (_) => TasmeeScreen(page: page, autoStart: true, onePage: true)));
  final r = TasmeeScreen.lastResult;
  if (r == null || r.$3 < before || r.$1 + r.$2 == 0) return;
  final all = TasmeeScreen.lastWords > r.$1 + r.$2 ? TasmeeScreen.lastWords : r.$1 + r.$2;
  final pct = (100 * r.$1 / all).floor();
  ArenaMine.tried();
  final tries = ArenaMine.tries;
  final better = pct > ArenaMine.best;
  String? err;
  if (better) {
    ArenaMine.setBest(pct);
    if (pct >= kArenaPass) {
      ArenaMine.won();
      if (Cloud.I.signedIn) {
        err = await Cloud.I.arenaSubmit(pct, tries, first: !ArenaMine.entered, name: ArenaMine.named ? DurarStore.I.shownName : 'قارئ');
        if (err == null) ArenaMine.setEntered();
      } else {
        err = 'ادخل بحسابك ليُكتب اسمك بين المتسابقين.';
      }
    }
  }
  if (!context.mounted) {
    if (!nav.mounted) return;
    context = nav.context;
  }
  final pass = pct >= kArenaPass;
  final top = Cloud.I.arenaTop;
  final rank = top.indexWhere((e) => e['u'] == Cloud.I.uid) + 1;
  await showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ProgressRing(
            value: pct / 100,
            size: 120,
            stroke: 11,
            alive: false,
            color: pass ? _green : brownOf(ctx),
            child: Text('${ar(pct)}%', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: pass ? _green : brownOf(ctx))),
          ),
          const SizedBox(height: 14),
          Text(pass ? tr('أتقنت صفحة اليوم') : tr('لم تبلغ الإتقان بعد'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
              pass
                  ? (rank > 0 ? 'ترتيبك الآن ${ar(rank)} • ${_triesText(tries)}' : _triesText(tries))
                  : 'الإتقان من ${ar(kArenaPass)}% • أعد المحاولة حتى تبلغها',
              textAlign: TextAlign.center,
              style: TextStyle(color: softInk(ctx), height: 1.7)),
          if (err != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(err, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFB3463F), fontWeight: FontWeight.w600, height: 1.6)),
            ),
          const SizedBox(height: 18),
          if (!pass || pct < 100)
            SoftButton(
                label: tr('أعد المحاولة'),
                icon: Sf.refresh_rounded,
                soft: pass,
                onTap: () {
                  Navigator.pop(ctx);
                  startArena(context);
                }),
          if (pass) ...[
            const SizedBox(height: 8),
            SoftButton(
                label: tr('شارك نتيجتك'),
                icon: Sf.ios_share_rounded,
                soft: true,
                onTap: () => Share.share(
                    'أتقنتُ صفحة اليوم (${tr('صفحة')} ${ar(page)}) في «ميدان الحفظ» بنسبة ${ar(pct)}% ${_triesText(tries)}.\nتطبيق تبيان القرآن: https://tibyanalquran.com')),
          ],
          const SizedBox(height: 8),
          SoftButton(label: tr('تم'), soft: true, onTap: () => Navigator.pop(ctx)),
        ]),
      ),
    ),
  );
}

/// How long is left of the arena's day, counted down by the second: when it ends the page changes for all.
class _DayLeft extends StatefulWidget {
  const _DayLeft();
  @override
  State<_DayLeft> createState() => _DayLeftState();
}

class _DayLeftState extends State<_DayLeft> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // the arena's day turns at two after midnight by the world's clock
    final end = DateTime.fromMillisecondsSinceEpoch((arenaDay() + 1) * 86400000 + 2 * 3600000, isUtc: true);
    var left = end.difference(DateTime.now().toUtc());
    if (left.isNegative) left = Duration.zero;
    String two(int n) => n.toString().padLeft(2, '0');
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Sf.schedule_rounded, size: 14, color: paneTone(context)),
      const SizedBox(width: 5),
      Text('${tr('تتبدّل الصفحة بعد')} ', style: TextStyle(color: paneTone(context), fontSize: 12.5, fontWeight: FontWeight.w600)),
      Text('${two(left.inHours)}:${two(left.inMinutes % 60)}:${two(left.inSeconds % 60)}',
          textDirection: TextDirection.ltr,
          style: TextStyle(color: paneTone(context), fontSize: 12.5, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
    ]);
  }
}

/// His last seven days in the arena, the oldest first: a day he mastered is filled, a day he tried
/// shows what he reached, and a day he missed is left empty.
class _Week extends StatelessWidget {
  const _Week();
  static const _names = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  @override
  Widget build(BuildContext context) {
    final h = ArenaMine.history, today = arenaDay();
    final brown = brownOf(context), soft = softInk(context);
    return SoftCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
      child: Row(children: [
        for (var d = today - 6; d <= today; d++)
          Expanded(
            child: Builder(builder: (context) {
              final v = h[d] ?? 0;
              final won = v >= kArenaPass;
              final day = DateTime.fromMillisecondsSinceEpoch(d * 86400000 + 2 * 3600000, isUtc: true).toLocal();
              return Column(children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: won ? _green : (v > 0 ? brown.withValues(alpha: 0.12) : Colors.transparent),
                    border: won ? null : Border.all(color: d == today ? brown : soft.withValues(alpha: 0.35), width: d == today ? 1.8 : 1.2),
                  ),
                  child: won
                      ? const Icon(Sf.check_rounded, size: 19, color: Colors.white)
                      : (v > 0 ? Text(ar(v), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: brown)) : null),
                ),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(d == today ? tr('اليوم') : tr(_names[day.weekday - 1]),
                      maxLines: 1, style: TextStyle(fontSize: 10.5, fontWeight: d == today ? FontWeight.w800 : FontWeight.w600, color: d == today ? brown : soft)),
                ),
              ]);
            }),
          ),
      ]),
    );
  }
}

Widget _medal(int rank, {double size = 26}) {
  final c = rank == 1 ? _gold : (rank == 2 ? _silver : (rank == 3 ? _bronze : null));
  return Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(shape: BoxShape.circle, color: c ?? Colors.transparent),
    child: Text(ar(rank), style: TextStyle(fontSize: size * 0.5, fontWeight: FontWeight.w800, color: c == null ? null : Colors.white)),
  );
}

/// The small strip at the top of «درر»: today's page, the first of the best, and «ابدأ التحدي».
class ArenaStrip extends StatefulWidget {
  const ArenaStrip({super.key});
  @override
  State<ArenaStrip> createState() => _ArenaStripState();
}

class _ArenaStripState extends State<ArenaStrip> {
  @override
  void initState() {
    super.initState();
    Cloud.I.init().then((_) => Cloud.I.arenaLoad());
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final soft = softInk(context);
    return ListenableBuilder(
      listenable: Listenable.merge([Cloud.I, AppSettings.I]),
      builder: (context, _) {
        final top = Cloud.I.arenaTop;
        final best = ArenaMine.best;
        final page = arenaPage();
        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
          child: SoftCard(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ArenaScreen())),
            child: Row(children: [
              TintSquare(Sf.emoji_events_rounded, brown, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${tr('ميدان الحفظ')} • ${tr('صفحة')} ${ar(page)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.5)),
                  Row(children: [
                    if (top.isNotEmpty) ...[
                      SizedBox(
                        width: 22.0 + 16 * ((top.length > 3 ? 3 : top.length) - 1),
                        height: 24,
                        child: Stack(children: [
                          for (var i = (top.length > 3 ? 3 : top.length) - 1; i >= 0; i--)
                            PositionedDirectional(
                              start: 16.0 * i,
                              child: Container(
                                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Theme.of(context).colorScheme.surface, width: 1.5)),
                                child: DurarAvatar('${top[i]['n'] ?? ''}', size: 21),
                              ),
                            ),
                        ]),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(
                          best >= kArenaPass
                              ? 'أتقنتها ${ar(best)}%'
                              : (best > 0 ? 'نتيجتك ${ar(best)}% • أعد المحاولة' : (top.isEmpty ? tr('كن أول من يتقنها اليوم') : 'أتقنها ${ar(Cloud.I.arenaCount)} اليوم')),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: best >= kArenaPass ? _green : soft, fontWeight: FontWeight.w600)),
                    ),
                  ]),
                ]),
              ),
              const SizedBox(width: 8),
              Pulse(
                low: 0.92,
                child: Material(
                  color: best >= kArenaPass ? brown.withValues(alpha: 0.12) : (isDark(context) ? const Color(0xFFF2F2F2) : const Color(0xFF1F1B14)),
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => startArena(context),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      child: Text(best >= kArenaPass ? tr('أعد') : (best > 0 ? tr('أعد المحاولة') : tr('ابدأ التحدي')),
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: best >= kArenaPass ? brown : (isDark(context) ? Colors.black : Colors.white))),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }
}

/// «ميدان الحفظ»: today's page, his own result, and the best of the day in their order.
class ArenaScreen extends StatefulWidget {
  const ArenaScreen({super.key});
  @override
  State<ArenaScreen> createState() => _ArenaScreenState();
}

class _ArenaScreenState extends State<ArenaScreen> {
  @override
  void initState() {
    super.initState();
    Cloud.I.init().then((_) => Cloud.I.arenaLoad());
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final soft = softInk(context);
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('ميدان الحفظ')), actions: [
        BarIcon(tooltip: tr('تحديث'), icon: const Icon(Sf.refresh_rounded), onPressed: () => Cloud.I.arenaLoad(force: true)),
        const SizedBox(width: 4),
      ]),
      body: ListenableBuilder(
        listenable: Listenable.merge([Cloud.I, AppSettings.I]),
        builder: (context, _) {
          final c = Cloud.I;
          final page = arenaPage();
          final q = QuranData.I;
          final top = c.arenaTop;
          final best = ArenaMine.best, tries = ArenaMine.tries;
          final pass = best >= kArenaPass;
          final myRank = top.indexWhere((e) => e['u'] == c.uid) + 1;
          final pa = q.pageAyahs[page];
          final next = arenaPage(arenaDay() + 1);
          Widget tile(IconData icon, Color tone, String v, String l) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: SoftCard(
                    tint: tone,
                    radius: 20,
                    padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
                    child: Column(children: [
                      Icon(icon, size: 20, color: isDark(context) ? Color.lerp(tone, Colors.white, 0.35) : tone),
                      const SizedBox(height: 4),
                      Text(v, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.3)),
                      FittedBox(fit: BoxFit.scaleDown, child: Text(tr(l), maxLines: 1, style: TextStyle(fontSize: 11.5, color: soft, fontWeight: FontWeight.w600))),
                    ]),
                  ),
                ),
              );
          Widget quick(IconData icon, String t, VoidCallback f) => Expanded(
                child: Material(
                  color: paneInk(context).withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: f,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(icon, size: 18, color: paneTone(context)),
                        const SizedBox(width: 6),
                        Flexible(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: paneInk(context), fontSize: 13.5, fontWeight: FontWeight.w700))),
                      ]),
                    ),
                  ),
                ),
              );
          return ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 16), children: [
            // today's page: what he has reached in it, how long it stays, the two ways to prepare, and the way in
            DarkHead(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  ProgressRing(
                    value: best / 100,
                    size: 78,
                    stroke: 7,
                    alive: false,
                    color: pass ? _green : paneTone(context),
                    child: Text(best > 0 ? '${ar(best)}%' : '—', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: pass ? _green : paneInk(context))),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('صفحة اليوم'), style: TextStyle(color: paneTone(context), fontSize: 12.5, fontWeight: FontWeight.w700)),
                      Text('${tr('صفحة')} ${ar(page)}', style: TextStyle(color: paneInk(context), fontSize: 28, fontWeight: FontWeight.w800, height: 1.35)),
                      Text('سورة ${surahName(q.surahOfPage(page))} • الجزء ${ar(q.juzOfPage(page))}',
                          style: TextStyle(color: paneInk(context).withValues(alpha: 0.72), fontSize: 13, height: 1.5)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 10),
                const Align(alignment: AlignmentDirectional.centerStart, child: _DayLeft()),
                if (best > 0)
                  Container(
                    margin: const EdgeInsets.only(top: 12),
                    padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
                    decoration: BoxDecoration(color: paneInk(context).withValues(alpha: 0.09), borderRadius: BorderRadius.circular(16)),
                    child: Text(
                        pass
                            ? 'أتقنتها ${ar(best)}% ${_triesText(tries)}${myRank > 0 ? ' • ترتيبك ${ar(myRank)}' : ''}'
                            : 'أفضل نتيجتك ${ar(best)}% • الإتقان من ${ar(kArenaPass)}%',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontWeight: FontWeight.w700, color: pass ? _green : paneTone(context), height: 1.6)),
                  ),
                const SizedBox(height: 12),
                Row(children: [
                  quick(Sf.menu_book_rounded, tr('راجعها في المصحف'), () => MushafScreen.open(context, page)),
                  const SizedBox(width: 8),
                  quick(Sf.headphones_rounded, tr('استمع إليها'), () {
                    if (pa.isNotEmpty) AudioCtl.I.playRange(pa.first, pa.last);
                  }),
                ]),
                const SizedBox(height: 12),
                GoldButton(label: best == 0 ? tr('ابدأ التحدي') : tr('أعد المحاولة'), icon: Sf.mic_rounded, onTap: () => startArena(context)),
                if (!c.signedIn)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: paneInk(context).withValues(alpha: 0.8)),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AccountScreen())),
                      icon: const Icon(Sf.person_outline_rounded, size: 18),
                      label: Text(tr('ادخل بحسابك ليُكتب اسمك')),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              tile(Sf.verified_rounded, _green, ar(ArenaMine.wins), 'أيام أتقنتها'),
              tile(Sf.local_fire_department_rounded, const Color(0xFFE08A1E), ar(ArenaMine.streak), 'أيام متتالية'),
              tile(Sf.groups_rounded, const Color(0xFF3478F6), ar(c.arenaCount), 'أتقنوها اليوم'),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 20, 6, 10),
              child: Text(tr('أسبوعك في الميدان'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            const _Week(),
            const SizedBox(height: 12),
            // tomorrow's page, to be made ready before its day
            SoftCard(
              radius: 24,
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              onTap: () => MushafScreen.open(context, next),
              child: Row(children: [
                TintSquare(Sf.event_rounded, brown, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${tr('صفحة الغد')}: ${tr('صفحة')} ${ar(next)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.5)),
                    Text('${tr('استعدّ لها من الآن')} • سورة ${surahName(q.surahOfPage(next))}', style: TextStyle(fontSize: 12.5, color: soft)),
                  ]),
                ),
                FwdIcon(color: soft),
              ]),
            ),
            const SizedBox(height: 12),
            SoftCard(
              radius: 24,
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotifScreen())),
              child: Row(children: [
                TintSquare(Sf.sports_score_rounded, brown, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('تحدَّ صديقًا'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.5)),
                    Text(tr('اختر صفحة أو سورة أو جزءًا، وأرسلها إليه برقمه أو اسمه'), style: TextStyle(fontSize: 12.5, color: soft)),
                  ]),
                ),
                FwdIcon(color: soft),
              ]),
            ),
            const SizedBox(height: 12),
            // the days gone by: each day's page, how many mastered it and who led it, gone through by the date
            // (asked 2026-12-31)
            SoftCard(
              radius: 24,
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ArenaLogScreen())),
              child: Row(children: [
                TintSquare(Sf.history_rounded, brown, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('سجل الميدان'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.5)),
                    Text(tr('عدد المتقنين والمتصدرون في كل يوم مضى، تنتقل بينها بالتاريخ'), style: TextStyle(fontSize: 12.5, color: soft)),
                  ]),
                ),
                FwdIcon(color: soft),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 22, 6, 10),
              child: Text(tr('المتصدّرون اليوم'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            if (top.isEmpty)
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(26)),
                child: Text(tr('لم يتقنها أحد بعد. كن أول من يتقنها اليوم.'), textAlign: TextAlign.center, style: TextStyle(color: soft, height: 1.7)),
              )
            else ...[
              _Podium(top: top, me: c.uid),
            ],
            ...(() {
              final fr = [for (final e in top) if (e['u'] == c.uid || DurarStore.I.follows.contains('${e['n']}')) e];
              if (fr.length < 2) return <Widget>[];
              return <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 22, 6, 10),
                  child: Text(tr('بينك وبين من تتابعهم'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(26)),
                  child: Column(children: [
                    for (var i = 0; i < fr.length; i++)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 8, 16, 8),
                        child: Row(children: [
                          _medal(i + 1),
                          const SizedBox(width: 10),
                          DurarAvatar('${fr[i]['n'] ?? ''}', size: 34),
                          const SizedBox(width: 12),
                          Expanded(child: Text('${fr[i]['n'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                          Text('${ar((fr[i]['p'] as num?)?.toInt() ?? 0)}%', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: brown)),
                        ]),
                      ),
                  ]),
                ),
              ];
            })(),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
              child: Text(
                  tr('كل يوم صفحة واحدة يحفظها الجميع، من أول المصحف إلى آخره ثم من جديد. تسمّعها بصوتك في التطبيق، والإتقان من 90%. الترتيب بالنسبة الأعلى، ثم المحاولات الأقل، ثم من سبق.'),
                  style: TextStyle(fontSize: 12.5, color: soft, height: 1.8)),
            ),
            // the hundred after the three, under the page's own word: small and quiet, each with his place
            if (top.length > 3) _Rest(top: top, me: c.uid),
            if (top.length >= Cloud.kArenaKeep && ArenaMine.best >= kArenaPass && ArenaMine.entered && !top.any((e) => e['u'] == c.uid))
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
                child: Text(tr('أنت بين من أتقنها اليوم. أعد المحاولة بنسبة أعلى لتدخل القائمة.'), style: TextStyle(fontSize: 12.5, height: 1.8, color: brown, fontWeight: FontWeight.w700)),
              ),
            const SizedBox(height: 16),
            Material(
              color: cs.surface,
              borderRadius: BorderRadius.circular(22),
              clipBehavior: Clip.antiAlias,
              child: SwitchListTile.adaptive(
                contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 2, 10, 2),
                value: ArenaMine.named,
                onChanged: (v) => ArenaMine.named = v,
                title: Text(tr('أظهر اسمي بين المتصدّرين'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                subtitle: Text(tr('إن أوقفته كُتبت نتيجتك باسم «قارئ»، من تسميعك القادم'), style: TextStyle(fontSize: 12, color: soft, height: 1.6)),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

/// The first three of the day on three steps: the first in the middle and highest, in gold;
/// the second and the third on his two sides, in silver and bronze.
/// After the three on the stand: the hundred that follow them, each with his place. Small and quiet, in
/// the manner of the contest's list of names, so that the three stay the strongest thing on the page.
class _Rest extends StatelessWidget {
  final List<Map<String, dynamic>> top;
  final String me;
  const _Rest({required this.top, required this.me});
  @override
  Widget build(BuildContext context) {
    final soft = softInk(context), brown = brownOf(context);
    final cs = Theme.of(context).colorScheme;
    final ink = cs.onSurface.withValues(alpha: 0.72);
    final n = top.length < Cloud.kArenaKeep ? top.length : Cloud.kArenaKeep;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 20, 8, 4),
        child: Row(children: [
          Container(width: 3, height: 14, decoration: BoxDecoration(color: brown.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 7),
          Expanded(child: Text(tr('بعد الثلاثة'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: ink))),
          Text(ar(n - 3), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: soft)),
        ]),
      ),
      for (var i = 3; i < n; i++)
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DurarProfileScreen(name: '${top[i]['n'] ?? ''}'))),
          child: Container(
            decoration: BoxDecoration(
              color: top[i]['u'] == me ? brown.withValues(alpha: 0.08) : null,
              borderRadius: top[i]['u'] == me ? BorderRadius.circular(10) : null,
              border: i > 3 && top[i]['u'] != me ? Border(top: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.35))) : null,
            ),
            padding: const EdgeInsetsDirectional.fromSTEB(4, 7, 8, 7),
            child: Row(children: [
              SizedBox(width: 30, child: Text(ar(i + 1), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft))),
              DurarAvatar('${top[i]['n'] ?? ''}', size: 24),
              const SizedBox(width: 9),
              Expanded(child: Text('${top[i]['n'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: ink))),
              Text('${ar((top[i]['p'] as num?)?.toInt() ?? 0)}%', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft)),
            ]),
          ),
        ),
    ]);
  }
}

/// Once after the developer begins the arena anew: his word to those who took part before, with the
/// way into the arena. Nothing when he wrote no word, or to one who never took part.
void arenaAnewTell(BuildContext context) {
  final s = AppSettings.I;
  final msg = Cloud.I.arenaMsg;
  if (arenaGen == 0 || msg.isEmpty || s.numOf('arSeenG', 0) == arenaGen) return;
  s.setNum('arSeenG', arenaGen);
  if (s.numOf('arD', 0) == 0) return;
  showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('ميدان الحفظ')),
      content: Text(msg, style: const TextStyle(height: 1.8)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('لاحقًا'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('ابدأ التحدي'))),
      ],
    ),
  ).then((go) {
    if (go == true && context.mounted) Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ArenaScreen()));
  });
}

class _Podium extends StatelessWidget {
  final List<Map<String, dynamic>> top;
  final String? me;
  const _Podium({required this.top, this.me});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final soft = softInk(context);
    Widget place(int rank) {
      if (rank > top.length) return const Expanded(child: SizedBox());
      final e = top[rank - 1];
      final name = '${e['n'] ?? ''}';
      final tone = rank == 1 ? _gold : (rank == 2 ? _silver : _bronze);
      final stepH = rank == 1 ? 74.0 : (rank == 2 ? 54.0 : 40.0);
      final av = rank == 1 ? 62.0 : 50.0;
      final mine = me != null && e['u'] == me;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DurarProfileScreen(name: name))),
          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: tone, width: 2.4)),
              child: DurarAvatar(name, size: av),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: mine ? brownOf(context) : null)),
            ),
            Text('${ar((e['p'] as num?)?.toInt() ?? 0)}%', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: tone, height: 1.4)),
            Text(_triesText((e['a'] as num?)?.toInt() ?? 1), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, color: soft)),
            const SizedBox(height: 6),
            Container(
              height: stepH,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tone.withValues(alpha: 0.95), tone.withValues(alpha: 0.55)]),
              ),
              child: Text(ar(rank), style: TextStyle(fontSize: rank == 1 ? 30 : 24, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
          ]),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 0),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(26)),
      child: SizedBox(
        height: 232,
        // the first in the middle, the second and the third on his two sides
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [place(2), place(1), place(3)]),
      ),
    );
  }
}


/// «سجل الميدان»: the days of the arena that have passed. One day at a time: its date, its page, how many mastered it
/// and its leaders; the arrows go a day back and forth, and the date itself opens the calendar.
class ArenaLogScreen extends StatefulWidget {
  const ArenaLogScreen({super.key});
  @override
  State<ArenaLogScreen> createState() => _ArenaLogScreenState();
}

class _ArenaLogScreenState extends State<ArenaLogScreen> {
  /// Yesterday is the newest day that is over; the arena's first day the oldest.
  late final int _last = arenaDay() - 1;
  late int _day = _last < kArenaStart ? kArenaStart : _last;
  final Map<int, (int, List<Map<String, dynamic>>)?> _got = {};
  final Set<int> _asked = {};

  @override
  void initState() {
    super.initState();
    _load(_day);
  }

  Future<void> _load(int d) async {
    if (_asked.contains(d)) return;
    _asked.add(d);
    final r = await Cloud.I.arenaDayOf(d);
    if (!mounted) return;
    setState(() {
      _got[d] = r;
      // a day that could not be read is asked again when he comes back to it
      if (r == null) _asked.remove(d);
    });
  }

  void _to(int d) {
    final to = d.clamp(kArenaStart, _last < kArenaStart ? kArenaStart : _last);
    if (to == _day) return;
    setState(() => _day = to);
    _load(to);
  }

  /// The date of an arena day (the day begins at 02:00 UTC).
  DateTime _date(int d) => DateTime.fromMillisecondsSinceEpoch(d * 86400000 + 2 * 3600000, isUtc: true);

  Future<void> _pick() async {
    final now = _date(_day);
    final v = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year, now.month, now.day),
      firstDate: () {
        final a = _date(kArenaStart);
        return DateTime(a.year, a.month, a.day);
      }(),
      lastDate: () {
        final z = _date(_last < kArenaStart ? kArenaStart : _last);
        return DateTime(z.year, z.month, z.day);
      }(),
    );
    if (v != null) _to(DateTime.utc(v.year, v.month, v.day).millisecondsSinceEpoch ~/ 86400000);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final brown = brownOf(context);
    final soft = softInk(context);
    final dt = _date(_day);
    const days = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    final page = arenaPage(_day);
    final ids = QuranData.I.pageAyahs[page];
    final got = _got[_day];
    final known = _got.containsKey(_day);
    final newest = _day >= _last, oldest = _day <= kArenaStart;
    Widget step(IconData i, String tip, bool on, VoidCallback f) => IconButton(
          tooltip: tr(tip),
          onPressed: on ? f : null,
          icon: Icon(i, color: on ? brown : soft.withValues(alpha: 0.35)),
        );
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('سجل الميدان'))),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 24), children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(24)),
          child: Row(children: [
            step(Sf.chevron_right_rounded, 'اليوم الذي قبله', !oldest, () => _to(_day - 1)),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _pick,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(children: [
                    Text(tr(days[dt.weekday - 1]), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.4)),
                    Text('${ar(dt.day)}/${ar(dt.month)}/${ar(dt.year)}', style: TextStyle(fontSize: 13, color: brown, fontWeight: FontWeight.w700, height: 1.5)),
                  ]),
                ),
              ),
            ),
            step(Sf.chevron_left_rounded, 'اليوم الذي بعده', !newest, () => _to(_day + 1)),
          ]),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(24)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${tr('صفحة')} ${ar(page)}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.4)),
                if (ids.isNotEmpty)
                  Text('${tr('سورة')} ${surahName(QuranData.I.ayahs[ids.first].s)}', style: TextStyle(fontSize: 13, color: soft, height: 1.5)),
              ]),
            ),
            Column(children: [
              Text(!known ? '…' : (got == null ? '-' : ar(got.$1)), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: brown, height: 1.3)),
              Text(tr('أتقنوها'), style: TextStyle(fontSize: 12.5, color: soft, fontWeight: FontWeight.w700)),
            ]),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 20, 6, 10),
          child: Text(tr('المتصدّرون'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        ),
        if (!known)
          const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()))
        else if (got == null)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(26)),
            child: Column(children: [
              Text(tr('تعذّر جلب هذا اليوم. تأكد من الاتصال.'), textAlign: TextAlign.center, style: TextStyle(color: soft, height: 1.7)),
              TextButton(onPressed: () => _load(_day), child: Text(tr('أعد المحاولة'))),
            ]),
          )
        else if (got.$2.isEmpty)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(26)),
            child: Text(tr('لم يتقنها أحد في ذلك اليوم.'), textAlign: TextAlign.center, style: TextStyle(color: soft, height: 1.7)),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(26)),
            child: Column(children: [
              for (var i = 0; i < got.$2.length; i++)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 16, 8),
                  child: Row(children: [
                    _medal(i + 1),
                    const SizedBox(width: 10),
                    DurarAvatar('${got.$2[i]['n'] ?? ''}', size: 34),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text('${got.$2[i]['n'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                    Text('${ar((got.$2[i]['p'] as num?)?.toInt() ?? 0)}%', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: brown)),
                  ]),
                ),
            ]),
          ),
      ]),
    );
  }
}
