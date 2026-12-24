---
title: Color picker
words: ColorPicker, color well, UIColorWell, swatch
---

# Color picker

A round swatch that opens a grid of colors in a popover. A finger slides over the grid, and the page takes each color as it goes.

*Recording: A tap on a round swatch opens a glass bubble with a grid of 108 colors. A finger slides across it, a white frame springs after it, and the icon of the page turns from blue to purple, red and yellow. A tap picks blue again.*

```dart
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart' show SemanticsProperties;
import 'package:flutter/widgets.dart';

/// A round swatch that opens a grid of colors in a popover, on a phone too.
class const ColorWell({
  required final Color color,
  required final ValueChanged<Color> onChanged,
  required final String label,
  super.key,
}) extends StatelessWidget {
  void _open(BuildContext well) => unawaited(
    showGlassPopover<void>(
      context: well,
      anchor: GlassAnchor.context(well),
      adaptation: GlassPopoverAdaptation.none,
      semanticLabel: label,
      builder: (context) => Padding(
        padding: const EdgeInsets.all(16),
        child: ColorGrid(color: color, onChanged: onChanged),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => GlassButton.plain(
    onPressed: () => _open(context),
    semanticLabel: '$label, ${GridColor.nearest(color).name}',
    style: GlassButton.styleFrom(
      padding: EdgeInsets.zero,
      minimumSize: const Size.square(44),
    ),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: SweepGradient(
          colors: [
            Color(0xFFFF5B5B),
            Color(0xFFFFD84D),
            Color(0xFF5FE07A),
            Color(0xFF52C8FF),
            Color(0xFF9B6BFF),
            Color(0xFFFF5B5B),
          ],
        ),
      ),
      child: SizedBox.square(
        dimension: 30,
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFFFFFFF), width: 2),
            ),
            child: const SizedBox.square(dimension: 24),
          ),
        ),
      ),
    ),
  );
}

/// A cell of the grid: grays in the first row, then a hue to each column and
/// a shade to each row.
extension type const GridColor(int cell) implements int {
  static const columns = 12;
  static const rows = 9;
  static const _hues = [
    ('cyan', 195.0),
    ('blue', 218.0),
    ('indigo', 252.0),
    ('purple', 283.0),
    ('pink', 330.0),
    ('red', 4.0),
    ('orange', 20.0),
    ('amber', 36.0),
    ('gold', 45.0),
    ('yellow', 55.0),
    ('lime', 68.0),
    ('green', 100.0),
  ];
  static const _lightness = [0.16, 0.25, 0.35, 0.45, 0.56, 0.68, 0.79, 0.89];

  static final values = [
    for (var i = 0; i < columns * rows; i++) GridColor(i),
  ];

  static GridColor nearest(Color color) {
    double off(Color other) =>
        (color.r - other.r).abs() +
        (color.g - other.g).abs() +
        (color.b - other.b).abs();
    return values.reduce((a, b) => off(b.color) < off(a.color) ? b : a);
  }

  int get column => cell % columns;
  int get row => cell ~/ columns;

  Color get color => row == 0
      ? HSLColor.fromAHSL(1, 0, 0, 1 - column / (columns - 1)).toColor()
      : HSLColor.fromAHSL(
          1,
          _hues[column].$2,
          0.92,
          _lightness[row - 1],
        ).toColor();

  /// What a screen reader calls it: "Dark blue 2", "Gray 40 percent".
  String get name {
    if (row == 0) {
      return switch (column) {
        0 => 'White',
        11 => 'Black',
        _ => 'Gray ${(100 * column / (columns - 1)).round()} percent',
      };
    }
    final hue = _hues[column].$1;
    return row <= 4 ? 'Dark $hue ${5 - row}' : 'Light $hue ${row - 4}';
  }
}

class const ColorGrid({
  required final Color color,
  required final ValueChanged<Color> onChanged,
  super.key,
}) extends StatefulWidget {
  @override
  State<ColorGrid> createState() => _ColorGridState();
}

class _ColorGridState() extends State<ColorGrid> {
  static const _still = AlwaysStoppedAnimation<double>(0);

  late var _picked = GridColor.nearest(widget.color);
  late final _at = MotionValue(_cellOf(_picked));

  Offset _cellOf(GridColor cell) =>
      Offset(cell.column.toDouble(), cell.row.toDouble());

  void _pick(GridColor cell, {bool byFinger = false}) {
    if (cell == _picked) return;
    setState(() => _picked = cell);
    withSpring(Spring.snappy, () => _at.target = _cellOf(cell));
    if (byFinger) MotionHaptic.selection.play(context);
    widget.onChanged(cell.color);
  }

  /// Picks from the moment a finger lands, and on every cell it slides over.
  late final _slide = FollowInteraction(
    _Finger((finger) {
      final Size(:width, :height) = context.size!;
      final column = finger.dx * GridColor.columns ~/ width;
      final row = finger.dy * GridColor.rows ~/ height;
      _pick(
        GridColor(
          row.clamp(0, GridColor.rows - 1) * GridColor.columns +
              column.clamp(0, GridColor.columns - 1),
        ),
        byFinger: true,
      );
    }),
    role: InteractionRole.observer,
  );

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: GridColor.columns / GridColor.rows,
    child: LayoutBuilder(
      builder: (context, box) {
        final cell = box.maxWidth / GridColor.columns;
        return InputZones<GridColor>(
          arrows: InputZoneArrows.grid,
          stops: InputZoneStops.one,
          current: _picked,
          activatesOnMove: true,
          interactions: [_slide],
          frames: _still,
          frameOf: (color) => InputZoneFrame(
            Rect.fromLTWH(color.column * cell, color.row * cell, cell, cell),
          ),
          zones: [
            for (final color in GridColor.values)
              InputZone(
                id: color,
                interactions: [
                  CommandInteraction(onActivate: (_) => _pick(color)),
                ],
                semantics: SemanticsProperties(
                  label: color.name,
                  button: true,
                  selected: color == _picked,
                ),
              ),
          ],
          child: CustomPaint(
            painter: const _Cells(),
            foregroundPainter: _Marker(_at),
            size: Size.infinite,
          ),
        );
      },
    ),
  );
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

class const _Cells() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / GridColor.columns;
    canvas.clipRSuperellipse(
      RSuperellipse.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(12),
      ),
    );
    for (final color in GridColor.values) {
      canvas.drawRect(
        Rect.fromLTWH(color.column * cell, color.row * cell, cell, cell),
        Paint()
          ..color = color.color
          ..isAntiAlias = false,
      );
    }
  }

  @override
  bool shouldRepaint(_Cells old) => false;
}

class _Marker(final ValueListenable<Offset> at) extends CustomPainter {
  this : super(repaint: at);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / GridColor.columns;
    final box = RRect.fromRectAndRadius(
      (at.value * cell & Size.square(cell)).inflate(2),
      const Radius.circular(7),
    );
    canvas
      ..drawRRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = const Color(0x40000000),
      )
      ..drawRRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFFFFFFFF),
      );
  }

  @override
  bool shouldRepaint(_Marker old) => old.at != at;
}

class const TagPage({super.key}) extends StatefulWidget {
  @override
  State<TagPage> createState() => _TagPageState();
}

class _TagPageState() extends State<TagPage> {
  var _color = const GridColor(61).color;

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: const GlassNavigationBar(title: Text('New list')),
    child: GlassContentScroll(
      child: ListView(
        children: [
          const SizedBox(height: 20),
          Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 96,
              height: 96,
              decoration: BoxDecoration(color: _color, shape: BoxShape.circle),
              child: const Icon(
                CupertinoIcons.leaf_arrow_circlepath,
                size: 46,
                color: Color(0xFFFFFFFF),
              ),
            ),
          ),
          GlassListSection(
            children: [
              const GlassListRow(title: Text('Name'), detail: Text('Garden')),
              GlassListRow(
                title: const Text('Color'),
                accessories: [
                  GlassListAccessory.custom(
                    ColorWell(
                      label: 'Color',
                      color: _color,
                      onChanged: (color) => setState(() => _color = color),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
```

