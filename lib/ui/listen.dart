import 'package:flutter/material.dart';

import '../data/quran.dart';
import '../data/reciters.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'hajuri.dart';
import 'mukhtasar_audio.dart';
import 'reader.dart' show AudioBar;
import 'reciters_screen.dart';
import 'search.dart';

/// The round mark of a reciter: the first letter of his name on a soft disc.
class ReciterMark extends StatelessWidget {
  final String name;
  final bool on;
  final double size;
  const ReciterMark(this.name, {super.key, this.on = false, this.size = 44});
  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final n = name.trim();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: on ? brown : brown.withValues(alpha: 0.13), shape: BoxShape.circle),
      child: Text(n.isEmpty ? '' : n.characters.first,
          style: TextStyle(
              fontSize: size * 0.42,
              fontWeight: FontWeight.w800,
              height: 1.2,
              color: on ? (isDark(context) ? const Color(0xFF1B1408) : Colors.white) : brown)),
    );
  }
}

/// «استمع»: the reciter in use, the listener's own reciters, the recitations by kind,
/// and the recorded tafsirs; every group ends with a way into all of it.
class ListenScreen extends StatefulWidget {
  const ListenScreen({super.key});
  @override
  State<ListenScreen> createState() => _ListenScreenState();
}

class _ListenScreenState extends State<ListenScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => Reciters.I.loadAll());
  }

  void _go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  Widget _rec(Reciter r) {
    final on = Reciters.I.currentId == r.id;
    return RowTile(
      leading: ReciterMark(r.name, on: on),
      title: r.name,
      sub: r.sub.isEmpty ? (r.perAyah ? 'آية بآية' : 'سورة كاملة') : r.sub,
      onTap: () => _go(ReciterSurahsScreen(r: r)),
    );
  }

  /// The first three of a group, then the way into the rest of it.
  Widget _group(String title, List<Reciter> l, {String? note}) {
    if (l.isEmpty) return const SizedBox.shrink();
    final rest = l.length - 3;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionTitle(title),
      ListCard([
        for (final r in l.take(3)) _rec(r),
        if (rest > 0)
          InkWell(
            onTap: () => _go(ReciterListScreen(title: title, list: l, note: note)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('المزيد • ${ar(rest)} آخرين',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: brownOf(context))),
                Icon(Icons.chevron_left_rounded, size: 20, color: brownOf(context)),
              ]),
            ),
          ),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final q = QuranData.I;
    return Scaffold(
      body: Stack(children: [
        SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: Listenable.merge([Reciters.I, AppSettings.I, UserStore.I]),
            builder: (context, _) {
              final rs = Reciters.I;
              final cur = rs.current;
              final lp = UserStore.I.lastPage.clamp(1, 604);
              final ls = q.surahOfPage(lp);
              final favIds = favReciterIds();
              final favs = [
                for (final id in favIds)
                  if (rs.byId(id) != null) rs.byId(id)!,
              ];
              bool has(Reciter r, String w) => r.sub.contains(w) || r.name.contains(w);
              final mujawwad = [...rs.perAyah, ...rs.all].where((r) => has(r, 'مجود')).toList();
              final muallim = [...rs.perAyah, ...rs.all].where((r) => has(r, 'معلم')).toList();
              final others = rs.all.where((r) => r.sub.isNotEmpty && !r.sub.contains('حفص')).toList();
              return ListView(
                padding: EdgeInsets.only(bottom: barRoom(context) + 70),
                children: [
                  BigHead('استمع', actions: [
                    (Icons.search_rounded, 'البحث', () => _go(const SearchScreen())),
                    (Icons.settings_rounded, 'الإعدادات', () => navRequest.value = kTabSettings),
                  ]),
                  // the reciter in use, and listening from where the reading stopped
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        gradient: const LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [Color(0xFF9A6A2C), Color(0xFF6E4A1E), Color(0xFF3F3220)],
                        ),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.white24)),
                            child: const Icon(Icons.headphones_rounded, color: Color(0xFFF6E3B8), size: 28),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              const Text('القارئ الحالي', style: TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600)),
                              Text(cur.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800, height: 1.5)),
                              if (cur.sub.isNotEmpty)
                                Text(cur.sub,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Color(0xFFF1D9A6), fontSize: 12.5, height: 1.5)),
                            ]),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(foregroundColor: const Color(0xFFF6E3B8)),
                            onPressed: () => _go(const RecitersScreen()),
                            child: const Text('تغيير', style: TextStyle(fontWeight: FontWeight.w800)),
                          ),
                        ]),
                        const SizedBox(height: 14),
                        Row(children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFF6E3B8),
                                foregroundColor: const Color(0xFF3F3220),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              onPressed: () {
                                final ids = q.pageAyahs[lp];
                                if (ids.isEmpty) return;
                                AudioCtl.I.playRange(ids.first, q.surahEndG(q.ayahs[ids.first].s), continueAfter: true);
                              },
                              icon: const Icon(Icons.play_arrow_rounded, size: 22),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('من حيث وقفت • صفحة ${ar(lp)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white38),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              onPressed: () => AudioCtl.I.playSurah(ls),
                              icon: const Icon(Icons.queue_music_rounded, size: 20),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('سورة ${surahName(ls)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                              ),
                            ),
                          ),
                        ]),
                      ]),
                    ),
                  ),
                  const SectionTitle('السور'),
                  ListCard([
                    RowTile(
                      leading: TintSquare(Icons.format_list_numbered_rtl_rounded, brown),
                      title: 'كل السور بصوت ${cur.name}',
                      sub: 'تشغيل أي سورة، وتنزيلها لتُسمع بلا إنترنت',
                      onTap: () => _go(ReciterSurahsScreen(r: cur)),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      children: [
                        for (final s in const [18, 36, 67, 56, 55, 32, 2, 12, 19])
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: ActionChip(
                              avatar: Icon(Icons.play_arrow_rounded, size: 18, color: brown),
                              label: Text(surahName(s)),
                              onPressed: () {
                                AudioCtl.I.playSurah(s);
                                toast(context, 'تشغيل سورة ${surahName(s)}');
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (favs.isNotEmpty) ...[
                    const SectionTitle('القرّاء المفضّلون لديّ'),
                    ListCard([for (final r in favs) _rec(r)]),
                  ] else
                    Padding(
                      padding: const EdgeInsets.fromLTRB(26, 14, 26, 0),
                      child: Text('افتح صفحة أي قارئ واضغط على القلب في أعلاها ليظهر هنا بين قرّائك المفضّلين.',
                          style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.7)),
                    ),
                  _group('تلاوات متصلة مع تظليل الآية', rs.timed, note: 'التلاوة لا تتوقف بين الآيات، والآية المقروءة تُظلَّل في المصحف.'),
                  _group('آية بآية للحفظ والتكرار', rs.perAyah, note: 'تصلح لتكرار الآية الواحدة والمقطع أثناء الحفظ.'),
                  const SectionTitle('التفاسير والشروح الصوتية'),
                  ListCard([
                    RowTile(
                      leading: TintSquare(Icons.record_voice_over_rounded, brown),
                      title: 'المختصر في التفسير',
                      sub: 'تُتلى الآية ثم يُقرأ تفسيرها • مركز تفسير',
                      onTap: () => _go(const MukhtasarAudioScreen()),
                    ),
                    RowTile(
                      leading: TintSquare(Icons.school_rounded, brown),
                      title: 'شرح تفسير ابن كثير',
                      sub: 'دروس الشيخ يحيى الحجوري، سورة سورة',
                      onTap: () => _go(const HajuriTafsirScreen()),
                    ),
                    RowTile(
                      leading: TintSquare(Icons.menu_book_rounded, brown),
                      title: 'مصحف الحجوري المرتل',
                      sub: 'سورة كاملة',
                      onTap: () => _go(ReciterSurahsScreen(r: rs.hajuri)),
                    ),
                  ]),
                  _group('تلاوات مجوّدة', mujawwad),
                  _group('المصحف المعلّم', muallim, note: 'تلاوات تعليمية متأنية.'),
                  _group('روايات أخرى غير حفص', others),
                  _group('معاني القرآن مسموعة بلغات أخرى', rs.spoken),
                  const SectionTitle('كل القرّاء'),
                  ListCard([
                    RowTile(
                      leading: TintSquare(Icons.groups_rounded, brown),
                      title: rs.all.isEmpty ? 'جميع القرّاء' : 'جميع القرّاء • ${ar(rs.all.length)} تلاوة',
                      sub: rs.all.isEmpty
                          ? (rs.loadingAll ? 'جارٍ تحميل القائمة…' : (rs.allError ?? 'تُحمَّل القائمة من الإنترنت أول مرة'))
                          : 'ابحث باسم القارئ واختر تلاوته',
                      onTap: () => _go(const RecitersScreen()),
                    ),
                    RowTile(
                      leading: TintSquare(Icons.person_add_alt_1_rounded, brown),
                      title: 'إضافة قارئ وصوته',
                      sub: 'أضف تلاوة من رابط تعرفه',
                      onTap: () => _go(const AddReciterScreen()),
                    ),
                  ]),
                ],
              );
            },
          ),
        ),
        // the player floats above the bar while something is playing
        Positioned(
          left: 0,
          right: 0,
          bottom: MediaQuery.of(context).padding.bottom + 4,
          child: const AudioBar(),
        ),
      ]),
    );
  }
}

