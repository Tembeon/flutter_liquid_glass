import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/src/motion_laws/anchored_placement.dart';
import 'package:apple_liquid_glass/src/motion_laws/followed.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

export 'package:apple_liquid_glass/motion/animation.dart'
    show Motion, MotionClock, Presented;

/// The tuning and geometry of the iOS 27 compact date picker
/// (UIDatePicker with the compact style) and the overlay it opens.
///
/// Fidelity: a value from another source says so on itself.
///
/// Fitted to the iOS 27 simulator and an iPhone 16 Pro: the overlay's
/// springs and delays. Measured there: its geometry (date-picker passport,
/// "Spec - overlay").
@internal
abstract final class DatePickerTuning() {
  /// The spring the overlay opens on.
  static const openSpring = Spring.response(0.32, dampingRatio: 0.8);

  /// The spring the overlay closes on.
  static const closeSpring = Spring.response(0.348, dampingRatio: 0.86);

  /// The spring an open overlay changes picker on when the other label of a
  /// date-and-time picker is tapped: the platter's frame moves from the
  /// calendar's placement to the wheels' (or back) while the two contents
  /// cross-fade, both pinned to the anchored corner.
  ///
  /// Critically damped, response 0.25 s, starting [switchDelay] after the lift
  /// of the tap. The outgoing content's opacity is one minus the progress, the
  /// incoming one's the progress.
  static const switchSpring = Spring.response(0.25);

  /// The time from the lift of the tap that opens the overlay to the
  /// start of its spring.
  static const double openDelay = 0.14;

  /// The time from the lift of the tap outside to the start of the
  /// closing spring.
  static const double closeDelay = 0.055;

  /// The time from the lift of the tap outside to the start of the
  /// closing spring while the overlay is still opening: the close turns
  /// the opening around from its value and velocity.
  static const double closeDelayWhileOpening = 0.037;

  /// The time from the lift of a tap on the label to the start of the
  /// open while the previous overlay is still closing: UIKit opens a new
  /// overlay from its hidden state and lets the old one finish its close.
  static const double reopenDelay = 0.072;

  /// The time from the lift of the tap on the other label to the start of
  /// the [switchSpring].
  static const double switchDelay = 0.088;

  /// The scale of the hidden overlay about its anchor.
  static const double hiddenScale = 0.2;

  /// The seconds the overlay fades in or out for under Reduce Motion, at its
  /// full size, and a switch between the pickers takes, both on UIView's
  /// default ease-in-out curve.
  ///
  /// UIDatePicker's overlay replaces its springs by this fade under Reduce
  /// Motion, for presenting, dismissing and switching pickers.
  ///
  /// Measured (states passport).
  static const double reducedMotionDuration = 0.3;

  /// The height of the hidden overlay's box before the scale: the overlay
  /// grows its box from this height to its own while it scales, so its
  /// content is revealed from the anchored edge.
  static const double hiddenHeight = 50;

  /// The distance from the label's center to the overlay's facing edge,
  /// across and along: the overlay's top sits this far below the label's
  /// center (or its bottom this far above), and its trailing edge this far
  /// before the center before it is moved inside the margins.
  static const double anchorOffset = 6;

  /// The space the overlay keeps from the sides of a screen [width]
  /// points wide: UIKit's layout margin there.
  static double marginFor(double width) =>
      GlassEnvironment.phoneLayoutMargin(width);

  /// The duration of the change between the calendar's day grid and its
  /// month and year wheels, in seconds: a tap on the month title fades the
  /// grid, the weekday initials and the month chevrons out and the wheels
  /// in, and turns the title's chevron a quarter turn to point down.
  ///
  /// Measured on an iPhone 16 Pro: its animations' duration and curve
  /// (date-picker passport, "Spec - month and year wheels").
  static const double yearPickerDuration = 0.25;

  /// The time from the lift of the tap on the month title to the start of
  /// the wheels fading in; UIKit builds the wheels first.
  ///
  /// Measured on an iPhone 16 Pro (date-picker passport, "Spec - month and
  /// year wheels").
  static const double yearPickerShowDelay = 0.069;

  /// The time from the lift of the tap on the month title to the start of
  /// the day grid fading back in.
  ///
  /// Measured on an iPhone 16 Pro (date-picker passport, "Spec - month and
  /// year wheels").
  static const double yearPickerHideDelay = 0.019;

