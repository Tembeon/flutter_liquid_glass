import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// How far a page is up, as its offset: 0 at rest and negative while lifted.
///
/// The content of one scroll view may go up by less, as the one under a large
/// title that it was scrolled past: that content had none of its page taken by
/// the title, and gets none back.
@internal
final class PageRise() extends ValueNotifier<double> {
  this : super(0);

  ScrollPosition? _scrolled;
  double _by = 0;
  final _back = Expando<double>();

  /// Lifts the page to [value], with the content of [scrolled] down [by] in it.
  void lift(double value, {ScrollPosition? scrolled, double by = 0}) {
    final stays = value == this.value;
    if (stays && by == _by && identical(scrolled, _scrolled)) return;
    _scrolled = scrolled;
    _by = by;
    this.value = value;
    if (stays) notifyListeners();
  }

  /// How far the content of [position] has been scrolled back so far for the
  /// lift.
  double backOf(ScrollPosition? position) =>
      position == null ? 0 : _back[position] ?? 0;

  // How far the content of [position] is still to be scrolled back from where
  // it stands.
  double _owes(ScrollPosition position) =>
      (identical(position, _scrolled) ? _by : 0.0) - backOf(position);

  double _takeBack(ScrollPosition position) {
    final by = _owes(position);
    _back[position] = backOf(position) + by;
    return by;
  }

  // The scroll view of [from] goes on from there in [to].
  void _goOn(ScrollPosition from, ScrollPosition to) => _back[to] = _back[from];
}

/// The room of a page's content, taller by as much as [lift] has the page
/// higher: the content ends where the page does, however high it stands.
@internal
class const LiftedRoom({
  /// How far the page is up.
  required final PageRise lift,
  required final Widget child,
  super.key,
}) extends StatelessWidget {
  /// Lays [child] out down to where the page ends.
  this;

  /// The lift of the room [context] stands in, or null.
  static PageRise? liftOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_LiftScope>()?.lift;

  @override
  Widget build(BuildContext context) => _LiftScope(
    lift: lift,
    child: _LiftedBox(lift: lift, child: child),
  );
}

class const _LiftScope({
  required final PageRise lift,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_LiftScope oldWidget) => lift != oldWidget.lift;
}

