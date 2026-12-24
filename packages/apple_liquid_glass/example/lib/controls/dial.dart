import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// The look of a [GlassDial]; a null field is the theme's, then the default.
@immutable
final class const DialStyle({
  final WidgetStateProperty<Color?>? tickColor,
  final WidgetStateProperty<Color?>? activeTickColor,
  final Glass? glass,
  final double? diameter,
  final TextStyle? valueTextStyle,
  final Widget Function(BuildContext context, DialDetails details)? builder,
}) extends GlassStyle<DialStyle> {
  @override
  DialStyle merge(DialStyle? other) => DialStyle(
    tickColor: GlassStyle.mergeStates(tickColor, other?.tickColor),
    activeTickColor: GlassStyle.mergeStates(
      activeTickColor,
      other?.activeTickColor,
    ),
    glass: glass ?? other?.glass,
    diameter: diameter ?? other?.diameter,
    valueTextStyle: switch ((valueTextStyle, other?.valueTextStyle)) {
      (final over?, final under?) => GlassStyle.mergeTextStyles(over, under),
      (final over, final under) => over ?? under,
    },
    builder: builder ?? other?.builder,
  );

  @override
  DialStyle lerp(DialStyle? other, double t) {
    if (other == null || this == other) return this;
    return DialStyle(
      tickColor: WidgetStateProperty.lerp<Color?>(
        tickColor,
        other.tickColor,
        t,
        GlassDynamicColor.lerp,
      ),
      activeTickColor: WidgetStateProperty.lerp<Color?>(
        activeTickColor,
        other.activeTickColor,
        t,
        GlassDynamicColor.lerp,
      ),
      glass: GlassStyle.lerpNullable(Glass.lerp)(glass, other.glass, t),
      diameter: GlassStyle.lerpNullable(lerpDouble)(
        diameter,
        other.diameter,
        t,
      ),
      valueTextStyle: GlassStyle.lerpNullable(TextStyle.lerp)(
        valueTextStyle,
        other.valueTextStyle,
        t,
      ),
      builder: t < 0.5 ? builder : other.builder,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DialStyle &&
      other.tickColor == tickColor &&
      other.activeTickColor == activeTickColor &&
      other.glass == glass &&
      other.diameter == diameter &&
      other.valueTextStyle == valueTextStyle &&
      other.builder == builder;

  @override
  int get hashCode => Object.hash(
    tickColor,
    activeTickColor,
    glass,
    diameter,
    valueTextStyle,
    builder,
  );
}

/// What a [DialStyle.builder] draws a dial from.
final class const DialDetails({
  required final MotionSelection<double> position,
  required final MotionSelection<GlassFrame> frame,
  required final ValueListenable<Set<WidgetState>> states,
  required final int detents,
}) {}

const _sweep = 1.5 * math.pi;

/// A dial's turn, in stops, and its press.
final class DialMotion(int start, final int last, {super.clock})
    extends Motion {
  this : _start = start.toDouble();

  final double _start;
  late final RubberBand _band = RubberBand(0, last.toDouble(), dimension: 1.6);
  late final _turn = own(MotionValue<double>(_start));
  late final _press = own(MotionValue<double>(0));
  double _raw = 0;
  double _finger = 0;
  bool held = false;

  /// How far a finger on the rim goes from one stop to the next.
  late final _coast = ScrollDeceleration.normal.glide(
    pointsPerUnit: 90 * _sweep / last,
  );

  double get shown => _turn.valueAt(now);
  double get press => _press.valueAt(now);
  int get passing => shown.round().clamp(0, last);
  int get heading => _turn.target.round().clamp(0, last);
  bool get driving => held || (_flung && !_turn.restsAt(now, 0.4));
  bool _flung = false;

  void grab(double t, Offset arm) {
    advance(t);
    held = true;
    _flung = false;
    _finger = arm.direction;
    _raw = _band.invert(_turn.valueAt(t));
    _turn.snap(t, _turn.valueAt(t));
    _press.retarget(t, 1, spring: Spring.snappy);
    changed();
  }

  void follow(double t, Offset arm) {
    advance(t);
    final turned =
        (arm.direction - _finger + math.pi) % (2 * math.pi) - math.pi;
    _raw += last * turned / _sweep;
    _finger = arm.direction;
    _turn.snap(t, _band.apply(_raw));
  }

  void release(double t, double speed) {
    advance(t);
    held = false;
    _flung = true;
    final lands = Projection.normal.landing(_turn.valueAt(t), speed);
    _turn
      ..setVelocity(t, speed)
      ..animate(
        t,
        lands.roundToDouble().clamp(0, last).toDouble(),
        animation: _coast,
      );
    _press.retarget(t, 0, spring: Spring.smooth);
    changed();
  }

  void turnTo(double t, int step) {
    advance(t);
    _flung = false;
    _turn.retarget(t, step.clamp(0, last).toDouble(), spring: Spring.snappy);
  }
}

final class _DialInteraction(
  final DialMotion motion,
  final ValueChanged<int> onKey,
) extends Interaction {
  this : super(role: InteractionRole.control);

  Offset _center = Offset.zero;
  Offset _arm = Offset.zero;

  @override
  Set<InputKind> get takes => const {InputKind.pointer, InputKind.adjustment};

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput() when accepts(input):
        _center = input.regionSize.center(Offset.zero);
        _arm = input.position - _center;
        motion.grab(input.time, _arm);
        return const InteractionUpdate(verdict: InteractionVerdict.claimed);
      case PointerMoveInput():
        _arm = input.position - _center;
        motion.follow(input.time, _arm);
      case PointerUpInput(:final velocity):
        final around = _arm.dx * velocity.dy - _arm.dy * velocity.dx;
        motion.release(
          input.time,
          input.heldStill
              ? 0
              : motion.last *
                    around /
                    math.max(_arm.distanceSquared, 400) /
                    _sweep,
        );
      case PointerCancelInput():
        motion.release(input.time, 0);
      case AdjustInput(:final command):
        final at = motion.heading;
        final to = switch (command) {
          ValueCommand.increase => at + 1,
          ValueCommand.decrease => at - 1,
          ValueCommand.increaseLarge => at + 3,
          ValueCommand.decreaseLarge => at - 3,
          ValueCommand.toMinimum => 0,
          ValueCommand.toMaximum => motion.last,
        }.clamp(0, motion.last);
        motion.turnTo(input.time, to);
        onKey(to);
      default:
    }
    return InteractionUpdate.none;
  }
}

