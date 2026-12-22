import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';

import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'hints.dart';
import 'watch_kit.dart' show ReciterDots, ReciterDotsKey;

class RecitersScreen extends StatefulWidget {
  final bool pick;
  const RecitersScreen({super.key, this.pick = false});
  @override
  State<RecitersScreen> createState() => _RecitersScreenState();
}

class _RecitersScreenState extends State<RecitersScreen> {
  String q = '';

  void _choose(Reciter r) {
    Reciters.I.select(r.id);
    toast(context, 'اخترت: ${Reciters.I.label(r)}');
  }

  /// A short hearing of the reciter, without choosing him and without leaving the page.
  void _sample(Reciter r) {
    final s = r.hasSurah(1) ? 1 : (r.surahs?.first ?? 1);
    AudioCtl.I.playSurah(s, reciter: r);
    toast(context, 'عيّنة: ${Reciters.I.label(r)} • سورة ${surahName(s)}');
  }

  /// The two ways of listening to a reciter, side by side.
  void _open(Reciter r) {
    final green = Theme.of(context).colorScheme.primary;
    Widget way(IconData icon, String title, String note, VoidCallback f) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: f,
            child: Container(
              height: 132,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              decoration: BoxDecoration(border: Border.all(color: green.withValues(alpha: 0.35)), borderRadius: BorderRadius.circular(12)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, color: green, size: 28),
                const SizedBox(height: 8),
                Text(tr(title), textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, height: 1.4)),
                const SizedBox(height: 4),
                Text(tr(note), textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, height: 1.4, color: Theme.of(context).hintColor)),
              ]),
            ),
          ),
        );
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(Reciters.I.label(r), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            Text(r.sub.isEmpty ? (r.perAyah ? 'آية بآية' : 'سورة كاملة') : r.sub, style: TextStyle(fontSize: 12.5, color: Theme.of(ctx).hintColor)),
            const SizedBox(height: 14),
            Row(children: [
              way(Sf.wifi_rounded, 'استماع بالإنترنت', 'الاستماع عند توفر الإنترنت فقط', () {
                Navigator.pop(ctx);
                _choose(r);
              }),
              const SizedBox(width: 10),
              way(Sf.download_for_offline_outlined, 'تنزيل واستماع بدون إنترنت', 'المصحف كاملًا أو سورًا تختارها', () {
                Navigator.pop(ctx);
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReciterSurahsScreen(r: r)));
              }),
            ]),
            const SizedBox(height: 6),
            Center(
              child: TextButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _sample(r);
                },
                icon: const Icon(Sf.play_circle_outline_rounded),
                label: Text(tr('استمع إلى عيّنة قبل أن تختار')),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  bool _match(Reciter r) => q.isEmpty || normalizeAr(r.name).contains(normalizeAr(q));

  Widget _tile(Reciter r) {
    final sel = Reciters.I.currentId == r.id;
    return ListTile(
      onTap: () => _open(r),
      leading: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => _sample(r),
        child: CircleAvatar(
          backgroundColor: sel ? kEmerald : kEmerald.withValues(alpha: 0.1),
          child: Icon(Sf.mic_rounded, color: sel ? Colors.white : kEmerald),
        ),
      ),
      title: Text(Reciters.I.label(r), style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(r.sub.isEmpty ? (r.perAyah ? 'آية بآية' : 'سورة كاملة') : r.sub, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ReciterDots(r),
          if (sel) const Icon(Sf.check_circle_rounded, color: kEmerald),
          IconButton(
            tooltip: tr('الاستماع والتنزيل'),
            icon: const Icon(Sf.download_for_offline_outlined),
            onPressed: () => _open(r),
          ),
          if (r.custom)
            IconButton(
              icon: const Icon(Sf.delete_outline_rounded),
              onPressed: () => Reciters.I.removeCustom(r.id),
            ),
        ],
      ),
    );
  }

  Widget _head(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 2),
        child: Text(tr(t), style: const TextStyle(fontWeight: FontWeight.w700, color: kGoldDeep)),
      );

  /// The other riwayat stand last, each under its name.
  List<Widget> _riwayat(Iterable<Reciter> others) {
    final groups = <String, List<Reciter>>{};
    for (final r in others) {
      groups.putIfAbsent(Reciters.riwayaOf(r), () => []).add(r);
    }
    return [
      for (final e in groups.entries) ...[_head('رواية ${e.key}'), ...e.value.map(_tile)],
    ];
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: GlassAppBar(
          title: Text(tr('القرّاء')),
          bottom: GlassTabs([tr('مع تظليل الآية'), tr('جميع القرّاء')]),
        ),
        body: ListenableBuilder(
          listenable: Reciters.I,
          builder: (context, _) {
            final rs = Reciters.I;
            final front = rs.front;
            final frontIds = {for (final r in front) r.id};
            final rest = rs.timed.where((r) => !frontIds.contains(r.id)).toList();
            // a search shows each voice once: no second row for the same files or for the reciter's
            // ayah-by-ayah copy (those stay under their own heading when nothing is searched)
            final ayahOnce = rs.once(rs.perAyah).toList();
            final allOnce = rs.once(rs.all).toList();
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: tr('ابحث في جميع القرّاء…'),
                      prefixIcon: const Icon(Sf.search_rounded),
                      filled: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    ),
                    onChanged: (v) {
                      setState(() => q = v.trim());
                      // a search looks through every reciter, not only the ones on this page
                      if (q.isNotEmpty) rs.loadAll();
                    },
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      ListView(
                        padding: const EdgeInsets.only(bottom: 30),
                        children: q.isNotEmpty
                            ? [
                                ...[...front, ...rest.where(Reciters.isHafs), ...ayahOnce, ...rest.where((r) => !Reciters.isHafs(r))].where(_match).map(_tile),
                                if (allOnce.where(_match).isNotEmpty) _head('من جميع القرّاء (سورة كاملة)'),
                                ...[...allOnce.where(Reciters.isHafs), ...allOnce.where((r) => !Reciters.isHafs(r))].where(_match).map(_tile),
                                if (rs.loadingAll) const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator()),
                              ]
                            : [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                                  child: Text(tr('اضغط على القارئ لتختار: استماع بالإنترنت، أو تنزيل. واضغط على دائرته لتسمع عيّنة منه.'),
                                      style: const TextStyle(fontSize: 12.5, height: 1.6)),
                                ),
                                _head('المقدَّمون'),
                                ...front.map(_tile),
                                if (rest.isNotEmpty) ...[
                                  _head('تلاوة متصلة بلا توقف (مع تظليل الآية)'),
                                  ...rest.where(Reciters.isHafs).map(_tile),
                                ] else if (rs.loadingTimed)
                                  const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator()),
                                _head('آية بآية (تصلح لتكرار الآية للحفظ)'),
                                ...rs.perAyah.map(_tile),
                                ..._riwayat(rest.where((r) => !Reciters.isHafs(r))),
                              ],
                      ),
                      // while searching, both pages show the same: every reciter that matches
                      if (q.isNotEmpty)
                        ListView(padding: const EdgeInsets.only(bottom: 30), children: [
                          ...[...front, ...rest.where(Reciters.isHafs), ...ayahOnce, ...rest.where((r) => !Reciters.isHafs(r))].where(_match).map(_tile),
                          if (allOnce.where(_match).isNotEmpty) _head('من جميع القرّاء (سورة كاملة)'),
                          ...[...allOnce.where(Reciters.isHafs), ...allOnce.where((r) => !Reciters.isHafs(r))].where(_match).map(_tile),
                          if (rs.loadingAll) const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator()),
                        ])
                      else
                        _AllTab(match: _match, tile: _tile, head: _head),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AllTab extends StatefulWidget {
  final bool Function(Reciter) match;
  final Widget Function(Reciter) tile;
  final Widget Function(String) head;
  const _AllTab({required this.match, required this.tile, required this.head});
  @override
  State<_AllTab> createState() => _AllTabState();
}

