// Replays what the offline listener heard (tool/sim_asr.py) through the app's own matcher and
// counts what a correct recitation would be wrongly blamed for.
import 'dart:convert';
import 'dart:io';

import '../lib/services/recite_matcher.dart';

void main(List<String> args) {
  final data = jsonDecode(File(args[0]).readAsStringSync()) as Map<String, dynamic>;
  final strict = args.length > 1 ? int.parse(args[1]) : 1;
  if (args.length > 2 && args[2] == 'start') return startTest(data);
  final fixOn = args.contains('fix');
  args = args.where((a) => a != 'fix').toList();
  final per = <String, List<int>>{}; // by the judges' label: clips, flagged, not finished, words, red, lifted
  if (args.length > 3) {
    junkJump = int.parse(args[2]);
    junkLife = double.parse(args[3]);
    print('junkJump $junkJump junkLife $junkLife');
  }
  var tw = 0, tRed = 0, tBlue = 0, tLeft = 0, tFlick = 0;
  final lags = <double>[];
  print('model ${data['model']}  strict $strict');
  print('case | words | not reached | red | blue | lag after ayah (avg / worst, s)');
  for (final c in data['cases'] as List) {
    final ws = (c['words'] as List).cast<Map<String, dynamic>>();
    final clean = (c['clean'] as Map).cast<String, dynamic>();
    final count = <int, int>{}, pos = <int, int>{};
    for (final w in ws) {
      count[w['g'] as int] = (count[w['g'] as int] ?? 0) + 1;
    }
    final words = <MWord>[];
    for (var k = 0; k < ws.length; k++) {
      final g = ws[k]['g'] as int, t = ws[k]['t'] as String;
      final cl = normAr(clean['$g'] as String).split(' ').where((x) => x.isNotEmpty).toList();
      final p = pos[g] ?? 0;
      pos[g] = p + 1;
      words.add(MWord('$k', g, (cl.length == count[g] && p < cl.length) ? cl[p] : normAr(t), t));
    }
    final lastOf = <int, int>{};
    for (var k = 0; k < words.length; k++) {
      lastOf[words[k].g] = k;
    }
    final ends = (c['ends'] as Map).cast<String, dynamic>();
    final doneAt = <int, double>{};
    var idx = 0, done = '', from = 0, baseIdx = 0, junk = 0, peak = 0;
    var junkAt = 0.0;
    var state = <String, int>{}, baseState = <String, int>{};
    var lastRaw = <String>[];
    final everRed = <String>{};
    final seen = <String, int>{};
    final fix = SelfFix();
    var lifted = 0;
    for (final e in c['events'] as List) {
      if (e.length > 3 && e[3] == false) continue; // no voice was heard in it (the app's VoiceGate)
      final at = (e[0] as num).toDouble();
      final fin = e[1] == 'f';
      final heard = '$done ${e[2]}'.trim();
      if (fin) done = heard;
      final raw = heard.split(' ').where((w) => normAr(w).isNotEmpty).toList();
      lastRaw = raw;
      // the same bookkeeping as the app (lib/ui/tasmee.dart, _consume)
      if ((e[0] as num) - junkAt > junkLife) junk = peak = 0;
      var out = matchRecitation(
          words: words,
          heard: raw.map(normAr).toList(),
          raw: raw,
          from: from,
          baseIdx: baseIdx,
          baseState: baseState,
          quiet: !fin,
          strict: strict,
          fresh: idx == 0,
          junk: fin && peak > junk ? peak : junk,
          seen: seen);
      if (fin && e.length > 4 && Platform.environment['DUO'] == '1') {
        final rb = '${e[4]}'.split(' ').where((w) => normAr(w).isNotEmpty).toList();
        final b = matchRecitation(words: words, heard: rb.map(normAr).toList(), raw: rb, baseIdx: baseIdx, baseState: baseState, strict: strict, fresh: idx == 0, junk: peak > junk ? peak : junk, seen: seen);
        out = secondOpinion(out, b, baseIdx, words);
      }
      if (out.idx >= idx) {
        idx = out.idx;
        state = out.state;
        if (fixOn) lifted = fix.apply(words, state, raw.map(normAr).toList(), idx);
      }
      if (fin) {
        if (out.junk > junk) junkAt = (e[0] as num).toDouble();
        junk = out.junk;
        peak = 0;
        from = raw.length;
        baseIdx = idx;
        baseState = Map.of(state);
      } else if (out.idx == baseIdx) {
        if (out.junk > peak) peak = out.junk;
      } else if (out.idx >= idx) {
        out.state.forEach((k, v) {
          if (v == 1) seen[k] = (seen[k] ?? 0) + 1;
        });
      }
      state.forEach((k, v) {
        if (v == 2) everRed.add(k);
      });
      lastOf.forEach((g, k) {
        if (idx > k) doneAt.putIfAbsent(g, () => at);
      });
    }
    tFlick += everRed.where((k) => state[k] != 2).length;
    final red = [for (final w in words) if (state[w.key] == 2) w];
    final blue = [for (final w in words) if (state[w.key] == 4) w];
    final cl = <double>[];
    doneAt.forEach((g, at) => cl.add(at - (ends['$g'] as num).toDouble()));
    lags.addAll(cl);
    final avg = cl.isEmpty ? 0 : cl.reduce((a, b) => a + b) / cl.length;
    final worst = cl.isEmpty ? 0 : cl.reduce((a, b) => a > b ? a : b);
    print('${c['name']} | ${words.length} | ${words.length - idx} | ${red.length} | ${blue.length} | '
        '${avg.toStringAsFixed(1)} / ${worst.toStringAsFixed(1)}');
    if (red.isNotEmpty) print('   red: ${red.map((w) => w.norm).join('، ')}');
    if (blue.isNotEmpty) print('   blue: ${blue.map((w) => w.text).join('، ')}');
    if (idx < words.length) print('   stopped before: ${words[idx].norm}');
    if (red.isNotEmpty || blue.isNotEmpty || idx < words.length) print('   heard: ${lastRaw.join(' ')}');
    final lab = (c['name'] as String).split(' ').last;
    if (lab == 'correct' || lab == 'in_correct') {
      final p = per.putIfAbsent(lab, () => List.filled(6, 0));
      p[0]++;
      if (red.isNotEmpty || idx < words.length) p[1]++;
      if (idx < words.length) p[2]++;
      p[3] += words.length;
      p[4] += red.length;
      p[5] += lifted;
      if (lifted > 0) print('LIFT $lab ${c['name']} | ${words.map((w) => w.norm).join(' ')} | fixed ${fix.fixed.map((k) => words[int.parse(k)].norm).join('، ')} | heard: ${lastRaw.join(' ')}');
    }
    tw += words.length;
    tRed += red.length;
    tBlue += blue.length;
    tLeft += words.length - idx;
  }
  per.forEach((lab, p) => print('LABEL $lab fix $fixOn strict $strict: clips ${p[0]} | flagged ${p[1]} | not finished ${p[2]} | words ${p[3]} | red ${p[4]} | lifted ${p[5]}'));
  lags.sort();
  final med = lags.isEmpty ? 0 : lags[lags.length ~/ 2];
  final p90 = lags.isEmpty ? 0 : lags[(lags.length * 0.9).floor().clamp(0, lags.length - 1)];
  print('TOTAL fix $fixOn strict $strict words $tw | not reached $tLeft (${(100 * tLeft / tw).toStringAsFixed(2)}%) | red that came and went $tFlick | wrongly red $tRed (${(100 * tRed / tw).toStringAsFixed(2)}%) | '
      'wrongly blue $tBlue (${(100 * tBlue / tw).toStringAsFixed(2)}%) | lag median ${med.toStringAsFixed(1)}s, 90% under ${p90.toStringAsFixed(1)}s');
}

