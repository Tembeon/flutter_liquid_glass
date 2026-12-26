import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart' show SemanticsProperties;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const GoalDial({super.key}) extends StatefulWidget {
  @override
  State<GoalDial> createState() => _GoalDialState();
}

class _GoalDialState() extends State<GoalDial> {
  static const _least = 5.0;
  static const _most = 180.0;
  static const _radius = 104.0;

  // #docregion turn
  /// The turn of one minute, in radians.
  static const _minute = 2 * math.pi / 60;
  static const _band = RubberBand(_least, _most, dimension: 12);

  final _minutes = MotionValue<double>(30);
  var _from = 0.0;

  late final _turn = TurnInteraction(
    onStart: (_) {
      _minutes.target = _minutes.value;
      _from = _band.invert(_minutes.value);
    },
    onUpdate: (turn) =>
        _minutes.target = _band.apply(_from + turn.rotation / _minute),
    onEnd: (turn) => _run(turn.velocity / _minute),
    onCancel: (_) => _run(0),
  );

  void _run(double perSecond) {
    final lands = Projection.normal.landing(_minutes.value, perSecond);
    _minutes.velocity = perSecond;
    withAnimation(
      ScrollDeceleration.normal.glide(pointsPerUnit: _minute * _radius),
      () => _minutes.target = lands.roundToDouble().clamp(_least, _most),
    );
  }
  // #enddocregion turn

  late final _keys = CommandInteraction(
    onAdjust: (input) => withSpring(
      Spring.snappy,
      () => _minutes.target = switch (input.command) {
        ValueCommand.increase => _minutes.target + 1,
        ValueCommand.decrease => _minutes.target - 1,
        ValueCommand.increaseLarge => _minutes.target + 10,
        ValueCommand.decreaseLarge => _minutes.target - 10,
        ValueCommand.toMinimum => _least,
        ValueCommand.toMaximum => _most,
      }.clamp(_least, _most),
    ),
  );
  late final _range = MotionSelection(
    () => AdjustRange.of(_minutes.target, min: _least, max: _most),
  );
  late final _angle = MotionSelection(() => _minutes.value * _minute);
  late final _whole = MotionSelection(
    () => _minutes.value.round().clamp(_least, _most).toInt(),
  );

  void _tick() => MotionHaptic.selection.play(context);

  @override
  void initState() {
    super.initState();
    _whole.addListener(_tick);
  }

  @override
  void dispose() {
    _whole.removeListener(_tick);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _whole,
    builder: (context, minutes, face) => InputRegion(
      interactions: [_turn, _keys],
      adjustRange: _range,
      semantics: SemanticsProperties(
        label: 'Goal',
        slider: true,
        value: '$minutes minutes',
        increasedValue: '${minutes + 1} minutes',
        decreasedValue: '${minutes - 1} minutes',
      ),
      child: ExcludeSemantics(
        child: Stack(
          alignment: Alignment.center,
          children: [
            face!,
            MotionNumericText(
              '$minutes',
              style: GlassTheme.textStyleOf(
                context,
                GlassTextRole.largeTitle,
              ).copyWith(color: GlassTheme.colorsOf(context).label),
            ),
          ],
        ),
      ),
    ),
    child: _Face(angle: _angle, radius: _radius),
  );
}

/// A disc of glass whose ticks turn under a mark that stays at the top.
class const _Face({
  required final ValueListenable<double> angle,
  required final double radius,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassSurface(
    child: SizedBox.square(
      dimension: 2 * radius + 24,
      child: Stack(
        fit: StackFit.expand,
        children: [
          MotionTransition(
            rotation: angle,
            child: CustomPaint(
              painter: _Ticks(radius, GlassTheme.colorsOf(context).label),
            ),
          ),
          Align(
            alignment: const Alignment(0, -0.94),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: GlassTheme.tintOf(context),
                shape: const StadiumBorder(),
              ),
              child: const SizedBox(width: 5, height: 30),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Ticks(final double radius, final Color ink) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    for (var i = 0; i < 60; i++) {
      final long = i % 5 == 0;
      canvas
        ..drawLine(
          Offset(0, -radius),
          Offset(0, long ? 18 - radius : 11 - radius),
          Paint()
            ..strokeWidth = long ? 2.5 : 1.5
            ..strokeCap = StrokeCap.round
            ..color = ink.withValues(alpha: long ? 0.8 : 0.35),
        )
        ..rotate(2 * math.pi / 60);
    }
  }

  @override
  bool shouldRepaint(_Ticks old) => old.radius != radius || old.ink != ink;
}
// #enddocregion

const demo = Demo(
  child: GoalDial(),
  backdrop: Backdrop.dunes,
  height: 340,
);