class _AllTabState extends State<_AllTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Hints.show(context, 'reciter_dots', tr('النقطة الخضراء بجانب القارئ تعني أن كلماته موزونة فتضيء الكلمة مع صوته، والذهبية أن التفسير والترجمة موزونان معه.'),
          icon: Sf.graphic_eq_rounded);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => Reciters.I.loadAll());
  }

  @override
  void dispose() {
    Hints.drop('reciter_dots');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rs = Reciters.I;
    if (rs.all.isEmpty) {
      if (rs.loadingAll) return const Center(child: CircularProgressIndicator());
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(rs.allError ?? tr('جارٍ التحميل…'), textAlign: TextAlign.center),
              const SizedBox(height: 10),
              FilledButton(onPressed: () => rs.loadAll(force: true), child: Text(tr('أعد المحاولة'))),
            ],
          ),
        ),
      );
    }
    // حفص first; the other riwayat last, each under its name
    final hafs = rs.all.where((r) => Reciters.isHafs(r) && widget.match(r)).toList();
    final groups = <String, List<Reciter>>{};
    for (final r in rs.all) {
      if (!Reciters.isHafs(r) && widget.match(r)) groups.putIfAbsent(Reciters.riwayaOf(r), () => []).add(r);
    }
    final rows = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
        child: Text('${ar(rs.all.length)} تلاوة (سورة كاملة). اكتب اسم القارئ في البحث.', style: const TextStyle(fontSize: 12.5)),
      ),
    ];
    final items = <Object>[
      ...hafs,
      for (final e in groups.entries) ...['رواية ${e.key}', ...e.value],
    ];
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 30),
      itemCount: items.length + 1,
      itemBuilder: (_, i) {
        if (i == 0) return rows.first;
        final it = items[i - 1];
        return it is Reciter ? widget.tile(it) : widget.head(it as String);
      },
    );
  }
}

