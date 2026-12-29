import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/direction.dart';
import 'package:apple_liquid_glass/src/foundation/mirror.dart';
import 'package:apple_liquid_glass/src/foundation/row_actions.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion_laws/slider_motion.dart'
    show SliderMotionSteps;
import 'package:apple_liquid_glass/src/raw/scoped_repaint_boundary.dart';
import 'package:apple_liquid_glass/src/raw/tooltip_scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/foundation.dart' show GlassSliderMetrics;

/// Builds a glass slider from [details].
///
/// {@macro apple_liquid_glass.raw_builder}
///
/// A slider's builder runs again when its states, width, stops, direction,
/// neutral value, thumb or metrics change, or when a different builder is
/// passed, not when only its value does: a builder that is a new closure on
/// every build of the slider's parent runs on each of them.
typedef GlassSliderBuilder = Widget Function(
  BuildContext context,
  GlassSliderDetails details,
);

/// What a [GlassSliderBuilder] builds a slider from.
///
/// See also:
///
///  * [RawGlassSlider], which describes its look with these.
///  * `GlassSliderTrack` and `GlassSliderThumb`, parts a builder may keep.
@immutable
final class const GlassSliderDetails({
  /// The frames of the track in the slider's box: it stretches toward a
  /// finger dragged past an end and thins.
  required final MotionSelection<GlassFrame> track,

  /// The frames of the fill from the track's start to the value.
  required final MotionSelection<GlassFrame> fill,

  /// The frames of the thumb: where it sits, how it stretches, and how far
  /// a finger has lifted it into glass.
  required final MotionSelection<GlassFrame> thumb,

  /// The centers of the tick marks in the slider's box, empty for a
  /// continuous slider.
  required final List<Offset> ticks,

  /// The states the slider is in.
  required final Set<WidgetState> states,

  /// The slider's states as they change, or null for a look that shows
  /// neither focus nor hover: a builder hands it to the `GlassSurface` of
  /// the thumb, whose renderer then draws the focus ring and the hover
  /// response.
  final ValueListenable<Set<WidgetState>>? statesListenable,

  /// Whether the look draws the thumb ([RawGlassSlider.showsThumb]).
  final bool showsThumb = true,

  /// The slider's geometry ([RawGlassSlider.metrics]): a look draws its
  /// ticks [GlassSliderMetrics.tickSize] across.
  final GlassSliderMetrics metrics = GlassSliderMetrics.ios,
}) {
  /// Describes a slider.
  this;
}

