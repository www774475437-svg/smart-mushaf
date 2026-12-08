import 'package:flutter/material.dart';

import '../data/browse_data.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';

/// Opens the book at the first chapter whose title holds [part].
Future<void> openFiqhChapter(BuildContext context, String part) async {
  await FiqhBook.I.load();
  if (!context.mounted) return;
  final p = FiqhBook.I.pageOfChapter(part);
  if (p < 0) {
    toast(context, tr('تعذّر فتح هذا الموضع من الكتاب'));
    return;
  }
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => FiqhPageScreen(start: p)));
}

/// The book's front: its card, where the reader stopped, and its chapters under the three volumes.
class FiqhBookScreen extends StatefulWidget {
  const FiqhBookScreen({super.key});
  @override
  State<FiqhBookScreen> createState() => _FiqhBookScreenState();
}

class _FiqhBookScreenState extends State<FiqhBookScreen> {
  String _q = '';
  int _vol = 0;

  @override
  void initState() {
    super.initState();
    FiqhBook.I.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _open(int p) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => FiqhPageScreen(start: p))).then((_) {
        if (mounted) setState(() {});
      });

  @override
  Widget build(BuildContext context) {
    final b = FiqhBook.I;
    if (b.pages.isEmpty) {
      return Scaffold(appBar: AppBar(title: Text(tr('فقه الأدعية والأذكار'))), body: const LoadingBody());
    }
    final last = AppSettings.I.numOf('fiqhPage', -1);
    final q = _q.trim();
    // the chapters of each volume
    final vols = <List<FiqhChapter>>[];
    for (final c in b.toc) {
      if (c.volume) {
        vols.add([]);
      } else if (vols.isNotEmpty) {
        vols.last.add(c);
      }
    }
    const volNames = ['الجزء الأول', 'الجزء الثاني', 'الجزء الثالث'];
    const volAbout = ['فضل الذكر، والقرآن، والأسماء الحسنى، والكلمات الأربع', 'الدعاء: فضله وآدابه وشروطه وأوقاته', 'أذكار اليوم والليلة والأحوال'];
    final v = _vol.clamp(0, vols.isEmpty ? 0 : vols.length - 1);
    final brown = brownOf(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('فقه الأدعية والأذكار'))),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color(0xFF9A6A2C), Color(0xFF6E4A1E), Color(0xFF3F3220)],
                ),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('فقه الأدعية والأذكار'),
                    style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800, height: 1.5)),
                Text(b.author, style: const TextStyle(color: Color(0xFFF1D9A6), fontSize: 14.5, fontWeight: FontWeight.w600, height: 1.7)),
                const SizedBox(height: 8),
                Text(b.info, style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.7)),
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
                      onPressed: () => _open(last >= 0 && last < b.pages.length ? last : 0),
                      icon: const Icon(Icons.menu_book_rounded, size: 20),
                      label: Text(
                        last > 0 && last < b.pages.length
                            ? 'متابعة القراءة • ج${ar(b.pages[last].vol)} ص${ar(b.pages[last].no)}'
                            : 'ابدأ القراءة',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                      ),
                    ),
                  ),
                ]),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: TextField(
              onChanged: (x) => setState(() => _q = x),
              decoration: InputDecoration(
                hintText: tr('بحث في أبواب الكتاب'),
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              ),
            ),
          ),
          if (q.isNotEmpty) ...[
            const SizedBox(height: 12),
            Builder(builder: (context) {
              final hits = [
                for (final c in b.toc)
                  if (!c.volume && c.title.contains(q)) c,
              ];
              if (hits.isEmpty) return Padding(padding: EdgeInsets.all(30), child: Center(child: Text(tr('لا نتائج'))));
              return RowsCard([
                for (final c in hits) (c.title, 'ج${ar(b.pages[c.page].vol)} • ص${ar(b.pages[c.page].no)}', () => _open(c.page)),
              ]);
            }),
          ] else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [
                for (var i = 0; i < vols.length && i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _vol = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: v == i ? brown : Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(volNames[i],
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: v == i ? (isDark(context) ? const Color(0xFF1B1408) : Colors.white) : null)),
                      ),
                    ),
                  ),
                ],
              ]),
            ),
            if (vols.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 12, 26, 10),
                child: Text(v < volAbout.length ? volAbout[v] : '',
                    style: TextStyle(fontSize: 13, color: softInk(context), fontWeight: FontWeight.w600, height: 1.6)),
              ),
              RowsCard([
                for (final c in vols[v]) (c.title, 'ص${ar(b.pages[c.page].no)}', () => _open(c.page)),
              ]),
            ],
          ],
        ],
      ),
    );
  }
}

/// The pages of the book one after another, as printed: the text, then the footnotes, then the page number.
class FiqhPageScreen extends StatefulWidget {
  final int start;
  const FiqhPageScreen({super.key, required this.start});
  @override
  State<FiqhPageScreen> createState() => _FiqhPageScreenState();
}

class _FiqhPageScreenState extends State<FiqhPageScreen> {
  late final PageController _pc = PageController(initialPage: widget.start);
  late int _i = widget.start;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => AppSettings.I.setNum('fiqhPage', widget.start));
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = FiqhBook.I;
    return ListenableBuilder(
      listenable: AppSettings.I,
      builder: (context, _) {
        final size = readSize();
        final pg = b.pages[_i.clamp(0, b.pages.length - 1)];
        final text = pg.paras.map((p) => p.startsWith('\u0001') ? p.substring(1) : p).join('\n\n');
        return Scaffold(
          appBar: AppBar(
            title: Text(b.chapterOf(_i), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
            actions: [
              CopyShare('$text\n\n[فقه الأدعية والأذكار، عبد الرزاق البدر (${pg.vol}/${pg.no})]'),
              const TextSizeButton(),
            ],
          ),
          body: PageView.builder(
            controller: _pc,
            itemCount: b.pages.length,
            onPageChanged: (i) {
              setState(() => _i = i);
              AppSettings.I.setNum('fiqhPage', i);
            },
            itemBuilder: (context, i) => _PageBody(page: b.pages[i], size: size),
          ),
        );
      },
    );
  }
}

class _PageBody extends StatelessWidget {
  final FiqhPage page;
  final double size;
  const _PageBody({required this.page, required this.size});

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
      children: [
        for (final p in page.paras)
          if (p.startsWith('\u0001'))
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 6, 0, 14),
              child: Text(p.substring(1),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: size + 1, fontWeight: FontWeight.w800, color: brown, height: 1.7)),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(p,
                  textAlign: TextAlign.justify,
                  style: TextStyle(fontFamily: 'Scheherazade', fontSize: size, height: 1.95)),
            ),
        if (page.notes.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 6, 0, 8),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Container(width: 90, height: 1, color: softInk(context).withValues(alpha: 0.5)),
            ),
          ),
          for (final n in page.notes)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(n, style: TextStyle(fontFamily: 'Scheherazade', fontSize: size - 5, height: 1.8, color: softInk(context))),
            ),
        ],
        const SizedBox(height: 16),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(color: brown.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
            child: Text('الجزء ${ar(page.vol)} • صفحة ${ar(page.no)}',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: brown)),
          ),
        ),
      ],
    );
  }
}
