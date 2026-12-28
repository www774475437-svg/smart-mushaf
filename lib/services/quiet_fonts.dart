import 'package:flutter/widgets.dart';

/// The app's own binding. It is the usual one in everything but this: when a font of a mushaf page is
/// opened, the phone is not told «the fonts changed».
///
/// That word makes every line of writing in the whole app be measured again, in every page that is
/// open or kept behind; and each mushaf page has a font of its own, so turning the pages said it again
/// and again, five times after every turn. On a strong phone no one sees it; on a weak one each time
/// held the screen for more than half a second, which was the lag at opening and at every turn.
/// Nothing needs that measuring: a page is written in its own font only after the font has opened
/// (until then it waits), so no line anywhere was ever measured in a font that was not there yet.
/// Every other change of fonts (the phone's own, or any other font the app opens) is told as before.
class TibyanBinding extends WidgetsFlutterBinding {
  static TibyanBinding? _made;
  static int _expect = 0;
  static int _until = 0;

  static WidgetsBinding ensure() {
    if (_made == null) {
      try {
        _made = TibyanBinding();
      } catch (_) {}
    }
    return WidgetsFlutterBinding.ensureInitialized();
  }

  /// Opens a font of a mushaf page without the whole app being measured again.
  static Future<void> quietly(Future<void> Function() open) async {
    if (_made == null || !identical(WidgetsBinding.instance, _made)) return open();
    _expect++;
    _until = DateTime.now().millisecondsSinceEpoch + 4000;
    var done = false;
    try {
      await open();
      done = true;
    } finally {
      // it did not open, so no word of it will come
      if (!done && _expect > 0) _expect--;
    }
  }

  @override
  Future<void> handleSystemMessage(Object systemMessage) async {
    if (_expect > 0 && systemMessage is Map && systemMessage['type'] == 'fontsChange') {
      if (DateTime.now().millisecondsSinceEpoch <= _until) {
        _expect--;
        return;
      }
      // waited for too long ago: this word is of something else
      _expect = 0;
    }
    return super.handleSystemMessage(systemMessage);
  }
}
