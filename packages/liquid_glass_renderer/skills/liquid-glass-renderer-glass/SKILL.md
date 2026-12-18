---
name: liquid-glass-renderer-glass
description: >-
  Use when adding, styling, moving or debugging glass drawn with the
  liquid_glass_renderer package (LiquidGlassLayer, LiquidGlass,
  LiquidGlassBlendGroup, LiquidGlassSettings, LiquidGlassTheme): what full
  glass needs from the app, how layers, shapes and settings fit together,
  when it draws fake glass, and the renderer's limits.
---

# Glass with liquid_glass_renderer

The renderer draws iOS 27-style Liquid Glass with Flutter's own rendering.
It draws; it never animates. Motion belongs to the app or to a widget
library on top, such as `apple_liquid_glass`.

## Setup

- Full glass needs Impeller and Flutter GPU. Turn Flutter GPU on in the
  app, not only on the command line:
  - iOS and macOS: `<key>FLTEnableFlutterGPU</key><true/>` in
    `Runner/Info.plist`.
  - Android: a `meta-data` named
    `io.flutter.embedding.android.EnableFlutterGPU` with value `true` inside
    `<application>` of `AndroidManifest.xml`.
  - Windows: `project.set_enable_flutter_gpu(true);` in
    `windows/runner/main.cpp`.
  - Linux: `fl_dart_project_set_enable_flutter_gpu(project, TRUE);` in
    `linux/runner/my_application.cc`.
- `flutter run --enable-flutter-gpu` tries it without those edits.
- Without Flutter GPU, on Skia and on the web, every layer draws fake glass.
  Nothing throws: check `precacheLiquidGlass()`'s answer when glass looks
  flat.
- Optionally `await precacheLiquidGlass()` before `runApp`, so the first
  frame draws full glass. `warmUp: true` also creates the GPU pipelines
  offscreen, at one offscreen frame a launch.

## Rules

- Glass shows what is painted behind it. Put the content and the glass in a
  `Stack`, the content first.
- A glass's `child` paints on top of the glass, clipped to the shape, and is
  never refracted. Content meant to be seen through glass goes under it.
- Every `LiquidGlass` needs a `LiquidGlassLayer` above it.
- A layer is one glass. Its `settings` are the whole look; a shape picks
  only its outline and its `tint`. Glass of another kind, regular next to
  clear for example, goes on a layer of its own.
- Put sibling shapes in one layer: a layer pays its per-layer work once.
  Keep layers no larger than their glass needs.
- The iOS 27 kinds (`LiquidGlassSettings.ios27Regular()`, `ios27Clear()`,
  the lifted lenses) take no numbers. For refraction, blur or shadows of
  your own use `LiquidGlassSettings.custom(colorModel: ...)`.
- The appearance, Increase Contrast, the Liquid Glass slider, Reduce
  Transparency and the fake-glass policy come from the nearest
  `LiquidGlassTheme`. Without one, the appearance and contrast follow
  `MediaQuery`. Flutter reports neither the slider nor Reduce Transparency:
  pass them with `LiquidGlassTheme.merge`.
- Shapes are `LiquidRoundedSuperellipse` (squircles and capsules,
  `LiquidRoundedSuperellipse.capsule`), `LiquidOval` and
  `LiquidRoundedRectangle`. One corner radius per shape, except a
  superellipse's top and bottom pair (`LiquidRoundedSuperellipse.vertical`).
  Any closed outline: `LiquidGlassLayer(field: LiquidGlassField.fromPath(path))`.
- Shapes melt together only inside a `LiquidGlassBlendGroup`, and every
  `LiquidGlass` inside one blends. At most 16 shapes may blend or sit within
  a few pixels of each other.
- A layer shades at most three looks exactly (a look: a size between 64 and
  160 points with a grey or a colored tint); glass past them draws with the
  nearest one and debug builds say so. Give such glass layers of its own.
- Glass that moves every frame is `LiquidGlass.live(frame: ...)` on a
  `ValueListenable<LiquidGlassShapeFrame>`: each frame reaches the render
  objects without a rebuild. Never rebuild the tree each frame to move
  glass.
- A touch glow is the frame's `glow`, a `LiquidGlassGlow` in the shape's own
  space, from its top left corner.
