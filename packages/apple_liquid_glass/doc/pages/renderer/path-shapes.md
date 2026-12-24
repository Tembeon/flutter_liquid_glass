---
title: A shape from a path
names: LiquidPathShape
---

# A shape from a path

Glass in the shape of a speech bubble, a star or a logo, as easily as glass in the shape of a circle, and glass that turns from one outline into another.

*Recording: A speech bubble of glass says On my way over dunes. A tap turns it into a red glass heart, its outline running from one to the other, and another tap turns it back.*

```dart
Path _bubble(Size size) {
  final bottom = size.height - 18;
  return Path()
    ..addRRect(
      RRect.fromLTRBR(0, 0, size.width, bottom, const Radius.circular(32)),
    )
    ..moveTo(84, bottom - 8)
    ..quadraticBezierTo(60, bottom + 14, 30, size.height)
    ..quadraticBezierTo(46, bottom + 2, 40, bottom - 8)
    ..close();
}

Path _heart(Size size) {
  final Size(width: w, height: h) = size;
  return Path()
    ..moveTo(w / 2, h)
    ..cubicTo(w * 0.1, h * 0.72, w * 0.16, 0, w * 0.36, 0)
    ..cubicTo(w * 0.44, 0, w * 0.49, h * 0.08, w / 2, h * 0.2)
    ..cubicTo(w * 0.51, h * 0.08, w * 0.56, 0, w * 0.64, 0)
    ..cubicTo(w * 0.84, 0, w * 0.9, h * 0.72, w / 2, h)
    ..close();
}

class const Message({super.key}) extends StatefulWidget {
  @override
  State<Message> createState() => _MessageState();
}

class _MessageState() extends State<Message> {
  static const _said = LiquidPathShape(_bubble);
  static const _loved = LiquidPathShape(_heart);

  var _isLoved = false;

  @override
  Widget build(BuildContext context) => LiquidGlassLayer(
    child: TweenAnimationBuilder(
      tween: Tween<double>(end: _isLoved ? 1 : 0),
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeInOutCubic,
      builder: (context, love, child) => LiquidGlass(
        shape: ShapeBorder.lerp(_said, _loved, love)! as LiquidShape,
        tint: const Color(0xFFFF2D55).withValues(alpha: love * 0.8),
        child: child!,
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _isLoved = !_isLoved),
        child: const SizedBox(
          width: 280,
          height: 170,
          child: Align(
            alignment: Alignment(0, -0.2),
            child: Text(
              'On my way!',
              style: TextStyle(
                color: Color(0xFFFFFFFF),
                fontSize: 26,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
```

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

A path shape never fuses. In a `LiquidGlassBlendGroup` it draws by itself, and debug builds say so.
Where it overlaps other glass of its layer, the two make one body with a hard join. To fuse outlines
softly, draw the fused outline as one path.

## Know what it costs

The outline is measured once for each size, about 3 ms in a debug build for a bubble of 300 by 200.
Glass with the same function and size shares the result. Moving, turning or scaling the glass
measures nothing.

A morph measures every frame, and so does a size that animates: about 2.6 ms a frame at 160 by 90
and 5 at 300 by 200, again in a debug build. Keep such glass small, or change its size by a scale. Details finer than about two pixels are rounded off in the glass, a little more on glass
larger than 200 by 200.

For full control, such as a thickness of your own or an outline you know as a formula, hand the layer
a [field](renderer/outlines) instead.

## Reference

### LiquidPathShape

- `pathOf`: `Path Function(Size size)`. The outline in a box of a given size whose top left lies at the origin, closed: an open contour is filled as if closed.
- `side`: `BorderSide`, by default `BorderSide.none`. The border outline's color and weight.

- `pathOf`: `Path Function(Size size)`. The outline in a box of a given size whose top left lies at the origin, closed: an open contour is filled as if closed.

- LiquidPathShape: A shape whose outline is any path: a speech bubble with its tail, a star, a logo.
