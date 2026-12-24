---
title: Outlines
words: custom shape, ClipPath, border radius, squircle
---

# Outlines

The edge of a piece of glass. Capsules, corners that sit inside other corners, and any path you can draw, for glass that isn't a rounded box.

*Recording: A cloud of clear glass with a temperature on it hangs beside a painted sun. A finger pulls it across the sun, which bends at the cloud's edge, and the temperature falls. Let go, it drifts back.*

That cloud is a rounded rectangle and two circles in one `Path`. Where contours overlap they make a
single body, so no rim runs across the middle, and the light and the bend follow the outer edge.

Glass takes its edge from one of two places: a `shape` for everything round-cornered, or an
`outline` for everything else.

## Start with a shape

*Recording: Five pieces of glass over a rocky coast: a capsule, a rounded box, one with wide top corners and tight bottom ones, one with circular corners and an oval.*

`LiquidShape.capsule` is the default and what buttons and bars wear. The corners of a
superellipse run into the sides without a visible start, which is the iOS corner.
`LiquidRoundedRectangle` has plain circular ones. A radius larger than the box allows is cut down to
half its short side.

A shape costs the renderer the least, fuses with its neighbors and changes size every frame if you
like. Use one whenever it will do.

## Fit one corner inside another

*Recording: Two glass trays, each holding a blue tile. On the left the gap between tile and tray is even all the way around. On the right the tile has the tray's own radius, and the gap swells at the corners.*

Two rounded corners look right together when they share a center. Take the radius of the outer one
and subtract the padding between them. The right tray above repeats the outer radius instead, and
its gap swells in every corner.

Below zero, stop: a radius of 0 is as sharp as it gets. When the padding is larger than the radius,
a small radius of your own reads better than a square corner.

## Use any border

`GlassSurface.outline` takes a `ShapeBorder`, so everything Flutter can draw as one works,
`StarBorder` and `BeveledRectangleBorder` included:

```dart
const GlassSurface(
  outline: StarBorder(points: 5, pointRounding: 0.4),
  child: SizedBox.square(dimension: 120),
)
```

The child is cut to the outline. Where the border has a `side`, glass ignores it.

`outline` belongs to a surface that holds still and stands alone. For a body that a touch lifts, or
one in a group, make the path a shape.

## Press it, or put it in a group

`LiquidPathShape` turns a path into a `shape`, so it goes wherever a capsule does: a surface, a
button, an island. The press lifts and stretches it, and the glow, the shadow and the focus ring
follow its edge:

```dart
class const Favorite({required final VoidCallback onPressed, super.key})
    extends StatelessWidget {
  static Path _star(Size size) => const StarBorder(
    points: 5,
    pointRounding: 0.4,
  ).getOuterPath(Offset.zero & size);

  @override
  Widget build(BuildContext context) => GlassButton(
    onPressed: onPressed,
    semanticLabel: 'Favorite',
    style: const GlassButtonStyle(
      shape: LiquidPathShape(_star),
      padding: WidgetStatePropertyAll(EdgeInsets.zero),
    ),
    child: const SizedBox.square(dimension: 96),
  );
}
```

An island that changes from a capsule to a path turns through every outline between. In a container
a path fuses with its neighbors as every other shape does: [Brand blossom](gallery/brand-blossom) is
made of seven.
[A shape from a path](renderer/path-shapes) says how to draw one and what it costs.

## Draw your own path

*Recording: A boarding pass of orange glass with two half circles bitten out where the stub joins. A tap tears the stub off: it drops and tilts, still glass. Another tap puts it back.*

`GlassPathBorder` takes a function from a size to a closed path. The pass draws one side of the
perforation, a corner cut inward by a small arc at the top and at the bottom, and the stub is the
same path mirrored. Side by side the arcs meet as half circles.

Three habits keep such a path easy to live with:

- **Measure from the size you are given.** The path is asked for again when the box changes, so one
  function fits every width.
- **Keep the function outside `build`.** Two borders are equal when their functions are, and a
  top-level or static function equals itself. A closure made in `build` is new each time, and the
  glass measures its edge all over again.
- **Leave corners a radius.** Light runs along the edge of glass, and a sharp point breaks it.

A path that crosses itself follows its `fillType`: with `PathFillType.evenOdd` an inner contour is a
hole.

## Move it, or change it

Moving an outlined body costs nothing extra. Put the surface in a `MotionTransition`, as the cloud
and the stub are, and the edge that was measured moves along.

A new edge has to be measured again: for liquid glass the package samples the distance to it across
the whole body. That is fine when a box changes size and too much for every frame of an animation.
If your body changes form as it moves, check whether a `shape` or two fused
[islands](glass/containers) can do it first.

If neither can, hand the edge over yourself. `GlassFrame.outline` takes a `GlassOutline`: a path in
the coordinates of the box, and a function for its `field`, the distances liquid glass is shaded
from. The renderer calls that function once, and only if it needs it. The path is where the body is
drawn, so leave `rect`, `scaleX` and `scaleY` out of such a frame: an assert stops you otherwise.

```dart
GlassOutline outlineOf(Path path) => GlassOutline(
  path,
  field: () => LiquidGlassField.fromPath(path, step: 4),
);

late final frame = MotionSelection(
  () => GlassFrame(outline: outlineOf(petal(bloom.value))),
);
```

`step` is the distance between samples, 2 points unless you say otherwise. A larger one measures
faster and rounds sharp corners more. A path that encloses nothing throws an `ArgumentError`, so keep
a body that shrinks away above zero. Without a `field` the body is drawn as flat glass. [Outlines of any form](renderer/outlines) covers fields in depth.

**An outline stands alone** Inside a `GlassContainer` or a `GlassGroup` a surface with an `outline` is drawn flat, because the
  glass of a group is built out of shapes. Give it a place outside the group, or give it a
  `LiquidPathShape`.

## Accessibility

An `outline` changes what is drawn and leaves the target alone. A finger can land anywhere in the box,
notches and corners included, and a `GlassButton` of any shape takes its whole box too. A bare surface
with a `LiquidPathShape` passes touches to its child inside the path alone, on liquid and fake glass.

## Reference

### GlassPathBorder

### GlassOutline
