---
name: liquid-glass-renderer-performance
description: >-
  Use when a screen with liquid_glass_renderer glass or
  LiquidGlassBackdropFilter drops frames or costs too much GPU time, when
  deciding whether to install the frame composer, or when reading
  LiquidGlassFrameReport: what glass costs, how the composer draws it from
  copies, and how to find the glass that reads the backdrop.
---

# The cost of liquid_glass_renderer glass

## What costs

- The unit of cost is the backdrop read, not the glass widget. Out of the
  box every glass layer and every `LiquidGlassBackdropFilter` reads its
  backdrop as Flutter's `BackdropFilter` does, and one backdrop read makes
  Impeller render the whole frame offscreen and split it at every read.
- A layer's cost grows with the area its glass covers. Each shadow adds its
  own cost. Fake glass pays the same read and blur as full glass.
- Moving one shape of a `LiquidGlassBlendGroup` against the others redraws
  the group's geometry; the group moving as one only moves it.

## Rules

- Install the composer once, before `runApp` and before
  `precacheLiquidGlass()`, unless the app has a reason not to. Glass and
  backdrop filters then draw from copies of the layers under them, glass
  that lies together shares one copy, and a copy is held while what it
  shows rests. `apple_liquid_glass` installs it itself.
- Put sibling shapes in one layer and keep layers no larger than their
  glass.
- Don't animate a blend group's shapes apart every frame when a plain layer
  would do.
- Keep shadows few and small.
- Don't hand-tune small blurs for speed: very small blurs can cost more than
  moderate ones. The iOS 27 kinds already pick their blur per device.
- For low power, draw an opaque surface instead of glass: no backdrop read
  at all.
- Glass reads the backdrop itself, even with the composer, over a platform
  view, over a `BackdropFilter`, over a layer type the composer does not
  know, and where its layer is rotated, skewed or scaled in a way a copy
  does not follow. Replace a `BackdropFilter` under glass with a
  `LiquidGlassBackdropFilter`. Teach the composer a custom layer type with
  `LiquidGlassUnderlay.registerLayer`.
- Judge cost on a physical device in profile mode, not in a debug build or
  on the host.

## Finding what a frame's glass took

`package:liquid_glass_renderer/composer.dart` reports every frame:

- `LiquidGlassFrameReports.addListener` hears each `LiquidGlassFrameReport`:
  its `passes`, its `reads` (each a `LiquidGlassReadReport` with its
  `source`, `footprint`, `passes` and, for a read that took the backdrop,
  its `backdropCause`), and its `work` by `LiquidGlassPassKind`.
- `debugPrintLiquidGlassFrameReports = true` prints them.
- `debugWarnLiquidGlassBackdropReads` (on by default in debug builds) names
  glass that keeps reading the backdrop for a cause the app controls, once.

## Examples

Install the composer:

```dart
import 'package:liquid_glass_renderer/composer.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  installLiquidGlassComposer();
  await precacheLiquidGlass();
  runApp(const SizedBox());
}
```

Log the reads that took the backdrop, and why:

```dart
import 'package:liquid_glass_renderer/composer.dart';

void logBackdropReads() {
  LiquidGlassFrameReports.addListener((report) {
    for (final read in report.reads) {
      if (read.backdropCause case final cause?) {
        debugPrint('frame ${report.frame}: ${read.footprint} read the '
            'backdrop ($cause)');
      }
    }
  });
}
```
