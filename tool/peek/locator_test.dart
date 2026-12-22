import 'package:flutter_test/flutter_test.dart';
import 'package:smart_mushaf/services/recite_matcher.dart';

/// Where in the Quran he recites from: the place is found from his first words, through words the
/// engine garbled before them, and never when two places fit.
void main() {
  final loc = QuranLocator([
    'والنجم اذا هوي'.split(' '),
    'ما ضل صاحبكم وما غوي'.split(' '),
    'وما ينطق عن الهوي'.split(' '),
    'ان هو الا وحي يوحي'.split(' '),
    'علمه شديد القوي'.split(' '),
    'ذو مره فاستوي'.split(' '),
    'ان هو الا ذكر للعالمين'.split(' '),
    'واذ اخذنا ميثاقكم لا تسفكون دماءكم'.split(' '),
    'واذ اخذنا ميثاقكم ورفعنا فوقكم الطور'.split(' '),
  ]);

  test('the first three words of a surah', () {
    final h = loc.find('والنجم اذا هوي'.split(' '), minWords: 3)!;
    expect([h.g, h.pos, h.endG, h.endPos, h.n], [0, 0, 1, 0, 3]);
  });

  test('four words are asked for unless told otherwise', () {
    expect(loc.find('والنجم اذا هوي'.split(' ')), isNull);
    final h = loc.find('والنجم اذا هوي ما'.split(' '))!;
    expect([h.g, h.pos, h.endG, h.endPos, h.n], [0, 0, 1, 1, 4]);
  });

  test('through what the engine garbled before', () {
    // as the phone wrote it while he recited سورة النجم
    final h = loc.find('وي ا نصع كا قي ولا ينذ ع اوب ان هو الله وحي وحي علمه'.split(' '))!;
    expect([h.g, h.pos], [3, 0]);
    expect([h.endG, h.endPos], [4, 1]);
    expect(h.n, 6);
  });

  test('two places fit: it waits', () {
    expect(loc.find('واذ اخذنا ميثاقكم'.split(' '), minWords: 3), isNull);
    final h = loc.find('واذ اخذنا ميثاقكم لا تسفكون'.split(' '))!;
    expect(h.g, 7);
  });

  test('too little, or not the Quran', () {
    expect(loc.find('ان هو الا'.split(' '), minWords: 3), isNull);
    expect(loc.find('ذهب الولد الي المدرسه اليوم'.split(' ')), isNull);
  });

  test('at the very beginning, after garbled words', () {
    final h = loc.find('قي كا نصع والنجم اذا هوي ما ضل'.split(' '))!;
    expect([h.g, h.pos, h.n], [0, 0, 5]);
  });
}
