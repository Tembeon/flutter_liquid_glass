---
title: Upgrading
---

# Upgrading

How to bring an app from 1.0.0-dev.2 or dev.3 to the beta. What dart fix does, what it leaves to you, and what looks different after.

The beta describes glass in another way than the previews did. `dart fix` makes the renames, and the tables
below cover what it can't decide for you.

## In four steps

1. Point `pubspec.yaml` at the beta and run `flutter pub get`. Until `1.0.0-beta.1` is on pub.dev, that means
   [the Git lines](renderer/overview#draw-your-first-glass).
2. Run `dart fix --apply`. It makes the renames.
3. Work through the errors that are left. Each one is below.
4. Look at the app on a device, in light and dark. Some of what changed shows no error.

If you had the renderer through `apple_liquid_glass`, which was nothing but an export of it in `1.0.0-dev.3`,
add `liquid_glass_renderer` to `pubspec.yaml` and import `package:liquid_glass_renderer/liquid_glass_renderer.dart`
before the second step.

`dart fix` makes Flutter's own fixes too. One of them turns the import of `package:flutter/material.dart`
into `package:material_ui/material_ui.dart`, and `package:flutter/cupertino.dart` into `cupertino_ui`. Add
the package with `flutter pub add material_ui`, or put your imports back: glass works with either.

If a coding agent does the work, the package ships a skill for it. Run
`dart run skills@ get --agent claude --all` in the root of your app, with the name of
[your agent](guide/agents).

## What looks different

Regular glass casts the shadow iOS 27 gives it. It used to cast none unless you passed one, and
`LiquidGlassSettings.ios27Regular(castsShadow: false)` still draws it that way.

If you gave regular glass a shadow of your own, you can delete it now.

*Recording: Two panels of regular glass on a pale page. The left one casts a soft wide shadow, the right one none.*

```dart
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

const cards = [
  GlassCard('ios27Regular()', settings: LiquidGlassSettings.ios27Regular()),
  GlassCard(
    'castsShadow: false',
    settings: LiquidGlassSettings.ios27Regular(castsShadow: false),
  ),
];

class const GlassCard(
  final String label, {
  super.key,
  required final LiquidGlassSettings settings,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => LiquidGlassLayer(
    settings: settings,
    child: LiquidGlass(
      shape: const LiquidRoundedSuperellipse(radius: 40),
      child: SizedBox(
        width: 280,
        height: 170,
        child: Center(
          child: Text(
            label,
            style: const TextStyle(fontSize: 19, color: Color(0xFF14211C)),
          ),
        ),
      ),
    ),
  );
}
```

Glass also draws [flat](renderer/fake-glass) on GPUs that are slow at the real thing, and wherever else it
used to turn into fake glass: on the web, on Skia, without Flutter GPU. For full glass on the slow GPUs as
well, set the policy above your app:

```dart
LiquidGlassTheme.merge(
  fallback: LiquidGlassFallback.whereUnavailable,
  child: app,
)
```

If your app should keep its fake glass where the real one doesn't draw, add
`standIn: LiquidGlassStandIn.fake`. It costs [more than full glass](renderer/fake-glass#what-each-one-costs)
on most phones, so glass no longer takes it by itself.

The iOS 27 faces were fitted again. Dark regular glass is lighter than it was, most of all with the slider
up, and small clear glass bends less. Glass of the direct color model looks as it did.

## What changed in the model

A layer is one glass now. Settings, appearance and shadows used to meet at each call; today the layer's
`LiquidGlassLayer.settings` is one value that holds them all, and a shape picks its outline and its tint.
What the system decides, such as light or dark, moved to the [theme](renderer/theme).

Most glass gets shorter. The dark look and the slider's 0.3 are no longer written here. They belong in a
`LiquidGlassTheme`. Without one, glass is as light or dark as the platform and the slider stands at 0:

```diff lang="dart"
 LiquidGlassLayer(
-  settings: LiquidGlassSettings.ios27Regular(
-    brightness: Brightness.dark,
-    tintAmount: 0.3,
-  ),
-  child: LiquidGlass(
-    shape: LiquidRoundedSuperellipse(borderRadius: 24),
-    appearance: LiquidGlassAppearance.ios27RegularDark(tint: blue),
+  child: LiquidGlass(
+    shape: LiquidRoundedSuperellipse(radius: 24),
+    tint: blue,
     child: label,
   ),
 )
```

An app with a light and dark mode of its own hands its brightness over once, in a
`LiquidGlassTheme.merge(brightness: ...)` above all its glass.

Glass with numbers of its own is `LiquidGlassSettings.custom`, with a face in `colorModel`. Here it is under a
theme that sets the slider for one part of the app:

```dart
final upgraded = LiquidGlassTheme.merge(
  sliderPosition: 0.3,
  child: const LiquidGlassLayer(
    settings: LiquidGlassSettings.custom(
      colorModel: LiquidGlassColorModel.direct(contourStrength: 0.1),
      blur: 6,
      lens: LiquidGlassLens(dispersion: -0.04),
    ),
    child: LiquidGlass(
      shape: LiquidRoundedSuperellipse(radius: 24),
      tint: Color(0x33007AFF),
      child: SizedBox(width: 160, height: 48),
    ),
  ),
);
```

## What dart fix does

| Before | After |
| --- | --- |
| `LiquidGlass.grouped(...)` | `LiquidGlass(...)`, except where the call has its own `const` |
| `LiquidGlassSettings.of(context)` | `LiquidGlassLayer.settingsOf(context)` |
| `LiquidGlassSettings.ios27RegularLight(...)`, `ios27RegularDark` | `LiquidGlassSettings.ios27Regular()` |
| `LiquidGlassColorModel.ios27(brightness: ...)` | `LiquidGlassColorModel.ios27Regular()` |
| `brightness:` of `LiquidGlassSettings.ios27Regular` | gone. If yours was not the platform's, [set it in the theme](#settings-and-color) |
| `borderRadius:` on the rounded shapes | `radius:` |
| `LiquidRoundedSuperellipse.copyWith(borderRadius: r)` | `copyWith(topLeft: r, topRight: r, bottomLeft: r, bottomRight: r)` |
| `LiquidGlass.precache(...)` | `precacheLiquidGlass()` |
| `useBackdropGroup:` and `backdropKey:` on glass | gone. The renderer shares reads by itself. Delete a `BackdropKey` you made for it |
| `debugPaintLiquidGlassGeometry` | the same name, imported from `rendering.dart` |

## What you do by hand

### The face it wore

`LiquidGlassSettings.custom` asks for the face that used to come from the appearance. Pick the one your glass
had, or it changes its look without an error:

| Before | `colorModel:` |
| --- | --- |
| no `defaultAppearance:` and no `appearance:` | `LiquidGlassColorModel.ios27Regular()` |
| `LiquidGlassAppearance.ios27Regular(...)`, `ios27RegularLight`, `ios27RegularDark` | `LiquidGlassColorModel.ios27Regular()` |
| `LiquidGlassAppearance.ios27Clear(...)` | `LiquidGlassColorModel.ios27Clear()` |
| `LiquidGlassAppearance(...)` | the `colorModel` it had, else `LiquidGlassColorModel.direct()` |
| `FakeGlass(...)` with no `appearance:` | `LiquidGlassColorModel.direct()` |

So the panel below keeps its milky face. Its `contourStrength` is gone, because an iOS 27 face brings the rim
iOS draws. Only the direct model takes strengths of its own:

```diff lang="dart"
 LiquidGlassLayer(
-  settings: LiquidGlassSettings(
+  settings: LiquidGlassSettings.custom(
+    colorModel: LiquidGlassColorModel.ios27Regular(),
     refractionHeight: 12,
-    frost: 2,
-    contourStrength: 0.2,
+    blur: 2,
   ),
   child: panel,
 )
```

Settings that changed none of these numbers need no custom glass. Leave `settings:` out.

### Settings and color

| Before | After |
| --- | --- |
| `LiquidGlassSettings(...)` | `LiquidGlassSettings.custom(colorModel: ...)`. `refractionHeight`, `refractionAmount` and `refractionFitsShape` keep their names |
| `frost:`, `ios27RegularFrost()`, `ios27ClearFrost()` | `blur:` of custom glass, the same number. The iOS 27 kinds blur by themselves and take none |
| `backdropShrink:`, `dispersion:` | `LiquidGlassLens(shrink: ..., dispersion: ...)` in `lens:` |
| `highlight:` | `glintStrength:` of `LiquidGlassColorModel.direct`. Written as `LiquidGlassDirectColorModel(...)` it has a `copyWith` |
| `contourStrength:`, `contourDirectionality:`, `bevelShadowStrength:` | the same names on `LiquidGlassColorModel.direct` |
| `tintAmount:` | `LiquidGlassThemeData.sliderPosition` |
| `brightness:` | `LiquidGlassThemeData.brightness`, or nothing: glass follows the platform |
| `LiquidGlassAppearance(...)`, `appearance:`, `defaultAppearance:` | the tint goes to `LiquidGlass.tint`, the brightness to the theme, [the color model](#the-face-it-wore) to the layer's settings, the visibility to a `LiquidGlassVisibility` |
| `LiquidGlassColorModel(parameters)` | one of its named constructors. The parameter types are gone |
| `LiquidGlass(shadows: ...)` | `LiquidGlassShadow` values in the `shadows` of custom glass, with the fields your `BoxShadow` had. Clear glass takes none: [paint them under it](renderer/light#cast-the-same-shadow-without-glass) |
| `settings.copyWith(...)`, `settings.blur` | only `LiquidGlassCustomSettings` has fields and a `copyWith`. [Write custom glass under that type](renderer/settings#read-and-copy-it) to use them. `ios27Regular().copyWith(frost: 0)` becomes `custom(colorModel: LiquidGlassColorModel.ios27Regular(), blur: 0)` |

A layer has one color model and one brightness. Shapes that wore another go on a layer of their own, a dark one
under its own `LiquidGlassTheme.merge(brightness: ...)`. Put the theme above that layer: between a layer and its
shape it changes nothing, which debug builds print. Shapes of two layers don't fuse, so a
`LiquidGlassBlendGroup` that melted light glass into dark can't be carried over.

### Widgets

| Before | After |
| --- | --- |
| `LiquidGlassLayer(fake: true)` | a `LiquidGlassTheme.merge` with `LiquidGlassFallback.always` and `LiquidGlassStandIn.fake` above the layer |
| `FakeGlass(...)` | a `LiquidGlass` in a `LiquidGlassLayer` under that theme, with [the face it wore](#the-face-it-wore) |
| `LiquidGlass.withOwnLayer(settings: s, ...)` | `LiquidGlassLayer(settings: s, child: LiquidGlass(...))` |
| `LiquidGlass.auto(...)` | `LiquidGlass(...)` under a layer. `LiquidGlassLayer.maybeSettingsOf` is null where there is none |
| `maxShapesPerLayer` of a blend group | gone. [A group takes any number of shapes](renderer/blending#the-limit-of-16) |
| `LiquidGlassLayer.existsIn(context)` | `LiquidGlassLayer.maybeSettingsOf(context) != null` |
| `LiquidGlassCapture(...)` | its child. Glass over glass works without it |
| `GlassGlow(...)`, `GlassGlowLayer(...)`, `LiquidStretch(...)`, `RawLiquidStretch(...)` | gone, the renderer animates nothing. Drive [live glass](renderer/live) yourself, or take the controls of `apple_liquid_glass` |
| `Offset.withResistance(r)` | `offset * (1 / (1 + offset.distance * r))` |

Three changes are easy to miss because the code may still compile:

- Every `LiquidGlass` inside a `LiquidGlassBlendGroup` blends. Move one that should not out of the group.
- `LiquidGlass.shape` is nullable, and null on live glass.
- `borderRadius` still exists on the rounded shapes, and is a `BorderRadius` you read. The number
  goes to the constructor as `radius`. You read it from `radius`, or from `topLeft` and the other three corners of a
  `LiquidRoundedSuperellipse`. `cornerRadius` is gone.

The values no longer have `props`, `toJson` or `fromJson`. They still compare by value. `LgrLogs` is gone,
and the `logging` dependency with it.

## Coming from 0.2

The first `1.0.0-dev` releases renamed most settings of 0.2.x. This table skips them and goes straight to
the beta:

| 0.2.x | Now |
| --- | --- |
| `glassColor` | `LiquidGlass.tint` |
| `thickness` | `LiquidGlassCustomSettings.refractionHeight` |
| `refractiveIndex` | `LiquidGlassCustomSettings.refractionAmount`, a length and not an index: choose it by eye |
| `blur` | `LiquidGlassCustomSettings.blur` |
| `saturation` | `LiquidGlassDirectColorModel.saturation` |
| `visibility` | `LiquidGlassVisibility` around the glass |
| `chromaticAberration` | `LiquidGlassLens.dispersion` |
| `lightIntensity` | `LiquidGlassDirectColorModel.glintStrength` |
| `lightAngle`, `ambientStrength` | gone |

## After the upgrade

Turn on [the composer](renderer/composer). It is new and off by default. On a Pixel 6a it took 44 to 60 %
off the GPU time of a list scrolling under glass.
