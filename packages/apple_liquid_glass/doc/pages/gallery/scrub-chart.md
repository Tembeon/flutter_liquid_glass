---
title: A chart to slide over
words: bar chart, line chart, graph, chart, sparkline, scrub
---

# A chart to slide over

Bars that tell their value to a finger. The value rides over the picked bar in a glass bubble, and the bars spring to another week.

*Recording: A finger slides over the bars of a week from right to left. The bar under it turns blue and a glass bubble with its value follows. A tap on Last week springs the bars to other heights and the average rolls to a new number.*

```dart
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart' show SemanticsProperties;
import 'package:flutter/widgets.dart';

typedef Day = ({String name, String initial, int steps});

class const StepsCard({super.key}) extends StatefulWidget {
  @override
  State<StepsCard> createState() => _StepsCardState();
}

class _StepsCardState() extends State<StepsCard> {
  static const _weeks = {
    'Last week': [5200, 8900, 7400, 3100, 9800, 11900, 6400],
    'This week': [7600, 4300, 9100, 10800, 6900, 12600, 8412],
  };
  static const _names = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  var _week = 'This week';

  @override
  Widget build(BuildContext context) {
    final colors = GlassTheme.colorsOf(context);
    final steps = _weeks[_week]!;
    final mean = steps.reduce((a, b) => a + b) ~/ steps.length;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: GlassDynamicColor.resolve(
          GlassColors.secondarySystemGroupedBackground,
          context,
        ),
        shape: const RoundedSuperellipseBorder(
          borderRadius: BorderRadius.all(Radius.circular(28)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Steps a day, on average',
              style: GlassTheme.textStyleOf(
                context,
                GlassTextRole.subheadline,
              ).copyWith(color: colors.secondaryLabel),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: MotionNumericText(
                grouped(mean),
                style: GlassTheme.textStyleOf(
                  context,
                  GlassTextRole.title1,
                ).copyWith(color: colors.label, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 14),
            DayChart(
              label: 'Steps',
              most: 14000,
              days: [
                for (final (i, name) in _names.indexed)
                  (name: name, initial: name[0], steps: steps[i]),
              ],
            ),
            const SizedBox(height: 16),
            GlassSegmentedControl<String>(
              groupValue: _week,
              onChanged: (week) => setState(() => _week = week),
              segments: [
                for (final week in _weeks.keys)
                  GlassSegment(value: week, label: Text(week)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String grouped(int number) => '$number'.replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+$)'),
  (_) => ',',
);

/// Bars a finger can slide across. The picked day keeps its color and wears
/// its value in a glass bubble; the arrow keys and a screen reader pick too.
class const DayChart({
  required final String label,
  required final List<Day> days,

  /// The value at the top of the chart.
  required final int most,
  super.key,
}) extends StatefulWidget {
  @override
  State<DayChart> createState() => _DayChartState();
}

class _DayChartState() extends State<DayChart> {
  static const _grow = Spring(
    bounce: 0.25,
    reduced: Spring(duration: 0.3),
  );

  late final _bars = [for (final _ in widget.days) MotionValue<double>(0)];
  late var _day = widget.days.length - 1;
  late final _at = MotionValue<double>(_day.toDouble());
  late final _range = MotionSelection(
    () => AdjustRange.of(
      _at.target,
      min: 0,
      max: widget.days.length - 1,
    ),
  );

  late final List<Interaction> _interactions = [
    FollowInteraction(_Finger(_pickAt), role: InteractionRole.control),
    CommandInteraction(
      onAdjust: (input) => _pick(switch (input.command) {
        ValueCommand.increase || ValueCommand.increaseLarge => _day + 1,
        ValueCommand.decrease || ValueCommand.decreaseLarge => _day - 1,
        ValueCommand.toMinimum => 0,
        ValueCommand.toMaximum => widget.days.length - 1,
      }),
    ),
  ];

  void _pickAt(Offset finger) {
    final width = context.size!.width;
    final from = Directionality.of(context) == TextDirection.rtl
        ? width - finger.dx
        : finger.dx;
    if (_pick(from * widget.days.length ~/ width)) {
      MotionHaptic.selection.play(context);
    }
  }

  bool _pick(int day) {
    final picked = day.clamp(0, widget.days.length - 1);
    if (picked == _day) return false;
    setState(() => _day = picked);
    withSpring(Spring.snappy, () => _at.target = picked.toDouble());
    return true;
  }

  @override
  void initState() {
    super.initState();
    _show();
  }

  @override
  void didUpdateWidget(DayChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    _show();
  }

  void _show() {
    for (final (i, bar) in _bars.indexed) {
      final height = widget.days[i].steps / widget.most;
      if (bar.target == height) continue;
      withSpring(_grow, () => bar.target = height, delay: i * 0.035);
    }
  }

  String _read(int day) {
    final Day(:name, :steps) = widget.days[day];
    return '$name, ${grouped(steps)}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = GlassTheme.colorsOf(context);
    final direction = Directionality.of(context);
    final last = widget.days.length - 1;
    return InputRegion(
      interactions: _interactions,
      adjustRange: _range,
      semantics: SemanticsProperties(
        label: widget.label,
        slider: true,
        value: _read(_day),
        increasedValue: _read(math.min(_day + 1, last)),
        decreasedValue: _read(math.max(_day - 1, 0)),
      ),
      child: ExcludeSemantics(
        child: Column(
          children: [
            SizedBox(
              height:
                  GlassTextRole.headline.lineHeightFor(
                    MediaQuery.textScalerOf(context),
                  ) +
                  12,
              child: CustomSingleChildLayout(
                delegate: _Above(_at, widget.days.length, direction),
                child: GlassSurface(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    child: MotionNumericText(
                      grouped(widget.days[_day].steps),
                      style: GlassTheme.textStyleOf(
                        context,
                        GlassTextRole.headline,
                      ).copyWith(color: colors.label),
                    ),
                  ),
                ),
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(
                size: const Size(double.infinity, 170),
                painter: _Bars(
                  _bars,
                  _at,
                  direction: direction,
                  tint: GlassTheme.tintOf(context),
                  line: GlassDynamicColor.resolve(
                    GlassColors.separator,
                    context,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final (i, day) in widget.days.indexed)
                  Expanded(
                    child: Text(
                      day.initial,
                      textAlign: TextAlign.center,
                      style:
                          GlassTheme.textStyleOf(
                            context,
                            GlassTextRole.caption1,
                          ).copyWith(
                            color: i == _day
                                ? colors.label
                                : colors.secondaryLabel,
                          ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Tells where the finger is, from the moment it lands.
final class _Finger(final ValueChanged<Offset> onMoved)
    extends PointerFollower {
  @override
  void down(PointerDownInput input) => onMoved(input.position);

  @override
  void move(PointerMoveInput input) => onMoved(input.position);

  @override
  void up(PointerUpInput input) {}

  @override
  void cancel(PointerCancelInput input) {}
}

double _middle(double day, int days, double width, TextDirection direction) {
  final x = width * (day + 0.5) / days;
  return direction == TextDirection.rtl ? width - x : x;
}

/// Holds the bubble over the picked bar, and inside the chart at its ends.
class _Above(
  final ValueListenable<double> at,
  final int days,
  final TextDirection direction,
) extends SingleChildLayoutDelegate {
  this : super(relayout: at);

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final x = _middle(at.value, days, size.width, direction);
    final most = math.max(0, size.width - childSize.width).toDouble();
    return Offset((x - childSize.width / 2).clamp(0, most), 0);
  }

  @override
  bool shouldRelayout(_Above old) => old.at != at || old.direction != direction;
}

class _Bars(
  final List<MotionValue<double>> bars,
  final ValueListenable<double> at, {
  required final TextDirection direction,
  required final Color tint,
  required final Color line,
}) extends CustomPainter {
  this : super(repaint: Listenable.merge([...bars, at]));

  @override
  void paint(Canvas canvas, Size size) {
    double middle(double day) =>
        _middle(day, bars.length, size.width, direction);
    final rule = Paint()..color = line;
    for (final height in const [0, 0.5, 1]) {
      final y = size.height * height;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rule);
    }
    final width = math.min(26, size.width / bars.length - 6);
    for (final (i, bar) in bars.indexed) {
      final picked = (1 - (at.value - i).abs()).clamp(0.0, 1.0);
      final top = size.height * (1 - bar.value.clamp(0.0, 1.0));
      if (picked > 0) {
        canvas.drawLine(
          Offset(middle(i.toDouble()), 0),
          Offset(middle(i.toDouble()), top),
          Paint()
            ..color = tint.withValues(alpha: 0.5 * picked)
            ..strokeWidth = 2,
        );
      }
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(
            middle(i.toDouble()) - width / 2,
            top,
            middle(i.toDouble()) + width / 2,
            size.height,
          ),
          topLeft: const Radius.circular(6),
          topRight: const Radius.circular(6),
        ),
        Paint()..color = tint.withValues(alpha: 0.3 + 0.7 * picked),
      );
    }
  }

  @override
  bool shouldRepaint(_Bars old) =>
      old.tint != tint || old.line != line || old.direction != direction;
}

class const _Page() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: const GlassNavigationBar(largeTitle: Text('Health')),
    child: GlassContentScroll(
      child: Builder(
        builder: (context) => ListView(
          padding: MediaQuery.paddingOf(context).add(const EdgeInsets.all(16)),
          children: const [StepsCard()],
        ),
      ),
    ),
  );
}
```

