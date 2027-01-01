import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/followed.dart';
import 'package:flutter/animation.dart' show Curves;

/// A finger resting on a context menu's view before its menu opens, as
/// UIKit's `UIContextMenuInteraction` runs it: the view grows by
/// [growthAfter] while the finger rests, and keeps its size under Reduce
/// Motion, as UIKit does. As it starts to grow it is lifted off the page
/// ([isLifted]), and its shadow comes by [shadowAfter].
///
/// The hold itself is a long press its host recognizes, staged by
/// [commitAfter] and [openAfter] and dropped beyond the touch's slop of
/// travel; the host starts the growth at the touch ([down]) and ends it
/// when the hold opens the menu or drops ([release]).
///
/// See also:
///
///  * `MenuMotion.context`, the menu the hold opens.
///  * `GlassContextMenu`, the widget that runs both.
final class ContextHoldMotion({super.clock}) extends Motion {
  /// Creates a hold no finger rests on.
  this;

  /// UIKit's growth of a held view before its menu opens, in points along
  /// its longest side, after [held] seconds: nothing for 0.184 s, then 32
  /// points a second to 8 points, then 20 a second to 15 points.
  ///
  /// Fitted to an iPhone 16 Pro (context-menu passport, "Spec").
  static double growthAfter(double held) {
    if (held <= _growthStart) return 0;
    if (held <= _growthKnee) return _growthFastRate * (held - _growthStart);
    return math.min(
      _growthKneePoints + _growthSlowRate * (held - _growthKnee),
      _growthPoints,
    );
  }

  static const double _growthStart = 0.184;
  static const double _growthKnee = 0.434;
  static const double _growthFastRate = 32;
  static const double _growthSlowRate = 20;
  static const double _growthPoints = 15;
  static const double _growthKneePoints =
      _growthFastRate * (_growthKnee - _growthStart);

  /// How dark the shadow of a lifted view is after [held] seconds, from 0 to 1:
  /// none for 0.23 s, then an ease in and out over 0.35 s.
  ///
  /// Measured on the iOS 27.3 simulator.
  static double shadowAfter(double held) => Curves.easeInOut.transform(
    ((held - _shadowStart) / _shadowTime).clamp(0.0, 1.0),
  );

  static const double _shadowStart = 0.23;
  static const double _shadowTime = 0.35;

  /// The hold time past which a release opens the menu anyway, and the
  /// view's own controls no longer get the touch.
  ///
  /// Measured on an iPhone 16 Pro, where a release at 0.400 s cancelled and
  /// one at 0.433 s opened (context-menu passport, "Spec").
  static const double commitAfter = 0.42;

  /// The hold time at which the menu opens under the finger.
  ///
  /// Measured on an iPhone 16 Pro (context-menu passport, "Spec").
  static const double openAfter = 0.78;

  double? _since;

  /// Whether a finger rests on the view.
  bool get isHeld => followed(_since != null);

  /// The view's growth now, 0 while no finger rests on it.
  double get growth => growthAt(now);

  /// The view's growth at time [t], 0 while no finger rests on it.
  double growthAt(double t) => switch (_since) {
    final since? when !traits.reduceMotion => growthAfter(t - since),
    _ => 0,
  };

  /// Whether the view is off the page now, under Reduce Motion too, where it
  /// keeps its size.
  ///
  /// Measured on the iOS 27.3 simulator: the row of a list lies in front of the
  /// list, on a ground of its own, from 0.19 to 0.21 s of the hold on.
  bool get isLifted => switch (_since) {
    final since? => now - since > _growthStart,
    _ => followed(false),
  };

  /// How dark the shadow of the lifted view is now, from 0 to 1.
  double get shadow => shadowAt(now);

  /// How dark the shadow of the lifted view is at time [t], from 0 to 1.
  double shadowAt(double t) => switch (_since) {
    final since? => shadowAfter(t - since),
    _ => 0,
  };

  @override
  bool get holds => isHeld;

  /// A finger came to rest on the view at time [t].
  void down(double t) {
    advance(t);
    _since = t;
    changed();
  }

  /// The hold ended at time [t]: it opened the menu, or the finger lifted
  /// early, moved off or was cancelled.
  ///
  /// The view drops back at once, and its shadow goes. Answers the growth it
  /// had then.
  double release(double t) {
    advance(t);
    final grown = growthAt(t);
    _since = null;
    changed();
    return grown;
  }
}
