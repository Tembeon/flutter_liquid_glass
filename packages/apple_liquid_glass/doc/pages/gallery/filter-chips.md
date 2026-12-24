---
title: Filter chips
words: FilterChip, ChoiceChip, chip, filter
---

# Filter chips

A row of filters under the bar that narrows the list below. One chip opens a menu, the others are on or off, and one clears them all.

*Recording: A tap on By the lake colors the chip, a chip with a cross and the number 1 slides in before the others, and two cabins leave the list. A price is picked in a menu, one more cabin leaves, and a tap on the cross brings all five back.*

`Wish` and `Cabin` are the parts to replace. The rest works for any list with ids.

## How it is built

### The chips stay under the bar

`GlassSafeAreaBar` holds the row under the navigation bar, and the list scrolls beneath both. Each chip
is a small `GlassButton`, whose `isSelected` gives it the color of the app and tells a screen reader that
it is on:

`website/demos/lib/demos/blocks/filter_chips.dart`

The price is a `GlassPopUpButton`. Its `builder` returns the same small button, and passes on what the
menu needs. The clear chip is in the row only while there is something to clear. `MotionLayout` slides
the others aside for it.

The chips keep their order. A chosen chip that jumped to the front would move the next one away from a
finger on its way to it.

### One change moves both

`website/demos/lib/demos/blocks/filter_chips.dart`

`withSpring` reaches everything the `setState` moves. The chips take its spring. The rows and the card
around them move on the list's own, as an iOS table's do. `GlassSliverListSection` finds out what left from
its `ids`.

## Accessibility

The number of cabins stands in the bar's subtitle, a live region, so a screen reader says how many are
left after each tap. The clear chip reads as "Clear 2 filters".

## Take it further

- For more filters than fit, open a [sheet](widgets/sheet) from a chip at the start of the row.
- No match is a state of its own: show the `Notice` of [Loading, empty, offline](gallery/page-states)
  with a button that clears the filters.

The widgets of this page: [button](widgets/button), [pop-up button](widgets/pop-up-button),
[bars of your own](widgets/safe-area-bar), [list](widgets/list) and
[layouts that animate](motion/layout).
