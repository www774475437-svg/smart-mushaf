import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/book_marks.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';

/// What the reader kept from the books, under three heads: coloured words, quotations, page marks.
/// With [book] it lists one book only (inside the reader); without it, the whole library.
class BookSavedList extends StatefulWidget {
  final String? book;
  final ScrollController? sc;
  final ValueChanged<BookMark> onOpen;
  const BookSavedList({super.key, this.book, this.sc, required this.onOpen});
  @override
  State<BookSavedList> createState() => _BookSavedListState();
}

class _BookSavedListState extends State<BookSavedList> {
  static const _kinds = ['h', 'q', 'b'];
  static const _names = ['التظليلات', 'الاقتباسات', 'العلامات'];
  static const _empty = [
    'لا تظليلات بعد. حدّد نصًّا في صفحة الكتاب ثم اختر لونًا.',
    'لا اقتباسات بعد. حدّد نصًّا في صفحة الكتاب ثم اختر «اقتباس».',
    'لا علامات بعد. اضغط علامة الصفحة أعلى صفحة الكتاب.',
  ];
  int tab = 0;

  /// -1 every colour, else one of the marker's colours.
  int color = -1;

  @override
  void initState() {
    super.initState();
    BookMarks.I.load();
  }

  String _out(BookMark m) => '«${m.text}»\n\n[${m.title} (${m.cite})]';

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final dark = isDark(context);
    return ListenableBuilder(
      listenable: BookMarks.I,
      builder: (context, _) {
        final mine = [
          for (final m in BookMarks.I.all)
            if (widget.book == null || m.book == widget.book) m,
        ];
        final rows = [
          for (final m in mine)
            if (m.kind == _kinds[tab] && (tab != 0 || color < 0 || m.color == color)) m,
        ];
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => tab = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: tab == i ? brown : Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(14)),
                      child: Text('${tr(_names[i])} ${ar(mine.where((m) => m.kind == _kinds[i]).length)}',
                          maxLines: 1,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: tab == i ? (dark ? const Color(0xFF1B1408) : Colors.white) : null)),
                    ),
                  ),
                ),
              ],
            ]),
          ),
          if (tab == 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Row(children: [
                for (var c = -1; c < kMarkColors.length; c++)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => color = c),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: color == c ? brown : brown.withValues(alpha: 0.2), width: color == c ? 1.6 : 1),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (c >= 0) ...[
                            Container(width: 12, height: 12, decoration: BoxDecoration(color: Color(kMarkColors[c]), shape: BoxShape.circle)),
                            const SizedBox(width: 6),
                          ],
                          Text(tr(c < 0 ? 'الكل' : kMarkNames[c]), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
          Expanded(
            child: rows.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(34),
                      child: Text(tr(_empty[tab]), textAlign: TextAlign.center, style: TextStyle(color: softInk(context), height: 1.8)),
                    ),
                  )
                : ListView.builder(
                    controller: widget.sc,
                    padding: barPad(context, const EdgeInsets.fromLTRB(16, 2, 16, 30)),
                    itemCount: rows.length,
                    itemBuilder: (context, n) {
                      final m = rows[n];
                      final bar = m.kind == 'h' ? Color(kMarkColors[m.color.clamp(0, kMarkColors.length - 1)]) : (m.kind == 'q' ? brown : kGoldDeep);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: SoftCard(
                          padding: EdgeInsets.zero,
                          onTap: () => widget.onOpen(m),
                          child: IntrinsicHeight(
                            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              Container(width: 5, color: bar),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 6, 6),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    if (m.kind == 'b')
                                      Row(children: [
                                        const Icon(Sf.bookmark_rounded, size: 18, color: kGoldDeep),
                                        const SizedBox(width: 6),
                                        Expanded(
                                            child: Text(m.text.isEmpty ? m.title : m.text,
                                                maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.6))),
                                      ])
                                    else
                                      Text(m.kind == 'q' ? '«${m.text}»' : m.text,
                                          maxLines: 6, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Scheherazade', fontSize: 18, height: 1.85)),
                                    const SizedBox(height: 2),
                                    Row(children: [
                                      Expanded(
                                        child: Text('${m.title} • ${m.cite}',
                                            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: brown, fontWeight: FontWeight.w700)),
                                      ),
                                      if (m.kind != 'b') ...[
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          tooltip: tr('نسخ مع العزو'),
                                          icon: Icon(Sf.copy_rounded, size: 18, color: softInk(context)),
                                          onPressed: () async {
                                            await Clipboard.setData(ClipboardData(text: _out(m)));
                                            if (context.mounted) toast(context, tr('نُسخ مع العزو'));
                                          },
                                        ),
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          tooltip: tr('مشاركة'),
                                          icon: Icon(Sf.ios_share_rounded, size: 18, color: softInk(context)),
                                          onPressed: () => Share.share(_out(m)),
                                        ),
                                      ],
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        tooltip: tr('حذف'),
                                        icon: Icon(Sf.delete_outline_rounded, size: 19, color: softInk(context)),
                                        onPressed: () => BookMarks.I.remove(m),
                                      ),
                                    ]),
                                  ]),
                                ),
                              ),
                            ]),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ]);
      },
    );
  }
}

/// «المحفوظات» of the library: everything kept from every book.
class BookSavedScreen extends StatelessWidget {
  final ValueChanged<BookMark> onOpen;
  const BookSavedScreen({super.key, required this.onOpen});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: GlassAppBar(title: Text(tr('محفوظات الكتب'))),
        body: BookSavedList(onOpen: onOpen),
      );
}
