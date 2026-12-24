---
title: A chart to slide over
words: bar chart, line chart, graph, chart, sparkline, scrub
---

# A chart to slide over

Bars that tell their value to a finger. The value rides over the picked bar in a glass bubble, and the bars spring to another week.

*Recording: A finger slides over the bars of a week from right to left. The bar under it turns blue and a glass bubble with its value follows. A tap on Last week springs the bars to other heights and the average rolls to a new number.*

`DayChart` takes days with a name and a number, and draws with one painter. For axes, several series or
zooming, take a chart package and lay the bubble of this page over it.

## How it is built

### A finger, keys and a screen reader

`website/demos/lib/demos/blocks/scrub_chart.dart`

A `DragInteraction` starts once the finger has moved ten points. This chart picks from the moment it lands,
so it [follows the finger](motion/follow#hear-where-the-finger-is) with `FollowInteraction.callbacks`.
With the role of a control the chart waits for a scroll view to begin a scroll, so a page with a chart
still scrolls.

The `CommandInteraction` answers the arrow keys, Home and End, and a screen reader's swipe up and down.
Only the finger plays a tick.

### The bubble

`website/demos/lib/demos/blocks/scrub_chart.dart`

A layout delegate places the bubble, over the bar and never past the end of the chart. It is told to lay
out again by the value that moves, so nothing is built while it slides. The digits in it roll.

### The painter

Each bar has a `MotionValue` for its height, and one more says which bar is picked. The painter draws
again when one of them moves. A picked bar takes its color as the value comes near, so the color passes
from bar to bar:

`website/demos/lib/demos/blocks/scrub_chart.dart`

## Accessibility

The chart reads as one slider: "Steps, Sunday, 8,412". In a right-to-left layout the first day is at the
right, and the arrow keys follow. The bars of the other days have a lighter shade of the same color, so
nothing is told by color alone: the bubble and the letter below name the pick.

## Take it further

- Let go and return to today: call `_pick` in `onLeft`, beside `onMoved`.
- Draw a line in place of bars: the bubble needs only the middle of a day.

The parts of this page: [presses, drags and holds](motion/gestures), [MotionValue](motion/values),
[GlassSurface](glass/surface) and [segmented control](widgets/segmented-control).
