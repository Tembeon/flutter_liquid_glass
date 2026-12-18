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

1. Raise the constraint in `pubspec.yaml`, then `flutter pub get`.
2. Run `dart fix --apply`. It makes the renames below.
3. Make the changes of "By hand" until `flutter analyze` is clean.
4. Look at the app on a device: iOS 27 regular glass now casts a shadow,
   and glass draws fake glass on slow GPUs by default.

## What dart fix renames

- `LiquidGlassSettings.of(context)` to `LiquidGlassLayer.settingsOf(context)`.
- `LiquidGlass.precache()` to `precacheLiquidGlass()`, which returns a
  `LiquidGlassSupport`.
- `LiquidGlass.grouped(...)` to `LiquidGlass(...)`, except a call written
  with its own `const`.
- `useBackdropGroup` and `backdropKey` leave `LiquidGlassLayer`: the
  renderer decides which glass shares a read. Delete a `BackdropKey` made
  only for the glass.
- `borderRadius:` to `radius:` on `LiquidRoundedSuperellipse` and
  `LiquidRoundedRectangle`.
- `LiquidGlassSettings.ios27RegularLight()` and `ios27RegularDark()` to
  `LiquidGlassSettings.ios27Regular()`; the `brightness` argument goes, as
  does `LiquidGlassColorModel.ios27(brightness: ...)`, now
  `LiquidGlassColorModel.ios27Regular()`. The appearance comes from the
  theme.
- `debugPaintLiquidGlassGeometry` comes from
  `package:liquid_glass_renderer/rendering.dart`.

## By hand

A layer is now one glass: its `settings` are one value, and a shape picks
only its outline and tint.

- iOS 27 glass: `LiquidGlassSettings.ios27Regular()` or `ios27Clear()`, with
  no numbers. `ios27RegularFrost()` and `ios27ClearFrost()` are gone; glass
  that blurs by a number of its own is custom glass.
- Other glass becomes `LiquidGlassSettings.custom(colorModel: ...)`.
  `refractionHeight`, `refractionAmount` and `refractionFitsShape` carry
  over; `frost` becomes `blur`; `backdropShrink` and `dispersion` go into
  `lens: LiquidGlassLens(shrink: ..., dispersion: ...)`; `highlight`,
  `contourStrength`, `contourDirectionality` and `bevelShadowStrength` go
  into the face, `LiquidGlassColorModel.direct(...)`.
- `tintAmount` becomes the theme's `sliderPosition`, and a `brightness` the
  theme's `brightness`: `LiquidGlassTheme.merge(...)` above the glass.
- `LiquidGlassSettings` has no getters and no `copyWith`. Read and copy
  custom glass through `LiquidGlassCustomSettings`.
- `LiquidGlassAppearance`, `LiquidGlassLayer.defaultAppearance` and
  `LiquidGlass.appearance` are gone: a tint is `LiquidGlass(tint: ...)`, the
  color model goes into the layer's settings, and shapes that wore other
  color models go on layers of their own. A shape's visibility is
  `LiquidGlassVisibility` around it, or `visibility` on its live frame.
- `LiquidGlass.shadows` is gone. Custom glass lists `LiquidGlassShadow`s;
  `ios27Regular(castsShadow: false)` keeps regular glass shadowless.
- `LiquidGlassLayer(fake: true)` becomes
  `LiquidGlassTheme.merge(fallback: LiquidGlassFallback.always)` above the
  layer. `FakeGlass` and `FakeGlass.inLayer` are gone: a `LiquidGlass` in a
  `LiquidGlassLayer` under that theme. Pass
  `fallback: LiquidGlassFallback.whereUnavailable` to keep full glass on
  slow GPUs.
- `LiquidGlass.withOwnLayer(settings: s, ...)` becomes
  `LiquidGlassLayer(settings: s, child: LiquidGlass(...))`, and
  `LiquidGlass.auto(...)` a `LiquidGlass(...)` under a layer. Code built
  with or without a layer asks `LiquidGlassLayer.maybeSettingsOf(context)`.
- Any `LiquidGlass` inside a `LiquidGlassBlendGroup` now blends: move a
  shape that should not out of the group.
- `GlassGlow`, `GestureMode`, `LiquidStretch`, `RawLiquidStretch` and
  `GlassGlowLayer` are gone: drive glass from your own motion with
  `LiquidGlass.live` frames and their `LiquidGlassGlow`, or use a widget
  library on the renderer.
- Remove `LiquidGlassCapture` and keep its child: glass over glass refracts
  the glass below without it.
- `LgrLogs` is gone, with the `logging` dependency.
- `LiquidGlassBlendGroup.maxShapesPerLayer` is gone; the limit is still 16.
- `LiquidGlassLayer.existsIn(context)` becomes
  `LiquidGlassLayer.maybeSettingsOf(context) != null`.
- `Offset.withResistance` is gone: write
  `offset * (1 / (1 + offset.distance * resistance))`.
- Values no longer mix in `Equatable` (`props` is gone; `==` still
  compares), and `toJson` and `fromJson` are gone.
- `LiquidGlassColorModel(parameters)` and its parameter types are gone.
- `borderRadius` on the two rounded shapes is a `BorderRadius`; the number
  is `radius` or `topRadius`.
- `LiquidGlass.shape` is nullable: null on a `.live` glass.

## After

```dart
const upgraded = LiquidGlassTheme(
  data: LiquidGlassThemeData(sliderPosition: 0.3),
  child: LiquidGlassLayer(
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
