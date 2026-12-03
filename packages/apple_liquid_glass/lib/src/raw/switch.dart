import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis/input.dart';
import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Builds a glass switch from [details]; it runs when the switch builds,
/// such as when its states change, never on a frame of its motion.
typedef GlassSwitchBuilder = Widget Function(
  BuildContext context,
  GlassSwitchDetails details,
);

/// What a [GlassSwitchBuilder] builds a switch from.
///
/// See also:
///
///  * [RawGlassSwitch], which describes its look with these.
///  * `GlassSwitchTrack` and `GlassSwitchKnob`, parts a builder may keep.
@immutable
final class GlassSwitchDetails {
  /// Describes a switch.
  const GlassSwitchDetails({
    required this.thumb,
    required this.progress,
    required this.states,
    this.metrics = GlassSwitchMetrics.ios,
    this.statesListenable,
  });

  /// The frames of the knob in the switch's box: where it sits, how it
  /// stretches, and how far a finger has lifted it into glass.
  final MotionSelection<GlassFrame> thumb;

  /// The switch's geometry: its box is [GlassSwitchMetrics.trackSize].
  final GlassSwitchMetrics metrics;

  /// How far the track has turned on, 0 off and 1 on.
  final MotionSelection<double> progress;

  /// The states the switch is in; [WidgetState.selected] when it is on.
  final Set<WidgetState> states;

  /// The switch's states as they change, or null for a look that shows
  /// neither focus nor hover: a builder hands it to the `GlassSurface` of
  /// the track, whose renderer then draws the focus ring and the hover
  /// response.
  final ValueListenable<Set<WidgetState>>? statesListenable;
}

/// A switch with the measured motion of iOS 27's `UISwitch` and no look of
/// its own: [builder] decides how it looks.
///
/// UIKit: `UISwitch`. SwiftUI: `Toggle`. Flutter: `CupertinoSwitch`.
///
/// The knob lifts into a clear lens under the finger, a tap toggles on release,
/// and a drag carries the knob with a rubber band past the ends and flips the
/// shown state every 25 points toward the other one. In a right-to-left context
/// on is to the left. The app's `ActivateIntent` (Space and Enter under a
/// `WidgetsApp`) and the accessibility tap toggle it. A finger takes it within
/// a 44 by 44 point area around its box (63 by 28, [metrics]), as UIKit's
/// does, where the
/// switch's parent leaves that room. Under Reduce Motion the knob travels
/// without lifting, growing or rubber-banding, as UIKit's does, and without
/// stretching, an approximation. A touch that changes the shown state plays a
/// light impact, as UIKit does; a key or an accessibility action plays none,
/// and a `MotionHapticScope` turns it off.
///
/// A look of its own keeps what it likes of the default: this one keeps
/// iOS's glass knob and draws a flat track of its own.
///
/// ```dart
/// RawGlassSwitch(
///   value: on,
///   onChanged: (value) => setState(() => on = value),
///   builder: (context, details) => Stack(
///     children: [
///       Positioned.fill(
///         child: ValueListenableBuilder(
///           valueListenable: details.progress,
///           builder: (context, progress, _) => DecoratedBox(
///             decoration: BoxDecoration(
///               color: Color.lerp(grey, brand, progress),
///               borderRadius: BorderRadius.circular(14),
///             ),
///           ),
///         ),
///       ),
///       Positioned.fill(child: GlassSwitchKnob(details: details)),
///     ],
///   ),
/// )
/// ```
///
/// Fidelity. From UIKit's code: the flip every 25 points of a drag and the knob
/// under Reduce Motion (switch passport, "Spec" and "Not reproduced / open").
/// Measured on the iOS 27.2 simulator: the 63 by 28 box (switch passport,
/// "Recheck").
///
/// See also:
///
///  * `GlassSwitch`, the iOS switch built on it.
///  * `GlassSwitchStyle`, the look of that switch.
///  * [SwitchMotion], how its knob and track move.
///  * [GlassSwitchMetrics], its geometry.
class RawGlassSwitch extends StatefulWidget {
  /// Creates a switch showing [value].
  const RawGlassSwitch({
    required this.value,
    required this.onChanged,
    required this.builder,
    this.statesController,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.metrics = GlassSwitchMetrics.ios,
    super.key,
  });

  /// Whether the switch is on.
  final bool value;

  /// Called with the new value when the user toggles the switch; null disables
  /// it.
  ///
  /// A switch whose [value] does not follow returns to it.
  final ValueChanged<bool>? onChanged;

  /// Builds the switch's look.
  final GlassSwitchBuilder builder;

  /// Where the switch publishes its states, or null for its own.
  ///
  /// The switch is its only writer: what else writes to it is written over.
  final WidgetStatesController? statesController;

  /// The switch's focus node, or null for its own.
  final FocusNode? focusNode;

  /// Whether the switch takes focus when it first appears.
  final bool autofocus;

  /// What accessibility reads for the switch.
  final String? semanticLabel;

  /// The switch's geometry, iOS's by default: a look of another size gives
  /// its own, and the knob's travel and the drag's distances follow it.
  final GlassSwitchMetrics metrics;