  /// The time from the lift of a second tap on the month title to the
  /// start of the day grid fading back in while the wheels still fade in.
  ///
  /// Measured on an iPhone 16 Pro (date-picker passport, "Spec - month and
  /// year wheels").
  static const double yearPickerHideDelayWhileShowing = 0.013;

  /// The duration of the label's highlight fading in and out, in seconds:
  /// UIKit's animation of its opacity with the timing curve
  /// [highlightCurve].
  ///
  /// Measured (date-picker passport, "Spec - compact labels").
  static const double highlightDuration = 0.47;

  /// The timing curve of the label's highlight.
  static const highlightCurve = Curves.ease;

  /// The opacity the label's text fades toward under a touch, about one half.
  ///
  /// Measured: inferred from the start of the animation (date-picker passport,
  /// "Spec - compact labels").
  static const double highlightOpacity = 0.5;
}

/// Where the overlay of a compact date picker sits.
///
/// See also:
///
///  * [placeDatePicker], which computes it.
@immutable
final class const DatePickerPlacement({
  /// The overlay's box.
  required final Rect rect,

  /// The point the overlay grows out of and shrinks into: the label's
  /// center across (kept on the overlay's edge when the label's center is
  /// past it), the overlay's facing edge along.
  required final Offset anchor,
}) {
  /// Creates a placement.
  this;

  /// Whether the overlay sits below its label.
  bool get below => anchor.dy <= rect.top + 0.5;

  @override
  bool operator ==(Object other) =>
      other is DatePickerPlacement &&
      other.rect == rect &&
      other.anchor == anchor;

  @override
  int get hashCode => Object.hash(rect, anchor);

  @override
  String toString() => 'DatePickerPlacement(anchor: $anchor, rect: $rect)';
}

/// Places the overlay of a compact date picker of [size] for a [label] in
/// [screen], as UIKit does on iOS 27.
///
/// The overlay hangs below the label, its top 6 points below the label's
/// center, or above it when there is no room below inside [padding]. Across,
/// it extends toward the leading side: its trailing edge sits as far before
/// the label's center, then it moves as little as it must to stay the phone's
/// layout margin ([GlassEnvironment.phoneLayoutMargin]) from the screen's
/// sides.
/// Measured on the iOS 27 simulator and an iPhone 16 Pro (date-picker
/// passport, "Spec - overlay").
///
/// An open overlay hangs from the point [about] where its label had its center
/// before the label took another size; it still shrinks into the center the
/// label has now.
///
/// See also:
///
///  * [DatePickerPlacement], what it returns.
DatePickerPlacement placeDatePicker({
  required Size size,
  required Rect label,
  required Size screen,
  EdgeInsets padding = EdgeInsets.zero,
  TextDirection textDirection = TextDirection.ltr,
  Offset? about,
}) {
  const offset = DatePickerTuning.anchorOffset;
  final margin = DatePickerTuning.marginFor(screen.width);
  final safe = AnchoredPlacement.safeArea(
    screen,
    padding,
    horizontalMargin: margin,
  );
  final c = about ?? label.center;
  final (:top, :below) = AnchoredPlacement.placeVertically(
    belowTop: c.dy + offset,
    aboveBottom: c.dy - offset,
    height: size.height,
    safe: safe,
    forceBelow: c.dy > screen.height,
  );
  final ideal = textDirection == TextDirection.ltr
      ? c.dx - offset - size.width
      : c.dx + offset;
  final left = AnchoredPlacement.clampHorizontal(
    idealLeft: ideal,
    width: size.width,
    safe: safe,
  );
  final rect = Rect.fromLTWH(left, top, size.width, size.height);
  return DatePickerPlacement(
    rect: rect,
    anchor: Offset(
      label.center.dx.clamp(rect.left, rect.right),
      below ? rect.top : rect.bottom,
    ),
  );
}

/// The press highlight of a compact date picker's label: the text dims under a
/// finger over 0.47 s on [Curves.ease] and comes back on release.
///
/// Under Reduce Motion (the motion's [Motion.traits]) the text does not dim
/// (approximation, not recorded on the device).
///
/// Times are seconds on the motion's timeline.
///
/// See also:
///
///  * [DatePickerMotion], the overlay the label opens.
final class DatePickerLabelMotion({super.clock}) extends Motion {
  /// Creates the motion of a label at full opacity.
  this;