/// The reciters the listener marked as his own.
List<String> favReciterIds() => AppSettings.I.textOf('favRec').split('\n').where((e) => e.isNotEmpty).toList();

void toggleFavReciter(String id) {
  final l = favReciterIds();
  if (!l.remove(id)) l.insert(0, id);
  AppSettings.I.setText('favRec', l.join('\n'));
}

class FavReciterButton extends StatelessWidget {
  final String id;
  const FavReciterButton(this.id, {super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.I,
      builder: (context, _) {
        final on = favReciterIds().contains(id);
        return IconButton(
          tooltip: on ? 'إزالة من المفضّلين' : 'إضافة إلى المفضّلين',
          icon: Icon(on ? Sf.star_rounded : Sf.star_border_rounded, color: on ? const Color(0xFFC9A24A) : null),
          onPressed: () {
            toggleFavReciter(id);
            toast(context, on ? 'أُزيل من المفضّلين' : 'أُضيف إلى المفضّلين');
          },
        );
      },
    );
  }
}

/// The page of one reciter: his name, play and shuffle, then every surah with a mark to listen to it
/// over the network and a mark to download it for listening without it.
class ReciterSurahsScreen extends StatelessWidget {
  final Reciter r;
  const ReciterSurahsScreen({super.key, required this.r});

