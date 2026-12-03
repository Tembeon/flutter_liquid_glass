import 'dart:ui';

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis/input.dart';
import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/src/raw/still.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A half of a stepper.
enum GlassStepperHalf {
  /// The minus half: on the left, on the right in a right-to-left context.
  decrement,

  /// The plus half: on the right, on the left in a right-to-left context.
  increment;

  /// Where this half lies in a stepper's [box] laid out in [direction].
  Rect rectIn(Rect box, TextDirection direction) {
    final width = box.width / 2;
    final leading =
        (this == GlassStepperHalf.decrement) ==
        (direction == TextDirection.ltr);
    return Rect.fromLTWH(
      leading ? box.left : box.left + width,
      box.top,
      width,
      box.height,
    );
  }
}

/// The geometry of a stepper: its box, the line between its halves and its
/// signs; iOS's by default.
///
/// A design system of another size gives a stepper its own: the halves, the
/// touch and the focus follow [size], and the default look draws its divider
/// and signs by the rest. The finger's distances (the 44 point target) and
/// the repeat's clock do not scale.
///
/// See also:
///
///  * [RawGlassStepper], which lays out and takes touches by them.
///  * `GlassStepperStyle`, whose `metrics` give them to a glass stepper.
@immutable
final class GlassStepperMetrics {
  /// Describes a stepper's geometry.
  const GlassStepperMetrics({
    required this.size,
    required this.dividerHeight,
    required this.signLength,
    required this.signThickness,
    required this.iconSize,
  });

  /// iOS 27's stepper: a 94 x 32 box, a 1 x 24 divider, and signs whose arms
  /// are 13.33 points long and 2 thick; icons in place of the signs 17 points
  /// (not measured).
  ///
  /// Measured on an iPhone 16 Pro and the iOS 27.2 simulator (stepper passport,
  /// "Recheck").
  static const ios = GlassStepperMetrics(
    size: Size(94, 32),
    dividerHeight: 24,
    signLength: 13.33,
    signThickness: 2,
    iconSize: 17,
  );

  /// The stepper's box, split into its two halves.
  final Size size;

  /// The height of the line between the halves.
  final double dividerHeight;

  /// The length of a sign's arms; iOS draws them a little longer at a limit
  /// and under Bold Text, and a look of another length scales those too.
  final double signLength;

  /// The thickness of a sign's arms, thicker under Bold Text by iOS's
  /// share.
  final double signThickness;

  /// The size of an icon a half shows in place of its sign.
  final double iconSize;

  /// These metrics with the given fields replaced.
  GlassStepperMetrics copyWith({
    Size? size,
    double? dividerHeight,
    double? signLength,
    double? signThickness,
    double? iconSize,
  }) => GlassStepperMetrics(
    size: size ?? this.size,
    dividerHeight: dividerHeight ?? this.dividerHeight,
    signLength: signLength ?? this.signLength,
    signThickness: signThickness ?? this.signThickness,
    iconSize: iconSize ?? this.iconSize,
  );

