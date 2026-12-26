---
title: Price range
words: RangeSlider, range slider, two thumbs, min max, price filter, histogram, RangeValues
---

# Price range

A slider with a thumb at either end of a range, over a chart of what lies in it. The button below counts along.

*Recording: A card with a chart of prices over a photo of dunes. A finger drags the right thumb to the left, the bars behind it fade and the button counts from 142 things down to 71. The left thumb is dragged out and back.*

```dart
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/rendering.dart' show SemanticsProperties;
import 'package:flutter/widgets.dart';

/// How many things of the shop cost up to 25, up to 50 and so on.
const priced = [2, 5, 9, 16, 24, 31, 27, 19, 14, 11, 7, 6, 4, 3, 2, 1];
const priceStep = 25;

class const PriceRangeCard({super.key}) extends StatefulWidget {
  @override
  State<PriceRangeCard> createState() => _PriceRangeCardState();
}

class _PriceRangeCardState() extends State<PriceRangeCard> {
  var _from = 3;
  var _to = 10;

  int get _found => priced.sublist(_from, _to).fold(0, (all, n) => all + n);

  @override
  Widget build(BuildContext context) => GlassSurface(
    role: GlassRole.panel,
    shape: const LiquidRoundedSuperellipse(radius: 28),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              MotionNumericText('\$${_from * priceStep}'),
              MotionNumericText('\$${_to * priceStep}'),
            ],
          ),
          RangeSlider(
            stops: priced.length,
            from: _from,
            to: _to,
            height: 96,
            painter: PriceBars.new,
            say: (stop) => '${stop * priceStep} dollars',
            onChanged: (from, to) => setState(() {
              _from = from;
              _to = to;
            }),
          ),
          const SizedBox(height: 16),
          GlassButton.filled(
            onPressed: () {},
            semanticLabel: 'Show $_found things',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Show '),
                MotionNumericText('$_found'),
                const Text(' things'),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// A slider with a thumb at either end of a range of whole stops.
class const RangeSlider({
  required final int stops,
  required final int from,
  required final int to,
  required final void Function(int from, int to) onChanged,
  required final String Function(int stop) say,
  required final double height,
  required final CustomPainter Function(RangeLook look) painter,
  super.key,
}) extends StatefulWidget {
  @override
  State<RangeSlider> createState() => _RangeSliderState();
}

class _RangeSliderState() extends State<RangeSlider> {
  static const _thumb = 28.0;

  // Where the thumbs are drawn, in stops: under a finger between two.
  late final _at = [
    MotionValue<double>(widget.from.toDouble()),
    MotionValue<double>(widget.to.toDouble()),
  ];
  late final _lift = [MotionValue<double>(0), MotionValue<double>(0)];
  late final _inputs = [_inputsOf(0), _inputsOf(1)];
  var _start = 0.0;
  double _travel = 1;

  List<int> get _given => [widget.from, widget.to];

  /// A thumb stops one short of the other.
  double _held(int thumb, double stop) => thumb == 0
      ? stop.clamp(0, _given[1] - 1)
      : stop.clamp(_given[0] + 1, widget.stops.toDouble());

  void _go(int thumb, double stop) {
    final next = _held(thumb, stop).round();
    if (next == _given[thumb]) return;
    MotionHaptic.selection.play(context);
    thumb == 0
        ? widget.onChanged(next, widget.to)
        : widget.onChanged(widget.from, next);
  }

  List<Interaction> _inputsOf(int thumb) {
    void lift(double to) =>
        withSpring(Spring.snappy, () => _lift[thumb].target = to);
    void land() => withSpring(Spring.snappy, () {
      _lift[thumb].target = 0;
      _at[thumb].target = _given[thumb].toDouble();
    });
    return [
      DragInteraction(
        role: InteractionRole.control,
        axis: Axis.horizontal,
        followsTextDirection: true,
        slop: 3,
        onStart: (_) {
          _start = _at[thumb].value;
          lift(1);
        },
        onUpdate: (drag) {
          final stop = _start + drag.translation.dx / _travel * widget.stops;
          _at[thumb].target = _held(thumb, stop);
          _go(thumb, stop);
        },
        onEnd: (_) => land(),
        onCancel: (_) => land(),
      ),
      CommandInteraction(
        onAdjust: (input) => _go(thumb, switch (input.command) {
          ValueCommand.increase => _given[thumb] + 1,
          ValueCommand.decrease => _given[thumb] - 1,
          ValueCommand.increaseLarge => _given[thumb] + 4,
          ValueCommand.decreaseLarge => _given[thumb] - 4,
          ValueCommand.toMinimum => 0,
          ValueCommand.toMaximum => widget.stops.toDouble(),
        }),
      ),
    ];
  }

  @override
  void didUpdateWidget(RangeSlider old) {
    super.didUpdateWidget(old);
    // A key, or the app, moved a thumb that no finger holds.
    withSpring(Spring.snappy, () {
      for (final thumb in [0, 1]) {
        if (_lift[thumb].target == 0) {
          _at[thumb].target = _given[thumb].toDouble();
        }
      }
    });
  }

  Widget _thumbOf(int thumb, Color tint) {
    final given = _given[thumb];
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return PositionedDirectional(
      start: 0,
      bottom: 0,
      child: MotionTransition(
        translateX: MotionSelection(() {
          final x = _at[thumb].value / widget.stops * _travel;
          return rtl ? -x : x;
        }),
        child: InputRegion(
          interactions: _inputs[thumb],
          semantics: SemanticsProperties(
            slider: true,
            label: thumb == 0 ? 'From' : 'To',
            value: widget.say(given),
            increasedValue: widget.say(_held(thumb, given + 1).round()),
            decreasedValue: widget.say(_held(thumb, given - 1).round()),
          ),
          child: SizedBox(
            width: _thumb,
            height: 44,
            child: Center(
              child: MotionTransition(
                scale: MotionSelection(() => 1 + 0.35 * _lift[thumb].value),
                child: GlassSurface(
                  glass: Glass.regular(tint: tint),
                  child: const SizedBox.square(dimension: _thumb),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tint = GlassTheme.tintOf(context);
    return LayoutBuilder(
      builder: (context, room) {
        _travel = room.maxWidth - _thumb;
        return SizedBox(
          height: widget.height,
          child: Stack(
            children: [
              Positioned.fill(
                left: _thumb / 2,
                right: _thumb / 2,
                bottom: 22,
                child: CustomPaint(
                  painter: widget.painter((
                    from: _at[0],
                    to: _at[1],
                    stops: widget.stops,
                    color: tint,
                    mirrored: Directionality.of(context) == TextDirection.rtl,
                  )),
                ),
              ),
              for (final thumb in [0, 1]) _thumbOf(thumb, tint),
            ],
          ),
        );
      },
    );
  }
}

/// What a painter draws the range from: the thumbs' places move every frame.
typedef RangeLook = ({
  MotionValue<double> from,
  MotionValue<double> to,
  int stops,
  Color color,
  bool mirrored,
});

/// A bar for every step of the price, over the track.
class PriceBars(final RangeLook look) extends CustomPainter {
  this : super(repaint: Listenable.merge([look.from.inFrame, look.to.inFrame]));

  @override
  void paint(Canvas canvas, Size size) {
    if (look.mirrored) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final step = size.width / look.stops;
    final most = priced.reduce(math.max);
    final lit = Paint()..color = look.color;
    final dim = Paint()..color = look.color.withValues(alpha: 0.25);
    void draw(Paint paint) {
      for (final (i, count) in priced.indexed) {
        final height = 4 + (size.height - 10) * count / most;
        canvas.drawRRect(
          RRect.fromLTRBAndCorners(
            i * step + 1,
            size.height - height,
            (i + 1) * step - 1,
            size.height,
            topLeft: const Radius.circular(3),
            topRight: const Radius.circular(3),
          ),
          paint,
        );
      }
      canvas.drawRect(
        Rect.fromLTWH(0, size.height - 1.5, size.width, 3),
        paint,
      );
    }

    final (from, to) = (look.from.value * step, look.to.value * step);
    draw(dim);
    canvas.clipRect(Rect.fromLTRB(from, 0, to, size.height + 2));
    draw(lit);
  }

  @override
  bool shouldRepaint(PriceBars old) => look != old.look;
}
```

