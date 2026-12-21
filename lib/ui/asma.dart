import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';

import '../data/browse_data.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';

final RegExp _marks = RegExp('[ً-ٰٟـ]');
String _plain(String s) => s.replaceAll(_marks, '').replaceAll(RegExp('[أإآ]'), 'ا');

/// «أسماء الله الحسنى»: the names in a grid; a touch opens the name with its meaning and explanation.
class AsmaScreen extends StatefulWidget {
  const AsmaScreen({super.key});
  @override
  State<AsmaScreen> createState() => _AsmaScreenState();
}

class _AsmaScreenState extends State<AsmaScreen> {
  String _q = '';

  /// The name whose meaning is open under its row (-1 none).
  int _open = -1;

  @override
  void initState() {
    super.initState();
    AsmaData.I.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  Widget _cell(BuildContext context, int i) {
    final n = AsmaData.I.names[i];
    final brown = brownOf(context);
    final dark = isDark(context);
    final on = _open == i;
    final cs = Theme.of(context).colorScheme;
    return Pulse(
      low: 0.96,
      child: GestureDetector(
        onTap: () => setState(() => _open = on ? -1 : i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 96,
          decoration: BoxDecoration(
            color: on ? Color.alphaBlend(kGold.withValues(alpha: dark ? 0.20 : 0.16), cs.surface) : cs.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: on ? kGold.withValues(alpha: 0.75) : (dark ? Colors.white10 : Colors.transparent), width: 1.4),
            boxShadow: dark ? null : const [BoxShadow(color: Color(0x0A000000), blurRadius: 10, offset: Offset(0, 2))],
          ),
          child: Stack(children: [
            PositionedDirectional(
              top: 9,
              start: 10,
              child: Container(
                constraints: const BoxConstraints(minWidth: 26),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: brown.withValues(alpha: 0.11), borderRadius: BorderRadius.circular(10)),
                child: Text(ar(i + 1), textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: brown)),
              ),
            ),
            PositionedDirectional(
              top: 10,
              end: 10,
              child: AnimatedRotation(
                turns: on ? 0.5 : 0,
                duration: const Duration(milliseconds: 220),
                child: Icon(Sf.expand_more_rounded, size: 20, color: softInk(context)),
              ),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 14, 8, 0),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(n.name, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 26, color: brown, height: 1.9)),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// The meaning of the open name, under its row: the short meaning, sharing, and the full explanation.
  Widget _panel(BuildContext context, int i) {
    final n = AsmaData.I.names[i];
    final brown = brownOf(context);
    final dark = isDark(context);
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
      decoration: BoxDecoration(
        color: Color.alphaBlend(kGold.withValues(alpha: dark ? 0.12 : 0.09), cs.surface),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kGold.withValues(alpha: 0.35)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(n.name, style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 23, color: brown, height: 1.8))),
          CopyShare('${n.name}\n${n.meaning}\n\n[شرح أسماء الله الحسنى، سعيد القحطاني]'),
        ]),
        Text(n.meaning, style: const TextStyle(fontSize: 15.5, height: 1.85, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: SoftButton(
            label: tr('الشرح كاملًا والأدلة'),
            icon: Sf.menu_book_rounded,
            soft: true,
            height: 44,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => NameScreen(index: i))),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = AsmaData.I.names;
    final q = _plain(_q.trim());
    final list = [
      for (var i = 0; i < all.length; i++)
        if (q.isEmpty || _plain(all[i].plain).contains(q) || _plain(all[i].meaning).contains(q)) i,
    ];
    final soft = softInk(context);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('أسماء الله الحسنى'))),
      body: all.isEmpty
          ? const LoadingBody()
          : LayoutBuilder(builder: (context, box) {
              final per = box.maxWidth >= 620 ? 4 : (box.maxWidth >= 430 ? 3 : 2);
              final rows = [for (var k = 0; k < list.length; k += per) list.sublist(k, (k + per).clamp(0, list.length))];
              return ListView.builder(
                padding: EdgeInsets.fromLTRB(16, 6, 16, barRoom(context) + 20),
                itemCount: rows.length + 2,
                itemBuilder: (context, r) {
                  if (r == 0) {
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      TextField(
                        onChanged: (v) => setState(() {
                          _q = v;
                          _open = -1;
                        }),
                        decoration: InputDecoration(
                          hintText: tr('بحث عن اسم أو معنى'),
                          prefixIcon: const Icon(Sf.search_rounded),
                          filled: true,
                          fillColor: Theme.of(context).colorScheme.surface,
                          isDense: true,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
                        child: Row(children: [
                          Expanded(child: Text(tr('اضغط على الاسم ليظهر معناه تحته'), style: TextStyle(fontSize: 12.5, color: soft, fontWeight: FontWeight.w600))),
                          Text('${ar(list.length)} ${tr('اسمًا')}', style: TextStyle(fontSize: 12.5, color: soft, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    ]);
                  }
                  if (r == rows.length + 1) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                      child: Text(
                          tr('الأسماء وشرحها من كتاب «شرح أسماء الله الحسنى في ضوء الكتاب والسنة» لسعيد بن علي بن وهف القحطاني، وترتيبها ترتيب الكتاب.'),
                          style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
                    );
                  }
                  final row = rows[r - 1];
                  final has = row.contains(_open);
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(children: [
                        for (var c = 0; c < per; c++) ...[
                          if (c > 0) const SizedBox(width: 10),
                          Expanded(child: c < row.length ? _cell(context, row[c]) : const SizedBox.shrink()),
                        ],
                      ]),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: has ? _panel(context, _open) : const SizedBox(width: double.infinity),
                    ),
                  ]);
                },
              );
            }),
    );
  }
}

