// Checks the finding of a place in the whole Quran (lib/services/recite_matcher.dart) on a few made-up ayahs.
import 'dart:io';

import '../lib/services/recite_matcher.dart';

void main() {
  List<String> w(String s) => s.split(' ');
  final loc = QuranLocator([
    w('بسم الله الرحمن الرحيم'),
    w('الحمد لله رب العالمين'),
    w('الرحمن علم القران خلق الانسان علمه البيان'),
    w('فباي الاء ربكما تكذبان'),
    w('خلق الانسان من صلصال كالفخار'),
    w('فباي الاء ربكما تكذبان'),
    w('قل اعوذ برب الفلق من شر ما خلق'),
    w('قل اعوذ برب الناس ملك الناس'),
    w('والضحي والليل اذا سجي ما ودعك ربك وما قلي'),
  ]);
  var bad = 0;
  void check(String name, bool ok) {
    stdout.writeln('${ok ? 'ok  ' : 'FAIL'} $name');
    if (!ok) bad++;
  }

  var h = loc.find(w('بسم الله الرحمن الرحيم قل اعوذ برب الفلق'));
  check('a new surah after the basmala', h != null && h.g == 6 && h.pos == 0 && h.endG == 6 && h.endPos == 4);
  h = loc.find(w('فباي الاء ربكما تكذبان'));
  check('a refrain alone fits two places: wait', h == null);
  h = loc.find(w('علمه البيان فباي الاء ربكما تكذبان'));
  check('the refrain after its own ayah is the first one', h != null && h.g == 2 && h.pos == 5 && h.endG == 4 && h.endPos == 0);
  h = loc.find(w('والضحي والليل اذا سجي'));
  check('a short ayah that is alone', h != null && h.g == 8 && h.pos == 0 && h.endPos == 4);
  h = loc.find(w('والضحا والليل اذا سجا ما ودعك'));
  check('the engine spells the long vowels its own way', h != null && h.g == 8);
  h = loc.find(w('قل اعوذ برب'));
  check('three words are too few', h == null);
  h = loc.find(w('هذا كلام ليس من القران ابدا'));
  check('words that are not from the Quran', h == null);
  check('opener whole', openerLen(w('بسم الله الرحمن الرحيم قل'), 0) == 4);
  check('opener both', openerLen(w('اعوذ بالله من الشيطان الرجيم بسم الله الرحمن الرحيم قل'), 0) == 9);
  check('opener being said', openerLen(w('بسم الله'), 0) == 2);
  check('no opener', openerLen(w('قل اعوذ برب الفلق'), 0) == 0);
  if (bad > 0) exit(1);
}
