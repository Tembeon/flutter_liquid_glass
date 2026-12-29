---
title: Blending
names: LiquidGlassBlendGroup, LiquidGlassFusion, LiquidGlassPlacedShape
---

# Blending

Shapes in a LiquidGlassBlendGroup reach for each other and join like drops of water once they are close enough.

*Recording: A finger pulls one of two joined glass drops away. The bridge between them thins and snaps, and forms again as the drop returns.*

```dart
Widget build(BuildContext context) => LiquidGlassLayer(
  child: LiquidGlassBlendGroup(
    blend: 40,
    child: SizedBox.expand(
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.translate(
            offset: const Offset(-52, 0),
            child: const _Drop(CupertinoIcons.sun_max_fill),
          ),
          Transform.translate(
            offset: const Offset(52, 0) + _pulled,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (drag) => setState(() => _pulled += drag.delta),
              child: const _Drop(CupertinoIcons.moon_fill),
            ),
          ),
        ],
      ),
    ),
  ),
);
```

The whole demo: [`blending/basic.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blending/basic.dart).

Wrap the shapes in a `LiquidGlassBlendGroup` below their `LiquidGlassLayer`. The group lays nothing
out: its child is any widget, and every `LiquidGlass` in it, however deep, joins in. You move the
shapes with ordinary widgets, and the glass between them follows.

## Set the distance

`blend` is how far apart two edges start to notice each other, in logical pixels. The default is 20.

- Closer than `blend`, facing edges bulge toward each other.
- Closer than half of it, they join.
- At 0 the shapes only unite where they overlap, with a sharp crease.

*Live glass on the page: A round and a square glass shape with a slider for how far they reach for each other*

Drag either shape. Slide one along the other: edges that lie side by side stay straight, and only the gap between them rounds.

The distance and the shape of the neck are measured on iOS 27. There, `spacing` of a glass container
means the same.

Every kind of shape blends with every other, a
[shape from a path](renderer/path-shapes#let-them-run-into-each-other) too. So a star, a speech bubble or
the cut corners of a brand run together as two circles do.

## Split a button into more

Shapes that lie on each other are one drop. Move them apart and they separate, so a menu of actions
can start as a single button.

*Recording: A tap on a round plus button sends three more drops out of it. Another tap draws them back in.*

```dart
Widget build(BuildContext context) => LiquidGlassLayer(
  child: LiquidGlassBlendGroup(
    blend: 28,
    child: Stack(
      alignment: Alignment.center,
      children: [
        for (final (index, icon) in _actions.indexed)
          AnimatedSlide(
            offset: _open ? Offset((index - 1) * 1.35, -1.3) : Offset.zero,
            duration: Duration(milliseconds: 500 + index * 60),
            curve: Curves.easeInOutCubic,
            child: _Drop(icon, shown: _open),
          ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _open = !_open),
          child: AnimatedRotation(
            turns: _open ? 0.125 : 0,
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeInOutCubic,
            child: const _Drop(CupertinoIcons.add, shown: true),
          ),
        ),
      ],
    ),
  ),
);
```

The whole demo: [`blending/expand.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blending/expand.dart).

The three drops stay in the tree while they are under the button. If a shape grows or shrinks instead, lay it
out at its full size and draw it smaller with a [live frame](renderer/live). The group sizes its lens by the
smallest box its shapes are laid out in, so one laid out tiny would flatten the bend of all the others. Where the
box isn't the size the shape ends at, say it in `LiquidGlassShapeFrame.restingSize`.

## What a group shares

- **The layer's glass.** Settings belong to the layer. To blend regular with regular and clear with
  clear in one row, nest the layers as [Layers and shapes](renderer/layers) shows.
- **One lens.** The smallest shape sizes the bevel for all, the way iOS 27 does it. A shape that fades
  out by `LiquidGlassVisibility` counts for as much of it as is still visible.
- **Tints stay their own.** Where two tinted shapes meet, the colors cross over. See
  [Tint and color](renderer/color).

A shape joins the nearest group above it. Groups inside groups are therefore separate, and shapes of
the same layer outside the group don't blend with it. A group in the child of another `LiquidGlass`
draws on a layer of its own, on top of that glass.

## The limit of 16

A blend group takes any number of shapes, and each spot of the screen is drawn from the nearest 16 of
them. In a trail, a wreath or a grid the shapes farther off than that have no part in the outline, so
such glass is whole at any length. A heap is not: where more than 16 shapes lie on one spot the ones
farthest from it are left out, and a debug build prints a warning, once per layer. It prints it as well
where many shapes lie within `blend` of one another and leaving some out may not show.

Rows of buttons never get near this. Give a heap of particles more layers, split where a missing bridge
is least visible: glass on different layers does not blend.

## What moving a shape costs

Moving one shape against the others draws the outline of the group again, in that frame. Moving the
whole group, as a scroll does, only moves the finished outline. So keep a group to the shapes that
meet, and put glass that never touches it outside.

## Paint the joined body yourself

A widget that draws a plain fill in place of glass can join its bodies the same way.
`LiquidGlassFusion.of`, from `rendering.dart`, takes the shapes where they lie and gives back each body
that some of them run together into: which shapes it is of, its outline and, for each color you hand it,
the part of the body that is in it. A shape that stands clear of the others is in none of them.

```dart
import 'package:liquid_glass_renderer/rendering.dart';

class JoinedDots extends CustomPainter {
  const JoinedDots(this.left);

  final double left;

  @override
  void paint(Canvas canvas, Size size) {
    const dot = LiquidOval();
    final bodies = LiquidGlassFusion.of([
      LiquidGlassPlacedShape(
        dot,
        size: const Size.square(60),
        transform: Matrix4.identity(),
      ),
      LiquidGlassPlacedShape(
        dot,
        size: const Size.square(60),
        transform: Matrix4.translationValues(left, 0, 0),
      ),
    ], blend: 32);
    for (final body in bodies) {
      canvas
        ..save()
        ..clipPath(body.outline);
      body.paintColors(canvas, const [Color(0xFF2F6FED), Color(0xFFED8A2F)]);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(JoinedDots oldDelegate) => oldDelegate.left != left;
}
```

The two colors cross over in the neck as two tints do. Finding the bodies takes little time and tracing
an outline up to about a millisecond in a debug build, so keep a fusion for as long as its shapes only move together.

## Reference

### `LiquidGlassBlendGroup`

Parameters of `LiquidGlassBlendGroup`:

- `child`: `Widget`, required. The child widget containing liquid glass shapes.
- `blend`: `double`, by default `20`. How far apart, in logical pixels, two shapes of the group start to blend, as the spacing of a UIKit glass container does: edges facing each other closer than `blend` bulge toward each other, and closer than half of it they join; edges that run side by side stay straight.

### `LiquidGlassPlacedShape`

Parameters of `LiquidGlassPlacedShape`:

- `shape`: `LiquidShape`, required. The shape.
- `size`: `Size`, required. The size it fills.
- `transform`: `Matrix4`, required. Where it lies.

- LiquidGlassBlendGroup: A widget that groups multiple liquid glass shapes for blending.
- LiquidGlassFusion: The body several shapes run together into, as glass of a `LiquidGlassBlendGroup` draws them: its outline, and how much of it is each shape's.
- LiquidGlassPlacedShape: A `shape` at `size`, its top left corner at the origin of coordinates that `transform` takes to those of the shapes around it.
