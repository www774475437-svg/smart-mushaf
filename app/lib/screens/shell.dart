import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/rendering.dart' show ScrollDirection;

import '../services/auth.dart';
import '../theme.dart';
import '../ui/kit.dart';
import '../ui/nav.dart';
import 'ask_screen.dart';
import 'browse_screen.dart';
import 'home_screen.dart';
import 'lists.dart';
import 'panel_screen.dart';
import 'settings_screen.dart';

/// الصفحات الكبرى والشريط السفلي. «اللوحة» تظهر للمشايخ والمشرفين وحدهم.
class Shell extends StatefulWidget {
  const Shell({super.key});
  static final tab = ValueNotifier<String>('home');
  static final askPart = ValueNotifier<int>(0);
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final _opened = <String>{'home'};
  bool _folded = false;
  final _tops = {for (final id in ['home', 'chapters', 'sheikhs', 'browse', 'panel']) id: ScrollController()};
  @override
  void dispose() {
    for (final c in _tops.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _go(String id) {
    if (_folded) setState(() => _folded = false);
    if (id == Shell.tab.value) {
      final c = _tops[id];
      if (c != null && c.hasClients) c.animateTo(0, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
    }
    Shell.tab.value = id;
  }

  bool _scrolled(UserScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    final fold = n.direction == ScrollDirection.reverse && n.metrics.pixels > 40;
    if (fold != _folded && n.direction != ScrollDirection.idle) setState(() => _folded = fold);
    return false;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: Listenable.merge([Shell.tab, Auth.I]),
      builder: (context, _) {
        final ids = ['home', 'chapters', 'ask', 'sheikhs', 'browse', if (Auth.I.staff) 'panel'];
        var i = ids.indexOf(Shell.tab.value);
        if (i < 0) i = 0;
        _opened.add(ids[i]);
        Widget page(String id) => !_opened.contains(id)
            ? const SizedBox.shrink()
            : switch (id) {
                'home' => HomeTab(controller: _tops[id]!, go: _go),
                'chapters' => ChaptersTab(controller: _tops[id]!),
                'ask' => AskTab(part: Shell.askPart),
                'sheikhs' => SheikhsTab(controller: _tops[id]!),
                'browse' => BrowseTab(controller: _tops[id]!),
                _ => PanelTab(controller: _tops['panel']!),
              };
        (IconData, String, int) dest(String id) => switch (id) {
              'home' => (CupertinoIcons.house_fill, 'الرئيسية', 0),
              'chapters' => (CupertinoIcons.folder_fill, 'الأبواب', 0),
              'ask' => (CupertinoIcons.chat_bubble_text_fill, 'اسأل الشيخ', Auth.I.unseen),
              'sheikhs' => (CupertinoIcons.person_2_fill, 'المشايخ', 0),
              'browse' => (CupertinoIcons.square_grid_2x2_fill, 'تصفح', 0),
              _ => (CupertinoIcons.tray_full_fill, 'اللوحة', PanelTab.waiting.value),
            };
        final top = MediaQuery.paddingOf(context).top, key = MediaQuery.viewInsetsOf(context).bottom > 0;
        return PopScope(
            canPop: i == 0,
            onPopInvokedWithResult: (did, _) => did ? null : _go('home'),
            child: Scaffold(
                body: Stack(children: [
              Positioned.fill(
                  child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 760),
                          child: NotificationListener<UserScrollNotification>(
                              onNotification: _scrolled, child: IndexedStack(index: i, children: [for (final id in ids) KeyedSubtree(key: ValueKey(id), child: TickerMode(enabled: id == ids[i], child: page(id)))]))))),
              Positioned(top: 0, left: 0, right: 0, height: top, child: IgnorePointer(child: ColoredBox(color: Pal.bg(context).withValues(alpha: .9)))),
              PositionedDirectional(top: top + 8, end: 16, child: HeadPane(onSearch: () => pushPage(context, const SearchScreen()), onSettings: () => pushPage(context, const SettingsScreen()))),
              Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: AnimatedSlide(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      offset: key ? const Offset(0, 2) : Offset.zero,
                      child: SafeArea(
                          top: false,
                          minimum: const EdgeInsets.only(bottom: 6),
                          child: Center(
                              heightFactor: 1,
                              child: ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 560),
                                  child: ListenableBuilder(listenable: PanelTab.waiting, builder: (context, _) => NavBar(items: [for (final id in ids) dest(id)], selected: i, collapsed: _folded, onTap: (n) => _go(ids[n]), onExpand: () => setState(() => _folded = false)))))))),
            ])));
      });
}