/// Beginning in the middle of a page: every settled stretch the listener heard is given alone to
/// findStart, as if he had just begun there. A found ayah is right when the reciter was at its
/// beginning during that stretch (by the times of the recording).
double junkLife = 12;

void startTest(Map<String, dynamic> data) {
  var all = 0, right = 0, wrong = 0, none = 0, top = 0, topWrong = 0;
  for (final need in [0.72, 0.8]) {
    all = right = wrong = none = top = topWrong = 0;
    for (final c in data['cases'] as List) {
      final ws = (c['words'] as List).cast<Map<String, dynamic>>();
      final words = [for (var k = 0; k < ws.length; k++) MWord('$k', ws[k]['g'] as int, normAr(ws[k]['t'] as String), ws[k]['t'] as String)];
      final ends = (c['ends'] as Map).cast<String, dynamic>();
      var prevAt = 0.0;
      for (final e in c['events'] as List) {
        if (e[1] != 'f') continue;
        final at = (e[0] as num).toDouble();
        final seg = (e[2] as String).split(' ').map(normAr).where((w) => w.isNotEmpty).toList();
        final from = prevAt;
        prevAt = at;
        if (seg.length < 2) continue;
        final p = findStart(words, seg, 0, need: need);
        // was the reciter at the top of the page in this stretch?
        final firstEnd = (ends['${words.first.g}'] as num?)?.toDouble() ?? 0;
        if (from < 1.0 || firstEnd > at) {
          top++;
          if (p != null) topWrong++;
          continue;
        }
        all++;
        if (p == null) {
          none++;
          continue;
        }
        final before = (ends['${words[p].g - 1}'] as num?)?.toDouble();
        if (before != null && before >= from - 2.5 && before <= from + 2.5) {
          right++;
        } else {
          wrong++;
        }
      }
    }
    print('START need $need | stretches in mid page $all: right ayah $right (${(100 * right / all).toStringAsFixed(1)}%) wrong ayah $wrong (${(100 * wrong / all).toStringAsFixed(1)}%) nothing found $none | at the top of the page $top: wrongly moved $topWrong');
  }
}
