import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/cloud.dart';
import '../services/durar_store.dart';
import '../services/settings.dart';
import '../services/use_time.dart';
import 'account.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'durar.dart' show DurarAvatar, DurarProfileScreen;
import 'durar_more.dart';
import 'tasmee.dart';

/// The share of right words a page needs to count as mastered.
const int kArenaPass = 90;

const _gold = Color(0xFFC9A24A), _silver = Color(0xFF9AA3AD), _bronze = Color(0xFFB07A4A), _green = Color(0xFF2E8B63);

/// What this reader did in the arena today, kept on the phone.
class ArenaMine {
  static AppSettings get _s => AppSettings.I;
  static bool get _today => _s.numOf('arD', 0) == arenaDay();

  /// A new day begins from nothing (called only when he recites, never while drawing).
  static void _roll() {
    if (_today) return;
    _s.setNum('arTry', 0);
    _s.setNum('arBest', 0);
    _s.setNum('arIn', 0);
    _s.setNum('arD', arenaDay());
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

  static void setBest(int p) => _s.setNum('arBest', p);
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
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TasmeeScreen(page: page, autoStart: true)));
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
        err = await Cloud.I.arenaSubmit(pct, tries, first: !ArenaMine.entered, name: DurarStore.I.shownName);
        if (err == null) ArenaMine.setEntered();
      } else {
        err = 'ادخل بحسابك ليُكتب اسمك بين المتسابقين.';
      }
    }
  }
  if (!context.mounted) return;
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
          const SizedBox(height: 8),
          SoftButton(label: tr('تم'), soft: true, onTap: () => Navigator.pop(ctx)),
        ]),
      ),
    ),
  );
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
          Widget cell(String v, String l) => Expanded(
                child: Column(children: [
                  Text(v, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  Text(tr(l), style: TextStyle(fontSize: 12, color: soft)),
                ]),
              );
          return ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 40), children: [
            Container(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
              decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(26)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(tr('صفحة اليوم'), textAlign: TextAlign.center, style: TextStyle(color: soft, fontWeight: FontWeight.w600)),
                Text('${tr('صفحة')} ${ar(page)}', textAlign: TextAlign.center, style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: brown, height: 1.4)),
                Text('سورة ${surahName(q.surahOfPage(page))} • الجزء ${ar(q.juzOfPage(page))}', textAlign: TextAlign.center, style: TextStyle(color: soft, height: 1.6)),
                const SizedBox(height: 14),
                if (best > 0)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                    decoration: BoxDecoration(color: (pass ? _green : brown).withValues(alpha: 0.10), borderRadius: BorderRadius.circular(18)),
                    child: Text(
                        pass
                            ? 'أتقنتها ${ar(best)}% ${_triesText(tries)}${myRank > 0 ? ' • ترتيبك ${ar(myRank)}' : ''}'
                            : 'أفضل نتيجتك ${ar(best)}% • الإتقان من ${ar(kArenaPass)}%',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontWeight: FontWeight.w700, color: pass ? _green : brown, height: 1.6)),
                  ),
                SoftButton(
                    label: best == 0 ? tr('ابدأ التحدي') : tr('أعد المحاولة'),
                    icon: Sf.mic_rounded,
                    soft: pass,
                    onTap: () => startArena(context)),
                if (!c.signedIn) ...[
                  const SizedBox(height: 10),
                  SoftButton(
                      label: tr('ادخل بحسابك ليُكتب اسمك'),
                      icon: Sf.person_outline_rounded,
                      soft: true,
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AccountScreen()))),
                ],
                const SizedBox(height: 14),
                Row(children: [
                  cell(ar(ArenaMine.wins), 'أيام أتقنتها'),
                  cell(ar(ArenaMine.streak), 'أيام متتالية'),
                  cell(ar(c.arenaCount), 'أتقنوها اليوم'),
                ]),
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
              if (top.length > 3) const SizedBox(height: 12),
            ],
            if (top.length > 3)
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(26)),
                child: Column(children: [
                  for (var i = 3; i < top.length; i++) ...[
                    if (i > 3) Divider(height: 1, indent: 60, color: cs.outlineVariant.withValues(alpha: 0.4)),
                    InkWell(
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DurarProfileScreen(name: '${top[i]['n'] ?? ''}'))),
                      child: Container(
                        color: top[i]['u'] == c.uid ? brown.withValues(alpha: 0.07) : null,
                        padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
                        child: Row(children: [
                          _medal(i + 1),
                          const SizedBox(width: 10),
                          DurarAvatar('${top[i]['n'] ?? ''}', size: 36),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${top[i]['n'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                              Text(_triesText((top[i]['a'] as num?)?.toInt() ?? 1), style: TextStyle(fontSize: 12, color: soft)),
                            ]),
                          ),
                          Text('${ar((top[i]['p'] as num?)?.toInt() ?? 0)}%', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: brown)),
                        ]),
                      ),
                    ),
                  ],
                ]),
              ),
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
          ]);
        },
      ),
    );
  }
}

/// The first three of the day on three steps: the first in the middle and highest, in gold;
/// the second and the third on his two sides, in silver and bronze.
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
