---
name: liquid-glass-renderer-upgrade
description: >-
  Use when upgrading an app from liquid_glass_renderer 1.0.0-dev.2 or
  1.0.0-dev.3 to the beta, or when code fails to compile against the beta
  with names such as LiquidGlassAppearance, FakeGlass, LiquidGlass.withOwnLayer,
  LiquidGlass.auto, GlassGlow, LiquidStretch, LiquidGlassCapture or
  ios27RegularFrost: what dart fix does and the changes it leaves to a hand.
---

# Upgrading to the liquid_glass_renderer beta

## Steps

1. Point `pubspec.yaml` at the beta, then run `flutter pub get`. Where pub.dev
   does not have `1.0.0-beta.1` yet, take the package from Git:

   ```yaml
   dependencies:
     liquid_glass_renderer:
       git:
         url: https://github.com/Tembeon/flutter_liquid_glass.git
         ref: main
         path: packages/liquid_glass_renderer
   ```

   An app that had the renderer through `apple_liquid_glass` `1.0.0-dev.3`,
   which only exported it, now also needs the dependency above and the import
   `package:liquid_glass_renderer/liquid_glass_renderer.dart`.

2. Run `dart fix --apply`. It makes the renames in the package's
   `lib/fix_data.yaml`, and Flutter's own fixes too: where it turned the import
   of `package:flutter/material.dart` or `cupertino.dart` into `material_ui` or
   `cupertino_ui`, add that package or put the import back.
3. Read the diff for a `brightness:` it removed that was not the platform's,
   such as `Theme.of(context).brightness` or a forced dark one, and give it to a
   `LiquidGlassTheme.merge(brightness: ...)` above the glass. No error names it.
4. Make the changes under "By hand" until `flutter analyze` is clean.
5. Look at the app on a device, in light and dark. iOS 27 regular glass now
   casts a shadow, its dark face is lighter, and glass is flat by default on slow
   GPUs and wherever it used to turn into fake glass.

## By hand

A layer is now one glass. Its `settings` are one value, and a shape picks only
its outline and tint.

- `dart fix` leaves a `const LiquidGlass.grouped(...)` call. Change it to
  `LiquidGlass(...)`.
- It also leaves a `BackdropKey` made only for the glass. Delete it.
- iOS 27 glass is `LiquidGlassSettings.ios27Regular()` or `ios27Clear()`, with
  no numbers. The appearance comes from the theme. `ios27RegularFrost()` and
  `ios27ClearFrost()` are gone. Glass that blurs by a number of its own is
  custom glass.
- Other glass becomes `LiquidGlassSettings.custom(colorModel: ...)`. The
  `colorModel` is the face the glass wore, which came from its appearance:
  - No `appearance` and no `defaultAppearance`, or one of
    `LiquidGlassAppearance.ios27Regular*`: `LiquidGlassColorModel.ios27Regular()`.
    This is the usual case. `direct()` here takes the milky face away.
  - `LiquidGlassAppearance.ios27Clear()`: `LiquidGlassColorModel.ios27Clear()`.
  - The unnamed `LiquidGlassAppearance(...)`: its `colorModel`, else
    `LiquidGlassColorModel.direct()`.
  - `FakeGlass` with no `appearance`: `LiquidGlassColorModel.direct()`.
- The numbers of `LiquidGlassSettings(...)`:
  - `refractionHeight`, `refractionAmount` and `refractionFitsShape` carry
    over.
  - `frost` becomes `blur`, the same number.
  - `backdropShrink` and `dispersion` go into
    `lens: LiquidGlassLens(shrink: ..., dispersion: ...)`.
  - `highlight` becomes `glintStrength` of `LiquidGlassColorModel.direct(...)`.
    `contourStrength`, `contourDirectionality` and `bevelShadowStrength` go
    there under their names. An iOS 27 face takes none of the four and draws
    iOS's own rim, so drop them there.
  - With none of these numbers it needs no custom glass. Leave `settings` out.
- `tintAmount` becomes the theme's `sliderPosition`, and `brightness` the
  theme's `brightness`. Set both with `LiquidGlassTheme.merge(...)` above the
  glass.