`DayChart` takes days with a name and a number, and draws with one painter. For axes, several series or
zooming, take a chart package and lay the bubble of this page over it.

## How it is built

### A finger, keys and a screen reader

`website/demos/lib/demos/blocks/scrub_chart.dart`

```dart
late final List<Interaction> _interactions = [
  FollowInteraction(_Finger(_pickAt), role: InteractionRole.control),
  CommandInteraction(
    onAdjust: (input) => _pick(switch (input.command) {
      ValueCommand.increase || ValueCommand.increaseLarge => _day + 1,
      ValueCommand.decrease || ValueCommand.decreaseLarge => _day - 1,
      ValueCommand.toMinimum => 0,
      ValueCommand.toMaximum => widget.days.length - 1,
    }),
  ),
];

void _pickAt(Offset finger) {
  final width = context.size!.width;
  final from = Directionality.of(context) == TextDirection.rtl
      ? width - finger.dx
      : finger.dx;
  if (_pick(from * widget.days.length ~/ width)) {
    MotionHaptic.selection.play(context);
  }
}

bool _pick(int day) {
  final picked = day.clamp(0, widget.days.length - 1);
  if (picked == _day) return false;
  setState(() => _day = picked);
  withSpring(Spring.snappy, () => _at.target = picked.toDouble());
  return true;
}
```