`ColorWell` is the swatch and `ColorGrid` the grid. Take the grid alone for a page or a sheet.

## How it is built

### The swatch opens a popover

`website/demos/lib/demos/blocks/color_picker.dart`

```dart
/// A round swatch that opens a grid of colors in a popover, on a phone too.
class const ColorWell({
  required final Color color,
  required final ValueChanged<Color> onChanged,
  required final String label,
  super.key,
}) extends StatelessWidget {
  void _open(BuildContext well) => unawaited(
    showGlassPopover<void>(
      context: well,
      anchor: GlassAnchor.context(well),
      adaptation: GlassPopoverAdaptation.none,
      semanticLabel: label,
      builder: (context) => Padding(
        padding: const EdgeInsets.all(16),
        child: ColorGrid(color: color, onChanged: onChanged),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => GlassButton.plain(
    onPressed: () => _open(context),
    semanticLabel: '$label, ${GridColor.nearest(color).name}',
    style: GlassButton.styleFrom(
      padding: EdgeInsets.zero,
      minimumSize: const Size.square(44),
    ),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: SweepGradient(
          colors: [
            Color(0xFFFF5B5B),
            Color(0xFFFFD84D),
            Color(0xFF5FE07A),
            Color(0xFF52C8FF),
            Color(0xFF9B6BFF),
            Color(0xFFFF5B5B),
          ],
        ),
      ),
      child: SizedBox.square(
        dimension: 30,
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFFFFFFF), width: 2),
            ),
            child: const SizedBox.square(dimension: 24),
          ),
        ),
      ),
    ),
  );
}
```

On a phone a popover turns into a sheet, which would cover the page that changes its color.
`GlassPopoverAdaptation.none` keeps it a popover.

### A grid of zones

One painter draws the 108 colors, and `InputZones` gives each its place, its keys and its name, without
a widget per color:

