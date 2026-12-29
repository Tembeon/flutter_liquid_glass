import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart'
    show InteractionSession, PanVelocityTracker;
import 'package:apple_liquid_glass/src/foundation/slider_metrics.dart';
import 'package:apple_liquid_glass/src/motion_laws/followed.dart';
import 'package:apple_liquid_glass/src/motion_laws/small_lens_motion.dart';
import 'package:meta/meta.dart';

export 'package:apple_liquid_glass/foundation.dart' show GlassSliderMetrics;

/// The springs of an iOS 27 slider.
@internal
abstract final class SliderTuning() {
  /// The critically damped spring, response 0.4 s, a released slider moves
  /// on from the release speed: a stepped one onto its stop, and a drag
  /// released past an end back onto that end, the stretch following it.
  ///
  /// Measured (slider passport, "Spec").
  static const releaseSpring = Spring.response(0.4);

  /// The spring an animated [SliderMotion.setValue] moves the thumb and fill
  /// on: iOS's programmatic-update spring, response 0.4, damping 0.8.
  ///
  /// The duration does not depend on the distance, whatever UISlider.h's "fixed
  /// velocity" says.
  ///
  /// Measured on the iOS 27 simulator (slider passport, "Spec").
  static const programmaticSpring = Spring.response(0.4, dampingRatio: 0.8);

  /// The spring a thumbless slider's track grows on under a finger and
  /// shrinks back on: response 0.39, damping 0.82.
  ///
  /// Fitted to the iOS 27.2 simulator (slider passport, "Thumbless and default
  /// drag mapping, overdrag stretch").
  static const thumblessPressSpring = Spring.response(
    0.39,
    dampingRatio: 0.82,
  );
}

