---
title: A player to pull up
words: lyrics, karaoke, mini player, miniplayer, sliding_up_panel, drag to open, pull up, interactive transition, expanding player
---

# A player to pull up

A mini player that a finger pulls open over the whole app, or a tap. The cover goes along to its place, the lyrics follow the song, and a flick down puts it away.

*Recording: A finger pulls a glass mini player up from the foot of the dunes. It grows into a page under the finger, its cover grows with it, and it opens to the whole screen as the finger lets go. A line of the lyrics is bright, then the next. A flick down shrinks the player back into its bar.*

`Photo` is this site's set of pictures. Put an image of yours in its place.

## How it is built

### A bar that opens a page

The mini player is a `GlassZoomSource`, and `onOpen` makes the page that zooms out of it. That gives you
the tap, the keyboard, the screen reader and the drag that closes the page. `pullToOpen` adds the finger
on the way up:

`website/demos/lib/demos/blocks/pull_up_player.dart`

The page is pushed as the pull begins, and the same touch goes on into it. The top of the page stays under
the finger, up and down again. A short flick is enough to open it, and a finger that rested before it
lifted counts as no speed. [Open it by a finger](widgets/page-route#open-it-by-a-finger) has the rules.

Once the player covers the screen, the page below stops drawing, its glass included.

### The cover goes along

The bar and the page show the same cover, each in its own layout. Give both a `Matched` with the same
`id`, and the two are one cover that grows with the page:

`website/demos/lib/demos/blocks/pull_up_player.dart`

Nothing measures where it stands, so the layouts are free to change with the window.
[Matched geometry](motion/matched#parts-of-a-page-that-zooms) has more.

### The lyrics

Each line is a `MotionPosed` that says where it stands from the line that is sung. A new line is one build,
and the springs do the rest:

`website/demos/lib/demos/blocks/pull_up_player.dart`

## Accessibility

- The bar is one button to a screen reader and to the keyboard, and opens as on a tap. Escape, Back and a
  screen reader's dismiss close the player.
- The page below is hidden from screen readers while the player is up.
- With Reduce Motion a tap fades the player in. A finger still moves it.

## Take it further

- Put the mini player in the `bottomAccessory` of a `GlassTabScaffold`. The scaffold draws the glass for it, so
  leave out the `GlassSurface`.
- Give the player a list. A swipe down that begins at its top takes the page along.
- Give the bar a pause button. It keeps its taps, and a pull that starts on it still opens the player.
- For controls, a scrubber and a tint from the artwork, see [Now playing](gallery/now-playing).

The parts of this page: [page transitions](widgets/page-route), [matched geometry](motion/matched) and
[layout that moves](motion/layout).