  late final _highlight = own(MotionValue<double>(1));

  /// The label's text dims under a finger at time [t].
  void press(double t) => _to(t, DatePickerTuning.highlightOpacity);

  /// The finger left the label at time [t].
  void release(double t) => _to(t, 1);

  void _to(double t, double opacity) {
    advance(t);
    _highlight.animate(
      t,
      traits.reduceMotion ? 1 : opacity,
      animation: const TimingCurve(
        duration: DatePickerTuning.highlightDuration,
        curve: DatePickerTuning.highlightCurve,
      ),
    );
  }

  /// The opacity of the label's text.
  double get highlight => _highlight.valueAt(now);
}

/// The motion of a compact date picker's overlay: opening out of its label
/// and closing back, and a switch between the date and the time picker.
///
/// One progress drives the overlay: it scales about its anchor from a fifth of
/// its size, fades in, and grows its box from 50 points to its own height, on a
/// spring of response 0.32 s and damping 0.8; closing reverses it on one of
/// 0.348 s and 0.86, velocity included. The progress and a switch rest within
/// 0.001. Under Reduce Motion (the motion's [Motion.traits]) the overlay fades
/// in and out at its full size over 0.3 s instead.
///
/// Times are seconds on the motion's timeline.
///
/// See also:
///
///  * [DatePickerLabelMotion], the label that opens it.
///  * [DatePickerCalendarMotion], the calendar inside it.
///  * `GlassCompactDatePicker`, the widget that runs it.
final class DatePickerMotion({
  /// Whether the overlay opens while an earlier one still closes: it opens
  /// 0.072 s after the tap instead of 0.14.
  final bool reopening = false,
  super.clock,
}) extends Motion with Presented {
  /// Creates the motion of a closed overlay on [clock]; a [reopening] one
  /// opens while an earlier overlay of the same picker still closes.
  this;

  /// The size of the time overlay: the hour and minute wheels.
  ///
  /// Measured (date-picker passport, "Spec - overlay").
  static const Size timeSize = Size(232, 204);

  /// The swing of the overlay's progress, and of a switch between the pickers,
  /// at which they rest.
  ///
  /// NEAR: the calendar's edge lands by up to 0.27 pt, looser than
  /// [MotionRest.length]; resting at 0.1 pt costs about 20 more frames.
  static const double _overlayRest = 1e-3;

  /// The swing at which a closing overlay counts as gone, and an opening
  /// one as open enough that a close waits the full delay. NEAR: 0.53 pt
  /// on the calendar's edge, behind an overlay that has faded out.
  static const double _closedRest = 2e-3;

  static double _rest() => _overlayRest;

  late final _progress = own(
    MotionValue<double>(
      0,
      spring: DatePickerTuning.openSpring,
      restDistance: _rest,
    ),
  );
  late final _fade = own(MotionValue<double>(0));
  late final _left = own(MotionValue<double>(1));
  late final _swap = own(
    MotionValue<double>(
      1,
      spring: DatePickerTuning.switchSpring,
      restDistance: _rest,
    ),
  );

  bool _open = false;
  double? _pendingAt;
  VoidCallback _cancelPending = _keep;
  int _pending = 0;
  bool _switching = false;

  static void _keep() {}

  // Whether the overlay's course runs under Reduce Motion: read as each open
  // or close starts, so a setting turned on meanwhile changes only the next.
  bool _reduced = false;

  bool _standsStill = false;

  /// Whether the overlay fades out where it stands ([leaveWithPage]), and no
  /// longer follows its label.
  bool get standsStill => followed(_standsStill);

  /// Whether the overlay is open or opening.
  bool get isOpen => followed(_open);

  /// Whether the overlay has closed and nothing of it moves.
  bool get isClosed => followed(
    !_open &&
        (_standsStill
            ? _left.restsAt(now)
            : _pendingAt == null &&
                  (_reduced
                      ? _fade.restsAt(now)
                      : _progress.restsAt(now, _closedRest))),
  );

  bool get _overlayRests {
    if (_pendingAt != null) return false;
    if (_reduced) return _fade.restsAt(now);
    final rest = _progress.restTime();
    return rest != null && rest <= now;
  }

  @override
  PresenceStatus get presence => followed(
    PresenceStatus.of(
      shown: _open,
      settled: _open ? _overlayRests : isClosed,
    ),
  );

  /// Opens the overlay at time [t]: the spring starts [delay] seconds
  /// later (0.14 by default, UIKit's latency from the lift of the tap, or
  /// 0.072 when [reopening]); until then whatever motion runs goes on.
  @override
  void open(double t, {double? delay}) {
    advance(t);
    if (_open) return;
    _open = true;
    _schedule(
      t +
          (delay ??
              (reopening
                  ? DatePickerTuning.reopenDelay
                  : DatePickerTuning.openDelay)),
      1,
      DatePickerTuning.openSpring,
    );
  }

  @override
  bool leave(double t) {
    advance(t);
    if (!_open && isClosed) return false;
    close(t);
    return true;
  }

  /// Closes the overlay at time [t] as its label goes, with its page or by
  /// itself: there is no label to close into, so it fades out where it stands
  /// over 0.3 s, whatever course its open is on.
  ///
  /// NEAR: what UIKit does with the overlay of a date picker that goes is not
  /// measured; the fade is the measured one under Reduce Motion.
  @override
  bool leaveWithPage(double t) {
    advance(t);
    if (!_open) return leave(t);
    _open = false;
    _standsStill = true;
    if (opacity == 0) {
      _left.snap(t, 0);
      return false;
    }
    _left.animate(
      t,
      0,
      animation: const TimingCurve(
        duration: DatePickerTuning.reducedMotionDuration,
      ),
    );
    return true;
  }

  /// Closes the overlay at time [t], the spring starting 0.055 seconds later
  /// from rest and 0.037 while the overlay still opens.
  void close(double t) {
    advance(t);
    final opening =
        _pendingAt != null ||
        (_reduced ? !_fade.restsAt(t) : !_progress.restsAt(t, _closedRest));
    _open = false;
    _schedule(
      t +
          (opening
              ? DatePickerTuning.closeDelayWhileOpening
              : DatePickerTuning.closeDelay),
      0,
      DatePickerTuning.closeSpring,
    );
  }

  // A later command waits for an earlier one still due before it, which
  // runs at its own time; one due after it is dropped.
  void _schedule(double due, double target, Spring spring) {
    final pending = _pendingAt;
    if (pending != null && due < pending) _cancelPending();
    final id = ++_pending;
    _pendingAt = due;
    _cancelPending = at(due, (s) {
      if (id == _pending) _pendingAt = null;
      final reduced = traits.reduceMotion;
      if (reduced != _reduced) {
        final shown = _reduced ? _fade.valueAt(s) : _progress.valueAt(s);
        if (reduced) {
          _fade.snap(s, shown);
        } else {
          _progress.snap(s, shown);
        }
        _reduced = reduced;
      }
      if (_reduced) {
        _fade.animate(
          s,
          target,
          animation: const TimingCurve(
            duration: DatePickerTuning.reducedMotionDuration,
          ),
        );
        _progress.snap(s, target);
        return;
      }
      _progress.retarget(s, target, spring: spring);
    });
  }

  /// The overlay's progress: 0 hidden, 1 open.
  double get progress => _reduced ? _fade.valueAt(now) : _progress.valueAt(now);

  /// The overlay's scale about its anchor.
  double get scale => followed(
    _reduced
        ? 1
        : DatePickerTuning.hiddenScale +
              (1 - DatePickerTuning.hiddenScale) * progress,
  );

  /// The overlay's opacity.
  double get opacity => progress.clamp(0.0, 1.0) * _left.valueAt(now);

  /// The height of the overlay's box before the scale, for an overlay
  /// [full] points tall.
  double height(double full) => followed(
    _reduced
        ? full
        : DatePickerTuning.hiddenHeight +
              (full - DatePickerTuning.hiddenHeight) * progress,
  );

  @override
  void didAdvance(double t) {
    if (_switching) {
      final rest = _swap.restTime();
      if (rest != null && rest <= t) _switching = false;
    }
  }

  /// Switches the overlay to the other picker at time [t], the lift of the tap
  /// on its label: 0.088 s later the platter moves to the new picker's
  /// placement on a critically damped spring of response 0.25 s while the
  /// two contents cross-fade ([swap]); under Reduce Motion both take 0.3 s on
  /// UIView's default curve instead (whether UIKit's platter moves or jumps
  /// then is not known).
  ///
  /// Switching [back] to the picker a running switch leaves turns that switch
  /// around from where it stands, velocity included.
  void switchPicker(double t, {required bool back}) {
    advance(t);
    final q = _swap.valueAt(t);
    final v = _swap.velocityAt(t);
    final start = t + DatePickerTuning.switchDelay;
    if (back && q < 1) {
      _swap.setPresentation(start, 1 - q, velocity: -v);
    } else {
      _swap.setPresentation(start, 0);
    }
    if (traits.reduceMotion) {
      _swap.animate(
        start,
        1,
        animation: const TimingCurve(
          duration: DatePickerTuning.reducedMotionDuration,
        ),
      );
    } else {
      _swap.retarget(start, 1);
    }
    _switching = true;
  }

  /// How far a switch between the pickers has gone: 0 the old picker's
  /// placement and content, 1 the new one's.
  double get swap => _swap.valueAt(now);

  /// Whether a switch between the pickers runs or waits to start.
  bool get switching => followed(_switching);
}