  Future<void> _all(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('تنزيل المصحف كاملًا')),
        content: Text(tr('تُنزَّل السور كلها واحدة بعد الأخرى لتسمعها بلا إنترنت. يأخذ ذلك وقتًا ومساحة كبيرة، فالأفضل أن يكون على الواي فاي. أبقِ التطبيق مفتوحًا حتى ينتهي.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('نزّل'))),
        ],
      ),
    );
    if (ok != true) return;
    final a = AudioCtl.I;
    for (var s = 1; s <= 114; s++) {
      if (r.hasSurah(s) && !a.isSurahDownloaded(r, s)) await a.downloadSurah(r, s);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final soft = softInk(context);
    final cs = Theme.of(context).colorScheme;
    final name = Reciters.I.label(r);
    void play(int s) {
      Reciters.I.select(r.id);
      AudioCtl.I.playSurah(s, reciter: r);
    }

    return Scaffold(
      appBar: GlassAppBar(actions: [FavReciterButton(r.id), const SizedBox(width: 4)]),
      body: ListenableBuilder(
        listenable: AudioCtl.I,
        builder: (context, _) {
          final a = AudioCtl.I;
          final have = [for (var s = 1; s <= 114; s++) if (r.hasSurah(s)) s];
          return ListView.builder(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 30),
            itemCount: 115,
            itemBuilder: (_, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(name, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, height: 1.4)),
                    const SizedBox(height: 14),
                    Center(
                      child: Container(
                        width: 104,
                        height: 104,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: cs.surface,
                          border: Border.all(color: brown.withValues(alpha: 0.25), width: 2),
                          boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0, 5))],
                        ),
                        child: Icon(Sf.mic_rounded, color: brown, size: 46),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (r.sub.isNotEmpty) Text(r.sub, textAlign: TextAlign.center, style: TextStyle(color: soft, fontSize: 13.5)),
                    const SizedBox(height: 16),
                    Row(children: [
                      Expanded(
                        child: SoftButton(
                          height: 52,
                          icon: Sf.play_arrow_rounded,
                          label: tr('تشغيل'),
                          onTap: have.isEmpty ? null : () => play(have.first),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SoftButton(
                          height: 52,
                          soft: true,
                          icon: Sf.shuffle_rounded,
                          label: tr('عشوائي'),
                          onTap: have.isEmpty ? null : () => play(have[DateTime.now().microsecondsSinceEpoch % have.length]),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 22),
                    Row(children: [
                      Expanded(child: Text(tr('قائمة السور'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                      TextButton.icon(
                        onPressed: () => _all(context),
                        icon: const Icon(Sf.download_for_offline_rounded, size: 20),
                        label: Text(tr('تحميل الكل')),
                      ),
                    ]),
                  ]),
                );
              }
              final s = i;
              final has = r.hasSurah(s);
              final key = '${r.id}|$s';
              final prog = a.downloads[key];
              final done = has && a.isSurahDownloaded(r, s);
              final now = a.active && a.surahPlaying == s && a.playingReciter?.id == r.id;
              final first = s == 1, last = s == 114;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Material(
                  color: cs.surface,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(top: Radius.circular(first ? 26 : 0), bottom: Radius.circular(last ? 26 : 0))),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: has ? () => play(s) : () => showNoSurahNotice(context),
                    child: Column(children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(18, 6, 8, 6),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(surahName(s),
                                  style: TextStyle(fontSize: 17, fontWeight: now ? FontWeight.w800 : FontWeight.w600, color: !has ? soft : (now ? brown : null), height: 1.5)),
                              if (!has)
                                Text(tr('غير متوفرة'), style: TextStyle(fontSize: 12, color: soft))
                              else if (done)
                                Text(tr('محمّلة • تعمل بدون إنترنت'), style: TextStyle(fontSize: 12, color: soft)),
                            ]),
                          ),
                          if (!has)
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Icon(Sf.volume_off_rounded, size: 22, color: soft),
                            ),
                          if (has) ...[
                            // the download, or its progress, or its removal once it is on the phone
                            if (prog != null)
                              Padding(
                                padding: const EdgeInsets.all(11),
                                child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(value: prog, strokeWidth: 3)),
                              )
                            else if (done)
                              IconButton(tooltip: tr('احذفها من الجوال'), icon: Icon(Sf.check_circle_rounded, color: brown), onPressed: () => a.deleteSurah(r, s))
                            else
                              IconButton(
                                tooltip: tr('تنزيل'),
                                icon: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(color: brown, shape: BoxShape.circle),
                                  child: const Icon(Sf.arrow_downward_rounded, color: Colors.white, size: 19),
                                ),
                                onPressed: () => a.downloadSurah(r, s),
                              ),
                            // listening over the network, with no download
                            IconButton(
                              tooltip: tr('استماع'),
                              icon: Icon(now && a.playing ? Sf.pause_rounded : Sf.play_arrow_rounded, color: now ? brown : soft, size: 30),
                              onPressed: () {
                                if (now) {
                                  a.toggle();
                                } else {
                                  play(s);
                                }
                              },
                            ),
                          ],
                        ]),
                      ),
                      if (!last) Divider(height: 1, indent: 18, color: cs.outlineVariant.withValues(alpha: 0.4)),
                    ]),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
