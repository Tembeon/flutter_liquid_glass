---
title: Outlines of any form
---

# Outlines of any form

Glass in the shape of any path, with holes and corners, and outlines you compute yourself for glass that changes form every frame.

*Recording: A finger drags a map pin of glass, a drop with a round hole in it, over a photo of a city.*

A `LiquidGlassField` describes one body of glass of any outline: for every point near it, how far the
edge is and which way it faces. Give it to `LiquidGlassLayer.field`, and the layer draws that body in
place of the outlines of its shapes.

If all you need is glass in the shape of a path, give a `LiquidGlass` a
[`LiquidPathShape`](renderer/path-shapes): it computes the field, clips the child and shares its
layer with other shapes. Use a field for a thickness of your own, for an outline you know as a
formula, or for one body made of several shapes' tints.

## Draw a path

`LiquidGlassField.fromPath` computes the field of any `Path`:

*Recording: A star, a jagged seal, a ring and a heart of glass over a rocky coast.*

- **Contours.** The fill type of the path decides what is inside. With `PathFillType.evenOdd` a
  second contour is a hole. Contours that overlap in the default fill make one body, with no edge
  where they cross.
- **Open contours** are closed, as when you fill them.
- **A path that encloses nothing**, such as an empty one or a single line, throws an `ArgumentError`.

The path is in the coordinates of the layer. Start it at the layer's top left corner and let the
widgets around the layer place it.

## Give the body a shape

The layer still needs a `LiquidGlass`. It takes no part in the outline, but gives the body its tint
and the box it is drawn in, which has to contain the body. A plain rectangle does:

```dart
const LiquidGlass(
  shape: LiquidRoundedRectangle(radius: 0),
  child: SizedBox.square(dimension: 180),
)
```

The child is clipped to this rectangle and not to the path. Clip content that reaches the edge with
a `ClipPath` of your own.

Several shapes under one field color their parts of the body, at most 16 of them. Fake glass gives the
whole body the tint of the first. The first that
casts a shadow casts the shadow of the whole body. A layer draws one field, so a second body takes a
second layer.

## Set the thickness

The bend of glass depends on how thick the body is across. `fromPath` measures the largest circle
that fits inside and takes its diameter, everywhere in the body. `thickness` sets another one:

*Recording: Four glass flowers over ruled paper. The thicker the glass, the wider the band along its edge that bends the lines.*

The same flower with four thicknesses. Left null, it is the diameter of the largest circle inside, here about 100.

Lower it for a body that is thick in one place and thin in most, such as a speech bubble with a tail.

## Compute it once

`fromPath` takes about 2 ms in a debug build for a rounded body of 300 by 200, and the first field of
an app about 20. Keep the result in a `static final` or in your `State`, and compute it again only
when the path changes.

`step` is the distance between two samples, 2 pixels by default. A larger step costs less and rounds
sharp corners more. Moving the layer costs nothing here, since the field moves with it.

## Change the outline every frame

For glass that changes form as it moves, fill the field yourself. If you can write down the distance
to your edge, a coarse grid is enough, because the shader interpolates between the samples:

*Recording: A blob of glass over flowers turns slowly, its three bulges running around its edge.*

Each node of the grid holds four numbers in `samples`:

1. the distance to the edge in logical pixels, negative inside;
2. how fast that distance grows along x,
3. and along y;
4. half the thickness of the body there.

Keep to these rules:

- The grid covers the body with a margin of at least two nodes on every side.
- `edge` is the same outline as a `Path`. The layer casts the shadow and clips fake glass by it.
- A field is compared by the identity of its `samples` and `edge`. Make a new list for a new outline,
  and don't write into one the layer already has.
- Leave the two slopes as they are and don't scale them to a length of 1. Where they are shorter, as
  in the neck between two joined drops, the glass bends less, as it should.
- Corners of the built-in shapes turn their light on a slightly larger radius than their outline has.
  If you fuse rounded boxes into a field, scale the radius behind your slopes by
  `LiquidGlassField.opticalCornerScale` to match them.

Hand the field over in a `LiquidGlassLayerFrame`, as the demo does, and no widget rebuilds.

The layer casts the shadows of its glass. A body you paint yourself casts the same ones through a
[`LiquidGlassSilhouette`](renderer/light#cast-the-same-shadow-without-glass).

## Follow a body that moves

A live shape can be drawn away from the box it was laid out in: moved by the `rect` of its frame, and
stretched by its scales. `LiquidGlassShapeFrame.bodyIn` returns the `LiquidGlassBody` for a box size,
so that what you paint over the glass lands on it:

*Recording: A finger stretches a glass capsule sideways. A blue outline follows its edge.*

- `drawnRect` is where the glass is seen, scale included. `rect` is the same before the scale.
- `toBox` is the transform from the body's own coordinates to the box, for painting that should stretch
  with the glass, or null where they are the same. `bounds` is the body in those coordinates.
- `childToBox` is the transform its child is drawn with. The child keeps the size of the box and stays
  centered on the body, `childOffset` from its corner.

You can also make a `LiquidGlassBody` yourself, to lay something out as if glass were there.

## Reference

### LiquidGlassField.fromPath

### LiquidGlassField

### LiquidGlassBody
