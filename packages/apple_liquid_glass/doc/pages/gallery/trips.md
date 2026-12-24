---
title: Trips on an iPad
---

# Trips on an iPad

A travel app for a wide window, with a sidebar, cards that zoom into a full page, and an inspector that slides in beside the photo.

*Recording: A tap on a photo card in a two column window zooms it into a full page. A button slides a glass panel in from the right with a budget, a segmented control, two steppers and two switches, and the budget rolls as the number of travelers changes. A drag down shrinks the page back into its card.*

This is the whole app but for its pictures: `Photo` holds this site's, so give each `Trip` an
`AssetImage` of your own. Open `TripsPage` as a page of an app that has a `GlassScope` above its
navigator, as in [Your first app](guide/first-app): without one, glass draws flat.

## How it is built

### The columns

A `GlassSplitView` stands the shelves beside the cards. `resizable` lets a pointer or a finger drag
the line between them, inside the `GlassWidthRange`. Each column is a `GlassPageScaffold` with a bar
of its own:

`website/demos/lib/demos/apps/trips.dart`

In a compact window the two columns become one stack of pages, the cards on top and the shelves behind
a back button. Once the user is back at the shelves, a tap on one has to bring the cards up again,
so `_choose` ends with `show`. Side by side that call does nothing:

`website/demos/lib/demos/apps/trips.dart`

### A card opens over both columns

Each card is a `GlassZoomSource`, and the route gets the same `MotionSource`. The page is pushed on
the root navigator, above the split view, so it grows out of the card over the whole window:

`website/demos/lib/demos/apps/trips.dart`

A `MotionSource` says which card a page came from, so there is one for each trip and it stays the same.
They live in the state of `TripsPage`: a card loses its own state when a shelf takes it away.

Clip the card outside its `GlassZoomSource` and give the source the same `borderRadius`. The page
stretches what is inside the source over itself as it opens, so a clip in there would show its own
corners on the way.

### Cards move when the shelf changes

The cards stand in a `Wrap` inside a `MotionLayout`. `_choose` calls `setState` inside `withSpring`, so
every card that stays springs to its new place:

`website/demos/lib/demos/apps/trips.dart`

### The inspector is one value

There is no inspector widget in the package. This one is a glass panel in a `Stack`, and
`_inspector` goes from 0 to 1. The panel and the photo both read it, so the photo makes room while
the panel comes in:

`website/demos/lib/demos/apps/trips.dart`

A second tap while it moves turns it round from where it is, with the speed it has.

At 0 the panel is out of sight, but Tab would still walk into it. `Visibility` takes it away until it
comes in again, and `maintainState` keeps what was set in it.

## Take it further

- Show the budget with `showGlassSheet` where the window is narrow.
- Drop the split view into a `GlassTabScaffold` for an app with more than trips in it.
- Give the cards a `GlassContextMenu` to share or delete a trip.

The widgets of this page: [split view](widgets/split-view),
[page transitions](widgets/page-route), [list](widgets/list), [stepper](widgets/stepper),
[segmented control](widgets/segmented-control), [bar items](widgets/bar-items) and
[MotionValue](motion/values).