- Fake glass keeps the blur, tint, face, glint, contour and shadows and
  leaves out refraction and the lens. The theme's `fallback` says where it
  draws: `LiquidGlassFallback.whereWeak` (the default) also on GPUs that
  draw full glass slowly, `whereUnavailable` only where full glass cannot
  draw, `always` everywhere. Fake glass is not cheaper than full glass.
- Frost a panel with `LiquidGlassBackdropFilter`, not Flutter's
  `BackdropFilter`: it shares the glass's copies when the composer is
  installed (see the `liquid-glass-renderer-performance` skill).
- In an app on `apple_liquid_glass`, build glass from that package's
  widgets and `GlassSurface`, which follow the renderer the app picks,
  instead of raw layers.

## Examples

A glass pill over content. Every sample here imports Flutter's widgets and
the main library:

```dart
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

class GlassPill extends StatelessWidget {
  const GlassPill({required this.content, super.key});

  final Widget content;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: content),
        const Center(
          child: LiquidGlassLayer(
            child: LiquidGlass(
              shape: LiquidRoundedSuperellipse(radius: 28),
              child: SizedBox(width: 220, height: 56),
            ),
          ),
        ),
      ],
    );
  }
}
```

Two shapes that melt into one, on clear glass in the dark appearance:

```dart
Widget clearToolbar() => LiquidGlassTheme.merge(
  brightness: Brightness.dark,
  child: const LiquidGlassLayer(
    settings: LiquidGlassSettings.ios27Clear(),
    child: LiquidGlassBlendGroup(
      blend: 24,
      child: Row(
        children: [
          LiquidGlass(
            shape: LiquidOval(),
            child: SizedBox.square(dimension: 56),
          ),
          SizedBox(width: 8),
          LiquidGlass(
            shape: LiquidRoundedSuperellipse(radius: 28),
            child: SizedBox(width: 180, height: 56),
          ),
        ],
      ),
    ),
  ),
);
```

The system state the app reads itself, passed once above the glass:

```dart
Widget withSystemGlass({
  required double sliderPosition,
  required bool reduceTransparency,
  required Widget app,
}) => LiquidGlassTheme.merge(
  sliderPosition: sliderPosition,
  reduceTransparency: reduceTransparency,
  child: app,
);
```

Glass of your own:

```dart
const customGlass = LiquidGlassLayer(
  settings: LiquidGlassSettings.custom(
    colorModel: LiquidGlassColorModel.direct(contourStrength: 0.08),
    refractionHeight: 8,
    refractionAmount: 34.5,
    lens: LiquidGlassLens(dispersion: -0.06),
    blur: 0,
    shadows: [
      LiquidGlassShadow(
        color: Color(0x24000000),
        offset: Offset(0, 6),
        blurRadius: 20,
      ),
    ],
  ),
  child: LiquidGlass(
    shape: LiquidRoundedRectangle(radius: 43),
    child: SizedBox(width: 116, height: 86),
  ),
);
```

A shape that glows where the finger is, with no rebuild per frame:

```dart
class GlowingButton extends StatefulWidget {
  const GlowingButton({super.key});

  @override
  State<GlowingButton> createState() => _GlowingButtonState();
}

class _GlowingButtonState extends State<GlowingButton> {
  static const _shape = LiquidRoundedSuperellipse(radius: 28);

  final _frame = ValueNotifier(const LiquidGlassShapeFrame(shape: _shape));

  void _glowAt(Offset? point) => _frame.value = LiquidGlassShapeFrame(
    shape: _shape,
    glow: point == null
        ? null
        : LiquidGlassGlow(center: point, sigma: 40, gain: 0.3, wash: 0.04),
  );

  @override
  void dispose() {
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LiquidGlassLayer(
    child: GestureDetector(
      onPanDown: (details) => _glowAt(details.localPosition),
      onPanUpdate: (details) => _glowAt(details.localPosition),
      onPanEnd: (_) => _glowAt(null),
      onPanCancel: () => _glowAt(null),
      child: LiquidGlass.live(
        frame: _frame,
        child: const SizedBox(width: 200, height: 56),
      ),
    ),
  );
}
```

Whether full glass draws on this device:

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final support = await precacheLiquidGlass();
  if (support case LiquidGlassUnavailableSupport(:final reason)) {
    debugPrint('Fake glass: $reason');
  }
  runApp(const SizedBox());
}
```
