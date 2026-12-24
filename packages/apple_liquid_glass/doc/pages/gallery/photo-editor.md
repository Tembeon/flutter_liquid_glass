---
title: Photo editor
---

# Photo editor

A photo, four adjustments on one ruler, and a glass lens you drag over the picture to see how it was.

*Recording: A finger pulls a ruler in a glass panel and the photo of a coast behind it turns warm. A round clear lens, dragged over the picture, shows it as it was before the edit.*

This is the whole app but for its picture: `Photo` holds this site's, so give
`_Picture` an image of your own. Open `PhotoEditor` as a page of an app that has a `GlassScope` above
its navigator, as in [Your first app](guide/first-app): without one, glass draws flat.

## How it is built

### The lens shows another picture

Glass bends what lies under it. So the photo as it was lies under the lens, clipped to the same
circle, and the clear glass on top gives it a rim and a thickness:

`website/demos/lib/demos/apps/photo_editor.dart`

One `MotionValue` holds the middle of both. It moves the glass through a `MotionTransition` and the
hole through `CustomClipper`'s `reclip`, so a drag rebuilds nothing.

`GlassSurface.interactive` adds the touch: the lens grows a little under the finger and leans the way
it goes.

### The ruler is a slider

Under the ruler is a `RawGlassSlider`, wider than the screen and turned around by `Directionality`, so
the scale moves with the finger and larger numbers come in from the right:

`website/demos/lib/demos/apps/photo_editor.dart`

`ticks` gives it 41 stops, one every 5, each with a haptic. The painter draws the scale around the
needle from `details.fill`, the part of the track up to the value, and lengthens its lines as the
slider's track grows under a finger. Without a thumb the fill is the value's share of the track, so its
width says where the scale stands:

`website/demos/lib/demos/apps/photo_editor.dart`

### Four amounts, one filter

Each adjustment could be a filter of its own, and each would cost a pass over the photo. All four are
linear, so one `ColorFilter.matrix` holds them:

`website/demos/lib/demos/apps/photo_editor.dart`

`Edit` tells its listeners when an amount changes. Only the filter and the ruler listen: the photo is
passed through as `child` and is not built again.

## Take it further

- Add a button to the bar that sets all four amounts back to 0.
- Compare by holding the photo itself: a `Listener` that hides the filter while a finger is down.
- Save at full size: draw the original on a `Canvas` with a `Paint` whose `colorFilter` is
  `Edit.filter`.

The widgets of this page: [raw controls](widgets/raw), [slider](widgets/slider),
[segmented control](widgets/segmented-control), [lenses and magnifiers](glass/lenses),
[bar items](widgets/bar-items) and [transitions](motion/transitions).
