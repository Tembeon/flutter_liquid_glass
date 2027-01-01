---
title: Flat and fake glass
words: web glass
---

# Flat and fake glass

A blurred, tinted card with the rim of real glass and no refraction. It stands in for full glass where you ask for it, and flat glass does where you don't.

*Recording: Two clear glass squares slide over two sheets of ruled paper with the words Full and Fake. The left one, full glass, bends the lines and letters at its edge. The right one, fake glass, leaves them straight.*

Full glass on the left, fake glass on the right, both on one frame.

```dart
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

class const LensPair({super.key}) extends StatefulWidget {
  @override
  State<LensPair> createState() => _LensPairState();
}

class _LensPairState() extends State<LensPair> {
  static const _side = 150.0;

  final _frame = ValueNotifier(_at(const Offset(20, 75)));

  static LiquidGlassShapeFrame _at(Offset place) => LiquidGlassShapeFrame(
    shape: const LiquidRoundedSuperellipse(radius: 44),
    rect: place & const Size.square(_side),
  );

  void _drag(DragUpdateDetails drag) =>
      _frame.value = _at(_frame.value.rect!.topLeft + drag.delta);

  @override
  void dispose() {
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onPanUpdate: _drag,
    child: Row(
      children: [
        Expanded(
          child: Paper(
            'Full',
            glass: ClearGlass(_frame),
          ),
        ),
        Expanded(
          child: Paper(
            'Fake',
            glass: LiquidGlassTheme.merge(
              fallback: LiquidGlassFallback.always,
              standIn: LiquidGlassStandIn.fake,
              child: ClearGlass(_frame),
            ),
          ),
        ),
      ],
    ),
  );
}

class const ClearGlass(
  final ValueNotifier<LiquidGlassShapeFrame> frame, {
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => LiquidGlassLayer(
    settings: const LiquidGlassSettings.ios27Clear(),
    child: LiquidGlass.live(frame: frame, child: const SizedBox.expand()),
  );
}

class const Paper(
  final String word, {
  super.key,
  required final Widget glass,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ClipRect(
    child: CustomPaint(
      painter: const _Lines(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: Text(
              word,
              style: const TextStyle(
                fontSize: 150,
                height: 1,
                fontWeight: FontWeight.w800,
                color: Color(0xFF15503C),
              ),
            ),
          ),
          glass,
        ],
      ),
    ),
  );
}

class const _Lines() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xFFFBF8EF), BlendMode.src);
    final rule = Paint()
      ..color = const Color(0xFF7FA7D9)
      ..strokeWidth = 2;
    for (var y = 15.0; y < size.height; y += 30) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rule);
    }
    canvas.drawLine(
      const Offset(46, 0),
      Offset(46, size.height),
      Paint()
        ..color = const Color(0xFFE4574F)
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_Lines oldDelegate) => false;
}
```

Not every device draws full glass, and some draw it slowly. Two simpler kinds stand in for it: flat glass,
which a layer takes by itself, and fake glass, which it takes only when your app asks. Both are the same
`LiquidGlassLayer` with the same shapes, settings and child.

## Where full glass doesn't draw

It can't on Skia, on the web, and in an app without Flutter GPU. It also needs a frame or two to load its
shaders, unless you [load them first](renderer/overview). Beyond that the theme decides:

Values of `LiquidGlassFallback`:

- `whereWeak`: The stand-in also on GPUs that draw full glass slowly: OpenGL ES on Android and Apple GPUs before the A13 (`LiquidGlassDeviceClass`). The default.
- `whereUnavailable`: Full glass wherever it draws, slow GPUs included: an app that wants the whole effect on every device that can show it.
- `always`: The stand-in everywhere: an app's choice, such as flat glass for low power.

The default leaves out the two kinds of GPU that draw full glass slowly. The iOS Simulator passes for
one of them, an Apple GPU before the A13, so glass in it is flat. To show the full effect there and on
those phones too:

```dart
LiquidGlassTheme.merge(
  fallback: LiquidGlassFallback.whereUnavailable,
  child: app,
)
```

To do without full glass on one screen, merge `LiquidGlassFallback.always` above it.

