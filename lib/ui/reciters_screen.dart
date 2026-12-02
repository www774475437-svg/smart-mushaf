import 'package:flutter/material.dart';

import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/settings.dart';
import 'common.dart';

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
    toast(context, 'اخترت: ${r.name}');
    if (widget.pick) Navigator.pop(context);
  }

  bool _match(Reciter r) => q.isEmpty || normalizeAr(r.name).contains(normalizeAr(q));

  Widget _tile(Reciter r) {
    final sel = Reciters.I.currentId == r.id;
    return ListTile(
      onTap: () => _choose(r),
      leading: CircleAvatar(
        backgroundColor: sel ? kEmerald : kEmerald.withValues(alpha: 0.1),
        child: Icon(Icons.mic_rounded, color: sel ? Colors.white : kEmerald),
      ),
      title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(r.sub.isEmpty ? (r.perAyah ? 'آية بآية' : 'سورة كاملة') : r.sub, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (sel) const Icon(Icons.check_circle_rounded, color: kEmerald),
          IconButton(
            tooltip: tr('السور والتحميل'),
            icon: const Icon(Icons.download_for_offline_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReciterSurahsScreen(r: r))),
          ),
          if (r.custom)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => Reciters.I.removeCustom(r.id),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr('القرّاء')),
          bottom: TabBar(tabs: [
            Tab(text: tr('مع تظليل الآية')),
            Tab(text: tr('جميع القرّاء')),
          ]),
        ),
        body: ListenableBuilder(
          listenable: Reciters.I,
          builder: (context, _) {
            final rs = Reciters.I;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: tr('ابحث عن قارئ…'),
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    ),
                    onChanged: (v) => setState(() => q = v),
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      ListView(
                        children: [
                          Padding(
                            padding: EdgeInsets.fromLTRB(20, 4, 20, 4),
                            child: Text(tr('هؤلاء القرّاء تُظلَّل معهم الآية أثناء التلاوة، ويمكن تكرار الآية والمقطع.'),
                                style: TextStyle(fontSize: 12.5)),
                          ),
                          if (rs.timed.isNotEmpty) ...[
                            Padding(
                              padding: EdgeInsets.fromLTRB(20, 10, 20, 2),
                              child: Text(tr('تلاوة متصلة بلا توقف (مع تظليل الآية)'),
                                  style: TextStyle(fontWeight: FontWeight.w700, color: kGoldDeep)),
                            ),
                            ...rs.timed.where(_match).map(_tile),
                            Padding(
                              padding: EdgeInsets.fromLTRB(20, 14, 20, 2),
                              child: Text(tr('آية بآية (تصلح لتكرار الآية للحفظ)'),
                                  style: TextStyle(fontWeight: FontWeight.w700, color: kGoldDeep)),
                            ),
                          ] else if (rs.loadingTimed)
                            const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator()),
                          ...rs.perAyah.where(_match).map(_tile),
                        ],
                      ),
                      _AllTab(match: _match, tile: _tile),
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
  const _AllTab({required this.match, required this.tile});
  @override
  State<_AllTab> createState() => _AllTabState();
}

class _AllTabState extends State<_AllTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => Reciters.I.loadAll());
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
    final list = rs.all.where(widget.match).toList();
    return ListView.builder(
      itemCount: list.length + 1,
      itemBuilder: (_, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
            child: Text('${ar(rs.all.length)} تلاوة (سورة كاملة). اكتب اسم القارئ في البحث.',
                style: const TextStyle(fontSize: 12.5)),
          );
        }
        return widget.tile(list[i - 1]);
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
          icon: Icon(on ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: on ? const Color(0xFFB3463F) : null),
          onPressed: () {
            toggleFavReciter(id);
            toast(context, on ? 'أُزيل من المفضّلين' : 'أُضيف إلى المفضّلين');
          },
        );
      },
    );
  }
}

/// Surahs of one reciter: play or download for offline listening.
class ReciterSurahsScreen extends StatelessWidget {
  final Reciter r;
  const ReciterSurahsScreen({super.key, required this.r});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(r.name), actions: [FavReciterButton(r.id)]),
      body: ListenableBuilder(
        listenable: AudioCtl.I,
        builder: (context, _) {
          final a = AudioCtl.I;
          return ListView.builder(
            itemCount: 114,
            itemBuilder: (_, i) {
              final s = i + 1;
              final has = r.hasSurah(s);
              final key = '${r.id}|$s';
              final prog = a.downloads[key];
              final done = has && a.isSurahDownloaded(r, s);
              return ListTile(
                enabled: has,
                leading: SurahNumberBadge(s),
                title: Text('سورة ${surahName(s)}'),
                subtitle: Text(has ? (done ? 'محمّلة • تعمل بدون إنترنت' : 'آياتها ${ar(QuranData.I.surahCount[s])}') : 'غير متوفرة'),
                onTap: has
                    ? () {
                        Reciters.I.select(r.id);
                        a.playSurah(s, reciter: r);
                        toast(context, 'تشغيل سورة ${surahName(s)}');
                      }
                    : null,
                trailing: !has
                    ? null
                    : prog != null
                        ? SizedBox(width: 26, height: 26, child: CircularProgressIndicator(value: prog, strokeWidth: 3))
                        : done
                            ? IconButton(
                                icon: const Icon(Icons.delete_outline_rounded),
                                onPressed: () => a.deleteSurah(r, s),
                              )
                            : IconButton(
                                icon: const Icon(Icons.download_rounded),
                                onPressed: () => a.downloadSurah(r, s),
                              ),
              );
            },
          );
        },
      ),
    );
  }
}
