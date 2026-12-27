import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/widgets.dart'
    show MotionClockScope, revealOffsetOf;
import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:apple_liquid_glass/src/raw/reveal_insets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// How long what a text shows takes to scroll into view, as Flutter scrolls its
/// caret there.
@internal
const Duration caretRevealDuration = Duration(milliseconds: 100);

/// The curve it goes there on.
@internal
const Curve caretRevealCurve = Curves.fastOutSlowIn;

/// The glide that brings what a text shows into view, which the keyboard comes
/// into the middle of.
///
/// Flutter glides there as the text takes the focus, and in every frame of the
/// keyboard goes there at once: the first of those would end the glide in one
/// jump. They go on with it instead, to where the text has to be by then, until
/// its time is over. A text that kept the focus out of view glides from the
/// first of those frames.
@internal
class RevealGlide(final BuildContext _context) {
  Duration _duration = caretRevealDuration;
  Curve _curve = caretRevealCurve;

  // The part of its time that the glide is in: in the frame of _since, or in
  // the next one while that is null.
  double _part = 1;
  Duration? _since;

  /// Hears that the scroll views around the text glide to what it shows, over
  /// [duration] on [curve].
  void start(Duration duration, Curve curve) {
    _duration = duration;
    _curve = curve;
    _goesOnFrom(0);
  }

  void _goesOnFrom(double part) {
    _part = part;
    _since = null;
    // An animation counts from the first frame it is drawn in.
    SchedulerBinding.instance.scheduleFrameCallback(
      (time) => _since ??= time,
      scheduleNewFrame: false,
    );
  }

  /// Goes on with the glide after a frame, to where [rect] of [text] is in view
  /// now: by the next frame's share of what is left at once, and by the rest on
  /// its own. False where less than a frame of it is left then, or nothing
  /// glides and the text only has to keep above the keyboard.
  bool goOn(RenderObject text, Rect rect) {
    final time = SchedulerBinding.instance.currentFrameTimeStamp;
    final past = time - (_since ?? time);
    var now = _part + past.inMicroseconds / _duration.inMicroseconds;
    final glides = now < 1;
    if (!glides) {
      _duration = caretRevealDuration;
      _curve = caretRevealCurve;
      now = 0;
    }
    final period = MotionClockScope.of(_context).framePeriod;
    final takes = _duration.inMicroseconds;
    final frame = period * Duration.microsecondsPerSecond / takes;
    final next = now + frame;
    if (next + frame > 1) {
      _part = 1;
      return false;
    }
    final ways = <(ScrollPosition, double)>[];
    final share = _After(_curve, now).transform(frame / (1 - now));
    var (box, shown, inside) = (text, rect, _context);
    var view = _context.findAncestorStateOfType<ScrollableState>();
    while (view != null) {
      final position = view.position;
      final around = view.context.findRenderObject()! as RenderBox;
      final place = MatrixUtils.transformRect(
        transformBetween(box, around),
        shown,
      );
      // As Flutter does, a page keeps its place, and a scroll view around this
      // one shows the edge of it that the text comes to.
      if (position.allowImplicitScrolling) {
        final to = revealOffsetOf(position, box, rect: shown);
        if (to != position.pixels) ways.add((position, to));
        shown = place.shift(
          axisDirectionToAxis(position.axisDirection) == Axis.vertical
              ? Offset(0, _wayInto(around.size.height, place.top, place.bottom))
              : Offset(_wayInto(around.size.width, place.left, place.right), 0),
        );
      } else {
        shown = place;
      }
      shown = RevealInsets.past(inside, view.context).inflateRect(shown);
      (box, inside) = (around, view.context);
      view = view.context.findAncestorStateOfType<ScrollableState>();
    }
    if (!glides && !ways.any(_leaps)) return false;
    for (final (position, to) in ways) {
      final from = position.pixels;
      position
        ..jumpTo(from + (to - from) * share)
        ..animateTo(
          to,
          duration: _duration * (1 - next),
          curve: _After(_curve, next),
        ).ignore();
    }
    _goesOnFrom(next);
    return true;
  }

  // Whether the keyboard alone does not ask for a way: it comes over a page
  // from below, and has come no further than it stands high.
  bool _leaps((ScrollPosition, double) way) {
    final (position, to) = way;
    final by = to - position.pixels;
    final view = View.of(_context);
    final keyboard = view.viewInsets.bottom / view.devicePixelRatio;
    return switch (position.axisDirection) {
      AxisDirection.down => by < 0 || by > keyboard,
      AxisDirection.up => by > 0 || -by > keyboard,
      AxisDirection.left || AxisDirection.right => true,
    };
  }
}

// The least way that brings what goes from [start] to [end] into a view of
// [extent], or has it fill that view.
double _wayInto(double extent, double start, double end) {
  final (first, last) = (-start, extent - end);
  return clampDouble(0, math.min(first, last), math.max(first, last));
}

// What [curve] still has to go after [part] of its time.
final class const _After(final Curve curve, final double part) extends Curve {
  @override
  double transformInternal(double t) {
    final gone = curve.transform(part);
    // A curve may be at its end before its time is over.
    if (gone == 1) return t;
    return (curve.transform(part + (1 - part) * t) - gone) / (1 - gone);
  }
}