/// A slider with the measured motion of iOS 27's `UISlider` and no look of
/// its own: [builder] decides how it looks.
///
/// UIKit: `UISlider`. SwiftUI: `Slider`. Flutter: `CupertinoSlider`.
///
/// Only the thumb is a handle: a touch on it lifts it into a lens, a drag maps
/// the finger's travel onto the value by the full track width, a release glides
/// on, and a drag past an end stretches the whole track. A tap on the track
/// does nothing, except on a slider that shows no thumb, whose whole track is
/// the handle and grows under the finger. With [ticks] the value snaps to
/// evenly spaced stops through UIKit's detent curve. A finger takes the thumb
/// within a 48 point tall area around the slider (34 points tall, [metrics]),
/// and a track without a thumb within a 44 point one, where the slider's
/// parent leaves that room. In a scroll view the handle takes the finger at
/// contact, and no scroll begins there; whichever way the finger goes from it,
/// neither does a sheet around it move. The value commands of the arrow keys
/// (mirrored in right-to-left), Home and End, and the accessibility increase
/// and decrease step it, a continuous slider by a tenth of the range (not
/// measured) and a stepped one to the next stop on that side, or take it to
/// [min] and [max], all of them within [enabledMin] and [enabledMax]; it has no
/// larger step, so Page Up and Page Down do nothing, and neither do Space and
/// Enter, as on Flutter's `Slider`. Under Reduce Motion the thumb never lifts,
/// as UIKit's does, and never stretches (an approximation, not measured); the
/// track still stretches past an end. In a right-to-left context the value
/// grows to the left. Without a bounded width the slider is 200 wide (not
/// measured). A dragging finger reaching an end or a stop plays UIKit's end or
/// detent haptic, approximated by a light impact and a selection click; a key
/// or an accessibility step plays none, and a `MotionHapticScope` turns them
/// off. Under a `GlassTooltip` the slider's own node carries the tooltip.
///
/// A look of its own: the track and its fill as glass, the fill tinted, and
/// the thumb as the lens the finger lifts.
///
/// ```dart
/// RawGlassSlider(
///   value: volume,
///   onChanged: (value) => setState(() => volume = value),
///   builder: (context, details) => Stack(
///     children: [
///       for (final frame in [details.track, details.fill])
///         Positioned.fill(
///           child: GlassSurface.live(
///             frame: frame,
///             role: GlassRole.track,
///             glass: Glass.regular(
///               tint: identical(frame, details.fill) ? brand : null,
///             ),
///             child: const SizedBox.expand(),
///           ),
///         ),
///       Positioned.fill(
///         child: GlassSurface.live(
///           frame: details.thumb,
///           role: GlassRole.lens,
///           child: const SizedBox.expand(),
///         ),
///       ),
///     ],
///   ),
/// )
/// ```
///
/// See also:
///
///  * `GlassSlider`, the iOS slider built on it.
///  * `GlassSliderStyle`, the look of that slider.
///  * [SliderMotion], how its thumb and track move.
///  * [GlassSliderMetrics], its geometry.
class const RawGlassSlider({
  /// The value shown.
  ///
  /// A new value that arrives during a drag or its glide waits until it ends.
  required final double value,

  /// Called with each new value as the user drags, as the released thumb glides
  /// on, and on each key or accessibility step; null disables the slider.
  ///
  /// A slider whose [value] does not follow returns to it.
  required final ValueChanged<double>? onChanged,

  /// Builds the slider's look.
  required final GlassSliderBuilder builder,

  /// Called with the value when a finger touches the thumb, and before each
  /// key or accessibility step; [onChangeEnd] follows.
  final ValueChanged<double>? onChangeStart,

  /// Called with the final value when the touch, its drag and its glide
  /// end, and after each key or accessibility step. They end too as the frame
  /// that disables or removes the slider does: a state that went with it is no
  /// longer mounted then.
  final ValueChanged<double>? onChangeEnd,

  /// The value at the track's start.
  final double min = 0,

  /// The value at the track's end.
  final double max = 1,

  /// The number of stops the value snaps to; below two it is continuous.
  ///
  /// A value set between stops shows at the nearest stop, a tie at the lower
  /// one, without calling [onChanged], as UIKit snaps at rest.
  final int ticks = 0,

  /// The value the fill starts from, toward the thumb on either side, or null
  /// for [min]: a balance or a pitch reads from its middle (`neutralValue`).
  ///
  /// Measured on the iOS 27.2 simulator (slider passport, "Recheck").
  final double? neutralValue,

  /// How much a key or a screen reader's increase or decrease changes the value
  /// of a slider without [ticks], as SwiftUI's `Slider(step:)` and UIKit's
  /// `accessibilityIncrement` set it; null for a tenth of the range.
  ///
  /// A finger still moves it freely.
  final double? adjustmentStep,

  /// Whether the value snaps to [ticks]; false, UIKit's
  /// `allowsTickValuesOnly = false`, lets it track the finger freely and takes
  /// a tick only within 0.05 of the track from it, where the thumb eases onto
  /// the tick and off it.
  ///
  /// Not measured (slider passport, "Spec").
  final bool snapsToTicks = true,

  /// The least the user can take the value to, between [min] and [max], as
  /// the lower end of UIKit's `enabledRange` and SwiftUI's `enabledBounds`;
  /// null leaves [min]. Nothing is drawn for it.
  final double? enabledMin,

  /// The most the user can take the value to, between [min] and [max], as
  /// the upper end of UIKit's `enabledRange` and SwiftUI's `enabledBounds`;
  /// null leaves [max]. Nothing is drawn for it.
  final double? enabledMax,

  /// Whether a new [value] from outside moves the thumb on UIKit's
  /// programmatic spring instead of jumping; a stepped slider always jumps.
  final bool animated = false,

  /// Where the slider publishes its states, or null for its own.
  ///
  /// The slider writes the states it keeps: disabled and the states of its
  /// touch, pointer and focus. A state another writer puts there, such as
  /// an app's selected or error, stays, as on Flutter's buttons; one of the
  /// slider's own that another writer sets is written over at the next
  /// change.
  final WidgetStatesController? statesController,

  /// The slider's focus node, or null for its own.
  final FocusNode? focusNode,

  /// Whether the slider takes focus when it first appears.
  final bool autofocus = false,

  /// What accessibility reads for the slider.
  final String? semanticLabel,

  /// Formats the value screen readers read, and the values one step up and
  /// down; null reads it as a percentage of the range.
  final String Function(double value)? semanticFormatterCallback,

  /// Whether the thumb shows, as UIKit's `sliderStyle` and SwiftUI's
  /// `sliderThumbVisibility` choose; without it the track is 7 points tall, a
  /// touch anywhere on it takes the slider without moving the value, and the
  /// track grows to 16.8 under the finger, as iOS 27.2's does.
  ///
  /// Measured on the iOS 27.2 simulator (slider passport, "Thumbless and
  /// default drag mapping, overdrag stretch").
  final bool showsThumb = true,

  /// The slider's geometry, iOS's by default: a look of another size gives
  /// its own, and the thumb's travel, the ticks and the rubber band past an
  /// end follow it.
  final GlassSliderMetrics metrics = GlassSliderMetrics.ios,
  super.key,
}) extends StatefulWidget {
  /// Creates a slider showing [value] between [min] and [max].
  this
    : assert(
        min < max,
        'A slider goes from min up to max, and got min: $min and max: $max.',
      );

  static const double _keyboardStep = 0.1;

  // UIKit grows the thumb to this for a finger; how far a track without one
  // reaches is not measured.
  static const PressReach _thumbReach = PressReach(
    minimumHit: Size.square(SliderMotion.minThumbHitSize),
  );

  @override
  State<RawGlassSlider> createState() => _RawGlassSliderState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DoubleProperty('value', value))
      ..add(
        ObjectFlagProperty<ValueChanged<double>>.has('onChanged', onChanged),
      )
      ..add(
        ObjectFlagProperty<ValueChanged<double>>.has(
          'onChangeStart',
          onChangeStart,
        ),
      )
      ..add(
        ObjectFlagProperty<ValueChanged<double>>.has(
          'onChangeEnd',
          onChangeEnd,
        ),
      )
      ..add(DoubleProperty('min', min, defaultValue: 0))
      ..add(DoubleProperty('max', max, defaultValue: 1))
      ..add(IntProperty('ticks', ticks, defaultValue: 0))
      ..add(DoubleProperty('neutralValue', neutralValue, defaultValue: null))
      ..add(
        DoubleProperty('adjustmentStep', adjustmentStep, defaultValue: null),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'snapsToTicks',
          snapsToTicks,
          defaultValue: true,
        ),
      )
      ..add(DoubleProperty('enabledMin', enabledMin, defaultValue: null))
      ..add(DoubleProperty('enabledMax', enabledMax, defaultValue: null))
      ..add(FlagProperty('animated', value: animated, ifTrue: 'animated'))
      ..add(
        DiagnosticsProperty<WidgetStatesController>(
          'statesController',
          statesController,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<FocusNode>(
          'focusNode',
          focusNode,
          defaultValue: null,
        ),
      )
      ..add(FlagProperty('autofocus', value: autofocus, ifTrue: 'autofocus'))
      ..add(StringProperty('semanticLabel', semanticLabel, defaultValue: null))
      ..add(
        ObjectFlagProperty<String Function(double value)>.has(
          'semanticFormatterCallback',
          semanticFormatterCallback,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>('showsThumb', showsThumb, defaultValue: true),
      )
      ..add(
        DiagnosticsProperty<GlassSliderMetrics>(
          'metrics',
          metrics,
          defaultValue: GlassSliderMetrics.ios,
        ),
      );
  }
}

