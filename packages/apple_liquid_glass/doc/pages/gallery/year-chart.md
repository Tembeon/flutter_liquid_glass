---
title: A year in a chart
words: chart, graph, bar chart, zoom, range, span, health, selection
---

# A year in a chart

Bars that one finger reads, two fingers span and a pinch takes from days to months. The reading rides over the bars in a bubble of glass.

*Recording: A chart of a week. A finger rests on a bar, a glass bubble with its minutes springs up and rides from bar to bar with the finger. Two fingers rest and a blue band shows the span between them, with its average above. Two fingers close, the days run together into weeks and then into the twelve months of a year. A tap on W goes back to a week.*

```dart
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/rendering.dart' show SemanticsProperties;
import 'package:flutter/widgets.dart';

/// How much time one bar stands for.
enum Scale(final double days, final String short) {
  day(7, 'W'),
  week(35, 'M'),
  month(365, 'Y');

  /// The scale whose bars are wide enough where [days] of them show.
  static Scale of(double days) => days < 16
      ? day
      : days < 110
      ? week
      : month;
}

/// One bar: the days it covers, its word on the axis and its full name.
typedef Bar = ({int from, int to, String word, String name});

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];
const _weekdays = ['Thu', 'Fri', 'Sat', 'Sun', 'Mon', 'Tue', 'Wed'];

final Map<Scale, List<Bar>> _bars = () {
  final first = DateTime.utc(2026);
  int of(DateTime day) => day.difference(first).inDays;
  String date(int day) {
    final at = first.add(Duration(days: day));
    return '${at.day} ${_months[at.month - 1].substring(0, 3)}';
  }

  return {
    Scale.day: [
      for (var d = 0; d < 365; d++)
        (
          from: d,
          to: d + 1,
          word: _weekdays[d % 7],
          name: '${_weekdays[d % 7]}, ${date(d)}',
        ),
    ],
    Scale.week: [
      for (var d = 0; d < 364; d += 7)
        (
          from: d,
          to: d + 7,
          word: date(d),
          name: '${date(d)} to ${date(d + 6)}',
        ),
    ],
    Scale.month: [
      for (var m = 1; m <= 12; m++)
        (
          from: of(DateTime.utc(2026, m)),
          to: of(DateTime.utc(2026, m + 1)),
          word: _months[m - 1][0],
          name: _months[m - 1],
        ),
    ],
  };
}();

/// A year of minutes in a chart that reads, zooms and scrolls. A finger that
/// rests reads a bar in a bubble of glass, a second one makes it a span, two
/// that part or close go from days to months.
class const YearChart({
  /// The minutes of each day of the year.
  required final List<double> minutes,
  final double height = 230,
  super.key,
}) extends StatefulWidget {
  @override
  State<YearChart> createState() => _YearChartState();
}

class _YearChartState() extends State<YearChart> {
  static const _axis = 26.0;
  static const _roof = 56.0;

  // The days in view, from the last one back.
  final _days = MotionValue<double>(Scale.day.days);
  final _end = MotionValue<double>(181);

  var _scale = Scale.day;
  late List<MotionValue<double>> _heights = _grow((_) => 0);

  // The bars of the scale before, under the present ones until those show.
  (List<Bar>, List<MotionValue<double>>)? _before;
  final _shown = MotionValue<double>(1, converter: MotionConverter.opacity);

  // Which bar is read, and how far the bubble is out.
  final _at = MotionValue<double>(180);
  final _bubble = MotionValue<double>(0, converter: MotionConverter.opacity);
  // The span between two fingers, in days, and how far it shows.
  final _from = MotionValue<double>(0);
  final _to = MotionValue<double>(0);
  final _band = MotionValue<double>(0, converter: MotionConverter.opacity);

  var _read = 180;
  (int, int)? _span;
  var _width = 1.0;

  List<Bar> get _row => _bars[_scale]!;

  double _mean(int from, int to) =>
      widget.minutes.sublist(from, to).reduce((a, b) => a + b) / (to - from);

  double _dayAt(double x) => _end.value + (x / _width - 1) * _days.value;
  double _xOf(double day) => (1 + (day - _end.value) / _days.value) * _width;

  int _barAt(double day) {
    final bar = _row.indexWhere((bar) => day < bar.to);
    return bar < 0 ? _row.length - 1 : bar;
  }

  /// Bars for the present scale that grow from the height that stood there,
  /// and show over the bars before them, which then fade.
  List<MotionValue<double>> _grow(double Function(double day) before) => [
    for (final bar in _row)
      MotionValue<double>(
        before((bar.from + bar.to) / 2),
        converter: MotionConverter.length,
      )..target = before((bar.from + bar.to) / 2),
  ];

  void _show(Scale scale) {
    if (scale == _scale) return;
    final (bars, heights) = (_row, _heights);
    setState(() {
      _read = _bars[scale]!.indexWhere((bar) => bars[_read].from < bar.to);
      _scale = scale;
      _before = (bars, heights);
      _heights = _grow((day) {
        final bar = bars.indexWhere((bar) => day < bar.to);
        return heights[bar < 0 ? heights.length - 1 : bar].value;
      });
    });
    _at.target = _read.toDouble();
    MotionHaptic.selection.play(context);
    _shown.target = 0;
    withSpring(Spring.smooth, () => _shown.target = 1);
    _rise();
  }

  void _rise() => withSpring(
    const Spring(duration: 0.55, bounce: 0.2, reduced: Spring.smooth),
    () {
      for (final (i, height) in _heights.indexed) {
        height.target = _mean(_row[i].from, _row[i].to);
      }
    },
  );

  @override
  void initState() {
    super.initState();
    _rise();
  }

  var _daysThen = 0.0;
  var _held = 0.0;

  late final _pinch = PinchInteraction(
    onStart: (pinch) {
      _daysThen = _days.value;
      _held = _dayAt(pinch.focalPoint.dx);
    },
    onUpdate: (pinch) {
      _days.target = (_daysThen / pinch.scale).clamp(5, 365);
      // The day between the fingers stays between them.
      _endAt(_held + (1 - pinch.focalPoint.dx / _width) * _days.target);
      _show(Scale.of(_days.target));
    },
    onEnd: (_) => _settle(),
    onCancel: (_) => _settle(),
  );

  void _endAt(double day) => _end.target = day.clamp(_days.target, 365);

  void _settle() {
    final scale = Scale.of(_days.value);
    _zoomTo(scale, _end.value + (scale.days - _days.value) / 2);
  }

  void _zoomTo(Scale scale, double end) {
    withSpring(Spring.snappy, () {
      _days.target = scale.days;
      _endAt(end);
    });
    _show(scale);
  }

  var _endThen = 0.0;

  late final _drag = DragInteraction(
    axis: Axis.horizontal,
    onStart: (_) => _endThen = _end.target = _end.value,
    onUpdate: (drag) =>
        _endAt(_endThen - drag.translation.dx / _width * _days.value),
    onEnd: (drag) {
      final perDay = _width / _days.value;
      final speed = drag.heldStill ? 0.0 : -drag.velocity.dx / perDay;
      _end.velocity = speed;
      withAnimation(
        ScrollDeceleration.normal.glide(pointsPerUnit: perDay),
        () => _endAt(
          Projection.normal.landing(_end.value, speed).roundToDouble(),
        ),
      );
    },
    onCancel: (_) => _end.target = _end.value,
  );

  late final _point = PointInteraction(
    onStart: _follow,
    onUpdate: _follow,
    onEnd: (_) => _leave(),
    onCancel: (_) => _leave(),
  );

  void _follow(PointInteractionDetails at) {
    final one = _barAt(_dayAt(at.position.dx));
    final other = at.isSpan ? _barAt(_dayAt(at.other!.dx)) : one;
    final span = (math.min(one, other), math.max(one, other));
    if (_bubble.target == 0 && _band.target == 0) {
      _at.target = one.toDouble();
      _from.target = _row[span.$1].from.toDouble();
      _to.target = _row[span.$2].to.toDouble();
    }
    withSpring(Spring.snappy, () {
      _at.target = one.toDouble();
      _from.target = _row[span.$1].from.toDouble();
      _to.target = _row[span.$2].to.toDouble();
      _band.target = at.isSpan ? 1 : 0;
      _bubble.target = at.isSpan ? 0 : 1;
    });
    final said = at.isSpan ? span : null;
    if (one == _read && said == _span) return;
    MotionHaptic.selection.play(context);
    setState(() {
      _read = one;
      _span = said;
    });
  }

  void _leave() {
    withSpring(Spring.smooth, () => _band.target = _bubble.target = 0);
    if (_span != null && mounted) setState(() => _span = null);
  }

  late final _keys = CommandInteraction(
    onAdjust: (input) {
      final step = switch (input.command) {
        ValueCommand.increase || ValueCommand.increaseLarge => 1,
        ValueCommand.decrease || ValueCommand.decreaseLarge => -1,
        ValueCommand.toMinimum => -_row.length,
        ValueCommand.toMaximum => _row.length,
      };
      final read = (_read + step).clamp(0, _row.length - 1);
      setState(() => _read = read);
      withSpring(Spring.snappy, () {
        _at.target = read.toDouble();
        _bubble.target = 1;
        final Bar(:from, :to) = _row[read];
        final start = _end.target - _days.target;
        if (from < start) _endAt(from + _days.target);
        if (to > _end.target) _endAt(to.toDouble());
      });
    },
  );

  // A pinch and a drag both start by moving, a reading by resting.
  late final List<Interaction> _interactions = [_point, _pinch, _drag, _keys];

  double _heightAt(double bar) {
    final low = bar.floor().clamp(0, _row.length - 1);
    final high = bar.ceil().clamp(0, _row.length - 1);
    final share = bar - bar.floor();
    return _heights[low].value * (1 - share) + _heights[high].value * share;
  }

  double _middleOf(double bar) {
    final low = _row[bar.floor().clamp(0, _row.length - 1)];
    final high = _row[bar.ceil().clamp(0, _row.length - 1)];
    final share = bar - bar.floor();
    return ((low.from + low.to) * (1 - share) + (high.from + high.to) * share) /
        2;
  }

  double _topOf(double minutes) {
    final floor = widget.height - _axis;
    return floor - (floor - _roof) * minutes / 90;
  }

  late final _frame = MotionSelection(() {
    final x = _xOf(_middleOf(_at.value)).clamp(48, math.max(48, _width - 48));
    final out = math.max(0.01, _bubble.value);
    return GlassFrame(
      rect: Rect.fromCenter(
        center: Offset(
          x.toDouble(),
          _topOf(_heightAt(_at.value)) - 12 - 20 * out,
        ),
        width: 96,
        height: 40,
      ),
      scaleX: 0.3 + 0.7 * out,
      scaleY: 0.3 + 0.7 * out,
      opacity: _bubble.value,
    );
  });

  String _say(int bar) {
    final Bar(:from, :to, :name) = _row[bar.clamp(0, _row.length - 1)];
    return '$name, ${_mean(from, to).round()} minutes';
  }

  @override
  Widget build(BuildContext context) {
    final colors = GlassTheme.colorsOf(context);
    final headline = GlassTheme.textStyleOf(
      context,
      GlassTextRole.headline,
    ).copyWith(color: colors.label);
    final (first, last) = _span ?? (_read, _read);
    final Bar(:from, :name) = _row[first];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _span == null
              ? name
              : '${name.split(' to ').first} to '
                    '${_row[last].name.split(' to ').last}',
          style: GlassTheme.textStyleOf(
            context,
            GlassTextRole.subheadline,
          ).copyWith(color: colors.secondaryLabel),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: MotionNumericText(
            '${_mean(from, _row[last].to).round()} min a day',
            style: GlassTheme.textStyleOf(
              context,
              GlassTextRole.title2,
            ).copyWith(color: colors.label, fontWeight: FontWeight.w700),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            _width = constraints.maxWidth;
            return InputRegion(
              interactions: _interactions,
              semantics: SemanticsProperties(
                label: 'Minutes moved',
                slider: true,
                value: _say(_read),
                increasedValue: _say(_read + 1),
                decreasedValue: _say(_read - 1),
              ),
              child: ExcludeSemantics(
                child: SizedBox(
                  height: widget.height,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RepaintBoundary(
                        child: CustomPaint(
                          painter: _Bars(
                            this,
                            _heights,
                            tint: GlassTheme.tintOf(context),
                            ink: GlassTheme.textStyleOf(
                              context,
                              GlassTextRole.caption2,
                            ).copyWith(color: colors.secondaryLabel),
                          ),
                        ),
                      ),
                      GlassSurface.live(
                        frame: _frame,
                        child: Center(
                          child: MotionNumericText(
                            '${_mean(_row[_read].from, _row[_read].to).round()}'
                            ' min',
                            style: headline,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        GlassSegmentedControl<Scale>(
          semanticLabel: 'Range',
          value: _scale,
          // Around the bar that was read last.
          onChanged: (scale) => _zoomTo(
            scale,
            (_middleOf(_read + 0.0) + scale.days / 2).ceilToDouble(),
          ),
          segments: [
            for (final scale in Scale.values)
              GlassSegment(value: scale, label: Text(scale.short)),
          ],
        ),
      ],
    );
  }
}

class _Bars(
  final _YearChartState chart,
  final List<MotionValue<double>> heights, {
  required final Color tint,
  required final TextStyle ink,
}) extends CustomPainter {
  this
    : super(
        repaint: Listenable.merge([
          chart._days,
          chart._end,
          chart._from,
          chart._to,
          chart._band,
          chart._shown,
          ...heights,
        ]),
      );

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final floor = size.height - _YearChartState._axis;
    final band = chart._band.value.clamp(0.0, 1.0);
    if (band > 0) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          chart._xOf(chart._from.value),
          _YearChartState._roof - 16,
          chart._xOf(chart._to.value),
          floor,
          const Radius.circular(12),
        ),
        Paint()..color = tint.withValues(alpha: 0.16 * band),
      );
    }
    final shown = chart._shown.value.clamp(0.0, 1.0);
    if (chart._before case (final row, final heights) when shown < 1) {
      _row(canvas, size, row, heights, 2 - 2 * shown, 1 - 2 * shown);
    }
    _row(canvas, size, chart._row, heights, 2 * shown, 2 * shown - 1);
  }

  // Bars that show by [shown], over words that show by [said]: the words of
  // two scales take turns, or they would run into each other.
  void _row(
    Canvas canvas,
    Size size,
    List<Bar> row,
    List<MotionValue<double>> heights,
    double shown,
    double said,
  ) {
    final floor = size.height - _YearChartState._axis;
    final bars = [
      for (final (i, bar) in row.indexed)
        if (chart._xOf(bar.to.toDouble()) >= 0 &&
            chart._xOf(bar.from.toDouble()) <= size.width)
          i,
    ];
    final words = {
      for (final i in bars)
        i: TextPainter(
          text: TextSpan(
            text: row[i].word,
            style: ink.copyWith(
              color: ink.color!.withValues(
                alpha: ink.color!.a * said.clamp(0, 1),
              ),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
    };
    final widest = words.values.fold<double>(
      0,
      (all, it) => math.max(all, it.width),
    );
    for (final i in bars) {
      final left = chart._xOf(row[i].from.toDouble());
      final right = chart._xOf(row[i].to.toDouble());
      final inset = math.min(5, (right - left) * 0.15);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(
            left + inset,
            math.min(floor, chart._topOf(heights[i].value)),
            right - inset,
            floor,
          ),
          topLeft: const Radius.circular(6),
          topRight: const Radius.circular(6),
        ),
        Paint()..color = tint.withValues(alpha: tint.a * shown.clamp(0, 1)),
      );
      // Every second word, or third, where all of them have no room.
      final word = words[i]!;
      if (i % ((widest + 6) / (right - left)).ceil() == 0) {
        word.paint(
          canvas,
          Offset((left + right - word.width) / 2, floor + 6),
        );
      }
      word.dispose();
    }
  }

  @override
  bool shouldRepaint(_Bars old) =>
      old.heights != heights || old.tint != tint || old.ink != ink;
}

final List<double> _minutes = [
  for (var d = 0; d < 365; d++)
    42 +
        18 * math.sin((d - 80) / 58) +
        9 * math.sin(d / 9) +
        20 * math.sin(d * 1.7) * math.cos(d / 5),
];

class const _Page() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: const GlassNavigationBar(largeTitle: Text('Moving')),
    child: Builder(
      builder: (context) => ListView(
        padding: MediaQuery.paddingOf(context).add(const EdgeInsets.all(16)),
        children: [
          DecoratedBox(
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
              child: YearChart(minutes: _minutes),
            ),
          ),
        ],
      ),
    ),
  );
}
```

