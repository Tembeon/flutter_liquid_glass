import 'dart:math' as math;

import 'package:apple_liquid_glass/src/motion/animation/clock.dart';
import 'package:apple_liquid_glass/src/motion/animation/loop.dart';
import 'package:apple_liquid_glass/src/motion/animation/motion.dart';
import 'package:apple_liquid_glass/src/motion/animation/selection.dart';
import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scroll.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Scrolls a scroll view while something a finger carries is held at an end of
/// what it shows between the bars.
///
/// UIKit: a table's or a collection's scroll under a drag. Flutter:
/// [EdgeDraggingAutoScroller], at the speed it has in Flutter's own reorderable
/// lists, here the same at every frame rate. UIKit's was not measured.
///
/// Give it where the carried thing is with every move of the finger
/// ([carry]); it scrolls on by itself while the finger rests at an end, and
/// tells of each scroll, for what the finger is over then has changed.
///
/// See also:
///
///  * `MotionDragSource`, whose drags scroll what they are over by it.
final class MotionEdgeScroll({
  /// The scroll view it scrolls.
  required final ScrollableState scrollable,

  /// Called with every scroll of [scrollable] until [dispose].
  required final VoidCallback onScrolled,
}) {
  /// Starts to hear the scrolls of [scrollable].
  this : _from = scrollable.position.pixels {
    _follow.attach();
    _hear();
  }

  // The points a second for each point past the end, and the most points that
  // count: the defaults of Flutter's reorderable lists.
  static const double _perPoint = 50;
  static const double _most = 20;

  // How much speed it gains in a second: all of it in a fifth of one, where
  // Flutter's lists set off at once. Not measured.
  static const double _gain = _perPoint * _most / 0.2;

  final double _from;
  final MotionFollow _follow = MotionFollow.widget(following: true);
  Rect? _held;
  late final MotionClock _clock = MotionClockScope.of(scrollable.context);
  late final _EdgeMotion _motion = _EdgeMotion(clock: _clock);
  late final MotionSelection<double> _frames = _motion.select(
    (motion) => motion.now,
  );
  double _time = 0;
  double _speed = 0;

  // A scroll view given other physics scrolls on by another position, which
  // says so to no one: it is asked for with each move and each scroll.
  ScrollPosition? _heard;

  void _hear() {
    final position = scrollable.position;
    if (identical(position, _heard)) return;
    _heard = position;
    _follow.hear([(position, onScrolled), (_frames, _scroll)]);
  }

  /// How far the scroll view has scrolled since the start.
  double get scrolled =>
      scrollable.mounted ? scrollable.position.pixels - _from : 0;

  /// What is carried lies at [rect], in global coordinates: past an end of what
  /// shows between the bars it scrolls the view, and stops when it is back.
  ///
  /// Nothing larger than what shows scrolls it.
  void carry(Rect rect) {
    if (!scrollable.mounted) return;
    _held = rect;
    _hear();
    if (_motion.loop.isMoving || _velocity == 0) return;
    _speed = 0;
    _time = _clock.frameTime;
    _motion.loop.wake(_time);
  }

  // By what the frame took: steps of a length of their own end between two
  // frames, and move the view by turns far and near.
  void _scroll() {
    final time = _clock.frameTime - _time;
    if (!_motion.loop.isMoving || time <= 0) return;
    _time += time;
    final velocity = _velocity;
    _motion.loop.isOn = velocity != 0;
    if (velocity == 0) return;
    _hear();
    final gain = _gain * time;
    _speed += (velocity - _speed).clamp(-gain, gain);
    final position = scrollable.position;
    final ScrollPosition(:pixels, :minScrollExtent, :maxScrollExtent) =
        position;
    // One pulled past its other end comes back from where it is.
    position.jumpTo(
      (pixels + _speed * time).clamp(
        math.min(pixels, minScrollExtent),
        math.max(pixels, maxScrollExtent),
      ),
    );
  }

  // How fast what is held has the view scroll now, in points a second.
  double get _velocity {
    final held = _held;
    if (held == null || !scrollable.mounted) return 0;
    final box = scrollable.context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return 0;
    final view = _barsOver(scrollable).deflateRect(_globalRect(box));
    final direction = scrollable.axisDirection;
    final (before, after, room) = switch (axisDirectionToAxis(direction)) {
      .vertical => (
        view.top - held.top,
        held.bottom - view.bottom,
        view.height - held.height,
      ),
      .horizontal => (
        view.left - held.left,
        held.right - view.right,
        view.width - held.width,
      ),
    };
    if (room < 0) return 0;
    final past = before > 0 ? -math.min(before, _most) : math.min(after, _most);
    if (before <= 0 && after <= 0 || past.abs() < 1) return 0;
    final velocity =
        _perPoint * (axisDirectionIsReversed(direction) ? -past : past);
    final ScrollPosition(:pixels, :minScrollExtent, :maxScrollExtent) =
        scrollable.position;
    return velocity < 0 && pixels <= minScrollExtent ||
            velocity > 0 && pixels >= maxScrollExtent
        ? 0
        : velocity;
  }

  /// Stops scrolling, as when the finger leaves the scroll view.
  void stop() => _held = null;

  /// Stops scrolling and hearing the scroll view.
  void dispose() {
    stop();
    _follow.detach();
  }
}

Rect _globalRect(RenderBox box) => MatrixUtils.transformRect(
  box.getTransformTo(null),
  Offset.zero & box.size,
);

// What the bars cover of [scrollable], which may lie clear of them: they stand
// at the edges of the largest box around it that has its padding, such as a
// page's.
EdgeInsets _barsOver(ScrollableState scrollable) {
  final padding = _paddingAt(scrollable.context);
  final view = scrollable.context.findRenderObject();
  if (padding == EdgeInsets.zero || view is! RenderBox || !view.hasSize) {
    return EdgeInsets.zero;
  }
  RenderBox? page;
  scrollable.context.visitAncestorElements((element) {
    if (_paddingAt(element) != padding) return false;
    if (element.renderObject case final RenderBox box when box.hasSize) {
      page = box;
    }
    return true;
  });
  if (page == null) return padding;
  final clear = padding.deflateRect(_globalRect(page!));
  final own = _globalRect(view);
  return EdgeInsets.fromLTRB(
    math.max(0, clear.left - own.left),
    math.max(0, clear.top - own.top),
    math.max(0, own.right - clear.right),
    math.max(0, own.bottom - clear.bottom),
  );
}

EdgeInsets _paddingAt(BuildContext context) =>
    context.getInheritedWidgetOfExactType<MediaQuery>()?.data.padding ??
    EdgeInsets.zero;

/// Scrolls [box], what is at [context], into view and clear of the bars over
/// the scroll view around it.
@internal
void showClearOfBars(BuildContext context, RenderBox box) {
  box.showOnScreen();
  final scrollable = context.findAncestorStateOfType<ScrollableState>();
  if (scrollable == null) return;
  final position = scrollable.position;
  final to = revealOffsetOf(position, box, covered: _barsOver(scrollable));
  if (to != position.pixels) position.jumpTo(to);
}

// Has the clock step for as long as something scrolls the view.
final class _EdgeMotion({super.clock}) extends Motion {
  late final loop = own(_EdgeLoop());
}

final class _EdgeLoop() extends MotionLoop {
  bool isOn = false;

  @override
  void wake(double t) {
    isOn = true;
    super.wake(t);
  }

  @override
  bool step(double t) => isOn;
}
