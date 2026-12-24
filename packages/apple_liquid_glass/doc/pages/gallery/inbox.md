---
title: Inbox
words: conversations, conversation list, pinned, long press to drag, hold to drag, drag after a long press, reorder grid, ReorderableGridView, LongPressDraggable
---

# Inbox

A list of conversations with swipe actions on both sides, under a grid of pinned ones that a held finger drags into another order.

*Recording: A finger holds a round picture among the pinned chats. It grows, follows the finger two places on, and the others slide into the gap. A row of the list below is swiped to the right, a tap on Pin sends it up into the grid, and the rows below close up.*

`Chat` is the part to replace. `PinnedChats` takes any list and hands back a new one in the new order.

## How it is built

### Hold first, then drag

The grid scrolls with the page, so a finger that moves at once has to scroll. A `LongPressInteraction` waits
for a finger that stays, and `Interaction.sequenced` hands the rest of the same touch to a
`DragInteraction`:

`website/demos/lib/demos/blocks/inbox.dart`

- `slop: 0` lets the picture follow from the first point. The hold has settled what the finger wants.
- The drag starts when the finger moves. One that lifts without moving ends the hold alone, so `_drop` runs
  from `onCommit` as well.
- `LayoutMotion` moves the others out of the way. [Let a finger
  reorder](motion/layout#let-a-finger-reorder) says how.

### A change on a spring

`website/demos/lib/demos/blocks/inbox.dart`

One `withSpring` moves all that the change touches: the row that leaves, the rows that close up, and the
grid, which gets a picture more. A `MotionSize` around the grid lets the list below ride along when a
line is added.

### Two sides of a row

`website/demos/lib/demos/blocks/inbox.dart`

The first action of a side is the one that a long swipe runs. `leading` and `trailing` follow the reading
direction.

## Accessibility

A screen reader offers "Move back" and "Move on" on each pinned chat, and the swipe actions as actions of
the row. The rows grow with the text size, and the grid cuts long names short.

## Take it further

- Open the conversation from a row or a picture: a `PressInteraction` with
  `role: InteractionRole.content` goes before the hold in the list of gestures. [Chat](gallery/chat) is
  the page to open.
- In a wide window, stand the inbox beside the conversation with a [split view](widgets/split-view).

The widgets of this page: [swipe actions](widgets/swipe-actions), [list](widgets/list),
[badge](widgets/badge), [layouts that animate](motion/layout) and
[presses, drags and holds](motion/gestures).