class _RawGlassSliderState()
    extends State<RawGlassSlider>
    with
        ControlStates<RawGlassSlider>,
        ControlledValue<RawGlassSlider>,
        RowActionsClaim<RawGlassSlider>,
        RawGlassTooltipClaim<RawGlassSlider> {
  late final SliderMotion _motion = _bound(
    SliderMotion(
      width: 0,
      value: _unit(widget.value),
      ticks: widget.ticks,
      snapsToTicks: widget.snapsToTicks,
      metrics: widget.metrics,
      onEvent: _deliver,
      clock: MotionClockScope.of(context),
    ),
  );
  late final _SliderInput _input = _SliderInput(
    motion: _motion,
    start: _start,
    end: _endUnlessGliding,
    command: _command,
  );
  late final List<Interaction> _interactions = [_input];
  late final MotionSelection<bool> _driving = _motion.select(_drivenBy);
  late _SliderFrames _frames = _SliderFrames(
    _motion,
    mirrored: false,
    neutral: _neutral,
  );
  Widget? _visual;
  Object? _visualKey;
  Set<WidgetState>? _visualStates;
  double? _reported;

  // The value the app heard last, which its next build brings back.
  double get _value => _reported ?? widget.value;

  // Where the widget's value sat, 0 to 1, when the slider last returned
  // to it.
  late double _given;
  bool _changing = false;

  @override
  void initState() {
    super.initState();
    _given = _unit(widget.value);
  }

  // A glide has no finger left to end it; a finger's touch ends by itself.
  @override
  void dispose() {
    if (!_input.pressed) _end(_value);
    super.dispose();
  }

  @override
  WidgetStatesController? get statesController => widget.statesController;

  @override
  MotionClock get valueClock => _motion.clock;

  SliderMotion _bound(SliderMotion motion) {
    return motion
      ..metrics = widget.metrics
      ..showsThumb = widget.showsThumb
      ..snapsToTicks = widget.snapsToTicks
      ..enabledMin = _enabledMin
      ..enabledMax = _enabledMax;
  }

  static bool _drivenBy(SliderMotion motion) =>
      motion.isDragging || motion.isGliding;

  @override
  ValueListenable<bool> get userDriving => _driving;

  // A value or range new from outside moves as the widget says; a change
  // the parent refused snaps back.
  @override
  void syncFromWidget() {
    final given = _given;
    final unit = _given = _unit(widget.value);
    if (widget.value == _reported || unit == _motion.reportedValue) return;
    _motion.setValue(
      _motion.clock.now,
      unit,
      animated: widget.animated && unit != given,
    );
    _reported = widget.value;
  }

  @override
  void didUpdateWidget(RawGlassSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    _motion.ticks = widget.ticks;
    _bound(_motion);
    if (oldWidget.min != widget.min ||
        oldWidget.max != widget.max ||
        oldWidget.ticks != widget.ticks ||
        oldWidget.snapsToTicks != widget.snapsToTicks) {
      _reported = null;
      // A glide that new ticks cut short says no end of its own.
      if (_changing && !_input.pressed) _endUnlessGliding();
    }
    _standDisabled();
    if (_neutral != _frames.neutral) {
      _frames = _SliderFrames(
        _motion,
        mirrored: _frames.mirrored,
        neutral: _neutral,
      );
    }
  }

  // A slider disabled while its thumb glides tells its app no more: the thumb
  // stands on the app's value, as a wheel disabled in a turn goes back to it.
  void _standDisabled() {
    if (widget.onChanged != null || !_motion.isGliding) return;
    _motion.setValue(_motion.clock.now, _unit(widget.value));
    _reported = widget.value;
    if (_changing) _endUnlessGliding();
  }

  double? get _neutral => switch (widget.neutralValue) {
    final value? => _unit(value),
    null => null,
  };

  double _unit(double value) => Ramp.fraction(value, widget.min, widget.max);

  double _out(double unit) => widget.min + unit * (widget.max - widget.min);

  void _deliver(SliderEvent event) {
    switch (event) {
      // A value during a drag or glide arms no return: the change ends
      // with SliderChangeEnded, which does, and the slider does not
      // rebuild on every value an app that does not follow ignores.
      case SliderChanged(:final value):
        runOutsideBuild(() {
          final now = _out(value);
          // What a disabled slider does not tell, the app's value is not.
          _reported = widget.onChanged == null ? null : now;
          tellApp(() => widget.onChanged?.call(now));
        });
      case SliderChangeEnded(:final value):
        _ended(_out(value));
      case SliderFelt(:final detent):
        (detent ? MotionHaptic.selection : MotionHaptic.lightImpact).play(
          context,
        );
    }
  }

  void _start() {
    if (_changing) return;
    _changing = true;
    final value = _value;
    tellApp(() => widget.onChangeStart?.call(value));
  }

  // Gone, the slider has no value to return to, and ends its change alone.
  void _ended(double value) =>
      mounted ? notifyChanged(() => _end(value)) : _end(value);

  void _end(double value) {
    if (!_changing) return;
    _changing = false;
    tellApp(() => widget.onChangeEnd?.call(value));
  }

  // A touch that never dragged, or left nothing to glide, raises no
  // SliderChangeEnded; it still ends the change it started.
  void _endUnlessGliding() {
    _standDisabled();
    if (_drivenBy(_motion)) return;
    _ended(_value);
  }

  double _stepFrom(double from, int delta) {
    final to = _motion.reachable(_nextFrom(from, delta));
    // A value set outside the enabled bounds steps back to them only.
    return (to - from) * delta > 0 ? to : from;
  }

  double _nextFrom(double from, int delta) {
    final ticks = widget.ticks;
    if (ticks < 2) {
      final step = switch (widget.adjustmentStep) {
        final step? when step > 0 => step / (widget.max - widget.min),
        _ => RawGlassSlider._keyboardStep,
      };
      return from + delta * step;
    }
    final steps = ticks - 1;
    final at = from * steps;
    // A stop the parent rounded sits a hair off it and still counts as it.
    final base = delta > 0 ? (at + 1e-6).floor() : (at - 1e-6).ceil();
    return (base + delta) / steps;
  }

  double get _enabledMin => switch (widget.enabledMin) {
    final least? => _unit(least),
    null => 0,
  };

  double get _enabledMax => switch (widget.enabledMax) {
    final most? => _unit(most),
    null => 1,
  };

  void _command(ValueCommand command) {
    // A finger on the thumb, and the glide it leaves, say the value.
    if (widget.onChanged == null || _input.pressed || _drivenBy(_motion)) {
      return;
    }
    final from = _unit(widget.value);
    final unit = switch (command) {
      ValueCommand.increase => _stepFrom(from, 1),
      ValueCommand.decrease => _stepFrom(from, -1),
      ValueCommand.toMinimum => _motion.reachable(0),
      ValueCommand.toMaximum => _motion.reachable(1),
      ValueCommand.increaseLarge || ValueCommand.decreaseLarge => from,
    };
    if (unit == from) return;
    final value = _out(unit);
    _start();
    tellApp(() => widget.onChanged?.call(value));
    _end(value);
  }

  Widget _visualFor(double width, Set<WidgetState> states) {
    final frames = _frames;
    final key = (
      widget.builder,
      width,
      widget.ticks,
      frames,
      widget.showsThumb,
      widget.metrics,
    );
    final visual = _visual;
    if (visual != null &&
        key == _visualKey &&
        setEquals(_visualStates, states)) {
      return visual;
    }
    _visualKey = key;
    _visualStates = states;
    final builder = widget.builder;
    final details = GlassSliderDetails(
      track: frames.track,
      fill: frames.fill,
      thumb: frames.thumb,
      ticks: frames.tickCenters(width, widget.ticks),
      states: states,
      statesListenable: widgetStates,
      showsThumb: widget.showsThumb,
      metrics: widget.metrics,
    );
    return _visual = Builder(
      builder: (context) => builder(context, details),
    );
  }

  void _measured(double t, Size size) => _motion.width = size.width;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rtl = context.isRightToLeft;
    if (rtl != _frames.mirrored) {
      _frames = _SliderFrames(_motion, mirrored: rtl, neutral: _neutral);
    }
  }

  @override
  Widget buildControl(BuildContext context) {
    final value = _unit(widget.value);
    final formatter = widget.semanticFormatterCallback;
    final percentValue = GlassLocalizations.of(context).percentValue;
    String percent(double unit) =>
        formatter?.call(_out(unit)) ?? percentValue(unit);
    return MotionScope(
      motion: _motion,
      child: InputRegion(
        interactions: _interactions,
        enabled: widget.onChanged != null,
        statesController: widgetStates,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        semantics: SemanticsProperties(
          label: widget.semanticLabel,
          tooltip: tooltip,
          slider: true,
          value: percent(value),
          increasedValue: percent(_stepFrom(value, 1)),
          decreasedValue: percent(_stepFrom(value, -1)),
          onLongPress: onRowLongPress,
          customSemanticsActions: rowActions,
        ),
        reach: widget.showsThumb
            ? RawGlassSlider._thumbReach
            : glassTargetReach,
        child: LimitedBox(
          maxWidth: 200,
          child: SizedBox(
            width: double.infinity,
            height: widget.metrics.height,
            // The ticks of the first frame need the width at build; the motion
            // hears it from MotionMeasure after layout, where it may change.
            child: ScopedRepaintBoundary(
              builder: (context, constraints) => MotionMeasure(
                onSize: _measured,
                child: withStates(
                  (context, states) => _visualFor(constraints.maxWidth, states),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What a slider shows of its motion: the frames of its track, fill and
/// thumb, laid out left to right or mirrored.
final class _SliderFrames(
  final SliderMotion _motion, {
  required final bool mirrored,

  /// Where the fill starts, 0 to 1, or null for the track's start.
  final double? neutral,
}) {
  double get _y => _motion.metrics.height / 2;

  late final MotionSelection<GlassFrame> track = _motion.select((motion) {
    final ends = motion.trackEnds;
    final height = _trackHeight(motion);
    return GlassFrame(
      rect: _shown(
        Rect.fromLTRB(ends.left, _y - height / 2, ends.right, _y + height / 2),
      ),
    );
  });

  late final MotionSelection<GlassFrame> fill = _motion.select((motion) {
    final ends = motion.trackEnds;
    final height = _trackHeight(motion);
    final neutral = this.neutral;
    if (neutral != null) {
      // From where the fill of the neutral value ends to where it ends now:
      // under the thumb's center, or at the value's share of a track
      // without a thumb.
      final width = motion.width;
      final length = ends.right - ends.left;
      double at(double u) => width <= 0
          ? ends.left
          : ends.left +
                (motion.showsThumb
                    ? motion.metrics.thumbCenterAt(width, u) * length / width
                    : u * length);
      final from = at(neutral);
      final to = at(motion.position);
      return GlassFrame(
        rect: _shown(
          Rect.fromLTRB(
            math.min(from, to),
            _y - height / 2,
            math.max(from, to),
            _y + height / 2,
          ),
        ),
      );
    }
    final end = motion.fillEnd.clamp(ends.left, double.infinity);
    return GlassFrame(
      rect: _shown(
        Rect.fromLTRB(ends.left, _y - height / 2, end, _y + height / 2),
      ),
    );
  });

  late final MotionSelection<GlassFrame> thumb = _motion.select((motion) {
    final x = motion.thumbCenter;
    return motion.lens.frameAt(
      motion.now,
      Offset(mirrored ? motion.width - x : x, _y),
      mirrored: mirrored,
    );
  });

  /// The tick centers of a slider [width] wide with [ticks] stops, from
  /// the width layout gives before the motion hears it.
  List<Offset> tickCenters(double width, int ticks) => [
    for (final x in _motion.metrics.tickCenters(width, ticks))
      Offset(mirrored ? width - x : x, _y + _motion.metrics.tickOffset),
  ];

  static double _trackHeight(SliderMotion motion) =>
      motion.currentTrackHeight.clamp(0.0, double.infinity);

  Rect _shown(Rect rect) => mirrored ? mirroredIn(rect, _motion.width) : rect;
}

/// A slider's touch: it takes a touch only on the thumb, and holds it against
/// a scroll from contact on.
final class _SliderInput({
  required final SliderMotion motion,
  required final VoidCallback start,
  required final VoidCallback end,
  required final ValueChanged<ValueCommand> command,
}) extends Interaction {
  this : super(role: InteractionRole.control);

  bool _touching = false;
  Offset _from = Offset.zero;
  ReadingMirror _mirror = ReadingMirror.none;

  @override
  Set<InputKind> get takes => const {InputKind.pointer, InputKind.adjustment};

  @override
  Set<Axis> get dragAxes => const {Axis.horizontal};

  @override
  bool get waitsForScrolls => false;

  @override
  bool get pressed => _touching;

  @override
  bool get dragged => _touching && motion.isDragging;

  @override
  bool accepts(PointerDownInput down) =>
      super.accepts(down) &&
      motion.hitsThumb(down.readingMirror.map(down).position.dx);

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case AdjustInput(command: final asked):
        command(asked);
      case PointerDownInput() when !accepts(input):
        // A delivery held for a scroll may come after the thumb moved away.
        return const InteractionUpdate(fails: true);
      case PointerDownInput() when accepts(input):
        _touching = true;
        _from = input.position;
        _mirror = input.readingMirror;
        start();
        motion.pointerDown(input.time, _mirror.map(input).position.dx);
        return const InteractionUpdate(verdict: .claimed);
      case PointerMoveInput() when _touching:
        motion.pointerMove(input.time, _mirror.map(input).position.dx);
        // A hold around the slider has a finger that rests; one that goes
        // from the thumb, whichever way, is the slider's to its release, and
        // neither a sheet nor a list in it takes it (measured on the iOS 27.3
        // simulator).
        if ((input.position - _from).distance >= SliderMotion.panSlop) {
          return const InteractionUpdate(verdict: .recognized);
        }
      case PointerUpInput() when _touching:
        _touching = false;
        motion.pointerUp(input.time, _mirror.map(input).position.dx);
        end();
        return const InteractionUpdate(verdict: .recognized);
      case PointerCancelInput() when _touching:
        _touching = false;
        motion.pointerCancel(
          input.time,
          revert: input.reason == PointerCancelReason.taken,
        );
        end();
        return const InteractionUpdate(fails: true);
      default:
    }
    return InteractionUpdate.none;
  }
}