If frames of full glass fail one after another, say through a fault in a phone's driver, layers draw the
stand-in too. They try full glass again after 5 seconds, and wait longer each time it fails.

## What draws in its place

Values of `LiquidGlassStandIn`:

- `flat`: Flat glass: a translucent fill in the color of the glass, a hairline and the shadows. It reads nothing of what lies under it and blurs nothing, so it costs what plain boxes do. The default.
- `fake`: Fake glass: the backdrop blurred and colored under a surface with the light of glass, with no refraction. It looks closer to full glass, and draws where that cannot, but on most devices takes more of the GPU and of the battery than full glass does.

Flat glass is the default because it costs least. It is a translucent fill in the color the glass would have,
its tint included, with a hairline and the shadows. Shapes of a [blend group](renderer/blending) still
flow together. It reads nothing of the page, so what lies under it shows through as it is, and a touch glow
brightens only the fill.

For the look of fake glass, name it beside the policy:

```dart
LiquidGlassTheme.merge(
  standIn: LiquidGlassStandIn.fake,
  child: app,
)
```

## What fake glass keeps

It draws from a backdrop blur and a small surface shader that runs on every Flutter engine, the web included.

| It keeps | It leaves out |
| --- | --- |
| A blur that grows with the glass, the same all over the pane | Refraction: the bend at the edge |
| The color of the face, the tint, the glass slider | The lens: pull, shrink and parted colors |
| The bright rim and the dark edge | The vibrancy of a custom face |
| The neck between two shapes that fuse | The haze |
| Shadows, glows, outlines of your own, and fading with `LiquidGlassVisibility` | A blur that is sharper at the rim |

The lifted lenses lose the most, since bending is what they do. The shapes of a
[blend group](renderer/blending) flow together as they do in full glass, their tints mixed across the
neck. Only the blur doesn't mix: while one of two joined shapes fades, it changes in a line halfway
between them.

## Know which one you have

`precacheLiquidGlass` returns what this device can do, and `liquidGlassSupport` holds the same answer
as a listenable:

```dart
final message = switch (liquidGlassSupport.value) {
  LiquidGlassPendingSupport() => 'still loading',
  LiquidGlassAvailableSupport(:final deviceClass) => 'full, $deviceClass',
  LiquidGlassUnavailableSupport(:final reason) => 'not here: $reason',
};
```

When glass looks flat where you expected it to bend, print this first. A `reason` means the engine or
the app's setup. `deviceClass` other than `LiquidGlassDeviceClass.capable` means the policy above chose
the stand-in. If both look right, some `LiquidGlassTheme` above has another policy, or its
`LiquidGlassThemeData.prefersReducedResourceUsage` is on. `LiquidGlassThemeData.effectiveFallback` is
the policy with that wish taken into account:

```dart
final policy = LiquidGlassTheme.of(context).effectiveFallback;
final full = policy.drawsFullGlass(liquidGlassSupport.value);
```

Use the same two lines when a widget of yours needs refraction to make sense, and draw something else
in its place.

## What each one costs

Fake glass costs more than its name suggests. It reads the page behind it and blurs it, as full glass does.
What it saves is the last shader, the one that bends and shades, and the texture that holds the outlines. A
`LiquidGlassLayer.backdrop` of one color, which spares full glass its read, does nothing for it.

In the bench of `apple_liquid_glass`, on an Android phone with Vulkan, fake glass took more GPU time than full
glass in 35 of 38 steps. On a weaker one without Vulkan, twelve buttons over scrolling text drew 1.15 W with
flat glass, 1.21 W with full glass and 1.69 W with fake glass, each held at 60 frames a second. Each of the
twelve read the page for itself then. Fake glass that blurs alike now shares its reads as full glass does, which
has not been measured on a phone yet.

**Fake glass is a look, not a saving** Ask for it where blurred glass has to be there and full glass can't draw, as on the web. For a slow phone or a
low battery take flat glass.

`flutter test` draws flat glass too, unless you [run it with two flags](renderer/overview#test-it).
How fake glass is painted is on [How fake glass is drawn](inside/fake-glass).