/// The motion of a date picker's calendar: its month page turns and its
/// change between the day grid and the month and year wheels.
///
/// Page turns keep their timing under Reduce Motion (approximation, not
/// recorded on the device).
///
/// Times are seconds on the motion's timeline.
///
/// See also:
///
///  * [DatePickerMotion], the overlay that holds the calendar.
///  * `GlassDatePicker`, the widget that runs it.
final class DatePickerCalendarMotion({super.clock}) extends Motion {
  /// Creates the motion of a calendar at rest.
  this;

  /// The size of the date overlay: a month calendar, five weeks or six
  /// (see [sixWeekRowHeight]), or the month and year wheels in its place.
  ///
  /// Measured (date-picker passport, "Spec - overlay").
  static const Size calendarSize = Size(320, 332);

  /// The height of a calendar row in a month of six weeks: UIKit keeps the
  /// calendar [calendarSize] and packs the six rows into the five rows'
  /// space.
  ///
  /// Measured on an iPhone 16 Pro (date-picker passport, "Spec - calendar").
  static const double sixWeekRowHeight = 38;

  late final _page = own(MotionValue<double>(1));
  late final _years = own(MotionValue<double>(0));
  late final _turns = own(MotionValue<double>(0));

  int _pageDirection = 0;
  int _queued = 0;
  int _dragged = 0;

