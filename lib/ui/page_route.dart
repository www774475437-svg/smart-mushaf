import 'package:flutter/material.dart' as m;
import 'package:flutter/widgets.dart';

/// Every page of the app opens and closes at the iPhone's own pace: unhurried, so the page comes in as a
/// card and the buttons at the top have the time to go over from one page to the other in order.
class MaterialPageRoute<T> extends m.MaterialPageRoute<T> {
  MaterialPageRoute({required super.builder, super.settings, super.maintainState, super.fullscreenDialog, super.allowSnapshotting});

  @override
  Duration get transitionDuration => const Duration(milliseconds: 500);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 460);
}
