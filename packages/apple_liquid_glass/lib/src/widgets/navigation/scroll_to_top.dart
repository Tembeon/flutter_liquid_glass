import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/raw/scroll_from_top.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Takes [position] to the top of its content on UIKit's curve, as a tap on the
/// status bar does (`UIScrollView.scrollsToTop`).
///
/// Lazy lists on the way turn out longer or shorter than they were reckoned at,
/// and move the scroll offset or the end it goes to: each frame goes its share
/// of what is left, where [ScrollPosition.animateTo], which knows where it
/// stands by the time alone, would step over by all that they were off.
@internal
void scrollToTop(ScrollPosition position) {
  final from = position.pixels;
  final to = position.downward(position.topEnd);
  if (position is! ScrollPositionWithSingleContext ||
      (from - to).abs() < position.physics.toleranceFor(position).distance) {
    position
        .animateTo(
          to,
          duration: ScrollToTopCurve.duration,
          curve: const ScrollToTopCurve(),
        )
        .ignore();
    return;
  }
  position.beginActivity(
    _ToTop(position, from: from, to: to, vsync: position.context.vsync),
  );
}

class _ToTop(
  super.position, {
  required final double from,
  required final double to,
  required super.vsync,
}) extends DrivenScrollActivity {
  this
    : super(
        from: from,
        to: to,
        duration: ScrollToTopCurve.duration,
        curve: const ScrollToTopCurve(),
      );

  // How much of the way was left at the last frame.
  double _left = 1;

  @override
  bool applyMoveTo(double value) {
    final position = delegate as ScrollPosition;
    final left = (value - to) / (from - to);
    final end = position.downward(position.topEnd);
    final now = _left == 0 ? end : end + (position.pixels - end) * left / _left;
    _left = left;
    return super.applyMoveTo(now);
  }
}