/// A dial with [detents] stops that turns under a finger, runs on with its
/// momentum and ticks at every stop it passes.
class const GlassDial({
  required final int value,
  required final int detents,
  required final ValueChanged<int>? onChanged,
  required final String semanticLabel,
  final String Function(int value)? semanticFormatter,
  final DialStyle? style,
  final WidgetStatesController? statesController,
  final FocusNode? focusNode,
  super.key,
}) extends StatefulWidget {
  static const defaults = DialStyle(
    tickColor: WidgetStatePropertyAll(GlassColors.tertiaryLabel),
    glass: Glass.regular(),
    diameter: 180,
  );

  @override
  State<GlassDial> createState() => _GlassDialState();
}

class _GlassDialState()
    extends State<GlassDial>
    with ControlledValue<GlassDial>, ControlStates<GlassDial> {
  late final _motion = DialMotion(
    widget.value,
    widget.detents - 1,
    clock: MotionClockScope.of(context),
  );
  late final _interactions = <Interaction>[
    _DialInteraction(_motion, _report),
  ];
  late final _position = _motion.select((m) => m.shown);
  late final _passing = _motion.select((m) => m.passing);
  late final _range = _motion.select(
    (m) => AdjustRange.of(m.heading.toDouble(), min: 0, max: m.last.toDouble()),
  );
  late final _frame = _motion.select(
    (m) => GlassFrame(
      shape: const LiquidOval(),
      scaleX: 1 + 0.03 * m.press,
      scaleY: 1 + 0.03 * m.press,
    ),
  );
  late int _told = widget.value;

  @override
  WidgetStatesController? get statesController => widget.statesController;

  @override
  MotionClock get valueClock => _motion.clock;

  @override
  late final ValueListenable<bool> userDriving = _motion.select(
    (m) => m.driving,
  );

  @override
  void initState() {
    super.initState();
    _passing.addListener(_passed);
  }

  @override
  void dispose() {
    _passing.removeListener(_passed);
    super.dispose();
  }

  void _passed() {
    if (!_motion.driving || _passing.value == _told) return;
    MotionHaptic.selection.play(context);
    _report(_passing.value);
  }

  void _report(int to) {
    if (to == _told) return;
    _told = to;
    notifyChanged(() => widget.onChanged?.call(to));
  }

  @override
  void syncFromWidget() {
    _told = widget.value;
    if (_motion.heading == widget.value) return;
    _motion.turnTo(_motion.clock.now, widget.value);
  }

  String _spoken(int value) =>
      widget.semanticFormatter?.call(value) ?? '$value';

  @override
  Widget buildControl(BuildContext context) {
    final look = GlassTheme.resolveStyle(
      context,
      widget.style,
      GlassDial.defaults,
    );
    final details = DialDetails(
      position: _position,
      frame: _frame,
      states: widgetStates,
      detents: widget.detents,
    );
    final last = widget.detents - 1;
    return MotionScope(
      motion: _motion,
      child: InputRegion(
        interactions: _interactions,
        enabled: widget.onChanged != null,
        statesController: widgetStates,
        focusNode: widget.focusNode,
        adjustRange: _range,
        semantics: SemanticsProperties(
          label: widget.semanticLabel,
          slider: true,
          value: _spoken(widget.value),
          increasedValue: _spoken(math.min(widget.value + 1, last)),
          decreasedValue: _spoken(math.max(widget.value - 1, 0)),
        ),
        child: SizedBox.square(
          dimension: look.diameter,
          child: withStates(
            (context, states) =>
                look.builder?.call(context, details) ??
                _DialFace(
                  details: details,
                  look: look,
                  states: states,
                  value: widget.value,
                ),
          ),
        ),
      ),
    );
  }
}

