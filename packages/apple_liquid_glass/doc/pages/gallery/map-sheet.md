---
title: Map and places
---

# Map and places

A map under a sheet that rests as a search field, opens to a list of places and carries the map's buttons along.

*Recording: A finger pulls the search field at the bottom of a map up into a list of places, and two round glass buttons rise with it. A tap on a cafe moves the map there, draws the way and makes the cafe's pin larger. The location button brings the map back, and the sheet is pulled down to its field.*

The map is a `CustomPainter`, so the app needs no network and no key. Put your own map in its place
and the rest stays. The code is whole: open `MapPage` as a page of an app that has
a `GlassScope` above its navigator, as in [Your first app](guide/first-app). Without one, glass
draws flat.

## How it is built

### Three heights, the lowest one a search field

A detent is a height the sheet rests at. One of 100 points or less rests as a capsule that floats
clear of the edges, which is all it takes to turn a list into a search field:

`website/demos/lib/demos/apps/map_sheet.dart`

Four parameters make it a part of the page. `largestUndimmedDetent` keeps the map bright and open to
touches up to the middle height, and with `isDismissible` false the sheet has no lower place to go
than its field. With `scalesOnTouch` false it keeps its size under a finger, and with `pageDragsMoveSheet` false a pan
of the map that ends over the sheet leaves it where it is.

### The buttons follow the sheet

The buttons live on the page and the sheet lives in a route above it. What joins them is the sheet's
controller: `GlassSheetController.rect` is where the sheet is drawn, in every frame. Two selections work
out from it how high the buttons stand and how much of them is left once the sheet goes on over them:

`website/demos/lib/demos/apps/map_sheet.dart`

A `MotionTransition` around the buttons takes both:

`website/demos/lib/demos/apps/map_sheet.dart`

Nothing on the page rebuilds while the sheet moves, under a finger or on its spring. `MotionTransition` moves
the layer its child is painted in, and the glass of the buttons reads the map at the new place.

Above the middle height the buttons stay where they are and fade as the sheet covers them, as the
controls of a map do.

### The camera is one value

The middle of the map is a `MotionValue`. A finger writes its `target` as it moves, and the map is
there at once. A place, tapped in the list or on the map, writes it inside `withSpring`, and the map
flies. The same spring draws the way:

`website/demos/lib/demos/apps/map_sheet.dart`

A finger that lands during the flight takes the map from where it is: the pan starts at the `value` on
screen, and a write with no spring ends the one that ran.

**Paint a big picture once** The town is 1200 x 1500 points of streets and houses. A `RepaintBoundary` keeps its picture, and
  only the layer moves. The way and the pins stand above it in a painter of their own, which repaints
  while the way is drawn.

## Take it further

- Show a place in a sheet of its own: a `showGlassSheet` called with a `context` from inside this one
  stacks on it.
- Wrap the layers button in a `GlassMenuAnchor` that offers the kinds of map.
- Let a pinch zoom: a [`PinchInteraction`](motion/gestures#pinch-and-turn) that always
  `movesWithOneFinger` takes the drag as well, as in [Pins on a map](gallery/map-pins). Give its scale to `MotionTransition.scale` in a second
  `MotionValue`.

The widgets of this page: [sheet](widgets/sheet), [search field](widgets/search-field),
[list](widgets/list), [button](widgets/button), [MotionValue](motion/values) and
[transitions](motion/transitions).
