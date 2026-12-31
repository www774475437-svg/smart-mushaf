import '../data/browse_data.dart' show hijriOf;

/// Ramadan as the calendar has it: its first and last day, and how many days are left to it (0 and less: it is in).
typedef Ramadan = ({DateTime first, DateTime last, int away});

/// Ramadan if it is in, or is no more than [within] days away; the seeing of the moon may move it by a day, as the
/// reader sets it in his calendar ([shift]).
Ramadan? ramadanNear(DateTime now, int shift, {int within = 45}) {
  final today = DateTime(now.year, now.month, now.day);
  DateTime day(DateTime d, int k) => DateTime(d.year, d.month, d.day + k);
  final h = hijriOf(today, shift);
  DateTime? first;
  var away = 0;
  if (h.$2 == 9) {
    away = 1 - h.$3;
    first = day(today, away);
  } else {
    for (var k = 1; k <= within && first == null; k++) {
      if (hijriOf(day(today, k), shift).$2 == 9) {
        first = day(today, k);
        away = k;
      }
    }
  }
  if (first == null) return null;
  var n = 0;
  while (n < 30 && hijriOf(day(first, n), shift).$2 == 9) {
    n++;
  }
  return (first: first, last: day(first, n - 1), away: away);
}
