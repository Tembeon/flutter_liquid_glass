import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/src/motions/small_lens.dart';
import 'package:flutter/gestures.dart' show LeastSquaresSolver;
import 'package:meta/meta.dart';

/// The springs of an iOS 27 slider.
@internal
abstract final class SliderTuning() {
  /// The critically damped spring, response 0.4 s, a released slider moves
  /// on from the release speed: a stepped one onto its stop, and a drag
  /// released past an end back onto that end, the stretch following it.
  ///
  /// From UIKit's code (slider passport, "Spec").
  static const releaseSpring = Spring.response(0.4);

  /// The spring an animated [SliderMotion.setValue] moves the thumb and fill
  /// on: iOS's programmatic-update spring, response 0.4, damping 0.8.
  ///
  /// The duration does not depend on the distance, whatever UISlider.h's "fixed
  /// velocity" says.
  ///
  /// From UIKit's code, confirmed on the iOS 27 simulator (slider passport,
  /// "Spec").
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

/// The geometry of a slider: its box, its track, the thumb at rest and
/// lifted, and its tick marks; iOS's by default.
///
/// A design system of another size gives a raw slider its own: the thumb
/// travels the track less its own width, the ticks sit under the thumb's
/// stops, and the rubber band past an end scales with the thumb's height,
/// so the motion keeps its feel in the other box. The finger's distances
/// (the pan's slop, the reach around the thumb, the projection that picks a
/// stop) belong to the finger and do not scale, nor do the springs and the
/// glide, which are times.
///
/// See also:
///
///  * [SliderMotion], which moves the thumb over it.
///  * `GlassSlider`, the widget drawn at it.
@immutable
final class const GlassSliderMetrics({
  /// The height of the slider's box; the track runs through its middle.
  required final double height,

  /// The height of the resting track.
  required final double trackHeight,

  /// The height of the track of a slider that draws no thumb.
  required final double thumblessTrackHeight,

  /// The height the track of a slider that draws no thumb grows to under a
  /// finger.
  required final double pressedThumblessTrackHeight,

  /// The resting thumb.
  required final Size thumbSize,

  /// The thumb lifted under a finger.
  required final Size liftedThumbSize,

  /// The diameter of a tick mark.
  required final double tickSize,

  /// How far below the track's center the tick centers sit.
  required final double tickOffset,
}) {
  /// Describes a slider's geometry.
  this;

  /// iOS 27's `UISlider`: a 34 point box, a 6 point track (7 without a thumb,
  /// radius 3.5, 16.8 while pressed), a 37 x 24 thumb lifted to 57.35 x 37.2
  /// and 3 point ticks 8.5 below the track's center.
  ///
  /// Measured on an iPhone 16 Pro and the simulator (slider passport, "Spec"
  /// and "Thumbless and default drag mapping, overdrag stretch"). Source not
  /// recorded: the box's height.
  static const ios = GlassSliderMetrics(
    height: 34,
    trackHeight: 6,
    thumblessTrackHeight: 7,
    pressedThumblessTrackHeight: 16.8,
    thumbSize: Size(37, 24),
    liftedThumbSize: Size(57.35, 37.2),
    tickSize: 3,
    tickOffset: 8.5,
  );

  /// The scale of the visual distances against iOS's: this thumb's height
  /// over iOS's.
  double get scale => thumbSize.height / ios.thumbSize.height;

  /// The distance of the first tick center from the track's start: half a
  /// point, scaled, before the thumb's center at the first stop, 18 on iOS.
  ///
  /// Measured (slider passport, "Spec").
  double get tickInset => thumbSize.width / 2 - 0.5 * scale;

  /// The tick centers along the unstretched track of a slider [width] wide
  /// with [ticks] stops, spaced by the thumb's travel; empty with fewer
  /// than two.
  List<double> tickCenters(double width, int ticks) {
    if (ticks < 2) return const [];
    final travel = travelIn(width);
    return [
      for (var i = 0; i < ticks; i++) tickInset + i * travel / (ticks - 1),
    ];
  }

  /// How far the thumb center travels between the ends of a slider [width]
  /// wide.
  double travelIn(double width) => math.max(0, width - thumbSize.width);

  /// Where the resting thumb's center stands along a slider [width] wide
  /// that shows [position], 0 at its start to 1 at its end.
  double thumbCenterAt(double width, double position) =>
      thumbSize.width / 2 + position * travelIn(width);

  /// These metrics with the given fields replaced.
  GlassSliderMetrics copyWith({
    double? height,
    double? trackHeight,
    double? thumblessTrackHeight,
    double? pressedThumblessTrackHeight,
    Size? thumbSize,
    Size? liftedThumbSize,
    double? tickSize,
    double? tickOffset,
  }) => GlassSliderMetrics(
    height: height ?? this.height,
    trackHeight: trackHeight ?? this.trackHeight,
    thumblessTrackHeight: thumblessTrackHeight ?? this.thumblessTrackHeight,
    pressedThumblessTrackHeight:
        pressedThumblessTrackHeight ?? this.pressedThumblessTrackHeight,
    thumbSize: thumbSize ?? this.thumbSize,
    liftedThumbSize: liftedThumbSize ?? this.liftedThumbSize,
    tickSize: tickSize ?? this.tickSize,
    tickOffset: tickOffset ?? this.tickOffset,
  );

  /// The metrics between [a] and [b] at [t]; a null end jumps to the other
  /// at the middle.
  static GlassSliderMetrics? lerp(
    GlassSliderMetrics? a,
    GlassSliderMetrics? b,
    double t,
  ) {
    if (identical(a, b)) return a;
    if (a == null || b == null) return t < 0.5 ? a : b;
    return GlassSliderMetrics(
      height: lerpDouble(a.height, b.height, t)!,
      trackHeight: lerpDouble(a.trackHeight, b.trackHeight, t)!,
      thumblessTrackHeight: lerpDouble(
        a.thumblessTrackHeight,
        b.thumblessTrackHeight,
        t,
      )!,
      pressedThumblessTrackHeight: lerpDouble(
        a.pressedThumblessTrackHeight,
        b.pressedThumblessTrackHeight,
        t,
      )!,
      thumbSize: Size.lerp(a.thumbSize, b.thumbSize, t)!,
      liftedThumbSize: Size.lerp(a.liftedThumbSize, b.liftedThumbSize, t)!,
      tickSize: lerpDouble(a.tickSize, b.tickSize, t)!,
      tickOffset: lerpDouble(a.tickOffset, b.tickOffset, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GlassSliderMetrics &&
      other.height == height &&
      other.trackHeight == trackHeight &&
      other.thumblessTrackHeight == thumblessTrackHeight &&
      other.pressedThumblessTrackHeight == pressedThumblessTrackHeight &&
      other.thumbSize == thumbSize &&
      other.liftedThumbSize == liftedThumbSize &&
      other.tickSize == tickSize &&
      other.tickOffset == tickOffset;

  @override
  int get hashCode => Object.hash(
    height,
    trackHeight,
    thumblessTrackHeight,
    pressedThumblessTrackHeight,
    thumbSize,
    liftedThumbSize,
    tickSize,
    tickOffset,
  );
}

/// The motion of an iOS 27 slider: value, thumb lens and track stretch.
///
/// Only the thumb is a handle: a press on it lifts the thumb lens, a tap
/// or a drag that starts on the track does nothing, except on a [thumbless]
/// slider, whose whole track is the handle. A drag begins once
/// the finger has moved [panSlop] pixels and maps its travel beyond that
/// distance onto the value by the full track width, as UIKit's pan
/// removes its hysteresis from the translation (a drag whose start had to
/// wait counts from where it begins, see [pointerMove]). So the thumb
/// trails the finger and never catches up with it: when the value reaches
/// an end, the finger leads the thumb by the slop plus the thumb width
/// times the travel left, and only past that point does the track
/// stretch. The thumb follows the value directly. On release the value
/// glides on: it keeps the release speed for [glideCoast], then the speed
/// decays exponentially with the time constant [glideDecay], so a release
/// at speed v travels v times their sum further, stopping at the ends. A
/// release while the track is stretched does not glide. Past either end
/// the whole track stretches toward the finger on a rubber band and gets
/// thinner ([stretch]); on release, after [releaseHold], the finger's travel
/// past the end springs back onto it on [SliderTuning.releaseSpring] from the
/// release speed, and the stretch follows it through the band.
///
/// The fill ends under the thumb center, except within [fillRamp] of
/// either end, where it runs linearly to the track end, so a full slider
/// is filled to its end and an empty one shows no fill.
///
/// With [ticks] (two or more) the value snaps to evenly spaced stops: the
/// reported value is the stop nearest to where the finger maps, and the
/// thumb and fill show that place through a detent curve: at a fraction u
/// of the way from the stop to the midpoint between two stops they have
/// left the stop by u to the power [tickExponent] of that way, so the
/// thumb sits near a stop and moves over to the next one only close to the
/// midpoint, with no smoothing and no dependence on the finger's speed. A
/// fast finger crosses that band within a frame or two and the thumb seems
/// to jump stop to stop; a slow one shows it between. After a release the
/// place springs ([SliderTuning.releaseSpring], from the release
/// speed) onto the stop nearest to where the release speed projects it
/// ([Projection.fast], when that is at least [tickProjectionThreshold]),
/// seen through the same curve, without a glide.
///
/// Without [snapsToTicks] (UIKit's `allowsTickValuesOnly = false`) the ticks
/// only catch: the value tracks the finger freely and takes a stop only within
/// [tickZone] of the track from it, as UIKit's does.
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
/// From UIKit's code, checked on a device: the pan, the stops and their
/// release, the track's stretch and its return. Fitted to the device: the
/// glide (slider passport, "Spec").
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

  /// Whether the value snaps to the ticks; without, they only catch it
  /// within [tickZone].
  var bool snapsToTicks = true,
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
    _overshoot = own(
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
      SmallLens(
        restSize: _metrics.thumbSize,
        liftedSize: _metrics.liftedThumbSize,
        position: _thumbAt,
      ),
    );
  }

  /// The slider's geometry; a new one takes effect at once.
  GlassSliderMetrics get metrics => _metrics;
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
  /// From UIKit's code, confirmed on a device (slider passport, "Spec").
  static const double panSlop = 10;

  /// Minimum hit-target width/height of a glass slider's thumb (`48 x 48` pt).
  ///
  /// From UIKit's code (slider passport, "Hit target, intrinsic size & fluid
  /// settings").
  static const double minThumbHitSize = 48;

  /// Seconds the value keeps the release speed after the release.
  ///
  /// Fitted to the device glides (slider passport, "Spec").
  static const double glideCoast = 0.04;

  /// The time constant, in seconds, of the release speed's exponential
  /// decay after [glideCoast].
  ///
  /// Fitted to the device glides (slider passport, "Spec").
  static const double glideDecay = 0.083;

  /// The most the track ever stretches past an end, scaled by
  /// [GlassSliderMetrics.scale]: the dimension of the [RubberBand], on
  /// UIKit's coefficient, that the finger's travel past the end goes through.
  ///
  /// From UIKit's code; 12 read on the iOS 27.2 simulator, which two frame
  /// fits agree with (slider passport, "Spec").
  static const double stretchAmount = 12;

  /// The share of the [stretch] the stretched track drifts by toward the
  /// finger: it grows by the rest of the stretch about a center moved by
  /// this share plus half, so its near end moves by `1 + drift / 2` of the
  /// stretch and its far end by `1.5 * drift`.
  ///
  /// From UIKit's code (slider passport, "Spec").
  static const double drift = 0.27;

  /// The share of its thickness a fully stretched track keeps, unless
  /// [minSquish] takes more.
  ///
  /// From UIKit's code (slider passport, "Spec").
  static const double squish = 0.92;

  /// The least a fully stretched track loses of its thickness, scaled by
  /// [GlassSliderMetrics.scale].
  ///
  /// From UIKit's code (slider passport, "Spec").
  static const double minSquish = 4;

  /// Seconds the stretched track holds still after a release before its
  /// return starts.
  ///
  /// NEAR, measured: UIKit's code starts the return as the pan ends, yet
  /// every recorded return past an end, on the simulator and on a device,
  /// starts about this long after the release reaches the slider, while the
  /// drag shows each touch at once (slider passport, "Spec").
  static const double releaseHold = 0.035;

  /// The span of value at either end over which the fill runs from the
  /// thumb center to the track end.
  ///
  /// Fitted to film (slider passport, "Spec").
  static const double fillRamp = 0.0198;

  /// The exponent of the stepped slider's detent curve: at a fraction u of the
  /// way from a stop to the midpoint between two stops, the thumb has left the
  /// stop by u to this power of that way.
  ///
  /// From UIKit's code, confirmed on a device (slider passport, "Spec").
  static const double tickExponent = 5;

  /// The shortest projection, in pixels, that picks a stop other than the one
  /// the finger left the thumb at.
  ///
  /// From UIKit's code, confirmed on a device (slider passport, "Spec").
  static const double tickProjectionThreshold = 10;

  /// The number of tick marks the value snaps to; below two the slider is
  /// continuous.
  ///
  /// A value set between stops, or held when the stops change, shows at
  /// the nearest stop, a tie at the lower one, and raises no
  /// event: UIKit snaps at rest without writing back.
  int get ticks => _ticks;
  set ticks(int value) {
    if (_ticks == value) return;
    final wasStepped = _stepped;
    _ticks = value;
    lens.follow(now);
    if (!_stepped) return;
    final stop = _stopNear(this.value);
    if (wasStepped && stop == _value) return;
    _programmatic = false;
    _glide = null;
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
  /// From UIKit's code (slider passport, "Spec").
  static const double tickZone = 0.05;

  /// The least and the most a drag or its glide can take the value to, 0
  /// to 1.
  double enabledMin = 0;

  /// See [enabledMin].
  double enabledMax = 1;

  double _enabled(double x) => x.clamp(enabledMin, enabledMax);

  // A value that does not snap, taken by a stop within [tickZone] of it.
  double _caught(double x) {
    if (ticks < 2) return x;
    final stop = _stopNear(x);
    return (x - stop).abs() <= tickZone ? stop : x;
  }

  /// The length of the track.
  double get width => _width;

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
  // The finger's travel past an end, before the band: a release springs it
  // back onto the end.
  late final MotionValue<double> _overshoot;
  _Glide? _glide;
  late final MotionValue<double> _settle;

  /// Whether a stepped slider shows its place through the detent curve:
  /// from a drag on, until the value is set from outside.
  bool _detented = false;

  /// The thumb's lens; it follows the thumb.
  late final SmallLens lens;

  _Press? _press;
  static const _release = #release;

  /// How far the thumb center travels between the ends.
  double get travel => metrics.travelIn(width);

  /// The value's visible rest: a swing that moves the thumb less than
  /// [MotionRest.length] along [travel].
  double get _valueRest => MotionRest.scale(travel);

  /// The rest of the place a stepped slider shows through the detent
  /// curve: the swing whose curved image moves the thumb less than
  /// [MotionRest.length]. Within half a step of a stop the curve shows a
  /// swing r as `half * (r / half)^tickExponent`.
  double _settleRest() {
    final rest = _valueRest;
    if (!_stepped || !_detented) return rest;
    final half = 0.5 / (ticks - 1);
    if (rest >= half) return rest;
    return half * math.pow(rest / half, 1 / tickExponent);
  }

  @override
  bool get holds => _glide != null;

  /// The current value, 0 to 1.
  double get value => _valueAt(now);

  /// The value last reported in a [SliderChanged], or set from
  /// outside.
  double get reportedValue => _reported;

  /// Whether the finger is dragging the thumb.
  bool get isDragging => _press?.dragging ?? false;

  /// Whether the value glides on after a release.
  bool get isGliding => _glide != null;

  /// Whether an animated [setValue] is moving the thumb.
  bool get isAnimatingValueChange =>
      _programmatic && !_settle.restsAt(now, _valueRest);

  /// How far the track stretches past an end: the finger's travel past it
  /// through a [RubberBand] of [stretchAmount], positive past the maximum
  /// end, negative past the minimum end.
  double get stretch => _stretchAt(now);

  double _stretchAt(double t) => RubberBand(
    0,
    0,
    dimension: stretchAmount * metrics.scale,
  ).overshoot(_overshoot.valueAt(t));

  /// The thumb center along the track, stretch included.
  double get thumbCenter => _thumbAt(now);

  /// Where the thumb shows the value, 0 to 1: the value itself, or for a
  /// stepped slider its place seen through the detent curve.
  double get position => _positionAt(now);

  /// The right end of the fill, stretch included: under the thumb center,
  /// running out to the track end within [fillRamp] of either end.
  double get fillEnd {
    final u = position;
    final half = metrics.thumbSize.width / 2;
    final slope = half / fillRamp + travel;
    final center = metrics.thumbCenterAt(width, u);
    final end = u < 0.5
        ? math.min(center, slope * u)
        : width - math.min(width - center, slope * (1 - u));
    final ends = trackEnds;
    if (width <= 0) return ends.left;
    return ends.left + end * (ends.right - ends.left) / width;
  }

  /// The tick centers along the unstretched track, empty when continuous.
  List<double> get tickCenters => metrics.tickCenters(width, ticks);

  /// The track ends, stretch included.
  ({double left, double right}) get trackEnds {
    final s = stretch;
    final near = (1 + drift / 2) * s;
    final far = 1.5 * drift * s;
    return s >= 0
        ? (left: far, right: width + near)
        : (left: near, right: width + far);
  }

  /// Whether the slider draws no thumb: its track is the metrics' thumbless
  /// height, a touch anywhere on it grabs it and drags the value from where
  /// it stands, and the track grows to the pressed thumbless height under
  /// the finger.
  ///
  /// Measured on the iOS 27.2 simulator (slider passport, "Thumbless and
  /// default drag mapping, overdrag stretch").
  bool thumbless = false;

  late final MotionValue<double> _pressed = own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );

  /// The track height: a thumbless track grown under a finger, and thinner
  /// while stretched.
  double get currentTrackHeight {
    final rest = thumbless
        ? lerpDouble(
            metrics.thumblessTrackHeight,
            metrics.pressedThumblessTrackHeight,
            _pressed.valueAt(now),
          )!
        : metrics.trackHeight;
    final amount = stretchAmount * metrics.scale;
    final f = amount < 1 ? 0.0 : stretch.abs() / amount;
    final squished = math.min(
      squish * rest,
      rest - minSquish * metrics.scale,
    );
    return rest * (1 - f) + squished * f;
  }

  /// Whether a press at [x] grabs the thumb: anywhere on a thumbless track.
  bool hitsThumb(double x) =>
      thumbless ||
      (x - thumbCenter).abs() <=
          math.max(metrics.thumbSize.width, minThumbHitSize) / 2;

  /// A finger touched the slider at [x]; only the thumb responds, or
  /// anywhere on a thumbless track.
  void pointerDown(double t, double x) {
    advance(t);
    if (isScheduled(_release)) {
      unschedule(_release);
      _overshoot.retarget(t, 0);
      lens.follow(t);
    }
    if (!hitsThumb(x)) return;
    _stopGlide();
    _stopProgrammatic(t);
    _press = _Press(t, x);
    lens.lift(t);
    if (thumbless) {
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
    press._release.add(t, x);
    if (!press.dragging) {
      final travel = x - press.downX;
      if (!begin && travel.abs() < panSlop) return;
      press.dragging = true;
      press.anchor = begin ? x : press.downX + travel.sign * panSlop;
      press.from = _stepped ? _positionAt(t) : _value;
      return;
    }
    final raw = press.from + (x - press.anchor) / width;
    final travel = raw * width;
    _overshoot.snap(t, travel - travel.clamp(0.0, width));
    lens.follow(t);
    final clamped = _enabled(raw.clamp(0.0, 1.0));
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
    _detented = true;
    _settle.snap(t, clamped);
    final stop = _stopNear(clamped);
    if (stop != _value) _emit(SliderFelt(detent: stop > 0 && stop < 1));
    _set(stop);
  }

  /// The finger left the slider at [x]: a slider released moving glides
  /// on, one released after the finger stopped glides on the speed of its
  /// last moves.
  void pointerUp(double t, double x) {
    advance(t);
    final press = _press;
    if (press == null) return;
    final velocity = press._release.at(t, x);
    _press = null;
    lens.unlift(t);
    _pressed.retarget(t, 0, spring: SliderTuning.thumblessPressSpring);
    if (!press.dragging) return;
    final stretched = _overshoot.target != 0;
    _releaseStretch(t, velocity);
    if (_stepped) {
      _settleOnStop(t, velocity);
      _emit(SliderChangeEnded(_value));
      return;
    }
    if (velocity == 0 || stretched) {
      _emit(SliderChangeEnded(_value));
      return;
    }
    _glide = _Glide(start: t, from: _value, speed: velocity / width);
    lens.follow(t);
  }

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
    if (!press.dragging) return;
    if (revert) {
      _overshoot.snap(t, 0);
      _set(_stepped ? _stopNear(press.from) : press.from);
      _settle.snap(t, press.from);
      lens.follow(t);
    }
    _releaseStretch(t, 0);
    if (_stepped && !revert) _settleOnStop(t, 0);
    _emit(SliderChangeEnded(_value));
  }

  /// Sends a released stepped slider's place, moving at [speed] pixels per
  /// second, to the stop its projection picks.
  void _settleOnStop(double t, double speed) {
    final from = _settle.valueAt(t);
    final v = width > 0 ? speed / width : 0.0;
    final projection = Projection.fast.copyWith(
      minDistance: width > 0 ? tickProjectionThreshold / width : 0,
    );
    final stop = _stopNear(projection.landing(from, v));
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

  /// Where a stepped slider shows place [p]: the nearest stop plus the
  /// way to the midpoint on that side times its fraction to the power
  /// [tickExponent]. Beyond the outer stops the place shows as it is, held
  /// on the track (UIKit rubber-bands a release overshoot there).
  double _detent(double p) {
    final steps = ticks - 1;
    final i = _stopIndex(p);
    final stop = i / steps;
    final half = 0.5 / steps;
    final low = i == 0 ? stop : stop - half;
    final high = i == steps ? stop : stop + half;
    final edge = p <= stop ? low : high;
    if (edge == stop) return p.clamp(0.0, 1.0);
    final u = (p.clamp(low, high) - stop) / half;
    return stop + half * math.pow(u, tickExponent);
  }

  /// Sets the value without a touch: the thumb jumps there, or with
  /// [animated] travels there on [SliderTuning.programmaticSpring] from
  /// where it shows, as UIKit's `setValue(_:animated: true)` does.
  ///
  /// The animated thumb stays between the ends; on iOS the spring's
  /// overshoot at an end stretches the track instead (not reproduced). A
  /// stepped slider jumps.
  void setValue(double t, double value, {bool animated = false}) {
    advance(t);
    final shown = _positionAt(t);
    _glide = null;
    final clamped = value.clamp(0.0, 1.0);
    _value = _stepped ? _stopNear(clamped) : clamped;
    _reported = _value;
    _detented = false;
    changed();
    unschedule(_release);
    _overshoot.snap(t, 0);
    if (animated && !_stepped && shown != _value) {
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
    final glide = _glide;
    if (glide == null) return;
    // Half the visible rest, so the glide's snap onto its end is invisible.
    if (glide.remaining(t) * travel < MotionRest.length / 2) {
      _glide = null;
      _set(_caught(_enabled(glide.end.clamp(0.0, 1.0))));
      _emit(SliderChangeEnded(_value));
      return;
    }
    _set(_enabled(glide.value(t).clamp(0.0, 1.0)));
  }

  void _stopGlide() {
    if (_glide == null) return;
    _value = _valueAt(now);
    _glide = null;
    _overshoot.snap(now, 0);
    lens.follow(now);
  }

  // The travel past an end springs back onto it from the release speed
  // after the hold, and the stretch is its band on every frame.
  void _releaseStretch(double t, double velocity) {
    if (_overshoot.target == 0 && _overshoot.valueAt(t) == 0) return;
    at(t + releaseHold, (s) {
      _overshoot
        ..setVelocity(s, velocity)
        ..retarget(s, 0);
      lens.follow(s);
    }, slot: _release);
  }

  void _set(double value) {
    _value = value;
    if (value == _reported) return;
    _reported = value;
    _emit(SliderChanged(value));
  }

  void _emit(SliderEvent event) => onEvent?.call(event);

  double _valueAt(double t) => _glide?.value(t).clamp(0.0, 1.0) ?? _value;

  double _positionAt(double t) {
    if (_programmatic) return _settle.valueAt(t).clamp(0.0, 1.0);
    if (!_stepped) return _valueAt(t);
    final p = _settle.valueAt(t);
    return _detented ? _detent(p) : p;
  }

  double _thumbAt(double t) =>
      metrics.thumbCenterAt(width, _positionAt(t)) +
      (1 + drift / 2) * _stretchAt(t);
}

/// The value's glide after a release: the release speed held for
/// [SliderMotion.glideCoast], then decaying exponentially.
class _Glide({
  required final double start,
  required final double from,
  required final double speed,
}) {
  static const double _coast = SliderMotion.glideCoast;
  static const double _decay = SliderMotion.glideDecay;

  double get end => from + speed * (_coast + _decay);

  double value(double t) {
    final dt = math.max(0, t - start);
    if (dt <= _coast) return from + speed * dt;
    return end - speed * _decay * math.exp(-(dt - _coast) / _decay);
  }

  double remaining(double t) => (end - value(t)).abs();
}

class _Press(double t, final double downX) {
  this {
    _release.add(t, downX);
  }

  bool dragging = false;
  double anchor = 0;
  double from = 0;
  final _release = _ReleaseSpeed();
}

// The speed a slider is released at, as the device glides were measured
// with (the glide's tuning rests on it): a least-squares quadratic over the
// newest 20 positions within 100 ms, broken at a 40 ms gap, as Flutter's
// VelocityTracker fits them; the lift joins the fit when it follows the
// last move within 40 ms, and a lift after a longer stop reads the speed of
// the moves before it.
class _ReleaseSpeed() {
  static const int _history = 20;
  static const double _horizon = 0.1;
  static const double _stopped = 0.04;
  static const int _fewest = 3;

  final List<(double, double)> _samples = [];

  void add(double t, double x) {
    if (_samples.length == _history) _samples.removeAt(0);
    _samples.add((t, x));
  }

  double at(double t, double x) {
    final held = _samples.isNotEmpty && _apart(_samples.last.$1, t);
    return _fit(held ? _samples : [..._samples, (t, x)]);
  }

  static bool _apart(double from, double to) => (to - from).abs() > _stopped;

  static double _fit(List<(double, double)> samples) {
    final (newest, _) = samples.last;
    final time = <double>[];
    final x = <double>[];
    var previous = newest;
    for (final (at, position) in samples.reversed.take(_history)) {
      final age = newest - at;
      if (age > _horizon || _apart(at, previous)) break;
      previous = at;
      time.add(-age * 1000);
      x.add(position);
    }
    if (time.length < _fewest) return 0;
    final fit = LeastSquaresSolver(
      time,
      x,
      List<double>.filled(time.length, 1),
    ).solve(2);
    return fit == null ? 0 : fit.coefficients[1] * 1000;
  }
}

/// What a [SliderMotion] tells its host.
///
/// See also:
///
///  * [SliderMotion], which raises them.
sealed class const SliderEvent();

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
