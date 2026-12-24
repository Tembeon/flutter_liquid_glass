---
title: Color picker
words: ColorPicker, color well, UIColorWell, swatch
---

# Color picker

A round swatch that opens a grid of colors in a popover. A finger slides over the grid, and the page takes each color as it goes.

*Recording: A tap on a round swatch opens a glass bubble with a grid of 108 colors. A finger slides across it, a white frame springs after it, and the icon of the page turns from blue to purple, red and yellow. A tap picks blue again.*

`ColorWell` is the swatch and `ColorGrid` the grid. Take the grid alone for a page or a sheet.

## How it is built

### The swatch opens a popover

`website/demos/lib/demos/blocks/color_picker.dart`

On a phone a popover turns into a sheet, which would cover the page that changes its color.
`GlassPopoverAdaptation.none` keeps it a popover.

### A grid of zones

One painter draws the 108 colors, and `InputZones` gives each its place, its keys and its name, without
a widget per color:

`website/demos/lib/demos/blocks/color_picker.dart`

Tab enters at the picked color, the arrows move to a neighbor and pick it.

A finger should pick from the moment it lands, and go on as it slides. That is one follower on the whole
grid in place of a press per zone:

`website/demos/lib/demos/blocks/color_picker.dart`

Its role is that of an observer, so it hears the finger whatever else listens.

### The colors

Grays, then a hue to each column and a shade to each row. The hues are chosen
by eye, closer together among the yellows:

`website/demos/lib/demos/blocks/color_picker.dart`

`GridColor.nearest` finds the cell for a color that was saved from somewhere else.

## Accessibility

Every color has a name of its own, such as "Dark blue 2", and the swatch reads the name of its color. The
hues, names and sizes are chosen by eye and not measured on iOS. An app in another language translates
the names in one place, `GridColor.name`.

## Take it further

- Add opacity: a [slider](widgets/slider) with a track of your own under the grid.
- Offer six colors of your brand first, and the grid behind a last, empty swatch.

The parts of this page: [popover](widgets/popover), [keys, commands and zones](motion/keyboard),
[velocity, projection and follow](motion/follow) and [list](widgets/list).