- `LiquidGlassSettings` has no getters and no `copyWith`. Custom glass has
  them where it is written as `LiquidGlassCustomSettings(...)`, and
  `LiquidGlassDirectColorModel(...)` has them for its color model.
  `LiquidGlassSettings.ios27Regular().copyWith(frost: 0)` becomes
  `LiquidGlassSettings.custom(colorModel: LiquidGlassColorModel.ios27Regular(), blur: 0)`.
- `LiquidGlassAppearance`, `LiquidGlassLayer.defaultAppearance` and
  `LiquidGlass.appearance` are gone:
  - A tint is `LiquidGlass(tint: ...)`, a brightness the theme's above the
    layer. A theme between a layer and its shape does nothing, which debug builds
    print.
  - The color model goes into the layer's settings.
  - Shapes that wore another color model or brightness go on a layer of their
    own, under their own theme. Shapes of two layers do not fuse.
  - A shape's visibility is a `LiquidGlassVisibility` around it, or
    `visibility` on its live frame.
- `LiquidGlass.shadows` is gone. Regular glass casts its own, so delete a soft
  shadow you gave it. Custom glass lists `LiquidGlassShadow`s.
  `ios27Regular(castsShadow: false)` keeps regular glass without a shadow.
  Clear glass takes none: paint it under the glass with
  `LiquidGlassSilhouette.shape(shape, rect).paintShadows(canvas, shadows)`.
- `LiquidGlassLayer(fake: true)` becomes
  `LiquidGlassTheme.merge(fallback: LiquidGlassFallback.always, standIn:
  LiquidGlassStandIn.fake)` above the layer. `FakeGlass` and
  `FakeGlass.inLayer` are gone. Use a `LiquidGlass` in a `LiquidGlassLayer`
  under that theme. If the app chose fake glass to save power, leave `standIn`
  out: flat glass costs far less.
- Where full glass does not draw, on Skia, on the web or without Flutter GPU,
  glass is flat now and not fake. To keep fake glass there, merge
  `standIn: LiquidGlassStandIn.fake` above the app. To keep full glass on slow
  GPUs, pass `fallback: LiquidGlassFallback.whereUnavailable`.
- `LiquidGlass.withOwnLayer(settings: s, ...)` becomes
  `LiquidGlassLayer(settings: s, child: LiquidGlass(...))`.
  `LiquidGlass.auto(...)` becomes a `LiquidGlass(...)` under a layer.
- Every `LiquidGlass` inside a `LiquidGlassBlendGroup` now blends. Move a
  shape that should not blend out of the group.
- `GlassGlow`, `GestureMode`, `LiquidStretch`, `RawLiquidStretch` and
  `GlassGlowLayer` are gone. Drive glass from your own motion with
  `LiquidGlass.live` frames and their `LiquidGlassGlow`, or use a widget
  library on the renderer.
- Remove `LiquidGlassCapture` and keep its child.
- `LgrLogs` is gone, with the `logging` dependency.
- `LiquidGlassBlendGroup.maxShapesPerLayer` is gone. A group has any number of
  shapes now, and one spot is drawn from the nearest 16.
- `LiquidGlassLayer.existsIn(context)` becomes
  `LiquidGlassLayer.maybeSettingsOf(context) != null`.
- `Offset.withResistance` is gone. Write
  `offset * (1 / (1 + offset.distance * resistance))`.
- Values no longer mix in `Equatable`. `props` is gone, and `==` still
  compares. `toJson` and `fromJson` are gone.
- `LiquidGlassColorModel(parameters)` and its parameter types are gone.
- `borderRadius` on the two rounded shapes is a `BorderRadius`. The number is
  `radius`, or `topLeft` and the other three of a
  `LiquidRoundedSuperellipse`. `cornerRadius` is gone.
- `LiquidGlass.shape` is nullable. It is null on a `.live` glass.

## After

A panel that set its bevel and its blur, and no appearance:

```dart
const panel = LiquidGlassLayer(
  settings: LiquidGlassSettings.custom(
    colorModel: LiquidGlassColorModel.ios27Regular(),
    refractionHeight: 12,
    blur: 2,
  ),
  child: LiquidGlass(
    shape: LiquidRoundedSuperellipse(radius: 24),
    child: SizedBox(width: 160, height: 48),
  ),
);
```

Glass of the direct model with a slider position and a tint:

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
