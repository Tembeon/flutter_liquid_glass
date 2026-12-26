# Liquid Glass Renderer

[![Pub Version](https://img.shields.io/pub/v/liquid_glass_renderer)](https://pub.dev/packages/liquid_glass_renderer)
[![Code Coverage](./coverage.svg)](./test/)
[![lints by lintervention][lintervention_badge]][lintervention_link]

iOS 27-style Liquid Glass for Flutter: glass that bends the page at its edge,
blurs and tints it, catches light on its rim, and melts into the glass beside
it. It is fitted to captures of Apple's own glass and drawn with Flutter's own
rendering, without Apple's private material APIs.

| Light | Dark |
| --- | --- |
| ![Tab bar in light mode](doc/readme/bottom-bar-light.jpg) | ![Tab bar in dark mode](doc/readme/bottom-bar-dark.jpg) |
| ![Toolbar buttons in light mode](doc/readme/controls-light.jpg) | ![Toolbar buttons in dark mode](doc/readme/controls-dark.jpg) |

The package draws glass and nothing else: no buttons, no gestures, no
animations. For ready controls, bars and sheets on this glass, take
`apple_liquid_glass`.

**[Read the documentation](https://tembeon.github.io/flutter_liquid_glass/renderer/overview/)**, or
[try every setting in the glass lab](https://tembeon.github.io/flutter_liquid_glass/renderer/lab/).

> **1.0 beta: the renderer was rewritten.**
>
> 1.0 replaces the whole API of `0.2.x`, and the beta changes much of the
> `1.0.0-dev` releases' API, with no deprecations. `dart fix --apply` makes the
> renames, and [Upgrading](https://tembeon.github.io/flutter_liquid_glass/renderer/upgrading/)
> lists the rest. The API may still change before 1.0, and Flutter GPU, which
> full glass needs, is still in preview. Profile your screens on physical
> devices before you ship.

## Requirements

- The Flutter version `pubspec.yaml` names, or newer.
- Impeller and Flutter GPU for full glass. Impeller is on by default on every
  platform but the web. Flutter GPU is off: pass `--enable-flutter-gpu` to
  `flutter run`, or turn it on in the app:
  - iOS and macOS: `FLTEnableFlutterGPU` in `Info.plist`.
  - Android: the `io.flutter.embedding.android.EnableFlutterGPU` meta-data in
    `AndroidManifest.xml`.
  - Windows: `project.set_enable_flutter_gpu(true)` in
    `windows/runner/main.cpp`, right after the project is made.
  - Linux: `fl_dart_project_set_enable_flutter_gpu(project, TRUE)` in
    `linux/runner/my_application.cc`, right after the project is made. Linux and
    Windows have the switch from Flutter 3.47.1.
- A pub cache the build may write to: the shaders are compiled into the
  package's folder, for the Flutter that builds the app.

Where full glass can't draw, as on the web, on Skia or without Flutter GPU,
layers draw [fake glass](https://tembeon.github.io/flutter_liquid_glass/renderer/fake-glass/) by themselves: blurred, tinted and lit, and
not bent.

| Full glass | Fake glass |
| --- | --- |
| ![Full glass tab bar](doc/readme/bottom-bar-light.jpg) | ![The same tab bar in fake glass](doc/readme/bottom-bar-fake-light.jpg) |
| ![Full glass tab bar in dark mode](doc/readme/bottom-bar-dark.jpg) | ![The same tab bar in fake glass in dark mode](doc/readme/bottom-bar-fake-dark.jpg) |

Until the beta is on pub.dev, `flutter pub add liquid_glass_renderer` brings
`1.0.0-dev.3`, whose API is an older one. Take the beta from Git, in your
`pubspec.yaml`:

```yaml
dependencies:
  liquid_glass_renderer:
    git:
      url: https://github.com/Tembeon/flutter_liquid_glass.git
      ref: main
      path: packages/liquid_glass_renderer
```

## Quick start

Glass shows what is painted under it, so put your content and the glass in a
`Stack`. A `LiquidGlassLayer` is the glass, and each `LiquidGlass` a shape of it:

```dart
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

class GlassPill extends StatelessWidget {
  const GlassPill({super.key});

  @override
  Widget build(BuildContext context) {
    return const Stack(
      children: [
        Positioned.fill(child: MyContent()),
        Center(
          child: LiquidGlassLayer(
            child: LiquidGlass(
              shape: LiquidShape.capsule,
              child: SizedBox(width: 220, height: 56),
            ),
          ),
        ),
      ],
    );
  }
}
```

A layer given no settings draws iOS 27 regular glass, as light or dark as the
platform. Two lines in `main` make it cheaper and ready from the first frame:

```dart
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  installLiquidGlassComposer();
  await precacheLiquidGlass();
  runApp(const MyApp());
}
```

[The composer](https://tembeon.github.io/flutter_liquid_glass/renderer/composer/) has glass read small copies of the page in place of
the screen. On a Pixel 6a the scenes measured took 43 to 70 % less GPU time with
it. Without `precacheLiquidGlass` the first glass on screen is fake for a frame or
two, while its shaders load. It returns
[what the device can draw](https://tembeon.github.io/flutter_liquid_glass/renderer/overview/#ask-what-the-device-can-draw).

## What it does

| | |
| --- | --- |
| [Layers and shapes](https://tembeon.github.io/flutter_liquid_glass/renderer/layers/) | Capsules, rounded rectangles and ovals, on one layer or stacked |
| [Kinds of glass](https://tembeon.github.io/flutter_liquid_glass/renderer/settings/) | iOS 27 regular and clear glass, the lenses it lifts out of a control, or numbers of your own |
| [Blending](https://tembeon.github.io/flutter_liquid_glass/renderer/blending/) | Shapes that reach for each other and join |
| [A shape from a path](https://tembeon.github.io/flutter_liquid_glass/renderer/path-shapes/), [Outlines of any form](https://tembeon.github.io/flutter_liquid_glass/renderer/outlines/) | A bubble, a star, a logo, or an outline you compute |
| [Tint and color](https://tembeon.github.io/flutter_liquid_glass/renderer/color/) | A tint for each shape, and how glass colors the page and lights its rim |
| [Refraction and lenses](https://tembeon.github.io/flutter_liquid_glass/renderer/refraction/) | The bend at the edge, pull, shrink and parted colors |
| [Glow and shadow](https://tembeon.github.io/flutter_liquid_glass/renderer/light/) | Light under a finger, and the shadows glass casts |
| [Following the system](https://tembeon.github.io/flutter_liquid_glass/renderer/theme/) | Dark mode, Increase Contrast, the Liquid Glass slider, Reduce Transparency, and where to draw fake glass |
| [Glass that moves](https://tembeon.github.io/flutter_liquid_glass/renderer/live/) | A new frame without a rebuild, and fading |
| [Backdrop filters](https://tembeon.github.io/flutter_liquid_glass/renderer/backdrop-filters/) | A frost, a color filter or your own shader, from the same copies |
| [Performance](https://tembeon.github.io/flutter_liquid_glass/renderer/performance/), [Frame reports](https://tembeon.github.io/flutter_liquid_glass/renderer/frame-report/) | What glass costs, and which glass on a screen costs it |

| Light | Dark |
| --- | --- |
| ![A button and a toolbar melting together](doc/readme/blend-light.jpg) | ![The same in dark mode](doc/readme/blend-dark.jpg) |
| ![Tinted glass melting together](doc/readme/colors-light.jpg) | ![The same over a night backdrop](doc/readme/colors-dark.jpg) |
| ![A text loupe and a round magnifier over an article](doc/readme/loupe-light.jpg) | ![The same loupes in dark mode](doc/readme/loupe-dark.jpg) |

The loupe is example code to copy,
[`example/lib/loupe/liquid_glass_loupe.dart`](example/lib/loupe/liquid_glass_loupe.dart):
glass never magnifies what it shows, so it draws the text again, larger, under a
layer of glass.

## Limitations

- Not yet battle-tested in production apps. The renderer is tested on iOS,
  Android and macOS. On Windows and Linux the example app of
  `apple_liquid_glass` draws full glass.
- One spot of the screen is drawn from at most 16 shapes, the nearest.
- A layer draws its glass over at most 32,464 device pixels down and across,
  counted from its topmost and leftmost glass, and over less where it holds a
  lot. [When to add a layer](https://tembeon.github.io/flutter_liquid_glass/renderer/layers/#when-to-add-a-layer) has this limit and the
  one of three looks to a layer. Debug builds say when you pass either.
- The child of a glass is painted on top of it, never refracted by it.
- Without the composer, glass leaves out the wide soft color of its
  surroundings, and glass under a fade that paints more than that glass has
  nothing to read. [Glass that moves](https://tembeon.github.io/flutter_liquid_glass/renderer/live/#let-glass-appear) tells how to fade it.
- In a Linux virtual machine under Parallels Desktop, whose OpenGL is virgl
  (the Mac's GPU, passed through), some glass draws only in a few
  rectangles and shows nothing elsewhere: after a pass into a texture of
  another height, that GL tells a shader its pixel's row as if the texture
  still had the old height. Mesa's llvmpipe and zink and Windows' ANGLE draw
  it right. Start the app with `LIBGL_ALWAYS_SOFTWARE=1` to draw with
  llvmpipe there. Glass on a Linux machine with a GPU of its own has not
  been tried yet.

## Example

```sh
cd packages/liquid_glass_renderer/example
flutter run -t lib/playground_main.dart --enable-impeller --enable-flutter-gpu
```

`lib/main.dart` is a short program to copy. The playground, started above, shows
every setting over several backdrops, and **Copy as Dart** gives what you tuned as
code. The [performance audit](example/tool/results/performance-audit.md) has
measurements, and the
[Android GPU power harness](example/tool/README.md#android-pixel-10) measures your
own screens.

## Agent skills

The package ships skills for AI coding agents: drawing glass
(`liquid-glass-renderer-glass`), finding what it costs
(`liquid-glass-renderer-performance`) and upgrading from the `1.0.0-dev` releases
(`liquid-glass-renderer-upgrade`). Install them from your app's root, with the
name of your agent (`claude`, `cursor`, `codex`, `copilot`, `cline`, `opencode`,
`antigravity` or `generic`):

```sh
dart run skills@ get --agent claude --all
```

Run it again after an upgrade. `dart run skills@ prune` removes the skills of
packages you no longer depend on.

[lintervention_link]: https://github.com/whynotmake-it/lintervention
[lintervention_badge]: https://img.shields.io/badge/lints_by-lintervention-3A5A40
