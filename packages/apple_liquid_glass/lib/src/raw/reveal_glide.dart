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

/// How long a page takes to bring a text in the focus into view, as UIKit
/// animates the offset of a scroll view.
///
/// Measured on the iOS 27.3 simulator, for ways of 110 to 516 points back from
/// under a navigation bar and up from under the keyboard.
@internal
const Duration fieldRevealDuration = Duration(milliseconds: 300);

/// The curve it goes there on: half a wave of a cosine, to 0.03 % of the way.
/// `Curves.easeInOutSine` is up to 2 % away from it.
@internal
const Curve fieldRevealCurve = Cubic(0.3642, 0, 0.6358, 1);

/// How long the keyboard has to stand still before the page brings the text in
/// the focus above it.
///
/// Measured on the iOS 27.3 simulator: the page stands while the keyboard
/// rises, and sets out 0.03 s after it.
@internal
const Duration keyboardRestPause = Duration(milliseconds: 30);

/// The glide that brings what a text shows into view.
///
/// Flutter glides there as the text takes the focus, and in every frame of the
/// keyboard goes there at once. On iOS the page goes twice: as the text takes
/// the focus, to where it shows without the keyboard, and once the keyboard
/// stands, to where it shows above that.
@internal
class RevealGlide(final BuildContext _context) {
  Duration _duration = fieldRevealDuration;
  Curve _curve = fieldRevealCurve;

  // The part of its time that the glide is in: in the frame of _since, or in
  // the next one while that is null.
  double _part = 1;
  Duration? _since;

  // What waits for the keyboard to stand still, where that was last seen, and
  // since when it is there.
  VoidCallback? _next;
  late double _keyboard;
  late Duration _stands;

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

  /// Calls [then], in place of what still waits, after the frame in which the
  /// keyboard, which moved in this one, has stood still for
  /// [keyboardRestPause].
  void onceKeyboardStands(VoidCallback then) {
    final waits = _next != null;
    _next = then;
    _keyboardMoved();
    if (!waits) _lookAgain();
  }

  double get _keyboardNow => View.of(_context).viewInsets.bottom;

  void _keyboardMoved() {
    _keyboard = _keyboardNow;
    _stands = SchedulerBinding.instance.currentFrameTimeStamp;
  }

  void _lookAgain() => SchedulerBinding.instance
    // After the frame: it only starts a glide, whose first frame is the next.
    ..addPostFrameCallback((time) {
      if (!_context.mounted) return;
      if (_keyboardNow != _keyboard) {
        _keyboardMoved();
      } else if (time - _stands >= keyboardRestPause) {
        final then = _next!;
        _next = null;
        then();
        return;
      }
      _lookAgain();
    })
    ..scheduleFrame();

  /// Goes on with the glide after a frame, to where [rect] of [text] is in view
  /// now: by the next frame's share of what is left at once, and by the rest on
  /// its own. False where less than a frame of it is left then, or nothing
  /// glides.
  bool goOn(RenderObject text, Rect rect) {
    final time = SchedulerBinding.instance.currentFrameTimeStamp;
    final past = time - (_since ?? time);
    final takes = _duration.inMicroseconds;
    final now = _part + past.inMicroseconds / takes;
    final period = MotionClockScope.of(_context).framePeriod;
    final frame = period * Duration.microsecondsPerSecond / takes;
    final next = now + frame;
    if (next + frame > 1) {
      _part = 1;
      return false;
    }
    final share = _After(_curve, now).transform(frame / (1 - now));
    for (final (position, to) in _waysTo(text, rect)) {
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

  // Where the scroll views around the text have to go for [rect] of [text] to
  // be in view, those that are not there.
  List<(ScrollPosition, double)> _waysTo(RenderObject text, Rect rect) {
    final ways = <(ScrollPosition, double)>[];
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
    return ways;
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
