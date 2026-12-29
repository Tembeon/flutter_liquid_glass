import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/search_motion.dart';

/// The presentation of a search field stacked under a navigation bar: the
/// page and its field move up until the field sits under the status bar,
/// the field narrows and turns to glass, the close button arrives, and the
/// bar's title and items fade out in time, not by how far the page has
/// risen.
///
/// Times are seconds on the clock's timeline.
///
/// Fitted to an iPhone 16 Pro: its springs (search passport, "Spec -
/// stacked lift with bar buttons").
///
/// See also:
///
///  * [SearchMotion], the toolbar's search field.
///  * `GlassNavigationBar`, the bar the field is stacked under.
final class StackedSearchMotion({
  required final MotionValue<double> _barFade,
  final bool _presented = false,
  super.clock,
}) extends Motion {
  /// Creates the motion of a field that stands `presented` or at rest and fades
  /// the navigation bar's large title and items through `barFade`, 1 there to 0
  /// gone.
  this {
    final from = _presented ? 1.0 : 0.0;
    _shown = own(
      MotionValue<double>(from, spring: SearchTuning.stackedSpring),
    );
    _glass = own(
      MotionValue<double>(from, spring: SearchTuning.stackedGlassSpring),
    );
  }

  /// How far the field is presented: 0 at rest under the bar, 1 under the
  /// status bar.
  double get shown => _shown.valueAt(now);
  late final MotionValue<double> _shown;

  /// How far the field's plain fill has turned to glass, 0 to 1.
  double get glass => _glass.valueAt(now);
  late final MotionValue<double> _glass;

  /// Presents the field at time [t].
  void present(double t) {
    advance(t);
    _shown.retarget(t, 1);
    _glass.retarget(t, 1);
    _barFade.retarget(t, 0, spring: SearchTuning.stackedFadeOutSpring);
  }

  /// Sends the field back at time [t].
  void dismiss(double t) {
    advance(t);
    _shown.retarget(t, 0);
    _glass.retarget(t, 0);
    _barFade.retarget(
      t,
      1,
      spring: SearchTuning.stackedFadeInSpring,
      delay: SearchTuning.stackedFadeInDelay,
    );
  }
}
