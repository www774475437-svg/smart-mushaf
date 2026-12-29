import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/book_marks.dart';
import 'package:smart_mushaf/data/kutub.dart';

/// The pages of the library's books come with marks of their source around names and headings; none of
/// them may reach the reader, and what he coloured before they were taken out stays on its words.
void main() {
  test('a page is read without the marks of its source', () {
    const raw = '٩ - حَدَّثَنَا <a href="inr://man-3902">عَبْدُ اللهِ بْنُ مُحَمَّدٍ </a>،  قَالَ: حَدَّثَنَا <a href="inr://man-4040">أَبُو عَامِرٍ </a>عَنِ النَّبِيِّ ﷺ قَالَ: <hadeeth-9>«الْإِيمَانُ بِضْعٌ وَسِتُّونَ شُعْبَةً».<hadeeth>\n<hadeeth-9> <hadeeth>';
    final p = bookPlain(raw);
    expect(p.contains('<'), false);
    expect(p.contains('>'), false);
    expect(p.startsWith('٩ - حَدَّثَنَا عَبْدُ اللهِ بْنُ مُحَمَّدٍ، قَالَ: حَدَّثَنَا أَبُو عَامِرٍ عَنِ النَّبِيِّ ﷺ قَالَ: «الْإِيمَانُ بِضْعٌ وَسِتُّونَ شُعْبَةً».'), true);
    expect(bookPlain('<span data-type="title" id=toc-2>الباب الأول\nفي أطراف من فضيلة تلاوة القرآن وحملته</span>\nقال الله'), 'الباب الأول\nفي أطراف من فضيلة تلاوة القرآن وحملته\nقال الله');
    expect(bookPlain("صورته: |<img  src='data:image/png;base64,AAAA' />| ثم"), 'صورته: ثم');
    // a page with no mark of the source is returned as it is, letter for letter
    const clean = 'قال الله  تعالى : ﴿إن الذين يتلون﴾ .';
    expect(identical(bookPlain(clean), clean), true);
  });

  test('a colouring made on the old text stays on its words', () async {
    SharedPreferences.setMockInitialValues({});
    final m = BookMarks.I;
    await m.load();
    const old = 'حَدَّثَنَا <a href="inr://man-1">مَالِكٌ، </a>عَنْ <a href="inr://man-2">نَافِعٍ </a>عَنِ ابْنِ عُمَرَ';
    final s = old.indexOf('عَنِ ابْنِ عُمَرَ');
    m.colour('bukhari', 'صحيح البخاري', 3, 'ص4', 0, s, old.length, 'عَنِ ابْنِ عُمَرَ', 1);
    final now = bookPlain(old);
    final got = m.colouredOn('bukhari', 3, [now]);
    expect(got.length, 1);
    expect(now.substring(got[0].start, got[0].end), 'عَنِ ابْنِ عُمَرَ');
    // and it was kept so: asked again, nothing moves
    final again = m.coloured('bukhari', 3);
    expect(again[0].start, got[0].start);
    // one that already stands on its words is left alone
    m.colour('tibyan', 'التبيان', 1, 'ص2', 0, 0, 3, 'قال', 0);
    final same = m.colouredOn('tibyan', 1, ['قال الله تعالى']);
    expect((same[0].start, same[0].end), (0, 3));
  });
}
