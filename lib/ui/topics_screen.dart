import 'package:flutter/material.dart';

import '../data/topics.dart';
import '../services/settings.dart';
import 'common.dart';

/// «المصحف الموضوعي»: the switch, and what each colour stands for.
class TopicsScreen extends StatefulWidget {
  const TopicsScreen({super.key});
  @override
  State<TopicsScreen> createState() => _TopicsScreenState();
}

class _TopicsScreenState extends State<TopicsScreen> {
  static const _names = ['الأزرق', 'الأخضر', 'الوردي', 'الأصفر', 'البنفسجي', 'البرتقالي', 'الرملي'];

  @override
  void initState() {
    super.initState();
    Topics.I.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Topics.I;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final card = Theme.of(context).cardColor;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('المصحف الموضوعي'))),
      body: ListenableBuilder(
        listenable: AppSettings.I,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
          children: [
            Material(
              color: card,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                // a small picture of a page: bands of the seven colours as they fall on the lines
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Column(children: [
                      for (final row in const [
                        [0, 0, 0, 3, 3],
                        [3, 3, 3, 3, 1],
                        [1, 1, 4, 4, 4],
                        [4, 2, 2, 2, 5],
                        [5, 5, 6, 0, 0],
                      ])
                        Row(children: [
                          for (final f in row)
                            Expanded(child: Container(height: 14, color: kTopicColors[f].withValues(alpha: dark ? 0.3 : 0.42))),
                        ]),
                    ]),
                  ),
                ),
                SwitchListTile(
                  title: Text(tr('تلوين الآيات بحسب الموضوع'), style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(tr('لون هادئ خلف كل آية في المصحف كله'), style: TextStyle(fontSize: 12.5)),
                  value: AppSettings.I.topicColors,
                  onChanged: (v) => AppSettings.I.topicColors = v,
                ),
              ]),
            ),
            const SizedBox(height: 12),
            if (!t.ready)
              const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
            else ...[
              for (var i = 0; i < t.families.length; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 14, 16, 14),
                  decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(20)),
                  child: IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Container(width: 7, decoration: BoxDecoration(color: kTopicColors[i], borderRadius: BorderRadius.circular(6))),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('اللون ${_names[i % _names.length]}',
                              style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color.alphaBlend(Colors.black.withValues(alpha: dark ? 0.0 : 0.35), kTopicColors[i]))),
                          const SizedBox(height: 2),
                          Text(t.families[i], style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.6)),
                          for (final c in t.categories[i])
                            if (c != t.families[i])
                              Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text('• $c', style: TextStyle(fontSize: 13.5, height: 1.6, color: Theme.of(context).hintColor)),
                              ),
                        ]),
                      ),
                    ]),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                child: Text(
                  'التقسيم من كتاب «${t.source['book'] ?? ''}»، ${t.source['publisher'] ?? ''}. وهو اجتهاد من مؤلفيه في بيان موضوعات الآيات، والألوان هنا من اختيار التطبيق.',
                  style: TextStyle(fontSize: 12, height: 1.8, color: Theme.of(context).hintColor),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
