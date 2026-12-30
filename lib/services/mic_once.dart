import 'dart:async';

import 'package:speech_to_text/speech_to_text.dart';

Future<void>? _busy;

/// The phone makes its listening ready for one asker at a time. A second asking while the first was still on its
/// way came back as a fault («multipleRequests»: a quick second press on the microphone, or two pages asking
/// together). Here the second waits for the first, and a phone that refuses is answered with «not ready», not a fault.
extension MicOnce on SpeechToText {
  Future<bool> ready({SpeechErrorListener? onError, SpeechStatusListener? onStatus}) async {
    while (_busy != null) {
      try {
        await _busy;
      } catch (_) {}
    }
    final c = Completer<void>();
    _busy = c.future;
    try {
      return await initialize(onError: onError, onStatus: onStatus);
    } catch (_) {
      return false;
    } finally {
      _busy = null;
      c.complete();
    }
  }
}
