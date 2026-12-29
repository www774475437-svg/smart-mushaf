import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Icon;

import '../config.dart';
import '../data/api.dart';
import '../services/auth.dart';
import '../services/prefs.dart';
import '../theme.dart';
import '../ui/cards.dart';
import '../ui/kit.dart';
import '../ui/sf.dart';
import '../widgets/common.dart';
import '../widgets/fatwa.dart';
import 'ask_screen.dart';
import 'fatwa_screen.dart';
import 'lists.dart';

class HomeTab extends StatelessWidget {
  final ScrollController controller;
  final ValueChanged<String> go;
  const HomeTab({super.key, required this.controller, required this.go});
  @override
  Widget build(BuildContext context) => SafeArea(
      bottom: false,
      child: Loaded(
          kept: () => Api.I.kept('/home'),
          load: () => Api.I.open('/home'),
          builder: (context, j, reload) {
            final fresh = rows(j['fresh']), read = rows(j['read']).where((f) => (f['views'] as num) > 4).toList(), feat = rows(j['featured']), ch = rows(j['chapters']), sh = rows(j['sheikhs']), ses = rows(j['sessions']), notice = '${j['notice'] ?? ''}';
            return RefreshIndicator.adaptive(
                onRefresh: reload,
                child: ListView(controller: controller, physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()), padding: EdgeInsets.only(top: 4, bottom: barRoom(context)), children: [
                  const PageHead(title: AppConfig.name),
                  SearchDoor(hint: 'ابحث بكلمة أو برقم الفتوى', onTap: () => pushPage(context, const SearchScreen())),
                  if (j['kept'] == true) Padding(padding: const EdgeInsets.fromLTRB(22, 10, 22, 0), child: Text('أنت بلا إنترنت، تقرأ المحفوظ في جهازك.', style: TextStyle(fontSize: 13.5, color: Pal.muted(context)))),
                  if (notice.isNotEmpty) SoftCard(margin: const EdgeInsets.fromLTRB(16, 12, 16, 0), tint: kAsk, child: Text(notice, style: const TextStyle(height: 1.7))),
                  for (final s in ses.take(2)) SessionCard(s),
                  Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: SoftCard(
                          tint: kAsk,
                          onTap: () => go('ask'),
                          child: Row(children: [
                            const Orb(null, kAsk, size: 50, child: Text('؟', style: TextStyle(fontFamily: kUiFont, fontSize: 27, height: 1.25, fontWeight: FontWeight.w700, color: Colors.white))),
                            const SizedBox(width: 14),
                            Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              const Text('اسأل الشيخ', style: TextStyle(fontFamily: kUiFont, fontSize: 18, fontWeight: FontWeight.w700)),
                              Text('اكتب سؤالك، ويصلك الجواب هنا وعلى بريدك', style: TextStyle(fontSize: 13.5, height: 1.6, color: Pal.muted(context))),
                            ])),
                            Icon(CupertinoIcons.chevron_left, size: 17, color: Pal.muted(context)),
                          ]))),
                  Heading('الأبواب', all: () => go('chapters')),
                  SizedBox(
                      height: 42,
                      child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: ch.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, i) => Center(child: TopPill(icon: CupertinoIcons.folder, label: '${ch[i]['name']}', onTap: () => pushPage(context, ListScreen(title: '${ch[i]['name']}', query: {'chapter': '${ch[i]['id']}'}, subs: rows(ch[i]['subs']))))))),
                  if (feat.isNotEmpty) ...[Heading('المختارات', all: () => pushPage(context, const ListScreen(title: 'المختارات', query: {'featured': '1'}, sortable: false))), for (final f in feat.take(4)) FatwaCard(f, small: true, onTap: () => openFatwa(context, f['id'] as int))],
                  Heading('أحدث الفتاوى', all: () => pushPage(context, const ListScreen(title: 'الفتاوى'))),
                  for (final f in fresh.take(8)) FatwaCard(f, onTap: () => openFatwa(context, f['id'] as int)),
                  if (fresh.isEmpty) const EmptyState(icon: CupertinoIcons.doc_text, text: 'لا فتاوى بعد.'),
                  if (read.isNotEmpty) ...[Heading('الأكثر قراءة', all: () => pushPage(context, const ListScreen(title: 'الأكثر قراءة', query: {'sort': 'read'}, sortable: false))), for (final f in read.take(5)) FatwaCard(f, small: true, onTap: () => openFatwa(context, f['id'] as int))],
                  Heading('المشايخ', all: () => go('sheikhs')),
                  for (final s in sh.take(4)) SheikhTile(s),
                  Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: GroupCard(padding: EdgeInsets.zero, children: [
                        GroupTile(icon: CupertinoIcons.clock_fill, title: 'النوازل', subtitle: 'المعاملات الحديثة وما استجدّ من المسائل', onTap: () => pushPage(context, const ListScreen(title: 'النوازل', query: {'modern': '1'}))),
                        GroupTile(icon: CupertinoIcons.person_2_fill, title: 'مجلس الفتوى', subtitle: 'وقت يفتحه الشيخ للأسئلة ويجيب فيه', onTap: () => pushPage(context, const SessionsScreen())),
                        GroupTile(icon: CupertinoIcons.bookmark_fill, title: 'المحفوظات', subtitle: 'تفتح بلا إنترنت', onTap: () => pushPage(context, IdsScreen(title: 'المحفوظات', ids: () => Auth.I.saves.toList().reversed, empty: 'اضغط علامة الحفظ في أي فتوى لتجدها هنا.'))),
                        if (Prefs.I.recent.isNotEmpty) GroupTile(icon: CupertinoIcons.book_fill, title: 'ما قرأته أخيرًا', onTap: () => pushPage(context, IdsScreen(title: 'ما قرأته أخيرًا', ids: () => Prefs.I.recent, empty: 'لم تقرأ شيئًا بعد.'))),
                      ])),
                ]));
          }));
}

