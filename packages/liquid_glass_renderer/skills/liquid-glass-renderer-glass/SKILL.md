---
name: liquid-glass-renderer-glass
description: >-
  Use for drawing glass in a Flutter app or a widget library with
  liquid_glass_renderer itself, without the widgets of apple_liquid_glass: a
  glass panel, capsule or lens over content, shapes that melt into each other,
  glass that moves, glows or has a form of its own, tint, blur, refraction.
  Use it too when such glass looks flat or like a plain blur, or changes right
  after the launch. Covers LiquidGlassLayer, LiquidGlass, LiquidGlass.live,
  LiquidGlassBlendGroup, LiquidGlassSettings, LiquidGlassTheme and
  precacheLiquidGlass.
---

# Glass with liquid_glass_renderer

The renderer draws glass and never animates it. Motion belongs to the app or to
a widget library on top, such as `apple_liquid_glass`.

## Look it up before you write it

The API is newer than what you were trained on, and the old one of
`1.0.0-dev.2` had other names. Fetch the page of what you need. Each holds
programs that compile, as Markdown:
`https://tembeon.github.io/flutter_liquid_glass/<page>/index.md`

| For | Page |
| --- | --- |
| a layer, its shapes, what refracts what | `renderer/layers` |
| the kinds of glass, glass of your own numbers | `renderer/settings` |
| shapes that melt into each other | `renderer/blending` |
| glass that moves every frame | `renderer/live` |
| a glow under a finger, shadows | `renderer/light` |
| tint and color, bending | `renderer/color`, `renderer/refraction` |
| any path as an outline | `renderer/path-shapes`, `renderer/outlines` |
| dark mode, contrast, Reduce Transparency | `renderer/theme` |
| what draws where full glass can't | `renderer/fake-glass` |
| frost without glass | `renderer/backdrop-filters` |

In an app that has `apple_liquid_glass`, the same pages are installed:
`dart run apple_liquid_glass:docs show renderer/layers`, and
`... api LiquidGlass` for a class. Offline and without it, read the `///`
comments in the package's `lib/src/widgets/` and `lib/src/painting/`.

## Setup

- Full glass needs Impeller and Flutter GPU. Turn Flutter GPU on in the app,
  as `flutter run --enable-flutter-gpu` does for one run:
  - iOS and macOS: `<key>FLTEnableFlutterGPU</key><true/>` in
    `Runner/Info.plist`.
  - Android: a `meta-data` named
    `io.flutter.embedding.android.EnableFlutterGPU` with value `true` inside
    `<application>` of `AndroidManifest.xml`.
  - Windows: `project.set_enable_flutter_gpu(true);` in
    `windows/runner/main.cpp`.
  - Linux: `fl_dart_project_set_enable_flutter_gpu(project, TRUE);` in
    `linux/runner/my_application.cc`.
- Without Flutter GPU, on Skia or on the web, every layer draws flat glass, a
  plain fill, and nothing throws. When glass looks flat, check what
  `precacheLiquidGlass()` returns.
- Call `installLiquidGlassComposer()`, from `composer.dart`, before anything else
  of the package. Without it one glass, however small, takes the whole frame
  offscreen (see the `liquid-glass-renderer-performance` skill).
- To draw full glass from the first frame, call `await precacheLiquidGlass()`
  before `runApp`. `warmUp: true` also creates the GPU pipelines in one
  offscreen frame per launch.

## Rules

- Glass shows what is painted behind it. Put the content and the glass in a
  `Stack`, the content first.
- A glass's `child` paints on top of the glass, clipped to the shape, and is
  never refracted. Content that should show through the glass goes under it.
- A layer is one glass. Its `settings` are the whole glass. A shape picks only
  its outline and its `tint`. Glass of another kind, such as clear next to
  regular, goes on a layer of its own.
- Put sibling shapes in one layer, which pays its per-layer work once. Keep
  layers no larger than their glass.
- The iOS 27 kinds (`LiquidGlassSettings.ios27Regular()`, `ios27Clear()` and
  the lifted lenses) take no numbers. For your own refraction, blur or
  shadows, use `LiquidGlassSettings.custom(colorModel: ...)`.
- The nearest `LiquidGlassTheme` above the layer gives the appearance, Increase
  Contrast, the Liquid Glass slider, Reduce Transparency, Reduce Motion and the
  fake-glass policy. Without a theme, the appearance, contrast and Reduce Motion
  follow `MediaQuery`. Flutter reports neither the slider nor Reduce
  Transparency, so pass them once, above the glass, with
  `LiquidGlassTheme.merge(sliderPosition: ..., reduceTransparency: ...)`.
