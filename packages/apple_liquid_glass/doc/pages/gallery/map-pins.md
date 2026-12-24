---
title: Pins on a map
words: marker, markers, cluster, clustering, google maps, flutter_map, mapbox, callout, annotation
---

# Pins on a map

Drops of glass on a map that run together as it zooms out, part as it zooms in, and open into a card.

*Recording: Two fingers draw a map of islands together, and drops of colored glass on it run into two larger drops that say 3 and 2. The fingers part, the drops come apart again. A tap on the green one opens it into a card with a harbour's name, which goes along as the map is thrown aside.*

One finger moves the map, two zoom and turn it, and so do a trackpad and a mouse wheel. The islands are a
`CustomPainter`, so the app needs no network and no key. Open `HarbourMap` as a page of an app that has a
`GlassScope` above its navigator, as in [Your first app](guide/first-app): without one, glass draws flat.

## How it is built

### The map is three values

Where the middle of the map lies, how many times it is enlarged and how far it is turned are `MotionValue`s, so
fingers write them, springs move them and everything on the map reads them:

`website/demos/lib/demos/apps/map_pins.dart`

`PinchInteractionDetails.carry` keeps what lies between the fingers between them.
[Pinch and turn](motion/gestures#pinch-and-turn) explains it, and the throw after it.

### A pin is a frame

A pin works its place out from the camera, and what it draws is one `GlassFrame`: a round drop, its card, or any
shape between the two.

`website/demos/lib/demos/apps/map_pins.dart`

A drag builds nothing: the painter repaints, and each frame of a pin goes straight to its glass. The card
follows the map while it grows because both are the same frame.

### A cluster is a place they share

When two pins come close on the screen, both get the same place to stand, on one spring:

`website/demos/lib/demos/apps/map_pins.dart`

That is all the code there is for merging. The pins lie in one `GlassGroup` with a `GlassMerge.spacing`, so
their glass flows together on the way and parts again on the way back, their colors with it.

A pair joins at 46 points and parts at 58. With one number for both, a finger that rests near it would have
them flicker.

### Touches and screen readers

The glass takes no touch of its own here, since each surface is laid out over the whole map. An `InputZones`
has a zone for each pin instead, at the place it is drawn:

`website/demos/lib/demos/apps/map_pins.dart`

A tap claims nothing before the finger has lifted, so a drag that starts on a pin moves the map. A screen
reader finds the pins as buttons with their names, a cluster as "3 harbours", and zooms the map by its
adjust gesture. The zones are there only for pins that show, and move with them.

## What it costs

A group reads one rectangle around all of its glass, and pins far apart make that large. The library shades only
the drops in it, and blurs all of it. With pins over a whole city, keep one group for each part of the map
whose pins may meet.

## Take it further

- Put the map under a sheet whose edge its buttons ride on, as [Map and places](gallery/map-sheet) does.
- Point a [popover](widgets/popover#keep-the-page-in-use) at a place in place of the card, with
  `modal: false`: it follows its anchor too, and finds the side where it fits.
- Let the user's own place pulse with a [`MotionIdle`](motion/transitions#keep-something-moving).

The widgets of this page: [GlassSurface](glass/surface), [input regions](motion/input),
[zones](motion/keyboard#many-parts-one-control) and [MotionValue](motion/values).