/// All the reciters of one group, with a search.
class ReciterListScreen extends StatefulWidget {
  final String title;
  final List<Reciter> list;
  final String? note;
  const ReciterListScreen({super.key, required this.title, required this.list, this.note});
  @override
  State<ReciterListScreen> createState() => _ReciterListScreenState();
}

class _ReciterListScreenState extends State<ReciterListScreen> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final f = normalizeAr(_q.trim());
    final l = f.isEmpty ? widget.list : widget.list.where((r) => normalizeAr('${r.name} ${r.sub}').contains(f)).toList();
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: TextField(
            onChanged: (v) => setState(() => _q = v),
            decoration: InputDecoration(
              hintText: 'ابحث عن قارئ',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: Theme.of(context).colorScheme.surface,
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
        ),
        if (widget.note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 4, 26, 4),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(widget.note!, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.7)),
            ),
          ),
        Expanded(
          child: ListenableBuilder(
            listenable: Reciters.I,
            builder: (context, _) => ListView.builder(
              padding: const EdgeInsets.only(bottom: 30),
              itemCount: l.length,
              itemBuilder: (context, i) {
                final r = l[i];
                return RowTile(
                  leading: ReciterMark(r.name, on: Reciters.I.currentId == r.id),
                  title: r.name,
                  sub: r.sub.isEmpty ? (r.perAyah ? 'آية بآية' : 'سورة كاملة') : r.sub,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReciterSurahsScreen(r: r))),
                );
              },
            ),
          ),
        ),
      ]),
    );
  }
}
