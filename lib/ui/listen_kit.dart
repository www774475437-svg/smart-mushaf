import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Icon;
import 'package:just_audio/just_audio.dart' show ProcessingState;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/audio.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'listen_way.dart';
import 'today.dart' show dayGreen;

/// What he has heard of the recorded lessons (ابن كثير بشرح الحجوري، المختصر الصوتي): a lesson is
/// marked when its recording ends, or by a long press on its row; and the last one he played in each
/// series is kept, so that «تابع» goes back to it. All of it stays on the phone.
class HeardStore extends ChangeNotifier {
  HeardStore._();
  static final HeardStore I = HeardStore._();

  final Set<String> _heard = {};
  final Map<String, String> _last = {};
  SharedPreferences? _p;
  StreamSubscription<ProcessingState>? _sub;

  static String keyOf(String series, String lesson) => '$series|$lesson';

  Future<void> load() async {
    if (_p != null) return;
    final p = _p = await SharedPreferences.getInstance();
    _heard.addAll(p.getStringList('heardLessons') ?? const []);
    for (final e in p.getStringList('heardLast') ?? const <String>[]) {
      final i = e.indexOf('|');
      if (i > 0) _last[e.substring(0, i)] = e.substring(i + 1);
    }
    notifyListeners();
    // a recording that reaches its end is a lesson heard
    try {
      _sub ??= AudioCtl.I.player.processingStateStream.listen((s) {
        final a = AudioCtl.I;
        if (s != ProcessingState.completed || a.surahPlaying != null) return;
        final t = a.customTitle, l = a.customSub;
        if (t != null && l != null) mark(t, l, true);
      }, onError: (_) {});
    } catch (_) {}
  }

  bool heard(String series, String lesson) => _heard.contains(keyOf(series, lesson));

  /// The last lesson he played in a series, if any.
  String? last(String series) => _last[series];

  void mark(String series, String lesson, bool on) {
    final k = keyOf(series, lesson);
    if (on ? !_heard.add(k) : !_heard.remove(k)) return;
    _p?.setStringList('heardLessons', _heard.toList());
    notifyListeners();
  }

  void played(String series, String lesson) {
    if (_last[series] == lesson) return;
    _last[series] = lesson;
    _p?.setStringList('heardLast', [for (final e in _last.entries) '${e.key}|${e.value}']);
    notifyListeners();
  }
}

/// Whether this recording is the one in the player now.
bool lessonNow(String series, String lesson) {
  final a = AudioCtl.I;
  return a.active && a.surahPlaying == null && a.customTitle == series && a.customSub == lesson;
}

/// The head of a page of recorded lessons, the same as the head of a reciter's page: the name large,
/// a round mark, a line about it, and the two buttons under them.
class ListenHead extends StatelessWidget {
  final String title, sub;
  final IconData icon;

  /// The first button («تشغيل», or «تابع» with where he stopped).
  final String go;
  final VoidCallback? onGo;

  /// The second, quieter button, when the page has one.
  final String? other;
  final IconData? otherIcon;
  final VoidCallback? onOther;
  const ListenHead({super.key, required this.title, required this.sub, required this.icon, required this.go, this.onGo, this.other, this.otherIcon, this.onOther});

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.4)),
        const SizedBox(height: 14),
        Center(
          child: Container(
            width: 104,
            height: 104,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: cs.surface,
              border: Border.all(color: brown.withValues(alpha: 0.25), width: 2),
              boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0, 5))],
            ),
            child: Icon(icon, color: brown, size: 46),
          ),
        ),
        const SizedBox(height: 10),
        Text(sub, textAlign: TextAlign.center, style: TextStyle(color: softInk(context), fontSize: 13.5, height: 1.7)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(flex: 3, child: SoftButton(height: 52, icon: Sf.play_arrow_rounded, label: go, onTap: onGo)),
          if (other != null) ...[
            const SizedBox(width: 10),
            Expanded(flex: 2, child: SoftButton(height: 52, soft: true, icon: otherIcon, label: other!, onTap: onOther)),
          ],
        ]),
        const SizedBox(height: 14),
      ]),
    );
  }
}

/// The search line of these pages, as on the page of the reciters.
class ListenSearch extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  const ListenSearch({super.key, required this.hint, required this.onChanged});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
        child: TextField(
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: const Icon(Sf.search_rounded),
            filled: true,
            fillColor: Theme.of(context).colorScheme.surface,
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
          ),
        ),
      );
}

/// One row of such a list, as a surah stands on a reciter's page: rows joined in one card with round
/// ends, the name (in the app's colour while it plays), a line under it, a green tick once heard, and
/// what the row carries at its end (the play button, or the arrow into a series).
class ListenRow extends StatelessWidget {
  final bool first, last;
  final Widget? lead;
  final String title;
  final String? sub;
  final bool now, heard;
  final Widget? trailing;
  final VoidCallback? onTap, onLongPress;
  const ListenRow({super.key, required this.first, required this.last, this.lead, required this.title, this.sub, this.now = false, this.heard = false, this.trailing, this.onTap, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final brown = brownOf(context);
    final soft = softInk(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Material(
        color: cs.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(first ? 26 : 0), bottom: Radius.circular(last ? 26 : 0))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Column(children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8),
              child: Row(children: [
                if (lead != null) ...[lead!, const SizedBox(width: 12)],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: now ? FontWeight.w800 : FontWeight.w600, color: now ? brown : null, height: 1.55)),
                    if (sub != null && sub!.isNotEmpty) Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: soft, height: 1.6)),
                  ]),
                ),
                if (heard)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(Sf.check_circle_rounded, size: 21, color: dayGreen(context)),
                  ),
                if (trailing != null) trailing! else const SizedBox(width: 8, height: 44),
              ]),
            ),
            if (!last) Divider(height: 1, indent: 18, color: cs.outlineVariant.withValues(alpha: 0.4)),
          ]),
        ),
      ),
    );
  }
}

/// The play button at the end of a lesson's row: it plays the lesson, or stops and resumes it when
/// it is the one in the player.
class LessonPlay extends StatelessWidget {
  final bool now;
  final VoidCallback onPlay;
  const LessonPlay({super.key, required this.now, required this.onPlay});
  @override
  Widget build(BuildContext context) {
    final a = AudioCtl.I;
    return IconButton(
      tooltip: tr('استماع'),
      icon: WaitRim(on: now && a.waiting, got: now ? a.bringing : null, radius: 18, dark: isDark(context), child: Padding(padding: const EdgeInsets.all(2), child: Icon(now && a.playing ? Sf.pause_rounded : Sf.play_arrow_rounded, color: now ? brownOf(context) : softInk(context), size: 30))),
      onPressed: () => now ? a.toggle() : onPlay(),
    );
  }
}