class const _DialFace({
  required final DialDetails details,
  required final DialStyle look,
  required final Set<WidgetState> states,
  required final int value,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final off = GlassDynamicColor.resolveStates(
      look.tickColor,
      states,
      context,
    )!;
    final on =
        GlassDynamicColor.resolveStates(
          look.activeTickColor,
          states,
          context,
        ) ??
        GlassTheme.tintOf(context);
    return Opacity(
      opacity: states.contains(WidgetState.disabled) ? 0.5 : 1,
      child: GlassSurface.live(
        frame: details.frame,
        glass: look.glass!,
        statesListenable: details.states,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _Ticks(details.position, details.detents, off, on),
            child: Center(
              child: MotionNumericText(
                '$value',
                style: GlassTheme.textStyleOf(
                  context,
                  GlassTextRole.largeTitle,
                ).merge(look.valueTextStyle),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Ticks(
  final MotionSelection<double> position,
  final int detents,
  final Color off,
  final Color on,
) extends CustomPainter {
  this : super(repaint: position);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    const start = math.pi / 2 + (2 * math.pi - _sweep) / 2;
    final at = position.value;
    for (var i = 0; i < detents; i++) {
      final arm = Offset.fromDirection(start + _sweep * i / (detents - 1));
      final near = math.max(0, 1 - (at - i).abs());
      canvas.drawLine(
        center + arm * (radius - 10),
        center + arm * (radius - 20 - 8 * near),
        Paint()
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = i <= at + 0.5 ? on : off,
      );
    }
  }

  @override
  bool shouldRepaint(_Ticks old) =>
      old.position != position ||
      old.detents != detents ||
      old.off != off ||
      old.on != on;
}