- A theme between a layer and its shape does nothing. Dark glass beside light
  glass goes on a layer of its own, under its own theme.
- The shapes are `LiquidRoundedSuperellipse` (also `.capsule`, `.vertical` with
  a top and a bottom radius, and `.only` with a radius for each corner),
  `LiquidOval`, `LiquidRoundedRectangle` and `LiquidPathShape`.
- Any other closed outline is a `LiquidPathShape(pathOf)`, `pathOf` a top-level
  or static function from a `Size` to a `Path`: glass, shadow, clip and hit test
  follow it. It fuses in a blend group as the others do. A closure made in
  `build` measures the outline again on each build. `renderer/path-shapes` has
  the whole pattern.
- One body in place of a layer's shapes is a field: `LiquidGlassLayer(field:
  LiquidGlassField.fromPath(path))` over one `LiquidGlass`, on a layer of its
  own. Compute it when the path changes and keep it in a `State`. In `build` it
  costs milliseconds every time. `renderer/outlines` has the whole pattern.
- Shapes blend only inside a `LiquidGlassBlendGroup`, and every `LiquidGlass`
  inside one blends. A group has any number of shapes; where more than 16 are
  heaped on one spot, that spot is drawn from the nearest 16.
- A layer shades at most three looks exactly. A look is a size between 64 and
  160 points with a grey or a colored tint. Glass past three draws with the
  nearest look, and debug builds say so. Give such glass a layer of its own.
- Glass that moves every frame is `LiquidGlass.live(frame: ...)` on a
  `ValueListenable<LiquidGlassShapeFrame>`: lay it out in the box it moves in,
  and write the place into the frame's `rect`. No widget is built. Glass is no
  target for a touch, so put a detector around it with
  `HitTestBehavior.opaque`.
- A touch glow is the frame's `glow`, a `LiquidGlassGlow` in the shape's own
  space, from its top left corner.
- Where full glass does not draw, flat glass does: a tinted fill, a hairline and
  the shadows, which read nothing. The theme's `fallback` says where. The default,
  `LiquidGlassFallback.whereWeak`, counts GPUs that draw full glass slowly, the
  iOS Simulator among them. Pass `whereUnavailable` to keep full glass there, or
  `always` for flat glass everywhere.
- `standIn: LiquidGlassStandIn.fake` in the theme draws fake glass there
  instead, blurred and lit without refraction. It saves nothing: it pays for the
  same read and blur and usually costs more than full glass. Set it only when the
  app has to show a blur where full glass cannot draw, as on the web.
- Frost a panel with `LiquidGlassBackdropFilter`, not Flutter's
  `BackdropFilter`. It draws from a copy too when the composer is installed.
- In a shader of your own (`LiquidGlassFilterEffect.shader`), do math in
  pixels at `highp`. On some mobile GPUs `mediump` is a 16-bit float with a
  largest value of 65504. A distance of more than about 256 pixels, squared,
  overflows there, and `flutter test` never shows it.
- In an app on `apple_liquid_glass`, build glass from that package's widgets
  and `GlassSurface`, which follow the renderer the app picks. A
  `LiquidGlassLayer` does not.

## Testing glass

- Run tests that draw glass with
  `flutter test --enable-impeller --enable-flutter-gpu`. Without the flags
  every layer draws flat glass, and nothing fails until a golden differs.
- A golden of glass differs between machines. Render and compare it on one OS
  version and GPU, such as one CI image.
- `flutter test` draws with the software backend of flutter_tester, not with a
  device's GPU. Look at glass on a device of each backend the app ships: Metal
  on Apple platforms, Vulkan or OpenGL ES on Android.

## Examples

A glass pill over content. Every sample here imports Flutter's widgets and the
main library:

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

Two shapes that blend into one, on clear glass in the dark appearance:

```dart
Widget clearToolbar() => LiquidGlassTheme.merge(
  brightness: Brightness.dark,
  child: const LiquidGlassLayer(
    settings: LiquidGlassSettings.ios27Clear(),
    child: LiquidGlassBlendGroup(
      blend: 24,
      child: Row(
        mainAxisSize: MainAxisSize.min,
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
      behavior: HitTestBehavior.opaque,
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
    debugPrint('Flat glass: $reason');
  }
  runApp(const SizedBox());
}
```
