import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/gestures.dart' show GestureBinding;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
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
/// next one. Steps that follow each other closely are one scroll, as a wheel
/// that turns fast makes and, on the web, two fingers on a trackpad: it goes to
/// the item nearest to where they add up to, the next one at least, and what it
/// passes on the way there turns no more. Mix it in, tell it of each move of a
/// finger, and ask it for the stop:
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
///     final stop = stopFor(
///       position,
///       nearest: (offset) =>
///           ((offset + velocity / 4) / _card).round() * _card,
///       extent: _card,
///     );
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

  /// The seconds between two steps of one scroll at most. NEAR: longer than the
  /// frames between those of a trackpad and shorter than the time between two
  /// notches turned one by one.
  static const _oneScroll = 0.1;

  /// A finger moves [position], and will let go of it: called from
  /// [applyPhysicsToUserOffset].
  @protected
  void fingerMoves(ScrollMetrics position) =>
      _restOf(position).hasFinger = true;

  // The scroll view asks right before each step of a wheel, the one word it
  // has for its physics on where the step begins.
  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) {
    if (_betweenFrames) _restOf(position).stepFrom = position.pixels;
    return super.shouldAcceptUserOffset(position);
  }

  // When a wheel turns. The layout of a frame asks too, and lets go again of
  // what is on its way.
  static bool get _betweenFrames =>
      SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle;

  /// Where [position] comes to rest: the place [nearest] gives for its offset,
  /// which these physics choose for what a finger lets go of, or one a wheel
  /// takes it to. The places lie [extent] apart from [origin] on.
  ///
  /// The ends of the content are such places too. It is to be called once for
  /// each [createBallisticSimulation] that ends in one.
  @protected
  double stopFor(
    ScrollMetrics position, {
    required double Function(double offset) nearest,
    required double extent,
    double origin = 0,
  }) {
    final rest = _restOf(position);
    final last = rest.stop;
    final way = rest.hasFinger ? 0 : _wayOfStep(position);
    final stepFrom = rest.stepFrom;
    rest
      ..hasFinger = false
      ..stepFrom = null;

    // The place nearest to [to], but one beyond [from] once it has moved on
    // from there, or [from] while it is still on its way there.
    double beyond(double from, double to) {
      final there = nearest(to);
      if ((there - from) * way > 0) return there;
      if ((position.pixels - from) * way <= precisionErrorTolerance) {
        return from;
      }
      // An end of the content is a place too, between two others.
      final at = (from - origin) / extent * way;
      return origin +
          ((at + precisionErrorTolerance).floor() + 1) * way * extent;
    }

    final double stop;
    if (way == 0 || last == null) {
      rest.scroll = null;
      stop = nearest(position.pixels);
    } else if (!_betweenFrames) {
      // New dimensions on its way: it goes on to its stop where that is still
      // one, and an end that moved is none.
      final at = (last - origin) / extent;
      final stays =
          (at - at.round()).abs() <= precisionErrorTolerance ||
          last == position.minScrollExtent ||
          last == position.maxScrollExtent;
      stop = stays ? last : nearest(position.pixels);
    } else if (stepFrom == null) {
      stop = beyond(last, position.pixels);
    } else {
      var scroll = rest.scroll;
      if (scroll == null ||
          scroll.way != way ||
          scroll.sinceStep.elapsedMicroseconds / 1e6 > _oneScroll) {
        scroll = rest.scroll = _WheelScroll(last, way);
      }
      scroll
        ..covered += position.pixels - stepFrom
        ..sinceStep.reset();
      stop = beyond(scroll.from, scroll.from + scroll.covered);
    }
    return rest.stop = stop.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
  }

  // Which way the scroll view moves with no simulation and no finger, or 0
  // where it does not, as after a jump or a new size at rest.
  static int _wayOfStep(ScrollMetrics position) =>
      position is ScrollPosition && position.isScrollingNotifier.value
      ? switch (position.userScrollDirection) {
          ScrollDirection.reverse => 1,
          ScrollDirection.forward => -1,
          ScrollDirection.idle => 0,
        }
      : 0;
}

// Where a scroll position rests or goes, and what moves it.
class _Rest() {
  double? stop;
  bool hasFinger = false;
  double? stepFrom;
  _WheelScroll? scroll;
}

// Steps of a wheel one after another, on from where the one before them left
// it.
class _WheelScroll(final double from, final int way) {
  double covered = 0;
  final Stopwatch sinceStep = GestureBinding.instance.samplingClock.stopwatch()
    ..start();
}