/// The motion of an iOS 27 slider: value, thumb lens and track stretch.
///
/// Only the thumb is a handle: a press on it lifts the thumb lens, a tap or a
/// drag that starts on the track does nothing, except on a slider without
/// [showsThumb], whose whole track is the handle. A drag begins once the finger
/// has moved [panSlop] pixels and maps its travel beyond that distance onto the
/// value by the full track width, as UIKit's pan removes its hysteresis from
/// the translation (a drag whose start had to wait counts from where it begins,
/// see [pointerMove]). So the thumb trails the finger and never catches up with
/// it: when the value reaches an end, the finger leads the thumb by the slop
/// plus the thumb width times the travel left, and only past that point does
/// the track stretch. The thumb follows the value directly. On release the
/// value springs ([SliderTuning.releaseSpring], from the release speed) onto
/// where the release speed projects it ([Projection.fast], when that is at
/// least 10 points), held between the ends, as UIKit's slider does: at its
/// pan's speed ([PanVelocityTracker]), so a finger that stopped before it
/// lifted releases at the speed of its last moves however long ago they were.
/// Past either end the whole track stretches toward the finger on a rubber band
/// and gets thinner ([stretch]); on release, after [releaseHold], the finger's
/// travel past the end springs back onto it on [SliderTuning.releaseSpring]
/// from the release speed, and the stretch follows it through the band. It
/// goes back like that too, without the hold, under a touch that catches the
/// thumb meanwhile, whatever that drags it to: a finger that pulls past the end
/// again adds to what is left (measured on the iOS 27.3 simulator, caught from
/// 0.01 to 0.38 s after the release). It goes back beside a thumb that travels
/// to a value set from outside too. UIKit loses a value set within 0.12 s of
/// the release; this slider takes it, as an app that sets one expects.
///
/// The fill ends under the thumb center, except within a fiftieth of either
/// end, where it runs linearly to the track end, so a full slider is filled to
/// its end and an empty one shows no fill. A slider without a thumb
/// ([showsThumb]) fills the value's share of the whole track.
///
/// With [ticks] (two or more) the value snaps to evenly spaced stops: the
/// reported value is the stop nearest to where the finger maps, and the thumb
/// and fill show that place through a detent curve: at a fraction u of the way
/// from the stop to the midpoint between two stops they have left the stop by u
/// to the power [tickExponent] of that way, so the thumb sits near a stop and
/// moves over to the next one only close to the midpoint, with no smoothing and
/// no dependence on the finger's speed. A fast finger crosses that band within
/// a frame or two and the thumb seems to jump stop to stop; a slow one shows it
/// between. After a release the place springs ([SliderTuning.releaseSpring],
/// from the release speed) onto the stop nearest to where the release speed
/// projects it ([Projection.fast], when that is at least 10 points), seen
/// through the same curve, without a glide.
///
/// Without [snapsToTicks] (UIKit's `allowsTickValuesOnly = false`) the ticks
/// only catch: the value tracks the finger freely and takes a stop only within
/// [tickZone] of the track from it. There the thumb and fill go through the
/// detent curve too, over that zone instead of half a step, so the thumb slows
/// down onto the stop and off it again without a jump; the speed of a release
/// carries the place on from where the finger left it, and onto the stop where
/// it ends in a zone.
/// [enabledMin] and [enabledMax] bound where a drag or its glide can take the
/// value, UIKit's `enabledRange`, which draws nothing at rest.
///
/// Times are seconds and positions pixels from the track's left end.
///
/// Every part rests within [MotionRest]: invisible, NEAR. A stepped
/// slider's place rests once its remaining swing, seen through the detent
/// curve, moves the thumb less than [MotionRest.length]. Each event goes
/// to [onEvent] as the command or the glide that raises it runs.
///
/// Measured on a device: the pan, the stops and their release, the track's
/// stretch and its return. Fitted to the device: the glide. Not
/// measured: the ticks that only catch (slider passport, "Spec").
///
/// See also:
///
///  * [SliderEvent], what it tells its host.
///  * [GlassSliderMetrics], the geometry it moves over.
///  * `GlassSlider`, the widget that runs it.
final class SliderMotion({
  required var double _width,
  required double value,
  var int _ticks = 0,

  var bool _snapsToTicks = true,
  var GlassSliderMetrics _metrics = GlassSliderMetrics.ios,

  /// Hears each event the slider raises.
  final void Function(SliderEvent event)? onEvent,
  super.clock,
}) extends Motion {
  /// Creates a slider of track [width] resting at [value], stepped by
  /// [clock] ([MotionClock.instance] when null) on screen; its thumb lens
  /// filters its motion once per frame of that clock.
  this : _value = value.clamp(0.0, 1.0), _reported = value.clamp(0.0, 1.0) {
    if (_stepped) _value = _reported = _stopNear(_value);
    _returning = own(
      MotionValue<double>(
        0,
        spring: SliderTuning.releaseSpring,
        converter: MotionConverter.length,
      ),
    );
    _settle = own(
      MotionValue<double>(
        _value,
        spring: SliderTuning.releaseSpring,
        restDistance: _settleRest,
      ),
    );
    lens = own(
      SmallLensMotion(
        restSize: _metrics.thumbSize,
        liftedSize: _metrics.liftedThumbSize,
        position: _thumbAt,
      ),
    );
  }

  /// The slider's geometry; a new one takes effect at once.
  GlassSliderMetrics get metrics => followed(_metrics);
  set metrics(GlassSliderMetrics value) {
    if (value == _metrics) return;
    _metrics = value;
    lens
      ..restSize = value.thumbSize
      ..liftedSize = value.liftedThumbSize
      ..resetFlex(now, _thumbAt(now))
      ..follow(now);
    changed();
  }

  @override
  bool get needsFullFrameRate => true;

  /// How far the finger moves before a drag begins; the value counts only the
  /// travel past it.
  ///
  /// Measured on a device (slider passport, "Spec").
  static const double panSlop = InteractionSession.panHysteresis;

  /// Minimum hit-target width/height of a glass slider's thumb (`48 x 48` pt).
  ///
  /// Not measured (slider passport, "Hit target, intrinsic
  /// size & fluid settings").
  static const double minThumbHitSize = 48;

  /// The most the track ever stretches past an end, scaled by
  /// [GlassSliderMetrics.scale]: the dimension of the [RubberBand], on
  /// UIKit's coefficient, that the finger's travel past the end goes through.
  ///
  /// Measured on the iOS 27.2 simulator: 12, which two frame fits agree with
  /// (slider passport, "Spec").
  static const double stretchAmount = 12;

  /// The share of the [stretch] the stretched track drifts by toward the
  /// finger: it grows by the rest of the stretch about a center moved by
  /// this share plus half, so its near end moves by `1 + drift / 2` of the
  /// stretch and its far end by `1.5 * drift`.
  ///
  /// Measured (slider passport, "Spec").
  static const double drift = 0.27;

  /// The share of its thickness a fully stretched track keeps, unless 4 points
  /// takes more.
  ///
  /// Measured (slider passport, "Spec").
  static const double _squish = 0.92;

  /// The least a fully stretched track loses of its thickness, scaled by
  /// [GlassSliderMetrics.scale].
  ///
  /// Measured (slider passport, "Spec").
  static const double _minSquish = 4;

  /// Seconds the stretched track holds still after a release before its
  /// return starts.
  ///
  /// NEAR, measured: UIKit starts the return as its pan ends, yet every
  /// recorded return past an end, on the simulator and on a device, starts
  /// about this long after the release reaches the slider, while the drag shows
  /// each touch at once (slider passport, "Spec").
  static const double releaseHold = 0.035;

  /// The span of value at either end over which the fill runs from the
  /// thumb center to the track end.
  ///
  /// Fitted to film (slider passport, "Spec").
  static const double _fillRamp = 0.0198;

  /// The exponent of the stepped slider's detent curve: at a fraction u of the
  /// way from a stop to the midpoint between two stops, the thumb has left the
  /// stop by u to this power of that way.
  ///
  /// Measured on a device (slider passport, "Spec").
  static const double tickExponent = 5;

  /// The shortest projection, in pixels, that picks a stop other than the one
  /// the finger left the thumb at.
  ///
  /// Measured on a device (slider passport, "Spec").
  static const double _tickProjectionThreshold = 10;

  /// The number of tick marks the value snaps to; below two the slider is
  /// continuous.
  ///
  /// A value set between stops, or held when the stops change, shows at
  /// the nearest stop, a tie at the lower one, and raises no
  /// event: UIKit snaps at rest without writing back.
  int get ticks => followed(_ticks);
  set ticks(int value) {
    if (_ticks == value) return;
    final wasStepped = _stepped;
    _ticks = value;
    _restep(wasStepped: wasStepped);
  }

  /// Whether the value snaps to the ticks; without, they only catch it
  /// within [tickZone].
  bool get snapsToTicks => followed(_snapsToTicks);
  set snapsToTicks(bool value) {
    if (_snapsToTicks == value) return;
    final wasStepped = _stepped;
    _snapsToTicks = value;
    _restep(wasStepped: wasStepped);
  }

  void _restep({required bool wasStepped}) {
    lens.follow(now);
    if (!_stepped) {
      _detented = false;
      return;
    }
    // What a drag gives back when it is taken is a stop too.
    if (_press case final press?) press.value = _caught(_enabled(press.value));
    final stop = _stopNear(value);
    if (wasStepped && stop == _value) return;
    _programmatic = false;
    _releasing = false;
    _value = _reported = stop;
    changed();
    _settle.snap(now, stop);
    _detented = false;
    lens.resetFlex(now, _thumbAt(now));
  }

  bool get _stepped => ticks >= 2 && snapsToTicks;

  /// The share of the track about each stop within which a slider that
  /// does not snap takes the stop.
  ///
  /// Not measured (slider passport, "Spec").
  static const double tickZone = 0.05;

  /// The least and the most a drag or its glide can take the value to, 0
  /// to 1.
  ///
  /// Bounds that come to leave out where a glide goes turn it back to them.
  double get enabledMin => followed(_enabledMin);
  set enabledMin(double value) {
    if (value == _enabledMin) return;
    _enabledMin = value;
    _reaim();
  }

  double _enabledMin = 0;

  /// See [enabledMin].
  double get enabledMax => followed(_enabledMax);
  set enabledMax(double value) {
    if (value == _enabledMax) return;
    _enabledMax = value;
    _reaim();
  }

  double _enabledMax = 1;

  double _enabled(double x) =>
      x.clamp(_enabledMin, math.max(_enabledMin, _enabledMax));

  // Turns a glide to an end the bounds no longer hold back to them, at its
  // speed; the value a drag gives back when it is taken lies in them too.
  void _reaim() {
    if (_press case final press?) press.value = _caught(_enabled(press.value));
    if (!_releasing) return;
    final target = _caught(_enabled(_settle.target));
    if (target == _settle.target) return;
    _settle.retarget(now, target, spring: SliderTuning.releaseSpring);
    lens.follow(now);
  }

  // The value at place [x]: the stop near it, if one takes it.
  double _caught(double x) {
    if (ticks < 2) return x;
    final stop = _enabledStopNear(x);
    return snapsToTicks || (x - stop).abs() <= tickZone ? stop : x;
  }

  /// The length of the track.
  double get width => followed(_width);

  /// Changes the track width without feeding the relayout into flex.
  set width(double value) {
    if (_width == value) return;
    _width = value;
    lens.resetFlex(now, _thumbAt(now));
    lens.follow(now);
  }

  double _value;
  double _reported;
  bool _programmatic = false;
  // The finger's travel past an end, before the band.
  double _past = 0;
  // What a finger left of it, on its way back onto the end by itself.
  late final MotionValue<double> _returning;
  bool _releasing = false;
  late final MotionValue<double> _settle;

  /// Whether a slider with ticks shows its place, [_settle]'s, through the
  /// detent curve: from a drag on, until the value is set from outside.
  bool _detented = false;

  /// The thumb's lens; it follows the thumb.
  late final SmallLensMotion lens;

  _Press? _press;
  static const _release = #release;

  /// How far the thumb center travels between the ends.
  double get travel => metrics.travelIn(width);

  /// The value's visible rest: a swing that moves the thumb less than
  /// [MotionRest.length] along [travel].
  double get _valueRest => MotionRest.scale(travel);

  /// The rest of a place shown through the detent curve that comes to a
  /// stop: the swing whose curved image moves the thumb less than
  /// [MotionRest.length]. Within [_detentReach] of a stop the curve shows a
  /// swing r as `reach * (r / reach)^tickExponent`.
  double _settleRest() {
    final rest = _valueRest;
    if (!_curved ||
        _caught(_settle.target) != _enabledStopNear(_settle.target)) {
      return rest;
    }
    final reach = _detentReach;
    if (rest >= reach) return rest;
    return reach * math.pow(rest / reach, 1 / tickExponent);
  }

  bool get _curved => _detented && ticks >= 2;

  // How far on either side of a stop the detent curve holds the thumb: to
  // the midpoint between two stops, or where the ticks only catch, over the
  // zone they do it in.
  double get _detentReach {
    final half = 0.5 / (ticks - 1);
    return snapsToTicks ? half : math.min(half, tickZone);
  }

  /// The current value, 0 to 1.
  double get value => _valueAt(now);

  /// The value last reported in a [SliderChanged], or set from
  /// outside.
  double get reportedValue => followed(_reported);

  /// Whether the finger is dragging the thumb.
  bool get isDragging => followed(_press?.dragging ?? false);

  /// Whether the value is still springing onto where a release sent it.
  bool get isGliding => followed(_releasing);

  /// Whether an animated [setValue] is moving the thumb.
  bool get isAnimatingValueChange =>
      followed(_programmatic && !_settle.restsAt(now, _valueRest));

  /// How far the track stretches past an end: the finger's travel past it
  /// through a [RubberBand] of [stretchAmount], positive past the maximum
  /// end, negative past the minimum end.
  double get stretch => _stretchAt(now);

  double _stretchAt(double t) => RubberBand(
    0,
    0,
    dimension: stretchAmount * metrics.scale,
  ).overshoot(_past + _returning.valueAt(t) + _releaseExcess(t));

  // A release spring that carries the value past an end stretches the track
  // by that excess, as UIKit's unclamped value does: a fling into an end
  // bounces off it.
  double _releaseExcess(double t) {
    if (!_releasing) return 0;
    final p = _settle.valueAt(t);
    return (p - p.clamp(0.0, 1.0)) * width;
  }

  /// The thumb center along the track, stretch included.
  double get thumbCenter => _thumbAt(now);

  /// Where the thumb shows the value, 0 to 1: the value itself, or for a
  /// stepped slider its place seen through the detent curve.
  double get position => _positionAt(now);

  /// The right end of the fill, stretch included: under the thumb center,
  /// running out to the track end within a fiftieth of either end; the value's
  /// share of the track without a thumb.
  ///
  /// Measured without a thumb on the iOS 27.2 simulator (slider passport,
  /// "Recheck").
  double get fillEnd {
    final u = position;
    final ends = trackEnds;
    if (width <= 0) return ends.left;
    if (!showsThumb) return ends.left + u * (ends.right - ends.left);
    final half = metrics.thumbSize.width / 2;
    final slope = half / _fillRamp + travel;
    final center = metrics.thumbCenterAt(width, u);
    final end = u < 0.5
        ? math.min(center, slope * u)
        : width - math.min(width - center, slope * (1 - u));
    return ends.left + end * (ends.right - ends.left) / width;
  }

  /// The tick centers along the unstretched track, empty when continuous.
  List<double> get tickCenters => metrics.tickCenters(width, ticks);

  /// The track ends, stretch included.
  SliderTrackEnds get trackEnds {
    final s = stretch;
    final near = (1 + drift / 2) * s;
    final far = 1.5 * drift * s;
    return s >= 0
        ? SliderTrackEnds(left: far, right: width + near)
        : SliderTrackEnds(left: near, right: width + far);
  }

  /// Whether the slider draws its thumb; without, its track is the metrics'
  /// thumbless height, a touch anywhere on it grabs it and drags the value
  /// from where it stands, and the track grows to the pressed thumbless
  /// height under the finger.
  ///
  /// Measured on the iOS 27.2 simulator (slider passport, "Thumbless and
  /// default drag mapping, overdrag stretch").
  bool get showsThumb => followed(_showsThumb);
  bool _showsThumb = true;
  set showsThumb(bool value) {
    if (value == _showsThumb) return;
    _showsThumb = value;
    changed();
  }

  late final MotionValue<double> _pressed = own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );

  /// The track height: a thumbless track grown under a finger, and thinner
  /// while stretched.
  double get currentTrackHeight {
    final rest = !showsThumb
        ? lerpDouble(
            metrics.thumblessTrackHeight,
            metrics.pressedThumblessTrackHeight,
            _pressed.valueAt(now),
          )!
        : metrics.trackHeight;
    final amount = stretchAmount * metrics.scale;
    final f = amount < 1 ? 0.0 : stretch.abs() / amount;
    final squished = math.min(
      _squish * rest,
      rest - _minSquish * metrics.scale,
    );
    return rest * (1 - f) + squished * f;
  }

  /// Whether a press at [x] grabs the thumb: anywhere on a thumbless track.
  bool hitsThumb(double x) =>
      !showsThumb ||
      (x - thumbCenter).abs() <=
          math.max(metrics.thumbSize.width, minThumbHitSize) / 2;

  /// A finger touched the slider at [x]; only the thumb responds, or
  /// anywhere on a thumbless track.
  void pointerDown(double t, double x) {
    advance(t);
    if (isScheduled(_release)) _letStretchGo(t);
    if (!hitsThumb(x)) return;
    _stopGlide(t);
    _stopProgrammatic(t);
    _press = _Press(t, x);
    lens.lift(t);
    if (!showsThumb) {
      _pressed.retarget(t, 1, spring: SliderTuning.thumblessPressSpring);
    }
  }

  /// The finger moved to [x].
  ///
  /// With [begin], a drag that has not begun yet begins here and counts
  /// the travel from [x], as UIKit's pan does when its start waited on
  /// another gesture: it resets its translation instead of removing the
  /// hysteresis.
  void pointerMove(double t, double x, {bool begin = false}) {
    advance(t);
    final press = _press;
    if (press == null) return;
    press.pan.addPosition(t, Offset(x, 0));
    if (!press.dragging) {
      final travel = x - press.downX;
      if (!begin && travel.abs() < panSlop) return;
      _stopProgrammatic(t);
      press.dragging = true;
      press.anchor = begin ? x : press.downX + travel.sign * panSlop;
      if (ticks >= 2 && !_detented) {
        // The thumb stands where a value set from outside put it: from here on
        // the curve shows it there, and holds a release on the track.
        _settle.snap(t, _placeShownAt(_settle.valueAt(t)));
        _detented = true;
      }
      press.from = _settle.valueAt(t);
      if (_value != _reported) _set(_caught(_enabled(_value)));
      press.value = _value;
      return;
    }
    _stopProgrammatic(t);
    final raw = press.from + (x - press.anchor) / width;
    final travel = raw * width;
    _past = travel - travel.clamp(0.0, width);
    lens.follow(t);
    final clamped = _enabled(raw.clamp(0.0, 1.0));
    _detented = true;
    _settle.snap(t, clamped);
    if (!_stepped) {
      final caught = _caught(clamped);
      if (caught != _value &&
          (caught == 0 || caught == 1 || caught != clamped)) {
        _emit(
          SliderFelt(detent: caught != clamped && caught > 0 && caught < 1),
        );
      }
      _set(caught);
      return;
    }
    final stop = _enabledStopNear(clamped);
    if (stop != _value) _emit(SliderFelt(detent: stop > 0 && stop < 1));
    _set(stop);
  }

  /// The finger left the slider at [x]: the value springs onto where the
  /// speed of the finger's last moves projects it, even when the finger
  /// stopped before it lifted.
  void pointerUp(double t, double x) {
    advance(t);
    final press = _press;
    if (press == null) return;
    final velocity = press.pan.velocity.dx;
    _press = null;
    lens.unlift(t);
    _pressed.retarget(t, 0, spring: SliderTuning.thumblessPressSpring);
    if (!press.dragging) return _resume(t);
    if (_stepped) {
      _releaseStretch(t, velocity);
      _settleOnStop(t, velocity);
      _emit(SliderChangeEnded(_value));
      return;
    }
    final v = width > 0 ? velocity / width : 0.0;
    final past = width > 0 ? _past / width : 0.0;
    final place = _settle.valueAt(t);
    final target = _caught(
      _enabled(_projection.landing(place + past, v).clamp(0.0, 1.0)),
    );
    // UIKit springs the unclamped place from the release speed: the value
    // takes the speed when it moves, the travel past an end only otherwise.
    _releaseStretch(t, target == place ? velocity : 0);
    if (target != place) {
      _settle
        ..snap(t, place)
        ..setVelocity(t, v)
        ..retarget(t, target, spring: SliderTuning.releaseSpring);
      lens.follow(t);
    }
    // A place that only settles onto the stop that has the value already
    // changes nothing more.
    if (target == _value) {
      _emit(SliderChangeEnded(_value));
    } else {
      _releasing = true;
    }
  }

  // A press that caught the thumb on its way to a value set from outside, and
  // never dragged it, lets it go on.
  void _resume(double t) {
    if (_value != _reported) setValue(t, _reported, animated: true);
  }

  Projection get _projection => Projection.fast.copyWith(
    minDistance: width > 0 ? _tickProjectionThreshold / width : 0,
  );

  /// The touch was cancelled; the value stays where it is, or, with
  /// [revert], returns to where the drag picked it up - for a touch
  /// another gesture took over before the slider owned it.
  void pointerCancel(double t, {bool revert = false}) {
    advance(t);
    final press = _press;
    if (press == null) return;
    _press = null;
    lens.unlift(t);
    _pressed.retarget(t, 0, spring: SliderTuning.thumblessPressSpring);
    if (!press.dragging) return _resume(t);
    if (revert) {
      _dropStretch(t);
      _set(press.value);
      _detented = false;
      if (_stepped) {
        // The drag may have caught the thumb on its way to a stop.
        _settle
          ..snap(t, press.from)
          ..retarget(t, _value);
      } else {
        _settle.snap(t, _value);
      }
      lens.follow(t);
    }
    _releaseStretch(t, 0);
    if (ticks >= 2 && !revert) {
      _settleOnStop(t, 0);
    } else if (_enabled(_value) case final within
        when !revert && within != _value) {
      // The bounds narrowed under a finger that did not move since.
      _settle.retarget(t, within, spring: SliderTuning.releaseSpring);
      lens.follow(t);
      _releasing = true;
      return;
    }
    _emit(SliderChangeEnded(_value));
  }

  /// Sends a released place among ticks, moving at [speed] pixels per second,
  /// to the stop that takes its projection.
  void _settleOnStop(double t, double speed) {
    final from = _settle.valueAt(t);
    final v = width > 0 ? speed / width : 0.0;
    final stop = _caught(_enabled(_projection.landing(from, v)));
    _settle.setVelocity(t, v);
    _settle.retarget(t, stop, spring: SliderTuning.releaseSpring);
    _set(stop);
    lens.follow(t);
  }

  /// The index of the stop nearest to [x]; a tie goes to the lower one.
  int _stopIndex(double x) {
    final steps = ticks - 1;
    return (x.clamp(0.0, 1.0) * steps - 0.5).ceil().clamp(0, steps);
  }

  double _stopNear(double x) => _stopIndex(x) / (ticks - 1);

  // The stop nearest to [x] a drag may take the value to: one within the
  // enabled bounds, where they hold any.
  double _enabledStopNear(double x) {
    final steps = ticks - 1;
    final first = (enabledMin * steps - 1e-6).ceil();
    final last = (enabledMax * steps + 1e-6).floor();
    final index = _stopIndex(x);
    return (first > last ? index : index.clamp(first, last)) / steps;
  }

  /// Where a slider with ticks shows place [p]: the nearest enabled stop plus
  /// [_detentReach] on that side times the fraction of it to the power
  /// [tickExponent]. Out of every stop's reach, and beyond the outer stops,
  /// the place shows as it is, held on the track (UIKit rubber-bands a release
  /// overshoot there).
  double _detent(double p) {
    final stop = _enabledStopNear(p);
    final reach = _detentReach;
    final u = (p - stop) / reach;
    if (u.abs() >= 1 || p <= 0 || p >= 1) return p.clamp(0.0, 1.0);
    return stop + reach * math.pow(u, tickExponent);
  }

  // The place [_detent] shows at [shown].
  double _placeShownAt(double shown) {
    final stop = _enabledStopNear(shown);
    final reach = _detentReach;
    final u = (shown - stop) / reach;
    if (u.abs() >= 1 || shown <= 0 || shown >= 1) return shown;
    return stop + reach * u.sign * math.pow(u.abs(), 1 / tickExponent);
  }

  /// Sets the value without a touch: the thumb jumps there, or with
  /// [animated] travels there on [SliderTuning.programmaticSpring] from
  /// where it shows, as UIKit's `setValue(_:animated: true)` does.
  ///
  /// The animated thumb stays between the ends; on iOS the spring's
  /// overshoot at an end stretches the track instead (not reproduced). A
  /// stepped slider jumps. A press on its way stops the thumb: a drag takes
  /// it from there, and a press that ends without one lets it go on.
  void setValue(double t, double value, {bool animated = false}) {
    advance(t);
    final shown = _positionAt(t);
    _stopGlide(t);
    final clamped = value.clamp(0.0, 1.0);
    _value = _stepped ? _stopNear(clamped) : clamped;
    _reported = _value;
    _detented = false;
    changed();
    final travels = animated && !_stepped;
    if (travels || shown == _value) {
      _letStretchGo(t);
    } else {
      _dropStretch(t);
    }
    if (travels && shown != _value) {
      if (!_programmatic) _settle.snap(t, shown);
      _programmatic = true;
      _settle.retarget(t, _value, spring: SliderTuning.programmaticSpring);
      lens.follow(t);
      return;
    }
    _programmatic = false;
    _settle.snap(t, _value);
    lens.resetFlex(t, _thumbAt(t));
  }

  void _stopProgrammatic(double t) {
    if (!_programmatic) return;
    _programmatic = false;
    _value = _settle.valueAt(t).clamp(0.0, 1.0);
    _settle.snap(t, _value);
  }

  @override
  void didAdvance(double t) {
    if (!_releasing) return;
    if (_settle.restsAt(t, _valueRest)) {
      _releasing = false;
      _settle.snap(t, _settle.target);
      _set(_settle.target);
      _emit(SliderChangeEnded(_value));
      return;
    }
    _set(_caught(_enabled(_valueAt(t))));
  }

  void _stopGlide(double t) {
    if (!_releasing) return;
    final excess = _releaseExcess(t);
    final speed = excess == 0 ? 0.0 : _settle.velocityAt(t) * width;
    _value = _valueAt(t);
    _releasing = false;
    _settle.snap(t, _value);
    _past += excess;
    _letStretchGo(t, speed: speed);
  }

  // The travel past an end springs back onto it from the release speed
  // after the hold, and the stretch is its band on every frame.
  void _releaseStretch(double t, double velocity) {
    if (_past == 0) return;
    at(
      t + releaseHold,
      (s) => _letStretchGo(s, speed: velocity),
      slot: _release,
    );
  }

  // The stretch goes back by itself from now on, beside what the next drag
  // adds.
  void _letStretchGo(double t, {double speed = 0}) {
    unschedule(_release);
    if (_past != 0) {
      _returning
        ..setPresentation(
          t,
          _returning.valueAt(t) + _past,
          velocity: _returning.velocityAt(t) + speed,
        )
        ..retarget(t, 0);
      _past = 0;
    }
    lens.follow(t);
  }

  void _dropStretch(double t) {
    unschedule(_release);
    _past = 0;
    _returning.snap(t, 0);
  }

  void _set(double value) {
    _value = value;
    if (value == _reported) return;
    _reported = value;
    _emit(SliderChanged(value));
  }

  void _emit(SliderEvent event) => onEvent?.call(event);

  double _valueAt(double t) =>
      _releasing ? _settle.valueAt(t).clamp(0.0, 1.0) : _value;

  double _positionAt(double t) {
    if (_programmatic) return _settle.valueAt(t).clamp(0.0, 1.0);
    if (_curved) return _detent(_settle.valueAt(t));
    return _stepped ? _settle.valueAt(t) : _valueAt(t);
  }

  double _thumbAt(double t) =>
      metrics.thumbCenterAt(width, _positionAt(t)) +
      (1 + drift / 2) * _stretchAt(t);
}