  @override
  State<RawGlassSwitch> createState() => _RawGlassSwitchState();
}

class _RawGlassSwitchState extends State<RawGlassSwitch>
    with ControlStates<RawGlassSwitch>, ControlledValue<RawGlassSwitch> {
  late final SwitchMotion _motion = SwitchMotion(
    value: widget.value,
    metrics: widget.metrics,
    onEvent: _deliver,
    clock: MotionClockScope.of(context),
  );
  late final _SwitchInput _input = _SwitchInput(
    motion: _motion,
    toggle: () => widget.onChanged?.call(!widget.value),
  );
  late final List<Interaction> _interactions = [_input];
  bool _mirrored = false;
  late MotionSelection<GlassFrame> _thumb = _thumbOf(mirrored: false);
  late final MotionSelection<double> _progress = _motion.select(
    (motion) => motion.color,
  );
  late final MotionSelection<bool> _touched = _motion.select(
    (motion) => motion.isTouched,
  );

  MotionSelection<GlassFrame> _thumbOf({required bool mirrored}) =>
      _motion.select((motion) {
        final t = motion.now;
        final lens = motion.lens;
        final size = lens.size(t);
        final metrics = motion.metrics;
        var x =
            metrics.inset +
            metrics.knobSize.width / 2 +
            motion.knob +
            lens.shift(t);
        if (mirrored) x = metrics.trackSize.width - x;
        return GlassFrame(
          rect: Rect.fromCenter(
            center: Offset(x, metrics.trackSize.height / 2),
            width: size.width * lens.scaleX(t),
            height: size.height * lens.scaleY(t),
          ),
          lift: lens.progress(t).clamp(0.0, 1.0),
        );
      });

  @override
  WidgetStatesController? get statesController => widget.statesController;

  @override
  MotionClock get valueClock => _motion.clock;

  @override
  ValueListenable<bool> get userDriving => _touched;

  @override
  void didUpdateWidget(RawGlassSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    _motion.metrics = widget.metrics;
  }

  @override
  void syncFromWidget() {
    if (widget.value == _motion.value) return;
    _motion.setValue(_motion.clock.now, value: widget.value);
  }

  void _deliver(SwitchEvent event) {
    switch (event) {
      case SwitchChanged(:final on):
        notifyChanged(() {
          if (on != widget.value) widget.onChanged?.call(on);
        });
      case SwitchShown():
        MotionHaptic.lightImpact.play(context);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mirrored = context.isRightToLeft;
    if (mirrored == _mirrored) return;
    _mirrored = mirrored;
    _thumb = _thumbOf(mirrored: mirrored);
  }

  @override
  Widget buildControl(BuildContext context) {
    return MotionScope(
      motion: _motion,
      child: _Centered(
        child: InputRegion(
          interactions: _interactions,
          enabled: widget.onChanged != null,
          states: {if (widget.value) WidgetState.selected},
          statesController: widgetStates,
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          semantics: SemanticsProperties(
            label: widget.semanticLabel,
            toggled: widget.value,
          ),
          reach: glassTargetReach,
          child: SizedBox.fromSize(
            size: widget.metrics.trackSize,
            child: withStates(
              (context, states) => widget.builder(
                context,
                GlassSwitchDetails(
                  thumb: _thumb,
                  progress: _progress,
                  states: states,
                  metrics: widget.metrics,
                  statesListenable: widgetStates,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Centres the switch in a larger box, and lets through the pointers its
/// input region takes outside the switch's own box.
class _Centered extends SingleChildRenderObjectWidget {
  const _Centered({required super.child});

  @override
  RenderPositionedBox createRenderObject(BuildContext context) =>
      _RenderCentered();
}

class _RenderCentered extends RenderPositionedBox {
  _RenderCentered() : super(widthFactor: 1, heightFactor: 1);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!hitTestChildren(result, position: position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}

/// A switch's touch: the press tracks the highlight and holds the touch
/// against a scroll, the motion follows the finger, and an activation
/// toggles.
final class _SwitchInput extends PressInteraction {
  _SwitchInput({required this.motion, required this.toggle});

  final SwitchMotion motion;
  final VoidCallback toggle;
  bool _mirrored = false;
  double _width = 0;

  @override
  Set<Axis> get dragAxes => const {Axis.horizontal};

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case ActivateInput():
        toggle();
        return InteractionUpdate(
          events: [ActivationEvent(time: input.time)],
        );
      case PointerDownInput() when accepts(input):
        _mirrored = input.textDirection == TextDirection.rtl;
        _width = input.regionSize.width;
        final local = _mirrored ? input.mirrored(_width) : input;
        motion.pointerDown(input.time, local.position.dx);
      case PointerMoveInput() when input.pointer == pointer:
        final local = _mirrored ? input.mirrored(_width) : input;
        motion.pointerMove(input.time, local.position.dx);
      case PointerUpInput() when input.pointer == pointer:
        final local = _mirrored ? input.mirrored(_width) : input;
        motion.pointerUp(input.time, local.position.dx);
      case PointerCancelInput() when input.pointer == pointer:
        motion.pointerCancel(input.time);
      default:
    }
    return super.handle(input);
  }
}