String _when(num ms) {
  final t = DateTime.fromMillisecondsSinceEpoch(ms.toInt()), now = DateTime.now();
  const d = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12, day = t.day == now.day && t.month == now.month && t.year == now.year ? 'اليوم' : '${d[t.weekday - 1]} ${t.day}/${t.month}';
  return '$day، الساعة $h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'صباحًا' : 'مساءً'} بتوقيتك';
}

class SessionCard extends StatelessWidget {
  final Json s;
  const SessionCard(this.s, {super.key});
  @override
  Widget build(BuildContext context) {
    final open = s['state'] == 'open';
    return SoftCard(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        tint: open ? kAsk : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(open ? 'مجلس الفتوى مفتوح الآن' : s['state'] == 'soon' ? 'مجلس الفتوى القادم' : 'مجلس سابق', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: open ? (isDark(context) ? const Color(0xFFF0A878) : kAsk) : Pal.muted(context))),
          const SizedBox(height: 4),
          Text('${s['title']}', style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700, height: 1.5)),
          Text('${sheikhOf(s)}، ${_when(s['starts'] as num)}', style: TextStyle(fontSize: 13.5, height: 1.7, color: Pal.muted(context))),
          if ('${s['about'] ?? ''}'.isNotEmpty) Text('${s['about']}', style: const TextStyle(height: 1.7)),
          const SizedBox(height: 12),
          Row(children: [
            if (open) Expanded(child: SoftButton(height: 46, label: 'أرسل سؤالك', onTap: () => pushPage(context, AskScreen(session: s)))),
            if (open) const SizedBox(width: 8),
            if ('${s['link'] ?? ''}'.isNotEmpty && s['state'] != 'done') ...[Expanded(child: SoftButton(height: 46, soft: true, label: 'رابط البث', onTap: () => openUrl(context, '${s['link']}'))), const SizedBox(width: 8)],
            if (s['state'] != 'soon') Expanded(child: SoftButton(height: 46, soft: true, label: 'أجوبته', onTap: () => pushPage(context, ListScreen(title: '${s['title']}', query: {'session': '${s['id']}'})))),
          ]),
        ]));
  }
}

class SessionsScreen extends StatelessWidget {
  const SessionsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('مجلس الفتوى')),
      body: Loaded(
          load: () => Api.I.open('/sessions'),
          builder: (context, j, reload) {
            final l = rows(j['items']);
            return RefreshIndicator.adaptive(onRefresh: reload, child: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
              if (l.isEmpty) const Padding(padding: EdgeInsets.only(top: 90), child: EmptyState(icon: CupertinoIcons.person_2, text: 'لا مجلس معلنًا الآن. يظهر هنا موعد المجلس القادم حين يحدده أحد المشايخ.')),
              for (final st in ['open', 'soon', 'done']) for (final s in l.where((x) => x['state'] == st)) SessionCard(s),
            ]));
          }));
}

/// فتاوى بأرقام معروفة: المحفوظات، وما قُرئ أخيرًا. تفتح بلا إنترنت.
class IdsScreen extends StatelessWidget {
  final String title, empty;
  final Iterable<int> Function() ids;
  const IdsScreen({super.key, required this.title, required this.ids, required this.empty});
  Future<Json> _load() async {
    final out = <Json>[];
    for (final id in ids().take(80)) {
      final k = await Api.I.kept('/fatwa/$id');
      if (k != null) {
        out.add(k);
        continue;
      }
      try {
        out.add(await Api.I.open('/fatwa/$id'));
      } on ApiError catch (e) {
        if (e.offline && out.isEmpty) rethrow;
      }
    }
    return {'items': out};
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Loaded(
          load: _load,
          builder: (context, j, reload) {
            final l = rows(j['items']);
            return l.isEmpty ? EmptyState(icon: CupertinoIcons.bookmark, text: empty) : ListView(padding: const EdgeInsets.only(top: 6, bottom: 40), children: [for (final f in l) FatwaCard(f, onTap: () async { await pushPage(context, FatwaScreen(f['id'] as int)); await reload(); })]);
          }));
}