  // The way of the page a finger last let go of, which may have come to rest
  // since; 0 once it went back or a button turned another.
  int _swiped = 0;

  // What a finger's travel adds to: how far the page it took was out.
  double? _grip;

  // The finger's travel since it took the grid.
  double _distance = 0;

  // The scroll of a wheel under way: when its last step came, what its steps
  // add up to and the months it has turned, both positive toward the next.
  double _scrolledAt = double.negativeInfinity;
  double _scrolled = 0;
  int _scrollTurns = 0;

  static const _settling = #settling;
  static const _paging = PagingPhysics();

  // The seconds between two steps of one scroll at most. NEAR: as pages have it
  // under a wheel ([WheelScrollPhysics]).
  static const _oneScroll = 0.1;

  /// Takes a page turn in the given direction as it starts, or refuses it
  /// with false: the calendar turns the month it shows.
  bool Function(int direction)? onTurn;

  /// Turns the calendar one month forward ([direction] 1) or back (-1) at time
  /// [t], after [onTurn] takes the turn.
  ///
  /// A running turn completes before another can start: one asked for meanwhile
  /// waits for it, and turns asked for together add up and run one by one.
  void turnPage(double t, int direction) {
    advance(t);
    _queued += direction;
    _nextTurn(t);
  }

  // Runs the turns asked for once the page is in place and no finger holds the
  // grid: a page under one never comes to rest by itself.
  void _nextTurn(double t) {
    while (_queued != 0 && _grip == null) {
      final rest = _page.restTime()!;
      if (rest > t) {
        at(rest, _settle, slot: _settling);
        return;
      }
      final direction = _queued.sign;
      _queued -= direction;
      _turnPage(t, direction);
    }
  }