/// Where a key takes a slider's value.
@internal
extension SliderMotionSteps on SliderMotion {
  /// The value a drag that ends at [x] leaves: within the enabled bounds, and
  /// on an enabled stop of a slider that snaps.
  double reachable(double x) =>
      _stepped ? _enabledStopNear(_enabled(x)) : _enabled(x);
}

class _Press(double t, final double downX) {
  this {
    pan.addPosition(t, Offset(downX, 0));
  }

  final pan = PanVelocityTracker();
  bool dragging = false;
  double anchor = 0;

  // The place and the value the drag picked up, apart while a thumb caught on
  // its way to a stop.
  double from = 0;
  double value = 0;
}

/// Where a slider's track ends, stretch included.
///
/// See also:
///
///  * [SliderMotion.trackEnds], which answers it.
@immutable
final class const SliderTrackEnds({
  /// The track's left end, in points from the slider's left edge.
  required final double left,

  /// The track's right end, in points from the slider's left edge.
  required final double right,
}) {
  /// Creates the ends.
  this;

  @override
  bool operator ==(Object other) =>
      other is SliderTrackEnds && other.left == left && other.right == right;

  @override
  int get hashCode => Object.hash(left, right);

  @override
  String toString() => 'SliderTrackEnds($left, $right)';
}

/// What a [SliderMotion] tells its host.
///
/// See also:
///
///  * [SliderMotion], which raises them.
abstract final class const SliderEvent();

/// The user changed the value to [value], 0 to 1.
final class const SliderChanged(
  /// The new value, 0 to 1.
  final double value,
) extends SliderEvent {
  /// Creates the event.
  this;
}

/// A drag, and the glide after it, ended on [value], 0 to 1; so does a
/// cancelled drag.
final class const SliderChangeEnded(
  /// The final value, 0 to 1.
  final double value,
) extends SliderEvent {
  /// Creates the event.
  this;
}

/// A dragging finger took the value onto either end, or, with [detent], onto
/// another inner stop of a stepped slider: the moments UIKit's slider plays its
/// end and detent haptics.
///
/// A fling gliding into an end raises none.
final class const SliderFelt({
  /// Whether the value reached an inner stop rather than an end.
  required final bool detent,
}) extends SliderEvent {
  /// Creates the event.
  this;
}
