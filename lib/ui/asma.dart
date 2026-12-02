import 'package:flutter/material.dart';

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

  @override
  void initState() {
    super.initState();
    AsmaData.I.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final all = AsmaData.I.names;
    final q = _plain(_q.trim());
    final list = [
      for (var i = 0; i < all.length; i++)
        if (q.isEmpty || _plain(all[i].plain).contains(q) || _plain(all[i].meaning).contains(q)) i,
    ];
    final brown = brownOf(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('شرح أسماء الله الحسنى'))),
      body: all.isEmpty
          ? const LoadingBody()
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                    child: TextField(
                      onChanged: (v) => setState(() => _q = v),
                      decoration: InputDecoration(
                        hintText: tr('بحث عن اسم أو معنى'),
                        prefixIcon: const Icon(Icons.search_rounded),
                        filled: true,
                        fillColor: Theme.of(context).colorScheme.surface,
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 190, mainAxisSpacing: 10, crossAxisSpacing: 10, mainAxisExtent: 104),
                    delegate: SliverChildBuilderDelegate(
                      childCount: list.length,
                      (context, k) {
                        final i = list[k];
                        final n = all[i];
                        return SoftCard(
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => NameScreen(index: i))),
                          child: Stack(children: [
                            PositionedDirectional(
                              top: 0,
                              start: 0,
                              child: Text(ar(i + 1), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: softInk(context))),
                            ),
                            Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(n.name,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 25, color: brown, height: 1.9)),
                              ),
                            ),
                          ]),
                        );
                      },
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(26, 8, 26, 40),
                    child: Text(
                        tr('الأسماء وشرحها من كتاب «شرح أسماء الله الحسنى في ضوء الكتاب والسنة» لسعيد بن علي بن وهف القحطاني، وترتيبها ترتيب الكتاب.'),
                        style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.7)),
                  ),
                ),
              ],
            ),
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
          appBar: AppBar(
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
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF9A6A2C), Color(0xFF6E4A1E), Color(0xFF3F3220)],
            ),
          ),
          child: Column(children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(n.name, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 44, color: Color(0xFFF6E3B8), height: 2.0)),
            ),
            const SizedBox(height: 4),
            Text(n.meaning,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600, height: 1.8)),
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
