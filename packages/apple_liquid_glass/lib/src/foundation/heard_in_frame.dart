import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:flutter/foundation.dart';

/// A listenable made from others, heard as they are: a render object that
/// listens to it hears them in the frame's resolve phase too.
///
/// One that forwards `addListener` alone hides that phase: what draws from it
/// shows a change the frame's layout made a frame late.
@internal
abstract class HeardThrough() implements RenderListenable {
  /// What it is made from.
  @protected
  Iterable<Listenable> get sources;

  /// The clock of the first source that has one; the app's clock where
  /// none has.
  @override
  MotionClock get clock =>
      sources.whereType<RenderListenable>().firstOrNull?.clock ??
      MotionClock.instance;

  @override
  void addListener(VoidCallback listener) {
    for (final source in sources) {
      source.addListener(listener);
    }
  }

  @override
  void removeListener(VoidCallback listener) {
    for (final source in sources) {
      source.removeListener(listener);
    }
  }

  @override
  void addRenderListener(VoidCallback listener) {
    for (final source in sources) {
      source.addRenderListener(listener);
    }
  }

  @override
  void removeRenderListener(VoidCallback listener) {
    for (final source in sources) {
      source.removeRenderListener(listener);
    }
  }
}
