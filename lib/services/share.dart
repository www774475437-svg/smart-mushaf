import 'dart:ui' show Offset, PlatformDispatcher, Rect;

import 'package:share_plus/share_plus.dart' as sp;

export 'package:share_plus/share_plus.dart' hide Share;

/// The phone's own window of sharing. The iPhone's newer system opens it only when it is told the place on
/// the screen it comes out of; without one the button does nothing. Every share in the app passes through
/// here, so a place is always given (the middle of the screen when the page names none).
class Share {
  static Rect _from(Rect? r) {
    if (r != null && !r.isEmpty) return r;
    final v = PlatformDispatcher.instance.views.first;
    final s = v.physicalSize / v.devicePixelRatio;
    return Rect.fromCenter(center: Offset(s.width / 2, s.height / 2), width: 2, height: 2);
  }

  static Future<sp.ShareResult> share(String text, {String? subject, Rect? sharePositionOrigin}) =>
      sp.Share.share(text, subject: subject, sharePositionOrigin: _from(sharePositionOrigin));

  static Future<sp.ShareResult> shareXFiles(List<sp.XFile> files, {String? subject, String? text, Rect? sharePositionOrigin}) =>
      sp.Share.shareXFiles(files, subject: subject, text: text, sharePositionOrigin: _from(sharePositionOrigin));
}