/// One name: the name large, its short meaning, the explanation, then the ayahs and hadiths it came in.
class NameScreen extends StatefulWidget {
  final int index;
  const NameScreen({super.key, required this.index});
  @override
  State<NameScreen> createState() => _NameScreenState();
}

class _NameScreenState extends State<NameScreen> {
  late final PageController _pc = PageController(initialPage: widget.index);
  late int _i = widget.index;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = AsmaData.I.names;
    return ListenableBuilder(
      listenable: AppSettings.I,
      builder: (context, _) {
        final size = readSize();
        final cur = all[_i.clamp(0, all.length - 1)];
        return Scaffold(
          appBar: GlassAppBar(
            title: Text('${ar(_i + 1)} من ${ar(all.length)}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
            actions: [
              CopyShare('${cur.name}\n${cur.meaning}\n\n${cur.explanation}\n\n[شرح أسماء الله الحسنى، سعيد القحطاني]'),
              const TextSizeButton(),
            ],
          ),
          body: PageView.builder(
            controller: _pc,
            itemCount: all.length,
            onPageChanged: (i) => setState(() => _i = i),
            itemBuilder: (context, i) => _NameBody(n: all[i], size: size),
          ),
        );
      },
    );
  }
}

class _NameBody extends StatelessWidget {
  final NameOfAllah n;
  final double size;
  const _NameBody({required this.n, required this.size});

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    Widget evidence(String title, List<List<String>> l, bool quran) => l.isEmpty
        ? const SizedBox.shrink()
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 18, 8, 8),
              child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            SoftCard(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < l.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(quran ? '﴿${l[i][0]}﴾' : '«${l[i][0]}»',
                          style: TextStyle(fontFamily: 'Scheherazade', fontSize: size, height: 1.95)),
                      if (l[i][1].isNotEmpty)
                        Text(l[i][1], style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.7)),
                    ]),
                  ),
                  if (i < l.length - 1) Divider(height: 1, color: isDark(context) ? Colors.white10 : Colors.black12),
                ],
              ]),
            ),
          ]);
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 20),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            // a quiet light gold, as the rest of the app; no dark brown
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: isDark(context) ? const [Color(0xFF2B2619), Color(0xFF1B1914)] : const [Color(0xFFFBF4E1), Color(0xFFF1E6C8)],
            ),
            border: Border.all(color: kGold.withValues(alpha: isDark(context) ? 0.30 : 0.45)),
          ),
          child: Column(children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(n.name,
                  style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 44, color: isDark(context) ? const Color(0xFFE9CF8E) : const Color(0xFF7A5416), height: 2.0)),
            ),
            const SizedBox(height: 4),
            Text(n.meaning,
                textAlign: TextAlign.center,
                style: TextStyle(color: isDark(context) ? Colors.white : const Color(0xFF3A3020), fontSize: 15, fontWeight: FontWeight.w600, height: 1.8)),
          ]),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(8, 18, 8, 8),
          child: Text(tr('الشرح'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        ),
        SoftCard(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          child: Text(n.explanation,
              textAlign: TextAlign.justify,
              style: TextStyle(fontFamily: 'Scheherazade', fontSize: size, height: 1.95)),
        ),
        evidence('من القرآن', n.quran, true),
        evidence('من السنة', n.hadith, false),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 16, 10, 0),
          child: Text(tr('من كتاب «شرح أسماء الله الحسنى في ضوء الكتاب والسنة» لسعيد بن علي بن وهف القحطاني.'),
              style: TextStyle(fontSize: 12.5, color: brown.withValues(alpha: 0.9), height: 1.7)),
        ),
      ],
    );
  }
}
