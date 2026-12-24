---
title: Colors
words: ColorScheme, CupertinoColors, system colors, dynamic color
---

# Colors

iOS 27's system colors with a value for light, dark, Increase Contrast and raised surfaces, how to make and resolve one of your own, and why the accent turns gray under an alert.

*Recording: Eighteen swatches, from systemBlue to systemGray6. Each has four fields with their hex values: light and dark on top, light and dark with Increase Contrast below.*

Left is light, right is dark. The lower half is what Increase Contrast turns them into. The demo reads the values from GlassColors.

A `GlassColors` constant is one color with several values. Which one you see depends on where it is
drawn: in light or dark, with or without Increase Contrast, on the page or on a sheet above it. The
values are measured on iOS 27.2.

They aren't the ones in Flutter's `CupertinoColors`, which are older. Nearly every accent changed
with the redesign: `systemBlue` is 0088FF where Cupertino has 007AFF, and `systemPurple` is far
closer to pink. Separators are fainter, and the gray labels are stronger under Increase Contrast.

## Colors by job

Pick a color by what it's for and the dark appearance comes with it.

*Recording: Two cards, one light and one dark. Each lists six label colors as text and twelve fills, separators and backgrounds as swatches, with the values.*

A percentage is the alpha. Colors without one are opaque.

- **Labels** are for text and glyphs, from `label` for a title to `quaternaryLabel` for a watermark.
  All but `label` and `link` are translucent, so they take on some of what lies under them.
- **Fills** go under things that stand on a page. The larger the thing, the fainter its fill:
  `systemFill` for a thin bar, `secondarySystemFill` for a gray button, `tertiarySystemFill` for a
  field or a segmented control, `quaternarySystemFill` for a wide area.
- **Backgrounds** come in two sets of three. The plain set starts from white. The grouped set starts
  from light gray and puts white cards on it, as Settings does. Take the next one in the same set
  for each layer you put on top.
- **Separators** are translucent, or `opaqueSeparator` where lines cross.

In the dark a background can't cast a visible shadow, so iOS makes raised surfaces lighter instead.
`systemBackground` is black on a page and 1C1C1E on a sheet. A presentation sets that level for its
content by itself.

## Use one

A component takes a dynamic color as it is and resolves it where it draws. Flutter's own widgets
don't know about it, so resolve it for them:

```dart
class Ground extends StatelessWidget {
  const Ground({super.key});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: GlassDynamicColor.resolve(GlassColors.systemBackground, context),
    child: child,
  );
}
```

`GlassDynamicColor.resolve` takes any `Color` and gives a plain one back unchanged, so you can call
it on a color you were handed. `GlassDynamicColor.maybeResolve` also takes null.

Resolve before you change it. `GlassColors.label.withValues(alpha: 0.5)` can't know which of its
values to fade: in debug it throws, and in release it fades the light one.

For text you rarely need any of this. Under a `GlassScope` plain text is already in the label color,
and `GlassTheme.colorsOf` gives the four label colors resolved, with your theme's in place.

## Make one

Give it as many values as you have:

```dart
const paper = GlassDynamicColor.withBrightness(
  color: Color(0xFFFFFBF2),
  darkColor: Color(0xFF38202A),
);

const rust = GlassDynamicColor.withBrightnessAndContrast(
  color: Color(0xFFC2542D),
  darkColor: Color(0xFFFF8A5B),
  highContrastColor: Color(0xFF8E3412),
  darkHighContrastColor: Color(0xFFFFB494),
);
```

The unnamed constructor takes all eight, with the raised ones. A theme that moves from one dynamic
color to another moves every value, so `GlassDynamicColor.lerp` gives a dynamic color back.

A resolved dynamic color still knows its other values, and it never equals a plain `Color` with the
same channels. `GlassDynamicColor.plain` drops them, for a test or a key that compares colors.

## Color on glass

Glass has no fixed color. It takes one from what lies under it, and a tint goes over that:

*Recording: Four glass tiles over a mountain photo: regular, clear, regular tinted orange and clear tinted orange.*

`Glass.regular` is the glass of bars, buttons and menus. `Glass.clear` lets nearly everything
through, for controls over photos and video, and needs content that reads by itself. Both take a
`tint`, which may be dynamic. Tint one thing on a page, the one people come for.

A fill on glass can go further and shift the glass under it instead of covering it, as a sheet's
rows do. That is vibrancy: `GlassVibrantFill` takes a color for opaque ground and a `GlassVibrancy`
for glass, and shows the one that fits where it is. [Content on glass](glass/content) explains it.

## The accent under an alert

*Recording: A packing list with a blue button in its bar and another at the bottom. An alert opens, every blue thing on the page turns gray, and closing the alert brings the blue back.*

While an alert, an action sheet or a popover is up, the accent of everything under it turns gray, so
the only color left is in the thing that asks. It switches when the presentation is halfway in and
back when it is halfway out.

The components do this through `GlassTheme.tintOf`. Use it for the accent in your own widgets and
they turn gray along with the rest. It needs a `GlassScope` above the navigator; without one nothing
dims.

```dart
class Star extends StatelessWidget {
  const Star({super.key});

  @override
  Widget build(BuildContext context) =>
      Icon(CupertinoIcons.star_fill, color: GlassTheme.tintOf(context));
}
```

`GlassTintAdjustment` pins it for one part, for a logo that must keep its color:

```dart
const GlassTintAdjustment(
  mode: GlassTintAdjustmentMode.normal,
  child: Logo(),
)
```

`GlassTintAdjustment.of` tells you the mode, and `GlassTintAdjustment.dim` gives the gray of a
color: its luminance, at 80 percent of its alpha.

For a presentation of your own, put its content in a `GlassTintDimming` with its progress. Place it
inside the `GlassPresentationBoundary`, so the content itself keeps its accent:

```dart
GlassPresentationBoundary(
  level: GlassInterfaceLevel.elevated,
  child: GlassTintDimming(progress: animation, child: child),
)
```

## Dim the page in your color

An alert, a sheet and a context menu lay black over the page: 20 percent in light, 48 in dark
(`GlassColors.dimmingOpacityOf`). `GlassColorScheme.dimming` replaces it everywhere at once, with its
alpha as the strength. A page that zooms out of a card and a sidebar over its content take it too.

*Recording: A tap on a button raises a sheet over a coast photo. The page behind it goes under a deep violet instead of black.*

One presentation can differ: `GlassSheetStyle`, `GlassAlertStyle` and `GlassMenuStyle` each have a
`dimmingColor` that wins over the theme's. A popover dims nothing, so for it the theme's color does
nothing either. Set `GlassPopoverStyle.dimmingColor` where the popover explains one thing and the rest
of the page should go quiet:

```dart
showGlassPopover<void>(
  context: context,
  anchor: GlassAnchor.context(context),
  style: const GlassPopoverStyle(dimmingColor: Color(0x59000000)),
  builder: (context) => const Text('Swipe a row to archive it'),
)
```

A transparent color leaves the page as bright as it was. It still takes no touches: a sheet that keeps
the page in use has a [`largestUndimmedDetent`](widgets/sheet#keep-the-page-in-use).

## Colors of a text field

The caret, the round handles at the ends of a selection and the selection itself have colors of
their own: `GlassColors.caret`, `GlassColors.selectionHandle` and `GlassColors.selection`. They go
with the default blue. With another accent, `GlassTheme.caretColorOf`,
`GlassColors.selectionHandleFor` and `GlassColors.selectionFor` give the matching ones.

## Reference