A `DragInteraction` starts once the finger has moved ten points. This chart picks from the moment it lands,
so it [follows the finger](motion/follow) with a `PointerFollower`:

`website/demos/lib/demos/blocks/scrub_chart.dart`

```dart
/// Tells where the finger is, from the moment it lands.
final class _Finger(final ValueChanged<Offset> onMoved)
    extends PointerFollower {
  @override
  void down(PointerDownInput input) => onMoved(input.position);

  @override
  void move(PointerMoveInput input) => onMoved(input.position);

  @override
  void up(PointerUpInput input) {}

  @override
  void cancel(PointerCancelInput input) {}
}
```

With the role of a control the chart waits for a scroll view to begin a scroll, so a page with a chart
still scrolls.

The `CommandInteraction` answers the arrow keys, Home and End, and a screen reader's swipe up and down.
Only the finger plays a tick.

### The bubble

`website/demos/lib/demos/blocks/scrub_chart.dart`

```dart
@override
Widget build(BuildContext context) {
  final colors = GlassTheme.colorsOf(context);
  final direction = Directionality.of(context);
  final last = widget.days.length - 1;
  return InputRegion(
    interactions: _interactions,
    adjustRange: _range,
    semantics: SemanticsProperties(
      label: widget.label,
      slider: true,
      value: _read(_day),
      increasedValue: _read(math.min(_day + 1, last)),
      decreasedValue: _read(math.max(_day - 1, 0)),
    ),
    child: ExcludeSemantics(
      child: Column(
        children: [
          SizedBox(
            height:
                GlassTextRole.headline.lineHeightFor(
                  MediaQuery.textScalerOf(context),
                ) +
                12,
            child: CustomSingleChildLayout(
              delegate: _Above(_at, widget.days.length, direction),
              child: GlassSurface(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: MotionNumericText(
                    grouped(widget.days[_day].steps),
                    style: GlassTheme.textStyleOf(
                      context,
                      GlassTextRole.headline,
                    ).copyWith(color: colors.label),
                  ),
                ),
              ),
            ),
          ),
          RepaintBoundary(
            child: CustomPaint(
              size: const Size(double.infinity, 170),
              painter: _Bars(
                _bars,
                _at,
                direction: direction,
                tint: GlassTheme.tintOf(context),
                line: GlassDynamicColor.resolve(
                  GlassColors.separator,
                  context,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final (i, day) in widget.days.indexed)
                Expanded(
                  child: Text(
                    day.initial,
                    textAlign: TextAlign.center,
                    style:
                        GlassTheme.textStyleOf(
                          context,
                          GlassTextRole.caption1,
                        ).copyWith(
                          color: i == _day
                              ? colors.label
                              : colors.secondaryLabel,
                        ),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
```