`YearChart` takes the minutes of 365 days. Four gestures share it, and the page around it still scrolls. For
a week of bars and one finger, take [the smaller chart](gallery/scrub-chart).

## How it is built

### One finger reads, two choose

[`blocks/year_chart.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/year_chart.dart)

```dart
late final _point = PointInteraction(
  onStart: _follow,
  onUpdate: _follow,
  onEnd: (_) => _leave(),
  onCancel: (_) => _leave(),
);

void _follow(PointInteractionDetails at) {
  final one = _barAt(_dayAt(at.position.dx));
  final other = at.isSpan ? _barAt(_dayAt(at.other!.dx)) : one;
  final span = (math.min(one, other), math.max(one, other));
  if (_bubble.target == 0 && _band.target == 0) {
    _at.target = one.toDouble();
    _from.target = _row[span.$1].from.toDouble();
    _to.target = _row[span.$2].to.toDouble();
  }
  withSpring(Spring.snappy, () {
    _at.target = one.toDouble();
    _from.target = _row[span.$1].from.toDouble();
    _to.target = _row[span.$2].to.toDouble();
    _band.target = at.isSpan ? 1 : 0;
    _bubble.target = at.isSpan ? 0 : 1;
  });
  final said = at.isSpan ? span : null;
  if (one == _read && said == _span) return;
  MotionHaptic.selection.play(context);
  setState(() {
    _read = one;
    _span = said;
  });
}

void _leave() {
  withSpring(Spring.smooth, () => _band.target = _bubble.target = 0);
  if (_span != null && mounted) setState(() => _span = null);
}
```

A [`PointInteraction`](motion/gestures#point) starts once a finger has rested, so a finger that moves at once
is left to the scroll and the zoom. It says where the finger is, and where the second one is. The chart turns
both into bars: what it shows snaps, whatever the finger does between two of them.

The first call sets the bubble's place without a spring, or it would fly in from the bar that was read last.

### A pinch goes from days to months

[`blocks/year_chart.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/year_chart.dart)

