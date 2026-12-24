---
title: Loading, empty, offline
words: skeleton, shimmer, placeholder, empty state, error state, ContentUnavailableView, retry
---

# Loading, empty, offline

A page for each state its data can be in. Bones as tall as the rows to come, a notice with a way on, and the content, fading into one another.

*Recording: Gray bars breathe in place of a list. They fade into a crossed out wifi sign, the words You are offline and a button. A tap on Try again brings the bars back, and then four orders.*

Copy the file, give `OrdersPage` a `fetch` of your own and put your rows where `GlassListRow` is.
`Notice` and `Bone` need no change.

## How it is built

### One value for every state

`Load` is a sealed class, so the `switch` in the page has to answer for loading, failed, empty and
loaded. Leave one out and the code does not compile:

`website/demos/lib/demos/blocks/page_states.dart`

`MotionContentTransition` fades from one to the next because each is another widget, by type or by key.
The two notices have the same type, so they carry keys.

### Bones the size of the rows

A loading row is a `GlassListRow` too, with a `Bone` for each text. The bone holds an empty `Text`,
which is as tall as a line, so the rows keep their height when the texts arrive, at every text size:

`website/demos/lib/demos/blocks/page_states.dart`

A `KeyframeValue` starts from the beginning of the motion clock. All bones read that one clock, so those
of a row breathe together, and each row starts a little later than the one above. `VisibleTickerMode`
stops them while the page is covered, and under Reduce Motion they stand still.

### A notice says what to do

`website/demos/lib/demos/blocks/page_states.dart`

It scrolls once a large text size makes it taller than the page. The icon bounces once as it comes in.
The sizes are chosen by eye and not measured on iOS.

## Accessibility

The loading rows read as one label, "Loading your orders". That label and the title of a notice are live
regions, so a screen reader says them without being asked. The orders are not.

## Take it further

- Loading that takes less than a third of a second looks calmer without bones: wait that long before
  you show them.
- Add a [pull to refresh](widgets/refresh) that keeps the old orders on the page while new ones load.

The widgets of this page: [list](widgets/list), [button](widgets/button),
[content that swaps](motion/text-and-symbols) and [page scaffold](widgets/page-scaffold).
