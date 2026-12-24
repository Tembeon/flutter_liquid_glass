---
title: A page poured from its button
---

# A page poured from its button

An app with no round corner and no iOS page. A cut plate of glass grows into its page under a finger, on the app's own spring, and is pulled back into its place.

*Recording: Three plates of colored glass with two cut corners stand at the foot of a dark page. A finger pulls the middle one up, its glass grows into a page under the finger, and lets go. The days on the page scroll, then a finger pulls the page back down into its plate.*

There is no tab bar, no sheet and no back button here, and nothing of iOS's look. What the library gives is
what lies under that: the route, the finger, the springs, the keys and the glass.

## How it is built

### One shape and one spring

`website/demos/lib/demos/blocks/poured_page.dart`

The glass wears the shape as a `LiquidPathShape`, and a `CustomClipper` cuts the page and its rows to the same
path. The spring swings past its end once. For a reader who asked for less motion it names a calmer one.

### The motion

A page of your own is a motion and a route. The motion has one progress, from the plate to the screen, and says
what follows from it: where the body is, how round its cut is, when the page takes over from the glass.

`website/demos/lib/demos/blocks/poured_page.dart`

[Presentations of your own](motion/presentations#a-page-that-comes-its-own-way) goes through it.

### Glass that turns into a page

The glass has the plate's shape at every size on the way. A path is measured again at each new size, so the
glass gives way to the page while it is still small, and from there a clip carries the shape on. The page is
laid out once, for the whole screen, and drawn as wide as the body.

`website/demos/lib/demos/blocks/poured_page.dart`

### A finger that takes it back

One `DragInteraction` moves the page. It lies around the whole page, the list included. The list scrolls
first, and a `ScrollHandoffController` gives the finger to the same drag once the list stands at its start, or
while the page is still on its way, so a page that opens can be caught by its rows.

## Accessibility

- A `GlassZoomSource` reads as a button and opens on a tap, on Space and on Enter. Escape, Back and a screen
  reader's dismiss close the page.
- Under Reduce Motion the page fades in where it stands. A finger still moves it.
- On Android the back gesture moves the page: `PresentedProgress` follows it.

## Take it further

- Another way through the room between the two is another `body`: an arc, or a width that comes before the height.
- Give the plates and the page a [`Matched`](motion/matched) with one `id` for a part that both show.
- Menus, alerts, sheets and rows of the same app take its corners and its spring in their styles:
  [Four levels of customization](guide/customization).

The parts of this page: [presentations](motion/presentations), [outlines](glass/outlines) and
[a list that pulls what holds it](motion/scroll#let-a-list-pull-what-holds-it).