class const _LiftedBox({
  required final PageRise lift,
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

class _RenderLiftedBox(var PageRise _lift)
    extends RenderProxyBox
    with RenderMotionFollowMixin {
  this {
    motionFollow.hear([(_lift, markNeedsLayout)]);
  }

  PageRise get lift => _lift;
  set lift(PageRise value) {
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

double _roomOf(PageRise lift) => math.max(0, -lift.value);

/// The room of a scroll view on a page that a [LiftedRoom] holds: as much of
/// what the lift gave as the content has something to show in.
///
/// So the content goes up with the page wherever it is scrolled to: at its end
/// too, which leaves the page's until the content is scrolled back over it.
@internal
class const LiftedScrollRoom({
  /// How far the page is up.
  required final PageRise lift,

  /// The position of the scroll view.
  required final ScrollPosition position,

  /// The scroll view.
  required final Widget child,
  super.key,
}) extends StatelessWidget {
  /// Lays [child] out as high as its content reaches.
  this;

  @override
  Widget build(BuildContext context) => _LiftedScroll(
    lift: lift,
    position: position,
    child: Builder(
      builder: (context) => NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) {
          if (notification.depth == 0) {
            context
                .findAncestorRenderObjectOfType<_RenderLiftedScroll>()
                ?.follow();
          }
          return false;
        },
        child: child,
      ),
    ),
  );
}

class const _LiftedScroll({
  required final PageRise lift,
  required final ScrollPosition position,
  required Widget super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderLiftedScroll createRenderObject(BuildContext context) =>
      _RenderLiftedScroll(lift, position)..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLiftedScroll renderObject,
  ) => renderObject
    ..lift = lift
    ..position = position
    ..following = followsMotion(context);
}

class _RenderLiftedScroll(
  var PageRise _lift,
  var ScrollPosition _position,
) extends RenderProxyBox with RenderMotionFollowMixin {
  this {
    motionFollow.hear([(_lift, _lifted)]);
  }

  double _room = 0;
  double _height = 0;
  // Whether the scroll view grows with the room: one of a height of its own
  // does not.
  bool _grows = false;
  // How much of the room the scroll view has.
  double _taken = 0;
  // Where it was left, and how long its content was.
  double? _pixels;
  double _laidOut = 0;

  double get _length => _position.hasContentDimensions
      ? _position.maxScrollExtent + _position.viewportDimension
      : 0;

  PageRise get lift => _lift;
  set lift(PageRise value) {
    if (identical(value, _lift)) return;
    _lift = value;
    motionFollow.hear([(_lift, _lifted)]);
    markNeedsLayout();
  }

  // The page lays the scroll view out for a room of another height alone, and
  // the bars may come to follow it while the page is up.
  void _lifted() {
    if (_lift._owes(_position) == 0) return;
    markNeedsLayout();
    // In a room of the same height it would not hear that it is scrolled.
    _viewportIn(child)?.markNeedsLayout();
  }

  static RenderObject? _viewportIn(RenderObject? object) {
    if (object is RenderAbstractViewport) return object;
    RenderObject? found;
    object?.visitChildren((child) => found ??= _viewportIn(child));
    return found;
  }

  ScrollPosition get position => _position;
  set position(ScrollPosition value) {
    if (identical(value, _position)) return;
    _lift._goOn(_position, value);
    if (attached) _position.removeListener(follow);
    _position = value;
    if (attached) value.addListener(follow);
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _position.addListener(follow);
  }

  @override
  void detach() {
    _position.removeListener(follow);
    super.detach();
  }

  /// Gives the scroll view the room that its content has come to reach into.
  void follow() {
    if (_taken >= _room) return;
    if (_position.pixels != _pixels || (_length - _laidOut).abs() > _hair) {
      markNeedsLayout();
    }
  }

  // As much of [_room] as the scroll view takes with [below] of its content
  // under where the page ends without its lift: under a finger and on its way
  // [atLeast] what it has.
  //
  // Less a hair: by a rounding past the end of its content, a scroll view would
  // not be kept in it any more.
  double _reached(double below, {required double? atLeast}) =>
      _room == 0 || below >= _room
      ? _room
      : math.min(math.max(below - _hair, atLeast ?? -_hair), _room);

  static const _hair = precisionErrorTolerance;

  void _scrollTo(double pixels) {
    final by = pixels - _position.pixels;
    if (by != 0) _position.correctBy(by);
  }

  void _layOut(double height) => child!.layout(
    constraints.copyWith(minHeight: height, maxHeight: height),
    parentUsesSize: true,
  );

  @override
  void performLayout() {
    if (!constraints.hasTightHeight) {
      super.performLayout();
      return;
    }
    final height = constraints.maxHeight;
    final room = math.min(_roomOf(_lift), height);
    if (room != _room) _grows = height != _height;
    _room = room;
    _height = height;
    size = constraints.biggest;
    final had = _taken;
    _taken = room;
    final rest = height - room;
    if (!_grows || !_position.hasPixels || !_position.hasContentDimensions) {
      _layOut(height);
    } else {
      final atLeast = _position.pixels != _pixels || _position.outOfRange
          ? had
          : null;
      final past = math.max<double>(
        0,
        _position.pixels - _position.maxScrollExtent,
      );
      final up = _position.axisDirection == AxisDirection.up;
      final back = _lift._takeBack(_position);
      final at = _position.pixels + (up ? back : -back);
      if (up) {
        final below = at - _position.minScrollExtent + had;
        _taken = _reached(below, atLeast: atLeast);
        _scrollTo(at + had - _taken);
      } else {
        _scrollTo(at);
        // Where the content ends is known once it is laid out.
        _layOut(height);
        final (first, last) = (
          _position.minScrollExtent,
          _position.maxScrollExtent,
        );
        _taken = _reached(
          last > first ? last + room - at : double.infinity,
          atLeast: atLeast,
        );
        if (_taken < room || at > last + past) {
          _taken = math.min(_taken, room - _hair);
          _scrollTo(math.min(at, last + room - _taken + past));
        }
      }
      _layOut(rest + _taken);
    }
    _pixels = _position.hasPixels ? _position.pixels : null;
    _laidOut = _length;
  }

  // Under its content the scroll view takes what it takes between its rows.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final height = child!.size.height;
    if (position.dy < height) {
      return super.hitTestChildren(result, position: position);
    }
    final edge = BoxHitTestResult();
    child!.hitTest(
      edge,
      position: Offset(position.dx, height - precisionErrorTolerance),
    );
    final path = edge.path.toList();
    final viewport = path.lastIndexWhere(
      (entry) => entry.target is RenderAbstractViewport,
    );
    final around = path
        .skip(viewport + 1)
        .map((entry) => entry.target)
        .whereType<RenderBox>();
    for (final box in around) {
      result.add(BoxHitTestEntry(box, position));
    }
    return around.isNotEmpty;
  }
}
