import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The room of a page's content, taller by as much as [lift] has the page
/// higher: the content ends where the page does, however high it stands.
@internal
class const LiftedRoom({
  /// The page's offset, 0 at rest and negative while lifted.
  required final ValueListenable<double> lift,
  required final Widget child,
  super.key,
}) extends StatelessWidget {
  /// Lays [child] out down to where the page ends.
  this;

  /// The lift of the room [context] stands in, or null.
  static ValueListenable<double>? liftOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_LiftScope>()?.lift;

  @override
  Widget build(BuildContext context) => _LiftScope(
    lift: lift,
    child: _LiftedBox(lift: lift, child: child),
  );
}

class const _LiftScope({
  required final ValueListenable<double> lift,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_LiftScope oldWidget) => lift != oldWidget.lift;
}

class const _LiftedBox({
  required final ValueListenable<double> lift,
  required Widget super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderLiftedBox createRenderObject(BuildContext context) =>
      _RenderLiftedBox(lift)..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLiftedBox renderObject,
  ) => renderObject
    ..lift = lift
    ..following = followsMotion(context);
}

class _RenderLiftedBox(var ValueListenable<double> _lift)
    extends RenderProxyBox
    with RenderMotionFollowMixin {
  this {
    motionFollow.hear([(_lift, markNeedsLayout)]);
  }

  ValueListenable<double> get lift => _lift;
  set lift(ValueListenable<double> value) {
    if (identical(value, _lift)) return;
    _lift = value;
    motionFollow.hear([(_lift, markNeedsLayout)]);
    markNeedsLayout();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    child!.layout(
      BoxConstraints.tight(Size(size.width, size.height + _roomOf(_lift))),
    );
  }

  // What passes the bottom of the box is what the lift has on the page.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      hitTestChildren(result, position: position);
}

double _roomOf(ValueListenable<double> lift) => math.max(0, -lift.value);

/// The physics of a scroll view in a [LiftedRoom], which goes back to where it
/// stood as the page does.
///
/// A lifted page shows more of the content, so a scroll view near its end
/// scrolls back to stay at it. The way it came goes with the room, unless it
/// was scrolled meanwhile.
@internal
class const LiftedRoomScrollPhysics._(
  // What the room took of the scroll, null where none is around it.
  final _Taken? _taken, {
  super.parent,
}) extends ScrollPhysics {
  static final _ofScrollable = Expando<_Taken>('LiftedRoomScrollPhysics');

  /// The physics of the scroll view at [scrollable] on [physics]: with the
  /// room of the page that has [lift], or with none.
  static ScrollPhysics over(
    ScrollPhysics physics, {
    required BuildContext scrollable,
    required ValueListenable<double>? lift,
  }) {
    // From a [GlassContentScroll] around another.
    for (ScrollPhysics? on = physics; on != null; on = on.parent) {
      if (on is LiftedRoomScrollPhysics) return physics;
    }
    if (lift == null) return LiftedRoomScrollPhysics._(null, parent: physics);
    final held = _ofScrollable[scrollable];
    final taken = held != null && identical(held.lift, lift)
        ? held
        : _ofScrollable[scrollable] = _Taken(lift);
    return LiftedRoomScrollPhysics._(taken, parent: physics);
  }

  @override
  LiftedRoomScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      LiftedRoomScrollPhysics._(_taken, parent: buildParent(ancestor));

  @override
  bool get allowUserScrolling => parent?.allowUserScrolling ?? true;

  @override
  bool get allowImplicitScrolling => parent?.allowImplicitScrolling ?? true;

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) {
    double adjusted(ScrollMetrics from, ScrollMetrics to) =>
        super.adjustPositionForNewDimensions(
          oldPosition: from,
          newPosition: to,
          isScrolling: isScrolling,
          velocity: velocity,
        );
    final taken = _taken;
    if (taken == null) return adjusted(oldPosition, newPosition);
    // In a glide or past its end the scroll has a way of its own.
    if (velocity != 0 || oldPosition.outOfRange) {
      taken.letGo();
      return adjusted(oldPosition, newPosition);
    }
    return taken.adjust(oldPosition, newPosition, adjusted);
  }

  @override
  bool operator ==(Object other) =>
      other is LiftedRoomScrollPhysics &&
      identical(other._taken, _taken) &&
      other.parent == parent;

  @override
  int get hashCode => Object.hash(_taken, parent);
}

class _Taken(final ValueListenable<double> lift) {
  double _room = 0;
  double _pixels = 0;
  // Where the scroll was left, to know whether something else moved it.
  double? _left;

  void letGo() {
    _room = _roomOf(lift);
    _pixels = 0;
  }

  double adjust(
    ScrollMetrics from,
    ScrollMetrics to,
    double Function(ScrollMetrics from, ScrollMetrics to) adjusted,
  ) {
    final (roomBefore, room) = (_room, _roomOf(lift));
    // A scroll view the room did not grow has nothing to get back from it.
    if (to.pixels != _left ||
        (room == 0 && from.viewportDimension == to.viewportDimension)) {
      _pixels = 0;
    }
    final at = adjusted(_without(roomBefore, from), _without(room, to));
    final left = room == 0 ? at : math.min(at, to.maxScrollExtent);
    _room = room;
    _pixels = at - left;
    return _left = left;
  }

  // The scroll as it would be with the page not lifted.
  ScrollMetrics _without(double room, ScrollMetrics metrics) =>
      room == 0 && _pixels == 0
      ? metrics
      : metrics.copyWith(
          pixels: metrics.pixels + _pixels,
          maxScrollExtent: metrics.maxScrollExtent + room,
          viewportDimension: math.max(0, metrics.viewportDimension - room),
        );
}
