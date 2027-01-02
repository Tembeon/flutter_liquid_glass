import 'package:apple_liquid_glass/foundation.dart' show GlassStyle;
import 'package:apple_liquid_glass/motion/animation.dart' show Spring;
import 'package:apple_liquid_glass/src/foundation/clock_seconds.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_tuning.dart';
import 'package:flutter/foundation.dart';

export 'package:apple_liquid_glass/motion/animation.dart' show Spring;

part 'package:apple_liquid_glass/src/raw/menu_motion_style.style.g.dart';

/// The springs and the hold a glass menu moves on in place of the measured
/// iOS 27 ones; a null field leaves it to the theme's style, then the
/// measured motion.
///
/// Each field replaces one spring or delay of the law the menu runs, a
/// button's menu or a context menu, whose morphs differ. The rest of the
/// law stays measured: the fades, kicks and blurs that follow the springs.
/// Under Reduce Motion the menu opens and closes on the measured springs,
/// whatever [open] and [close] say.
///
/// Fidelity. UIKit gives an app no say over a menu's motion, so a menu on
/// other springs no longer moves as iOS's.
///
/// See also:
///
///  * `GlassMenuStyle.motion`, which holds it.
///  * `RawGlassMenuAnchor.motion`, which takes it.
@immutable
final class const GlassMenuMotionStyle({
  /// The spring the menu opens on, out of its source, unless Reduce Motion
  /// is on.
  ///
  /// Null keeps the measured one: the morph's eject spring, which differs
  /// between a button's menu and a context menu.
  final Spring? open,

  /// The spring the menu closes on, back into its source, unless Reduce
  /// Motion is on.
  ///
  /// Null keeps the measured one: the morph's absorb spring.
  final Spring? close,

  /// How long a finger rests on a menu's button before the menu opens under
  /// it without a release; 220 milliseconds by default.
  ///
  /// A context menu opens as its preview lifts, which this leaves as
  /// measured.
  final Duration? holdDelay,

  /// The spring a submenu card grows out of its row on and goes back into
  /// it on, at every depth.
  ///
  /// Null keeps the measured ones, which differ between the push out of the
  /// root menu, a push out of a card and the way back.
  final Spring? submenu,

  /// The spring the highlight slides on from one row to the next.
  final Spring? highlight,
}) with Diagnosticable, _$GlassMenuMotionStyle {
  /// Creates a style.
  this;

  /// The style between [a] and [b] at [t].
  static GlassMenuMotionStyle? lerp(
    GlassMenuMotionStyle? a,
    GlassMenuMotionStyle? b,
    double t,
  ) => _$lerpGlassMenuMotionStyle(a, b, t);
}

/// Package-internal members of [GlassMenuMotionStyle].
@internal
extension GlassMenuMotionStyleInternal on GlassMenuMotionStyle? {
  /// The law a menu on this motion runs: the measured button's menu, or the
  /// context menu when [context], with the springs and the hold it sets in
  /// their place.
  MenuTuning tuning({required bool context}) {
    final base = context ? MenuTuning.context : MenuTuning.standard;
    final motion = this;
    if (motion == null) return base;
    return base.copyWith(
      open: motion.open,
      close: motion.close,
      holdDuration: switch (motion.holdDelay) {
        final delay? => delay.inClockSeconds,
        null => null,
      },
      submenu: motion.submenu,
      highlight: motion.highlight,
    );
  }
}
