import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/kids.dart';

/// The children's road at its three strengths: names that never clash, nothing on it that cannot be asked about,
/// and the old road's stages all still on it. Writes the list the voices are made from (tool/kids/make.py).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('the road', () async {
    await QuranData.I.load();
    final clips = kidClips();
    Directory('peek').createSync();
    File('peek/kid_clips.json').writeAsStringSync(jsonEncode(clips));
    final roads = [for (var l = 0; l < 3; l++) buildKidRoad(l)];
    print('ROAD ${[for (final r in roads) r.length]} clips ${clips.length} packs ${[for (var k = 0; k < kKidPacks; k++) clips.keys.where((c) => kidPackOf(c) == k).length]}');
    for (final r in roads) {
      final ids = {for (final s in r) s.id};
      expect(ids.length, r.length, reason: 'every stage has a name of its own');
      for (final id in kidFirstRoad()) {
        expect(ids.contains(id), isTrue, reason: 'a stage of the first road is lost: $id');
      }
      for (final s in r) {
        expect(s.title.isNotEmpty, isTrue);
        for (final k in s.pool) {
          final it = KidItem(k);
          expect(clips.containsKey(it.clip), isTrue, reason: '$k has no voice');
        }
        if (s.kind == KidKind.test) expect(s.pool.length, greaterThanOrEqualTo(7), reason: s.id);
      }
    }
    expect(roads[0].length < roads[1].length && roads[1].length < roads[2].length, isTrue);
    expect(kidFirstRoad().length, 28 * 8 + 28 + 56 + kKidRules.length + roads[1].where((s) => s.kind == KidKind.ayah).length);
    // the strong road ends with the whole Quran memorised
    expect(roads[2].where((s) => s.kind == KidKind.ayah).length, QuranData.I.ayahs.length);
    // a word joined again from its parts is the word
    for (final w in kKidAllWords) {
      expect(kidParts(w).join(), w);
      expect(kidParts(w).length, greaterThan(1), reason: w);
    }
  });
}