  /// The metrics between [a] and [b] at [t]; a null end jumps to the other
  /// at the middle.
  static GlassStepperMetrics? lerp(
    GlassStepperMetrics? a,
    GlassStepperMetrics? b,
    double t,
  ) {
    if (identical(a, b)) return a;
    if (a == null || b == null) return t < 0.5 ? a : b;
    return GlassStepperMetrics(
      size: Size.lerp(a.size, b.size, t)!,
      dividerHeight: lerpDouble(a.dividerHeight, b.dividerHeight, t)!,
      signLength: lerpDouble(a.signLength, b.signLength, t)!,
      signThickness: lerpDouble(a.signThickness, b.signThickness, t)!,
      iconSize: lerpDouble(a.iconSize, b.iconSize, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GlassStepperMetrics &&
      other.size == size &&
      other.dividerHeight == dividerHeight &&
      other.signLength == signLength &&
      other.signThickness == signThickness &&
      other.iconSize == iconSize;

  @override
  int get hashCode =>
      Object.hash(size, dividerHeight, signLength, signThickness, iconSize);
}

/// Builds a glass stepper from [details]; it runs again when the held half
/// or the states change.
typedef GlassStepperBuilder = Widget Function(
  BuildContext context,
  GlassStepperDetails details,
);

/// What a [GlassStepperBuilder] builds a stepper from.
///
/// See also:
///
///  * [RawGlassStepper], which describes its look with these.
///  * `GlassStepperPlatter` and `GlassStepperSign`, parts a builder may keep.
@immutable
final class GlassStepperDetails {
  /// Describes a stepper.
  const GlassStepperDetails({
    required this.pressed,
    required this.canDecrement,
    required this.canIncrement,
    required this.states,
    this.metrics = GlassStepperMetrics.ios,
    this.statesListenable,
  });

  /// The half a finger holds, or null.
  final GlassStepperHalf? pressed;

  /// Whether a step down stays at or above the minimum.
  final bool canDecrement;

  /// Whether a step up stays at or below the maximum.
  final bool canIncrement;

  /// The states the stepper is in.
  final Set<WidgetState> states;

  /// The stepper's geometry: its box is [GlassStepperMetrics.size].
  final GlassStepperMetrics metrics;

  /// The stepper's states as they change, or null for a look that shows
  /// neither focus nor hover: a builder hands it to the `GlassSurface` of
  /// the halves, whose renderer then draws the focus ring and the hover
  /// response.
  final ValueListenable<Set<WidgetState>>? statesListenable;
}

/// A stepper with the behavior of iOS 27's `UIStepper` and no look of its own:
/// [builder] decides how it looks.
///
/// UIKit: `UIStepper`. SwiftUI: `Stepper`. Flutter: none.
///
/// There is no motion: a held half highlights at once and clears on release. A
/// tap commits on release. A held half repeats on a clock that starts with the
/// touch: every half second for the first six steps, every tenth of a second up
/// to the twentieth, then every twentieth ([HoldRepeat]). A repeat steps only
/// while the finger is on a half's own box and the step is allowed; one that
/// finds it elsewhere steps nothing and slows the clock back to half a second,
/// without restarting it. Sliding to the other half moves the highlight and the
/// repeat with it without a step. Leaving the control's 44 point tall target,
/// which reaches above and below its 32 point box where its parent leaves that
/// room, drops the highlight but keeps the touch: coming back takes it up
/// again, and a release outside changes nothing. A release after a repeat adds
/// no step.
///
/// A step that would cross [min] or [max] is refused, not clamped, so with a
/// fractional [step] a half disables before the value reaches its limit; with
/// [wraps] it goes on from the other end and no half disables. Without
/// [autorepeat] a touch steps once, at its release, however long it is held.
/// [onChangeStart] comes with the touch and [onChangeEnd] with its release,
/// once, with the value the touch left. The halves swap in a right-to-left
/// context, minus on the right, and the arrow keys follow them: the arrow
/// toward plus increments, as up does. Home and End take the value to [min] and
/// [max]; the stepper has no larger step, so Page Up and Page Down do nothing,
/// and neither do Space and Enter, as on Flutter's `Slider`. The stepper is one
/// Tab stop; its halves are zones that are not focus targets. Screen readers
/// see two buttons with 44 point targets that announce the value and run the
/// same commands as the keys, inside one adjustable node with the value and the
/// accessibility increase and decrease. A disabled stepper ignores input;
/// [builder] sees [WidgetState.disabled].
///
/// A look of its own: two signs, each faint at its end of the range.
///
/// ```dart
/// RawGlassStepper(
///   value: count,
///   onChanged: (value) => setState(() => count = value),
///   builder: (context, details) => Row(
///     children: [
///       for (final (sign, can) in [
///         ('-', details.canDecrement),
///         ('+', details.canIncrement),
///       ])
///         Expanded(
///           child: Center(
///             child: Text(sign, style: TextStyle(color: can ? ink : faint)),
///           ),
///         ),
///     ],
///   ),
/// )
/// ```
///
/// Fidelity. From UIKit's code: the repeat's clock and its slowing back off a
/// half (stepper passport, "The repeat clock"). Measured on an iPhone 16 Pro:
/// the highlight, the commit on release and the slide to the other half
/// (stepper passport, "Device"). Measured on the iOS 27.2 simulator: the halves
/// in right-to-left and a touch without autorepeat (stepper passport, "Recheck"
/// and "Behaviour with real touches").
///
/// See also:
///
///  * `GlassStepper`, the iOS stepper built on it.
///  * `GlassStepperStyle`, the look of that stepper.
///  * [GlassStepperMetrics], its geometry.
///  * [HoldRepeat], the clock a held half repeats on.
class RawGlassStepper extends StatefulWidget {
  /// Creates a stepper showing [value] between [min] and [max].
  const RawGlassStepper({
    required this.value,
    required this.onChanged,
    required this.builder,
    this.onChangeStart,
    this.onChangeEnd,
    this.min = 0,
    this.max = 100,
    this.step = 1,
    this.wraps = false,
    this.autorepeat = true,
    this.decrementLabel,
    this.incrementLabel,
    this.semanticFormatterCallback,
    this.semanticLabel,
    this.statesController,
    this.focusNode,
    this.autofocus = false,
    this.metrics = GlassStepperMetrics.ios,
    super.key,
  }) : onIncrement = null,
       onDecrement = null,
       _custom = false;

  /// Creates a stepper that holds no value and calls [onIncrement] and
  /// [onDecrement] for its halves, as SwiftUI's
  /// `Stepper(onIncrement:onDecrement:)`: a null callback disables its
  /// half, and screen readers hear [semanticLabel] with no value.
  const RawGlassStepper.custom({
    required this.onIncrement,
    required this.onDecrement,
    required this.builder,
    this.autorepeat = true,
    this.decrementLabel,
    this.incrementLabel,
    this.semanticLabel,
    this.statesController,
    this.focusNode,
    this.autofocus = false,
    this.metrics = GlassStepperMetrics.ios,
    super.key,
  }) : value = 0,
       onChanged = null,
       onChangeStart = null,
       onChangeEnd = null,
       min = 0,
       max = 0,
       step = 1,
       wraps = false,
       semanticFormatterCallback = null,
       _custom = true;

  /// Called for a step of the plus half of a [RawGlassStepper.custom].
  final VoidCallback? onIncrement;

  /// Called for a step of the minus half of a [RawGlassStepper.custom].
  final VoidCallback? onDecrement;

  final bool _custom;

  /// The value.
  final double value;

  /// Called with the new value when the user steps; null disables the
  /// stepper.
  final ValueChanged<double>? onChanged;

  /// Builds the stepper's look.
  final GlassStepperBuilder builder;

  /// Called with the value when a finger comes down on a half that can
  /// step.
  final ValueChanged<double>? onChangeStart;

  /// Called with the value the touch left when it lifts from a half, after
  /// its steps: one call for a hold however many steps it took, as UIKit's
  /// `valueChanged` comes once at the release when `isContinuous` is off.
  final ValueChanged<double>? onChangeEnd;

  /// The lowest value.
  final double min;

  /// The highest value.
  final double max;

  /// How much one step changes the value; greater than zero.
  final double step;

  /// Whether a step past [max] goes on from [min] and one past [min] from
  /// [max], rather than being refused: plus at 10 of 10 shows 0.
  final bool wraps;

  /// Whether a held half repeats; without, a touch steps once, when it
  /// lifts, however long it is held.
  final bool autorepeat;

  /// What screen readers announce for the minus half; null reads
  /// [GlassLocalizations.decrementLabel].
  final String? decrementLabel;

  /// What screen readers announce for the plus half; null reads
  /// [GlassLocalizations.incrementLabel].
  final String? incrementLabel;

  /// Formats the value each half announces; null uses up to twelve
  /// significant digits without binary floating-point tails.
  final String Function(double value)? semanticFormatterCallback;

  /// What accessibility reads for the stepper.
  final String? semanticLabel;

  /// Where the stepper publishes its states, or null for its own.
  ///
  /// The stepper is its only writer: what else writes to it is written over.
  final WidgetStatesController? statesController;

  /// The stepper's focus node, or null for its own.
  final FocusNode? focusNode;

  /// Whether the stepper takes focus when it first appears.
  final bool autofocus;

  /// The stepper's geometry, iOS's by default: a look of another size gives
  /// its own, and the halves, the touch and the focus follow its
  /// [GlassStepperMetrics.size].
  final GlassStepperMetrics metrics;

  @override
  State<RawGlassStepper> createState() => _RawGlassStepperState();
}

class _RawGlassStepperState extends State<RawGlassStepper>
    with ControlStates<RawGlassStepper> {
  late final _StepperInput _input = _StepperInput(
    onPressed: (half) => setState(() => _pressed = half),
    canStep: _canStep,
    onStep: _stepBy,
    onCommand: _command,
    onBegin: _began,
    onEnd: _ended,
    repeats: () => widget.autorepeat,
  );
  late final List<Interaction> _interactions = [_input];
  late final Map<GlassStepperHalf, Interaction> _halfInputs = {
    for (final half in GlassStepperHalf.values)
      half: CommandInteraction(
        role: InteractionRole.control,
        onActivate: (_) => _halfActivated(half),
      ),
  };
  final GlobalKey _halves = GlobalKey();
  GlassStepperHalf? _pressed;

  // The value the touch has stepped to, for an app that reads it only at
  // the end and does not rebuild in between.
  double? _touched;

  @override
  WidgetStatesController? get statesController => widget.statesController;

  @override
  void didUpdateWidget(RawGlassStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_touched != null && widget.value != oldWidget.value) {
      _touched = widget.value;
    }
  }

  bool get enabled => widget._custom
      ? widget.onIncrement != null || widget.onDecrement != null
      : widget.onChanged != null;

  VoidCallback? _callbackOf(GlassStepperHalf half) => switch (half) {
    GlassStepperHalf.decrement => widget.onDecrement,
    GlassStepperHalf.increment => widget.onIncrement,
  };

  double get _minimum => widget.min.isFinite ? widget.min : 0;

  double get _maximum =>
      widget.max.isFinite && widget.max >= _minimum ? widget.max : _minimum;

  double get _value {
    final value = _touched ?? widget.value;
    return value.isFinite ? value.clamp(_minimum, _maximum) : _minimum;
  }

  double get _step => widget.step.isFinite && widget.step > 0 ? widget.step : 0;

  // A step lands within the range up to rounding: 0.9 + 0.1 reaches a
  // maximum of 1.
  bool _canStep(GlassStepperHalf half) {
    if (widget._custom) return _callbackOf(half) != null;
    final step = _step;
    if (step == 0) return false;
    if (widget.wraps && _maximum > _minimum) return true;
    final slack = step * 1e-9;
    return switch (half) {
      GlassStepperHalf.decrement => _value - step >= _minimum - slack,
      GlassStepperHalf.increment => _value + step <= _maximum + slack,
    };
  }

  double _after(GlassStepperHalf half) {
    if (!_canStep(half)) return _value;
    final delta = half == GlassStepperHalf.increment ? _step : -_step;
    final next = _value + delta;
    final slack = _step * 1e-9;
    if (widget.wraps && next > _maximum + slack) return _minimum;
    if (widget.wraps && next < _minimum - slack) return _maximum;
    return next.clamp(_minimum, _maximum);
  }

  void _stepBy(GlassStepperHalf half) {
    if (widget._custom) return _callbackOf(half)?.call();
    final next = _after(half);
    if (next == _value) return;
    if (_touched != null) _touched = next;
    widget.onChanged?.call(next);
  }

  void _began() {
    _touched = _value;
    widget.onChangeStart?.call(_value);
  }

  void _ended() {
    final value = _value;
    _touched = null;
    widget.onChangeEnd?.call(value);
  }

  void _command(ValueCommand command) {
    switch (command) {
      case ValueCommand.increase:
        _stepBy(GlassStepperHalf.increment);
      case ValueCommand.decrease:
        _stepBy(GlassStepperHalf.decrement);
      case ValueCommand.toMinimum:
        if (_value > _minimum) widget.onChanged?.call(_minimum);
      case ValueCommand.toMaximum:
        if (_value < _maximum) widget.onChanged?.call(_maximum);
      case ValueCommand.increaseLarge || ValueCommand.decreaseLarge:
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = GlassLocalizations.of(context);
    String format(double value) =>
        widget.semanticFormatterCallback?.call(value) ?? _format(value);
    final custom = widget._custom;
    final value = custom ? null : format(_value);
    InputZone<GlassStepperHalf> half(GlassStepperHalf half, String label) =>
        InputZone(
          id: half,
          interactions: [_halfInputs[half]!],
          enabled: enabled && _canStep(half),
          focusable: false,
          reach: glassTargetReach,
          semantics: SemanticsProperties(
            label: label,
            value: value,
            button: true,
          ),
        );
    final direction = Directionality.of(context);
    return InputRegion(
      interactions: _interactions,
      enabled: enabled,
      statesController: widgetStates,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      semantics: SemanticsProperties(
        label: widget.semanticLabel,
        value: value,
        increasedValue: custom
            ? null
            : format(_after(GlassStepperHalf.increment)),
        decreasedValue: custom
            ? null
            : format(_after(GlassStepperHalf.decrement)),
      ),
      reach: glassTargetReach,
      child: SizedBox.fromSize(
        size: widget.metrics.size,
        child: InputZones<GlassStepperHalf>(
          key: _halves,
          zones: [
            half(
              GlassStepperHalf.decrement,
              widget.decrementLabel ?? strings.decrementLabel,
            ),
            half(
              GlassStepperHalf.increment,
              widget.incrementLabel ?? strings.incrementLabel,
            ),
          ],
          frameOf: (half) => InputZoneFrame(
            half.rectIn(Offset.zero & widget.metrics.size, direction),
          ),
          frames: still,
          child: withStates(
            (context, states) => widget.builder(
              context,
              GlassStepperDetails(
                pressed: _pressed,
                canDecrement: _canStep(GlassStepperHalf.decrement),
                canIncrement: _canStep(GlassStepperHalf.increment),
                states: states,
                metrics: widget.metrics,
                statesListenable: widgetStates,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // A half's button runs the stepper's own command through the actions
  // above the halves, so an app that overrides AdjustValueIntent hears it.
  void _halfActivated(GlassStepperHalf half) {
    final context = _halves.currentContext;
    if (context == null) return;
    Actions.maybeInvoke(
      context,
      AdjustValueIntent(switch (half) {
        GlassStepperHalf.decrement => ValueCommand.decrease,
        GlassStepperHalf.increment => ValueCommand.increase,
      }),
    );
  }

  static String _format(double value) {
    final digits = value.toStringAsPrecision(12);
    final number = double.parse(digits);
    return number == number.truncateToDouble()
        ? number.toInt().toString()
        : number.toString();
  }
}

/// A stepper's touch, its repeat and its value commands.
final class _StepperInput extends Interaction {
  _StepperInput({
    required this.onPressed,
    required this.canStep,
    required this.onStep,
    required this.onCommand,
    required this.onBegin,
    required this.onEnd,
    required this.repeats,
  }) : super(role: InteractionRole.control);

  final ValueChanged<GlassStepperHalf?> onPressed;
  final bool Function(GlassStepperHalf half) canStep;
  final ValueChanged<GlassStepperHalf> onStep;
  final ValueChanged<ValueCommand> onCommand;
  final VoidCallback onBegin;
  final VoidCallback onEnd;
  final bool Function() repeats;

  bool _touching = false;
  TextDirection _direction = TextDirection.ltr;
  PressReach _reach = PressReach.box;
  GlassStepperHalf? _half;
  Offset _position = Offset.zero;
  Rect _box = Rect.zero;
  final _repeat = HoldRepeat();

  @override
  bool get pressed => _half != null;

  @override
  Set<InputKind> get takes => const {InputKind.pointer, InputKind.adjustment};

  @override
  Set<Axis> get dragAxes => const {Axis.horizontal};

  @override
  double? get nextDue => _repeat.due;

  GlassStepperHalf? _halfIn(Rect box) {
    for (final half in GlassStepperHalf.values) {
      final rect = half.rectIn(box, _direction);
      if (_position.dx >= rect.left && _position.dx < rect.right) return half;
    }
    return null;
  }

  GlassStepperHalf? _held() =>
      _reach.contains(_box, _position) ? _halfIn(_box) : null;

  void _track(Offset position, Rect box) {
    _position = position;
    _box = box;
    final half = _held();
    if (half == _half) return;
    _half = half;
    onPressed(half);
  }

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case AdjustInput(:final command):
        onCommand(command);
      case PointerDownInput() when accepts(input):
        _direction = input.textDirection;
        _reach = input.reach;
        _position = input.position;
        _box = Offset.zero & input.regionSize;
        if (_held() == null) return const InteractionUpdate(fails: true);
        _touching = true;
        if (repeats()) {
          _repeat.start(input.time);
        } else {
          _repeat.reset();
        }
        _track(input.position, _box);
        onBegin();
        return const InteractionUpdate(verdict: .claimed);
      case PointerMoveInput() when _touching:
        _track(input.position, input.regionBox);
      case PointerUpInput() when _touching:
        _track(input.position, input.regionBox);
        final half = _half;
        final repeated = _repeat.repeated;
        _end();
        if (half != null && !repeated) onStep(half);
        onEnd();
        return const InteractionUpdate(verdict: .recognized);
      case PointerCancelInput() when _touching:
        _end();
        onEnd();
        return const InteractionUpdate(fails: true);
      default:
    }
    return InteractionUpdate.none;
  }

  void _end() {
    _touching = false;
    _repeat.reset();
    if (_half == null) return;
    _half = null;
    onPressed(null);
  }

  @override
  InteractionUpdate advance(double time) {
    final due = _repeat.due;
    if (due == null || time < due) return InteractionUpdate.none;
    final half = _box.contains(_position) ? _halfIn(_box) : null;
    final fires = half != null && canStep(half);
    if (_repeat.advance(time, fires: fires)) onStep(half!);
    return InteractionUpdate.none;
  }
}
