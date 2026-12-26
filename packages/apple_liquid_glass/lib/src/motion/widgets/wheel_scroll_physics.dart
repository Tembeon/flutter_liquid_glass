import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/widgets.dart';

/// Scroll physics that rest on items or pages, and that a mouse wheel moves on
/// from one to the next.
///
/// UIKit: a paging scroll view under a mouse. Flutter: none; a
/// [PageScrollPhysics] goes back to its page after every step of a wheel that
/// is shorter than half of it.
///
/// A step of the wheel is let go as it is made, at rest. A finger that lets go
/// there means the nearer item; a wheel, which has no way to go on, means the
/// next one. Mix it in, tell it of each move of a finger, and ask it for the
/// stop:
///
/// ```dart
/// class CardPhysics extends ScrollPhysics with WheelScrollPhysics {
///   const CardPhysics({super.parent});
///
///   static const double _card = 300;
///
///   @override
///   CardPhysics applyTo(ScrollPhysics? ancestor) =>
///       CardPhysics(parent: buildParent(ancestor));
///
///   @override
///   double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
///     fingerMoves(position);
///     return super.applyPhysicsToUserOffset(position, offset);
///   }
///
///   @override
///   Simulation? createBallisticSimulation(
///     ScrollMetrics position,
///     double velocity,
///   ) {
///     if (position.outOfRange) {
///       return super.createBallisticSimulation(position, velocity);
///     }
///     final nearest = ((position.pixels + velocity / 4) / _card).round() * _card;
///     final stop = stopFor(position, nearest: nearest, extent: _card);
///     return ScrollSpringSimulation(spring, position.pixels, stop, velocity);
///   }
/// }
/// ```
///
/// Not measured: what a wheel does to a paging view of iOS.
///
/// See also:
///
///  * `SnapScrollPhysics` and `GlassPageScrollPhysics`, which do this.
mixin WheelScrollPhysics on ScrollPhysics {
  static final Expando<_Rest> _rests = Expando('where a scroll rests');

  static _Rest _restOf(ScrollMetrics position) => _rests[position] ??= _Rest();

  /// A finger moves [position], and will let go of it: called from
  /// [applyPhysicsToUserOffset].
  @protected
  void fingerMoves(ScrollMetrics position) =>
      _restOf(position).hasFinger = true;

  /// Where [position] comes to rest: [nearest], the place these physics choose
  /// for what a finger lets go of, or the next one where a wheel has moved it
  /// out of the one it rests in or goes to. The places lie [extent] apart from
  /// [origin] on.
  ///
  /// The ends of the content are such places too. It is to be called once for
  /// each [createBallisticSimulation] that ends in one.
  @protected
  double stopFor(
    ScrollMetrics position, {
    required double nearest,
    required double extent,
    double origin = 0,
  }) {
    final rest = _restOf(position);
    final last = rest.stop;
    final isWheel = !rest.hasFinger && _isStep(position);
    rest.hasFinger = false;
    var stop = nearest;
    if (isWheel && last != null) {
      final way = switch ((position as ScrollPosition).userScrollDirection) {
        ScrollDirection.reverse => 1,
        ScrollDirection.forward => -1,
        ScrollDirection.idle => 0,
      };
      // Steps that come while it is still on its way there add nothing to it:
      // a wheel that turns smoothly makes many.
      if ((nearest - last) * way <= 0) {
        // An end of the content is a place too, between two others.
        final at = (last - origin) / extent * way;
        stop = (position.pixels - last) * way > precisionErrorTolerance
            ? origin +
                  ((at + precisionErrorTolerance).floor() + 1) * way * extent
            : last;
      }
    }
    return rest.stop = stop.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
  }

  // Whether the scroll view moves with no simulation and no finger, which a
  // jump or a new size does at rest.
  static bool _isStep(ScrollMetrics position) =>
      position is ScrollPosition &&
      position.isScrollingNotifier.value &&
      position.userScrollDirection != ScrollDirection.idle;
}

// Where a scroll position rests or goes, and whether a finger has it.
class _Rest() {
  double? stop;
  bool hasFinger = false;
}
