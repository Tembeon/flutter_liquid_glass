---
title: Photo viewer
words: InteractiveViewer, lightbox, flick away, swipe to dismiss, pinch to zoom, image viewer, media viewer, photo grid
---

# Photo viewer

A grid whose photos open to the whole screen. Swipe to the next one, pinch or tap twice to zoom, and throw it down to send it back into the grid.

*Recording: A photo of flowers grows out of a grid to the whole screen. A swipe brings a mountain lake, two fingers zoom into it and out again, and a drag down shrinks it into its own place in the grid, beside the one it came from.*

Give `PhotoGrid` a list of shots, each an image and a name. It goes into a page as it is.

## How it is built

### The way back leads to the photo on show

`showGlassFullScreen` grows the page out of a `MotionSource` and sends it back there. Here one source
moves along: the grid gives it to the photo the viewer shows now. Turn three pages and close, and the
page shrinks into the photo you turned to:

`website/demos/lib/demos/blocks/photo_viewer.dart`

`endOfFrame` lets the grid hand the source over before the page looks for it.

The drag down, the swipe from the edge and the pinch that close the page come with it. They have to hold
still while a photo is zoomed, and `zoomDismissShouldBegin` is asked each time one starts.

### Two values zoom

`website/demos/lib/demos/blocks/photo_viewer.dart`

- What lies between the fingers stays between them: `PinchInteractionDetails.carry` finds the offset.
- One finger moves the photo only while it is zoomed (`movesWithOneFinger`). Otherwise it turns the page.
- `RubberBand` lets the photo go a little past its smallest and largest size, and `_let` springs it back.
- `Projection.normal` finds where a throw would land, and `_held` keeps that inside the photo's edges.

`MotionTransition` draws all of it on one layer, so the photo is not laid out or painted again.

### Pages that let go

`website/demos/lib/demos/blocks/photo_viewer.dart`

While a photo is zoomed, its pinch takes the finger before the pages do, and the buttons leave the photo
alone. A single
tap hides and shows them. `GlassTraitsOverride` makes them dark whatever the app wears, as they stand on
black.

## Accessibility

A photo in the grid is a button with the photo's name, for Tab and Return too. In the viewer the left and
right arrows turn pages, Escape closes it, and the counter reads "5 of 18". Tab
reaches the photo, where all four arrows zoom it, as a screen reader's increase and decrease do.

## Take it further

- Put a [toolbar](widgets/toolbar) with Share and Delete at the bottom.
- Load a large image once a photo is zoomed: change the `Image` when `onZoomed` says so.

The parts of this page: [full screen](widgets/full-screen), [MotionValue](motion/values),
[velocity, projection and follow](motion/follow) and [page view](widgets/page-view).