A layout delegate places the bubble, over the bar and never past the end of the chart. It is told to lay
out again by the value that moves, so nothing is built while it slides. The digits in it roll.

### The painter

Each bar has a `MotionValue` for its height, and one more says which bar is picked. The painter draws
again when one of them moves. A picked bar takes its color as the value comes near, so the color passes
from bar to bar:

`website/demos/lib/demos/blocks/scrub_chart.dart`

```dart
double _middle(double day, int days, double width, TextDirection direction) {
  final x = width * (day + 0.5) / days;
  return direction == TextDirection.rtl ? width - x : x;
}

/// Holds the bubble over the picked bar, and inside the chart at its ends.
class _Above(
  final ValueListenable<double> at,
  final int days,
  final TextDirection direction,
) extends SingleChildLayoutDelegate {
  this : super(relayout: at);

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final x = _middle(at.value, days, size.width, direction);
    final most = math.max(0, size.width - childSize.width).toDouble();
    return Offset((x - childSize.width / 2).clamp(0, most), 0);
  }

  @override
  bool shouldRelayout(_Above old) => old.at != at || old.direction != direction;
}

class _Bars(
  final List<MotionValue<double>> bars,
  final ValueListenable<double> at, {
  required final TextDirection direction,
  required final Color tint,
  required final Color line,
}) extends CustomPainter {
  this : super(repaint: Listenable.merge([...bars, at]));

  @override
  void paint(Canvas canvas, Size size) {
    double middle(double day) =>
        _middle(day, bars.length, size.width, direction);
    final rule = Paint()..color = line;
    for (final height in const [0, 0.5, 1]) {
      final y = size.height * height;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rule);
    }
    final width = math.min(26, size.width / bars.length - 6);
    for (final (i, bar) in bars.indexed) {
      final picked = (1 - (at.value - i).abs()).clamp(0.0, 1.0);
      final top = size.height * (1 - bar.value.clamp(0.0, 1.0));
      if (picked > 0) {
        canvas.drawLine(
          Offset(middle(i.toDouble()), 0),
          Offset(middle(i.toDouble()), top),
          Paint()
            ..color = tint.withValues(alpha: 0.5 * picked)
            ..strokeWidth = 2,
        );
      }
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(
            middle(i.toDouble()) - width / 2,
            top,
            middle(i.toDouble()) + width / 2,
            size.height,
          ),
          topLeft: const Radius.circular(6),
          topRight: const Radius.circular(6),
        ),
        Paint()..color = tint.withValues(alpha: 0.3 + 0.7 * picked),
      );
    }
  }

  @override
  bool shouldRepaint(_Bars old) =>
      old.tint != tint || old.line != line || old.direction != direction;
}
```

## Accessibility

The chart reads as one slider: "Steps, Sunday, 8,412". In a right-to-left layout the first day is at the
right, and the arrow keys follow. The bars of the other days have a lighter shade of the same color, so
nothing is told by color alone: the bubble and the letter below name the pick.

## Take it further

- Let go and return to today: call `_pick` in the `up` and the `cancel` of `_Finger`.
- Draw a line in place of bars: the bubble needs only the middle of a day.

The parts of this page: [presses, drags and holds](motion/gestures), [MotionValue](motion/values),
[GlassSurface](glass/surface) and [segmented control](widgets/segmented-control).