[`GlassSlider`](widgets/slider) has one thumb, and so has [its raw core](widgets/raw). For the lowest and the
highest price copy `RangeSlider`: it takes a range of whole stops, says how a stop reads, and leaves the track to a
painter of yours.

## How it is built

[`blocks/price_range.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/price_range.dart)

```dart
/// A slider with a thumb at either end of a range of whole stops.
class const RangeSlider({
  required final int stops,
  required final int from,
  required final int to,
  required final void Function(int from, int to) onChanged,
  required final String Function(int stop) say,
  required final double height,
  required final CustomPainter Function(RangeLook look) painter,
  super.key,
}) extends StatefulWidget {
  @override
  State<RangeSlider> createState() => _RangeSliderState();
}

class _RangeSliderState() extends State<RangeSlider> {
  static const _thumb = 28.0;

  // Where the thumbs are drawn, in stops: under a finger between two.
  late final _at = [
    MotionValue<double>(widget.from.toDouble()),
    MotionValue<double>(widget.to.toDouble()),
  ];
  late final _lift = [MotionValue<double>(0), MotionValue<double>(0)];
  late final _inputs = [_inputsOf(0), _inputsOf(1)];
  var _start = 0.0;
  double _travel = 1;

  List<int> get _given => [widget.from, widget.to];

  /// A thumb stops one short of the other.
  double _held(int thumb, double stop) => thumb == 0
      ? stop.clamp(0, _given[1] - 1)
      : stop.clamp(_given[0] + 1, widget.stops.toDouble());

  void _go(int thumb, double stop) {
    final next = _held(thumb, stop).round();
    if (next == _given[thumb]) return;
    MotionHaptic.selection.play(context);
    thumb == 0
        ? widget.onChanged(next, widget.to)
        : widget.onChanged(widget.from, next);
  }

  List<Interaction> _inputsOf(int thumb) {
    void lift(double to) =>
        withSpring(Spring.snappy, () => _lift[thumb].target = to);
    void land() => withSpring(Spring.snappy, () {
      _lift[thumb].target = 0;
      _at[thumb].target = _given[thumb].toDouble();
    });
    return [
      DragInteraction(
        role: InteractionRole.control,
        axis: Axis.horizontal,
        followsTextDirection: true,
        slop: 3,
        onStart: (_) {
          _start = _at[thumb].value;
          lift(1);
        },
        onUpdate: (drag) {
          final stop = _start + drag.translation.dx / _travel * widget.stops;
          _at[thumb].target = _held(thumb, stop);
          _go(thumb, stop);
        },
        onEnd: (_) => land(),
        onCancel: (_) => land(),
      ),
      CommandInteraction(
        onAdjust: (input) => _go(thumb, switch (input.command) {
          ValueCommand.increase => _given[thumb] + 1,
          ValueCommand.decrease => _given[thumb] - 1,
          ValueCommand.increaseLarge => _given[thumb] + 4,
          ValueCommand.decreaseLarge => _given[thumb] - 4,
          ValueCommand.toMinimum => 0,
          ValueCommand.toMaximum => widget.stops.toDouble(),
        }),
      ),
    ];
  }

  @override
  void didUpdateWidget(RangeSlider old) {
    super.didUpdateWidget(old);
    // A key, or the app, moved a thumb that no finger holds.
    withSpring(Spring.snappy, () {
      for (final thumb in [0, 1]) {
        if (_lift[thumb].target == 0) {
          _at[thumb].target = _given[thumb].toDouble();
        }
      }
    });
  }

  Widget _thumbOf(int thumb, Color tint) {
    final given = _given[thumb];
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return PositionedDirectional(
      start: 0,
      bottom: 0,
      child: MotionTransition(
        translateX: MotionSelection(() {
          final x = _at[thumb].value / widget.stops * _travel;
          return rtl ? -x : x;
        }),
        child: InputRegion(
          interactions: _inputs[thumb],
          semantics: SemanticsProperties(
            slider: true,
            label: thumb == 0 ? 'From' : 'To',
            value: widget.say(given),
            increasedValue: widget.say(_held(thumb, given + 1).round()),
            decreasedValue: widget.say(_held(thumb, given - 1).round()),
          ),
          child: SizedBox(
            width: _thumb,
            height: 44,
            child: Center(
              child: MotionTransition(
                scale: MotionSelection(() => 1 + 0.35 * _lift[thumb].value),
                child: GlassSurface(
                  glass: Glass.regular(tint: tint),
                  child: const SizedBox.square(dimension: _thumb),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tint = GlassTheme.tintOf(context);
    return LayoutBuilder(
      builder: (context, room) {
        _travel = room.maxWidth - _thumb;
        return SizedBox(
          height: widget.height,
          child: Stack(
            children: [
              Positioned.fill(
                left: _thumb / 2,
                right: _thumb / 2,
                bottom: 22,
                child: CustomPaint(
                  painter: widget.painter((
                    from: _at[0],
                    to: _at[1],
                    stops: widget.stops,
                    color: tint,
                    mirrored: Directionality.of(context) == TextDirection.rtl,
                  )),
                ),
              ),
              for (final thumb in [0, 1]) _thumbOf(thumb, tint),
            ],
          ),
        );
      },
    );
  }
}
```

- **Each thumb is a region of its own**, an [`InputRegion`](motion/input) with a drag, so two fingers can move both.
  It has the role of a control: in a page or a sheet that scrolls the thumb keeps the finger it has.
- **The app hears whole stops, the thumb goes with the finger.** Its place is a `MotionValue`, between two stops
  while it is held. Let go, it springs onto the one the app has.
- **A thumb stops one short of the other.** `_held` says so for a finger, a key and a screen reader alike.
- **Nothing builds while a finger rests between two stops.** The painter listens to the two places.

## Accessibility

A screen reader finds two sliders, "From" and "To", each with its price. Tab goes from one to the other, the arrows
move a thumb by one stop, Page Up and Page Down by four, Home and End as far as it goes. `say` is what is read, so
give it words: "75 dollars". In a right-to-left language the range starts at the right.

## Take it further

- To narrow a list, call `onChanged` with the list's `setState` inside `withSpring`: see [Shelf](gallery/shelf).
- For a plain track draw two lines in the painter. It gets the color and the two places.

The parts of this page: [presses, drags and holds](motion/gestures), [MotionValue](motion/values),
[numbers that roll](motion/text-and-symbols#roll-a-number) and [glass surfaces](glass/surface).
