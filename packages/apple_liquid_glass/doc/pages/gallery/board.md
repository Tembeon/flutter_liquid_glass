---
title: Board
words: kanban, trello, task board, columns, drag and drop, drag between lists, move between lists
---

# Board

A board of columns whose cards are carried from one into the other, and into a glass bin that swells under them.

*Recording: A card with a photo is lifted and let go lower in its column. Another is carried to the side of the screen, where the board scrolls, and lands between two cards of the next column. A third shrinks into a glass bin at the bottom, which swells while the card is over it.*

`Chore` is the part to replace, with `ChoreCard` that draws one. The page keeps a list of columns, each with a
list of chores.

## How it is built

### A column

`website/demos/lib/demos/blocks/board.dart`

- The list sits in a scroll view of its own, so a long column scrolls alone, and the room below its last card
  takes a drop too.
- `margin` is the room between the cards. A lifted card leaves it behind.
- The board around the columns is a `ListView` that scrolls sideways. It knows nothing of the cards; a card
  held at its side scrolls it all the same.

### One change

`website/demos/lib/demos/blocks/board.dart`

Every drop comes through here: within a column, into another, into the compost. While a card is carried
nothing changes, so an undo has one step to take back.

### The compost

`website/demos/lib/demos/blocks/board.dart`

Its `builder` hears of the lift with `MotionDropPhase.offered` and of the card over it with
`MotionDropPhase.over`. `reach` lets a card count that is let go a little beside it.

## Accessibility

A screen reader reads each card as one and offers "Move to Under way", "Move to Done" and "Move to Compost" on
it, with "Move up" and "Move down". They come from the `label` of each place. With a keyboard, Space picks a
card up, the arrows carry it and Space drops it.

## Take it further

- Select several cards and return them from `SliverMotionDragList.carries`: they gather in the hand.
- Save the board in `_drop`, and put the old columns back when that fails: the card flies home.
- Let a column refuse with `SliverMotionDragList.accepts`, such as one that has room for three.

[Drag and drop](motion/drag-and-drop) tells the rest. The other widgets of this page:
[page scaffold](widgets/page-scaffold), [surface](glass/surface) and
[layouts that animate](motion/layout).