  void _turnPage(double t, int direction) {
    if (!(onTurn?.call(direction) ?? true)) return;
    _pageDirection = direction;
    _swiped = 0;
    _page.snap(t, 0);
    _page.animate(t, 1, animation: const TimingCurve.sineInOut());
  }

  bool _scrollGoesOn(double t, double distance) =>
      t - _scrolledAt <= _oneScroll && distance * _scrolled > 0;

  /// A wheel has scrolled the day grid by [distance] points toward the next
  /// month (negative toward the previous one) at time [t], on pages [width]
  /// points wide: a mouse's, or two fingers on a trackpad where the platform
  /// reports them as a wheel, as the web does.
  ///
  /// A wheel does not say when it lets go, so no month follows it. Steps that
  /// come closely one after another are one scroll, which turns to the month
  /// nearest to where they add up to, the next one at least, each as
  /// [turnPage] does. It turns none before it has gone as far as a finger that
  /// starts to drag ([InteractionSession.panHysteresis]): a scroll up or down
  /// strays that much.
  ///
  /// Not measured: UIKit hears two fingers as it hears one that drags.
  void scrollPages(double t, double distance, {required double width}) {
    if (!_scrollGoesOn(t, distance)) {
      _scrolled = 0;
      _scrollTurns = 0;
    }
    _scrolledAt = t;
    _scrolled += distance;
    final far = _scrolled.abs();
    if (far < InteractionSession.panHysteresis) return;
    final pages = math.max(1, (far / width).round());
    final months = _scrolled > 0 ? pages : -pages;
    final turns = months - _scrollTurns;
    _scrollTurns = months;
    if (turns != 0) turnPage(t, turns);
  }

  /// A finger has dragged the day grid [distance] points toward the next
  /// month (negative toward the previous one) by time [t], on pages
  /// [width] points wide: the month it pulls in turns in at once through
  /// [onTurn] and follows the finger, as UIKit's calendar pages under a
  /// finger; a month [onTurn] refuses does not move.
  ///
  /// A page still settling from the last drag stops under the finger, which
  /// takes it on from there and, once it is all in, pulls in the one after it.
  void dragPage(double t, double distance, {required double width}) {
    advance(t);
    final grip = _grip ??= _take(t, width);
    _distance = distance;
    var travel = grip + distance;
    if (grip != 0 && _dragged != 0 && travel * _dragged >= width) {
      _grip = grip - _dragged * width;
      travel -= _dragged * width;
      _dragged = 0;
    }
    final direction = travel.sign.toInt();
    if (direction != _dragged) {
      if (_dragged != 0) onTurn?.call(-_dragged);
      _dragged = direction != 0 && (onTurn?.call(direction) ?? true)
          ? direction
          : 0;
      if (_dragged != 0) _pageDirection = _dragged;
    }
    _page.snap(
      t,
      _dragged == 0 ? 1 : (travel.abs() / width).clamp(0.0, 1.0),
    );
  }

  void _showPage(double t) {
    // Before the motion comes to [t], which on a page that was covered may be
    // long after the frame it stands at: the page would go back on the way.
    unschedule(_settling);
    _queued = 0;
    advance(t);
    _swiped = 0;
    _dragged = 0;
    if (_grip != null) _grip = -_distance;
    _page.snap(t, 1);
  }

  int get _turnsBack => _grip != null
      ? -_dragged
      : _page.target == 0
      ? -_swiped
      : 0;

  // A finger takes the grid; the answer is how far the page it lets no
  // longer settle is out.
  double _take(double t, double width) {
    unschedule(_settling);
    final direction = _dragged = _page.restsAt(t) ? 0 : _swiped;
    _swiped = 0;
    return direction * _page.valueAt(t) * width;
  }