```dart
var _daysThen = 0.0;
var _held = 0.0;

late final _pinch = PinchInteraction(
  onStart: (pinch) {
    _daysThen = _days.value;
    _held = _dayAt(pinch.focalPoint.dx);
  },
  onUpdate: (pinch) {
    _days.target = (_daysThen / pinch.scale).clamp(5, 365);
    // The day between the fingers stays between them.
    _endAt(_held + (1 - pinch.focalPoint.dx / _width) * _days.target);
    _show(Scale.of(_days.target));
  },
  onEnd: (_) => _settle(),
  onCancel: (_) => _settle(),
);

void _endAt(double day) => _end.target = day.clamp(_days.target, 365);

void _settle() {
  final scale = Scale.of(_days.value);
  _zoomTo(scale, _end.value + (scale.days - _days.value) / 2);
}

void _zoomTo(Scale scale, double end) {
  withSpring(Spring.snappy, () {
    _days.target = scale.days;
    _endAt(end);
  });
  _show(scale);
}
```

`_days` is how many days are in view and `_end` is the last of them. The pinch moves both, so that the day
under the fingers stays there. Let go, and the nearest of the three scales takes over on a spring.

### Bars grow from where they were

[`blocks/year_chart.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/year_chart.dart)

```dart
/// Bars for the present scale that grow from the height that stood there,
/// and show over the bars before them, which then fade.
List<MotionValue<double>> _grow(double Function(double day) before) => [
  for (final bar in _row)
    MotionValue<double>(
      before((bar.from + bar.to) / 2),
      converter: MotionConverter.length,
    )..target = before((bar.from + bar.to) / 2),
];

void _show(Scale scale) {
  if (scale == _scale) return;
  final (bars, heights) = (_row, _heights);
  setState(() {
    _read = _bars[scale]!.indexWhere((bar) => bars[_read].from < bar.to);
    _scale = scale;
    _before = (bars, heights);
    _heights = _grow((day) {
      final bar = bars.indexWhere((bar) => day < bar.to);
      return heights[bar < 0 ? heights.length - 1 : bar].value;
    });
  });
  _at.target = _read.toDouble();
  MotionHaptic.selection.play(context);
  _shown.target = 0;
  withSpring(Spring.smooth, () => _shown.target = 1);
  _rise();
}

void _rise() => withSpring(
  const Spring(duration: 0.55, bounce: 0.2, reduced: Spring.smooth),
  () {
    for (final (i, height) in _heights.indexed) {
      height.target = _mean(_row[i].from, _row[i].to);
    }
  },
);
```

A new scale has other bars, each with a [`MotionValue`](motion/values) of its own. It starts at the height
that stood in its place, so seven days sink or rise into one week, also in the middle of a change.

### The bubble rides on the bars

[`blocks/year_chart.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/year_chart.dart)

