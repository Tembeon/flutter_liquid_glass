import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Ruler({super.key}) extends StatefulWidget {
  @override
  State<Ruler> createState() => _RulerState();
}

class _RulerState() extends State<Ruler> {
  static const _last = 60;
  static const _apart = 14.0;
  static const _band = RubberBand(0, _last * _apart, dimension: 160);

  // How far the tape has moved, in points: `_apart` of them to a minute.
  final _tape = MotionValue<double>(25 * _apart);
  late final _minutes = MotionSelection(() => _minuteAt(_tape.value));
  var _from = 0.0;

  static int _minuteAt(double tape) => (tape / _apart).round().clamp(0, _last);

  // #docregion glide
  late final List<Interaction> _interactions = [
    DragInteraction(
      axis: Axis.horizontal,
      followsTextDirection: true,
      onStart: (_) => _from = _band.invert(_tape.value),
      onUpdate: (drag) =>
          _tape.target = _band.apply(_from - drag.translation.dx),
      onEnd: (drag) => _glide(-drag.velocity.dx),
      onCancel: (_) => _glide(0),
    ),
    CommandInteraction(
      onAdjust: (input) => _turnTo(switch (input.command) {
        ValueCommand.increase => _minuteAt(_tape.target) + 1,
        ValueCommand.decrease => _minuteAt(_tape.target) - 1,
        ValueCommand.increaseLarge => _minuteAt(_tape.target) + 5,
        ValueCommand.decreaseLarge => _minuteAt(_tape.target) - 5,
        ValueCommand.toMinimum => 0,
        ValueCommand.toMaximum => _last,
      }),
    ),
  ];

  void _glide(double speed) {
    final stop = _minuteAt(Projection.normal.landing(_tape.value, speed));
    _tape.velocity = speed;
    withAnimation(
      ScrollDeceleration.normal.glide(),
      () => _tape.target = stop * _apart,
    );
  }
  // #enddocregion glide

  void _tick() => MotionHaptic.selection.play(context);

  @override
  void initState() {
    super.initState();
    _minutes.addListener(_tick);
  }

  @override
  void dispose() {
    _minutes.removeListener(_tick);
    super.dispose();
  }

  void _turnTo(int minute) => withSpring(
    Spring.snappy,
    () => _tape.target = minute.clamp(0, _last) * _apart,
  );

  @override
  Widget build(BuildContext context) {
    final colors = GlassTheme.colorsOf(context);
    return ValueListenableBuilder(
      valueListenable: _minutes,
      builder: (context, minutes, tape) => InputRegion(
        interactions: _interactions,
        semantics: SemanticsProperties(
          label: 'Timer',
          slider: true,
          value: '$minutes minutes',
          increasedValue: '${(minutes + 1).clamp(0, _last)} minutes',
          decreasedValue: '${(minutes - 1).clamp(0, _last)} minutes',
        ),
        child: ExcludeSemantics(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$minutes min',
                style: GlassTheme.textStyleOf(
                  context,
                  GlassTextRole.largeTitle,
                ).copyWith(color: colors.label),
              ),
              tape!,
            ],
          ),
        ),
      ),
      child: SizedBox(
        width: 320,
        height: 76,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _Tape(
              _tape,
              direction: Directionality.of(context),
              ink: colors.secondaryLabel,
              mark: GlassTheme.tintOf(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tape(
  final ValueListenable<double> tape, {
  required final TextDirection direction,
  required final Color ink,
  required final Color mark,
}) extends CustomPainter {
  this : super(repaint: tape);

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.width / 2;
    final paint = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i <= _RulerState._last; i++) {
      final away = i * _RulerState._apart - tape.value;
      if (away.abs() > middle) continue;
      final x = direction == TextDirection.rtl ? middle - away : middle + away;
      final fades = 1 - away.abs() / middle;
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x, size.height - (i % 5 == 0 ? 34 : 20)),
        paint..color = ink.withValues(alpha: ink.a * fades),
      );
    }
    canvas.drawLine(
      Offset(middle, size.height),
      Offset(middle, 14),
      paint
        ..color = mark
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_Tape old) =>
      old.direction != direction || old.ink != ink || old.mark != mark;
}
// #enddocregion

const demo = Demo(child: Ruler(), height: 260);
