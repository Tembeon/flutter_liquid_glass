import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scroll.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Scrolls a scroll view while something a finger carries is held at an end of
/// what it shows between the bars.
///
/// UIKit: a table's or a collection's scroll under a drag. Flutter:
/// [EdgeDraggingAutoScroller], which scrolls here at the speed of Flutter's
/// own reorderable lists. UIKit's was not measured.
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

  // The default of Flutter's reorderable lists.
  static const double _perPoint = 50;

  final double _from;
  final MotionFollow _follow = MotionFollow.widget(following: true);
  late final EdgeDraggingAutoScroller _scroller = EdgeDraggingAutoScroller(
    scrollable,
    velocityScalar: _perPoint,
    onScrollViewScrolled: () {
      if (scrollable.mounted && _hear()) onScrolled();
    },
  );

  // A scroll view given other physics scrolls on by another position, which
  // says so to no one: it is asked for with each move and each scroll.
  ScrollPosition? _heard;

  bool _hear() {
    final position = scrollable.position;
    if (identical(position, _heard)) return false;
    _heard = position;
    _follow.hear([(position, onScrolled)]);
    return true;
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
    final box = scrollable.context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    _hear();
    final bars = _barsOver(scrollable);
    final vertical =
        axisDirectionToAxis(scrollable.axisDirection) == Axis.vertical;
    final extent = vertical
        ? rect.height + bars.vertical
        : rect.width + bars.horizontal;
    if (extent > (vertical ? box.size.height : box.size.width)) return stop();
    _scroller.startAutoScrollIfNecessary(
      vertical
          ? Rect.fromLTRB(0, rect.top - bars.top, 0, rect.bottom + bars.bottom)
          : Rect.fromLTRB(rect.left - bars.left, 0, rect.right + bars.right, 0),
    );
  }

  /// Stops scrolling, as when the finger leaves the scroll view.
  void stop() => _scroller.stopAutoScroll();

  /// Stops scrolling and hearing the scroll view.
  void dispose() {
    stop();
    _follow.detach();
  }
}

// What the bars cover of [scrollable].
EdgeInsets _barsOver(ScrollableState scrollable) =>
    scrollable.context
        .getInheritedWidgetOfExactType<MediaQuery>()
        ?.data
        .padding ??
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