  /// The finger that dragged the grid lets go at time [t] moving
  /// [velocity] points a second toward the next month: the grid turns to
  /// the page UIKit's paging chooses ([PagingPhysics]: one page the way
  /// the finger moves above 300 points a second, the nearest page
  /// otherwise) and settles on its spring from the release's speed; a page
  /// it turns back from goes back through [onTurn] once it is in place.
  void releasePage(double t, double velocity, {required double width}) {
    advance(t);
    final direction = _dragged;
    _dragged = 0;
    _grip = null;
    if (direction == 0) return _nextTurn(t);
    final q = _page.valueAt(t);
    final target = _paging.targetPage(
      offset: width * (1 + direction * q),
      pageExtent: width,
      velocity: velocity,
      pageCount: 3,
    );
    final turns = target - 1 == direction;
    _page.setVelocity(t, direction * velocity / width);
    _page.retarget(t, turns ? 1 : 0, spring: _paging.spring);
    _swiped = direction;
    if (turns) return _nextTurn(t);
    at(_page.restTime() ?? t, _settle, slot: _settling);
  }

  // The page has come to rest: one let go short of its turn goes back.
  void _settle(double t) {
    if (_page.target == 0) _settleRevert(t);
    _nextTurn(t);
  }

  // A page dragged and let go short of its turn goes back once it is in
  // place.
  void _settleRevert(double t) {
    onTurn?.call(-_swiped);
    _swiped = 0;
    _page.snap(t, 1);
  }

  /// Whether a finger drags the day grid.
  bool get pageDragged => followed(_dragged != 0);

  /// How far the current page turn has gone, from 0 (the old
  /// month in place) to 1 (the new one); 1 when no turn runs.
  double get page => _page.valueAt(now);

  /// The direction of the latest page turn: 1 forward, -1 back, 0 none.
  int get pageDirection => followed(_pageDirection);

  /// Whether the calendar shows, or turns to, its month and year wheels.
  bool get showsYearPicker => _years.target == 1;

  /// Turns the calendar to its month and year wheels ([show] true) or back
  /// to its day grid at time [t], the tap's lift.
  ///
  /// The change starts 0.069 s later to the wheels and 0.019 s back (0.013
  /// when the wheels still fade in) and runs 0.25 s on UIKit's ease in and
  /// out ([TimingCurve.easeInOut]) from wherever the previous
  /// change stands then, as UIKit restarts its animations from the
  /// presentation value; until then the previous change goes on.
  ///
  /// The month title's chevron ([yearPickerTurn]) adds each change on top of
  /// the ones still running instead of restarting from the current angle.
  /// Measured on an iPhone 16 Pro (date-picker passport, "Spec - month and year
  /// wheels").
  void showYearPicker(double t, {required bool show}) {
    advance(t);
    final target = show ? 1.0 : 0.0;
    final moving = t < (_years.restTime() ?? double.infinity);
    final delay = show
        ? DatePickerTuning.yearPickerShowDelay
        : moving
        ? DatePickerTuning.yearPickerHideDelayWhileShowing
        : DatePickerTuning.yearPickerHideDelay;
    _years.animate(
      t,
      target,
      animation: const TimingCurve.easeInOut(
        duration: DatePickerTuning.yearPickerDuration,
      ),
      delay: delay,
    );
    if (target != _turns.target) {
      _turns.animate(
        t,
        target,
        animation: const TimingCurve.easeInOut(
          duration: DatePickerTuning.yearPickerDuration,
          additive: true,
        ),
        delay: delay,
      );
    }
  }

  /// How far the month title's chevron has turned toward pointing down: 0
  /// pointing forward, 1 down.
  double get yearPickerTurn => _turns.valueAt(now);

  /// How far the calendar has turned to its month and year wheels: 0 the
  /// day grid, 1 the wheels.
  double get yearPicker => _years.valueAt(now);
}

/// What the calendar tells its motion.
@internal
extension DatePickerCalendarMotionInternal on DatePickerCalendarMotion {
  /// Whether a step of [distance] at time [t] goes on with the scroll of the
  /// last [DatePickerCalendarMotion.scrollPages], which a calendar with no
  /// month left that way keeps from the views around it.
  bool scrollGoesOn(double t, double distance) => _scrollGoesOn(t, distance);

  /// Another month shows at time [t] than the one the page comes to, as when
  /// the app sets a value: the page is in place, no turn asked for before is
  /// still to come and none goes back. A finger that holds the page drags the
  /// new month from where the finger is.
  void showPage(double t) => _showPage(t);

  /// The turn that takes the page now out back, 1 forward or -1 back: of one
  /// a finger holds, should it let go here, or let go of short of its turn; 0
  /// where the month [onTurn] took last stays.
  int get turnsBack => followed(_turnsBack);
}