`website/demos/lib/demos/blocks/color_picker.dart`

```dart
@override
Widget build(BuildContext context) => AspectRatio(
  aspectRatio: GridColor.columns / GridColor.rows,
  child: LayoutBuilder(
    builder: (context, box) {
      final cell = box.maxWidth / GridColor.columns;
      return InputZones<GridColor>(
        arrows: InputZoneArrows.grid,
        stops: InputZoneStops.one,
        current: _picked,
        activatesOnMove: true,
        interactions: [_slide],
        frames: _still,
        frameOf: (color) => InputZoneFrame(
          Rect.fromLTWH(color.column * cell, color.row * cell, cell, cell),
        ),
        zones: [
          for (final color in GridColor.values)
            InputZone(
              id: color,
              interactions: [
                CommandInteraction(onActivate: (_) => _pick(color)),
              ],
              semantics: SemanticsProperties(
                label: color.name,
                button: true,
                selected: color == _picked,
              ),
            ),
        ],
        child: CustomPaint(
          painter: const _Cells(),
          foregroundPainter: _Marker(_at),
          size: Size.infinite,
        ),
      );
    },
  ),
);
```

Tab enters at the picked color, the arrows move to a neighbor and pick it.

A finger should pick from the moment it lands, and go on as it slides. That is one follower on the whole
grid in place of a press per zone:

`website/demos/lib/demos/blocks/color_picker.dart`

```dart
void _pick(GridColor cell, {bool byFinger = false}) {
  if (cell == _picked) return;
  setState(() => _picked = cell);
  withSpring(Spring.snappy, () => _at.target = _cellOf(cell));
  if (byFinger) MotionHaptic.selection.play(context);
  widget.onChanged(cell.color);
}

/// Picks from the moment a finger lands, and on every cell it slides over.
late final _slide = FollowInteraction(
  _Finger((finger) {
    final Size(:width, :height) = context.size!;
    final column = finger.dx * GridColor.columns ~/ width;
    final row = finger.dy * GridColor.rows ~/ height;
    _pick(
      GridColor(
        row.clamp(0, GridColor.rows - 1) * GridColor.columns +
            column.clamp(0, GridColor.columns - 1),
      ),
      byFinger: true,
    );
  }),
  role: InteractionRole.observer,
);
```

Its role is that of an observer, so it hears the finger whatever else listens.

### The colors

Grays, then a hue to each column and a shade to each row. The hues are chosen
by eye, closer together among the yellows:

`website/demos/lib/demos/blocks/color_picker.dart`

```dart
/// A cell of the grid: grays in the first row, then a hue to each column and
/// a shade to each row.
extension type const GridColor(int cell) implements int {
  static const columns = 12;
  static const rows = 9;
  static const _hues = [
    ('cyan', 195.0),
    ('blue', 218.0),
    ('indigo', 252.0),
    ('purple', 283.0),
    ('pink', 330.0),
    ('red', 4.0),
    ('orange', 20.0),
    ('amber', 36.0),
    ('gold', 45.0),
    ('yellow', 55.0),
    ('lime', 68.0),
    ('green', 100.0),
  ];
  static const _lightness = [0.16, 0.25, 0.35, 0.45, 0.56, 0.68, 0.79, 0.89];

  static final values = [
    for (var i = 0; i < columns * rows; i++) GridColor(i),
  ];

  static GridColor nearest(Color color) {
    double off(Color other) =>
        (color.r - other.r).abs() +
        (color.g - other.g).abs() +
        (color.b - other.b).abs();
    return values.reduce((a, b) => off(b.color) < off(a.color) ? b : a);
  }

  int get column => cell % columns;
  int get row => cell ~/ columns;

  Color get color => row == 0
      ? HSLColor.fromAHSL(1, 0, 0, 1 - column / (columns - 1)).toColor()
      : HSLColor.fromAHSL(
          1,
          _hues[column].$2,
          0.92,
          _lightness[row - 1],
        ).toColor();

  /// What a screen reader calls it: "Dark blue 2", "Gray 40 percent".
  String get name {
    if (row == 0) {
      return switch (column) {
        0 => 'White',
        11 => 'Black',
        _ => 'Gray ${(100 * column / (columns - 1)).round()} percent',
      };
    }
    final hue = _hues[column].$1;
    return row <= 4 ? 'Dark $hue ${5 - row}' : 'Light $hue ${row - 4}';
  }
}
```

`GridColor.nearest` finds the cell for a color that was saved from somewhere else.

## Accessibility

Every color has a name of its own, such as "Dark blue 2", and the swatch reads the name of its color. The
hues, names and sizes are chosen by eye and not measured on iOS. An app in another language translates
the names in one place, `GridColor.name`.

## Take it further

- Add opacity: a [slider](widgets/slider) with a track of your own under the grid.
- Offer six colors of your brand first, and the grid behind a last, empty swatch.

The parts of this page: [popover](widgets/popover), [keys, commands and zones](motion/keyboard),
[velocity, projection and follow](motion/follow) and [list](widgets/list).
