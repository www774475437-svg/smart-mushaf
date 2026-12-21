import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Icon, showModalBottomSheet;
import 'glass_sheet.dart';

import '../services/settings.dart';
import '../services/tr.dart';
import 'common.dart';
import 'mushaf_lines.dart';

/// «وضع التصفح»: the mushaf laid open two pages at a time, small, one opening under another, to
/// look over many pages at once. The page being read wears a frame in the app's colour; a press on
/// any page opens it, and the round mark at the top brings the list back to the page being read.
Future<void> showBrowseMode(BuildContext context, {required int page, required void Function(int page) onGo}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black26,
    builder: (_) => _Browse(page: page, onGo: onGo),
  );
}

class _Browse extends StatefulWidget {
  final int page;
  final void Function(int page) onGo;
  const _Browse({required this.page, required this.onGo});
  @override
  State<_Browse> createState() => _BrowseState();
}

class _BrowseState extends State<_Browse> {
  late final ScrollController _sc;
  double _rowH = 0;

  int get _row => (widget.page - 1) ~/ 2;

  @override
  void initState() {
    super.initState();
    _sc = ScrollController();
  }

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  void _toMine({bool jump = false}) {
    if (!_sc.hasClients || _rowH <= 0) return;
    final to = (_row * _rowH - 40).clamp(0.0, _sc.position.maxScrollExtent);
    if (jump) {
      _sc.jumpTo(to);
    } else {
      _sc.animateTo(to, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final night = AppSettings.I.theme == ReadTheme.night;
    final col = pageColors(AppSettings.I.theme);
    final acc = accentOf(night);
    // a whole page as the mushaf draws it, then shrunk to half the width of the sheet
    final fullW = mq.size.width, fullH = mq.size.height - mq.padding.vertical - 2;
    final cellW = (mq.size.width - 28) / 2;
    final cellH = cellW * fullH / fullW;
    _rowH = cellH + 46;
    var placed = false;

    Widget cell(int p) {
      if (p > 604) return SizedBox(width: cellW, height: cellH);
      final mine = p == widget.page;
      return GestureDetector(
        onTap: () {
          Navigator.of(context).pop();
          widget.onGo(p);
        },
        child: Container(
          width: cellW,
          height: cellH,
          foregroundDecoration: mine ? BoxDecoration(border: Border.all(color: acc, width: 2.5), borderRadius: BorderRadius.circular(10)) : null,
          color: col.bg,
          child: IgnorePointer(
            child: FittedBox(
              fit: BoxFit.fill,
              child: SizedBox(width: fullW, height: fullH, child: MushafLinesPage(key: ValueKey('b$p'), page: p, showInfo: false, onLongPress: (_) {})),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(top: screenTopInset(context) + 16),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            color: (night ? const Color(0xFF08080A) : const Color(0xFFF2F2F7)).withValues(alpha: 0.96),
            child: Stack(children: [
              LayoutBuilder(builder: (context, _) {
                if (!placed) {
                  placed = true;
                  WidgetsBinding.instance.addPostFrameCallback((_) => _toMine(jump: true));
                }
                return ListView.builder(
                  controller: _sc,
                  padding: EdgeInsets.fromLTRB(14, 84, 14, mq.padding.bottom + 30),
                  itemExtent: _rowH,
                  itemCount: 302,
                  itemBuilder: (context, i) {
                    final a = i * 2 + 1, b = a + 1;
                    final small = TextStyle(fontSize: 13, color: night ? Colors.white54 : const Color(0xFF8C8577), fontWeight: FontWeight.w600);
                    final on = small.copyWith(color: acc, fontWeight: FontWeight.w800);
                    return Column(children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: night ? null : const [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 3))],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          // the mushaf opens from the right: the odd page on the right, the even on the left
                          child: Directionality(
                            textDirection: TextDirection.rtl,
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              cell(a),
                              Container(width: 0.6, height: cellH, color: col.frame.withValues(alpha: 0.5)),
                              cell(b),
                            ]),
                          ),
                        ),
                      ),
                      SizedBox(
                        height: 30,
                        child: Directionality(
                          textDirection: TextDirection.rtl,
                          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text('$a', style: a == widget.page ? on : small),
                            Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text('—', style: small)),
                            Text('$b', style: b == widget.page ? on : small),
                          ]),
                        ),
                      ),
                    ]);
                  },
                );
              }),
              // the top fades over the pages, with the name and the two round buttons
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 92,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.6, 1], colors: [
                        (night ? const Color(0xFF08080A) : const Color(0xFFF2F2F7)),
                        (night ? const Color(0xFF08080A) : const Color(0xFFF2F2F7)).withValues(alpha: 0.9),
                        (night ? const Color(0xFF08080A) : const Color(0xFFF2F2F7)).withValues(alpha: 0),
                      ]),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 14,
                left: 16,
                right: 16,
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Row(children: [
                    GlassCircle(Sf.my_location_rounded, size: 44, color: acc, tip: tr('صفحتي'), onTap: _toMine),
                    Expanded(child: Text(tr('وضع التصفح'), textAlign: TextAlign.center, style: TextStyle(color: acc, fontSize: 19, fontWeight: FontWeight.w800))),
                    GlassCircle(Sf.close_rounded, size: 44, onTap: () => Navigator.of(context).pop()),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
