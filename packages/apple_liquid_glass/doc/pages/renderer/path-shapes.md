---
title: A shape from a path
---

# A shape from a path

Glass in the shape of a speech bubble, a star or a logo, as easily as glass in the shape of a circle, and glass that turns from one outline into another.

*Recording: A speech bubble of glass says On my way over dunes. A tap turns it into a red glass heart, its outline running from one to the other, and another tap turns it back.*

`LiquidPathShape` is a `LiquidShape` like the others. Give it a function from a size to a path, and
the glass, its shadow and glow, and the clip and hit test of its child follow that path.

## Draw the path

```dart
Path ticket(Size size) => Path()
  ..fillType = PathFillType.evenOdd
  ..addRRect(
    RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)),
  )
  ..addOval(Rect.fromCircle(center: Offset(26, size.height / 2), radius: 9));

const pass = LiquidGlass(
  shape: LiquidPathShape(ticket),
  child: SizedBox(width: 220, height: 80),
);
```

- **Measure from the size you are given.** The function is asked again when the box changes.
- **The fill decides what is inside**, as when you fill the path on a canvas. With
  `PathFillType.evenOdd` an inner contour is a hole. In the default fill, contours that overlap make
  one body if they run the same way around. A tail drawn the other way cuts a gap where it meets its
  bubble.
- **Keep the function outside `build`.** Two shapes are equal when their functions are, and a
  top-level or static function equals itself. A closure made in `build` is new each time, and the
  glass measures its outline all over again.
- **A border of Flutter's is a path too.** For a star, return
  `const StarBorder().getOuterPath(Offset.zero & size)`.

A path may reach outside its box, like a tail that hangs below a message. That part is glass too, but
touches reach the child only inside the box.

## Turn one outline into another

`ShapeBorder.lerp` takes a path shape and any other `LiquidShape`, as the demo above does. The two
outlines are matched point by point, corners included. A contour the other one lacks, such as a
hole, shrinks to a point. A morph can start from another one that was stopped halfway.

To animate without a rebuild, write the shape into the frames of a
[`LiquidGlass.live`](renderer/live).

## Put several on one layer

A layer draws any number of path shapes beside its other shapes, from one read of the page. Eight
bubbles take the same passes over the same pixels as eight rounded rectangles.

Where two of them overlap they make one body with a crease at the join. To have them reach for each
other instead, put them in a [blend group](renderer/blending).

## Let them run into each other

In a `LiquidGlassBlendGroup` a path shape fuses with every other shape, another path or one of the
built-in ones, by the same law: the same reach, the same neck, the colors crossing over in it.

*Recording: A finger drags a gem of glass with cut corners towards a glass star. A bridge grows between the two, they melt into one body, and part again as the gem goes back.*

It keeps fusing while its outline changes, as in a morph, and a shape may turn into a path or back
in the middle of it.

Fake glass fuses nothing, paths included. There the shapes overlap as separate bodies.

## Know what it costs

The outline is measured once for each size, in about 2 ms of a debug build for a bubble of 300 by 200.
Glass with the same function and size shares the result. Moving, turning or scaling the glass
measures nothing, and neither does dragging two path shapes together. A `blend` above 20 measures a
little more ground around the outline, once.

A morph measures every frame, and so does a size that animates: about 1 ms a frame at 160 by 90, 2 at
300 by 200 and 3 to 4 at 1000 by 700, again in a debug build. So let one such shape change at a
time. Where several change at once, or a large one opens beside much else, animate `scaleX` and
`scaleY` of a [live frame](renderer/live) and take the new size when it rests. Details finer than about
two pixels are rounded off in the glass, a little more on glass larger than 200 by 200.

For full control, such as a thickness of your own or an outline you know as a formula, hand the layer
a [field](renderer/outlines) instead.

## Reference

### LiquidPathShape