```dart
double _heightAt(double bar) {
  final low = bar.floor().clamp(0, _row.length - 1);
  final high = bar.ceil().clamp(0, _row.length - 1);
  final share = bar - bar.floor();
  return _heights[low].value * (1 - share) + _heights[high].value * share;
}

double _middleOf(double bar) {
  final low = _row[bar.floor().clamp(0, _row.length - 1)];
  final high = _row[bar.ceil().clamp(0, _row.length - 1)];
  final share = bar - bar.floor();
  return ((low.from + low.to) * (1 - share) + (high.from + high.to) * share) /
      2;
}

double _topOf(double minutes) {
  final floor = widget.height - _axis;
  return floor - (floor - _roof) * minutes / 90;
}

late final _frame = MotionSelection(() {
  final x = _xOf(_middleOf(_at.value)).clamp(48, math.max(48, _width - 48));
  final out = math.max(0.01, _bubble.value);
  return GlassFrame(
    rect: Rect.fromCenter(
      center: Offset(
        x.toDouble(),
        _topOf(_heightAt(_at.value)) - 12 - 20 * out,
      ),
      width: 96,
      height: 40,
    ),
    scaleX: 0.3 + 0.7 * out,
    scaleY: 0.3 + 0.7 * out,
    opacity: _bubble.value,
  );
});
```

`_at` moves from bar to bar on a spring. Between two of them the bubble stands as high as the line from the one
to the other. It is a [live surface](glass/surface#move-it), so nothing is built or laid out while it moves.

## Accessibility

- The chart reads as one slider: "Tue, 30 Jun, 70 minutes". A screen reader's swipe up and down and the arrow
  keys go from bar to bar, and the chart follows to a bar that is out of view.
- What two fingers do has a second way: the segments below change the scale. The span is an extra, with
  nothing to find in it that the bars don't say.
- A mouse reads by resting on a bar, and chooses a span by dragging.
- Under Reduce Motion the bars lose their bounce.

## Take it further

- Keep the span after the fingers have left: leave `_band` and `_span` alone in `_leave`, and clear them at the
  next reading.
- Draw a line in place of the bars: `_middleOf` and `_heightAt` already answer between two of them.
- Load a year at a time: `_end` says where the reader is.

The parts of this page: [presses, drags and holds](motion/gestures), [follow and
throw](motion/follow), [MotionValue](motion/values) and [GlassSurface](glass/surface).
