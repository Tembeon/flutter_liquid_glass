---
title: Arrangements and panes
words: TwoPane, inspector, side by side
---

# Arrangements and panes

Lays two children side by side, stacked, one alone or one over the other, by the size of the window, and gives each the safe area of its own part.

*Recording: A music player in a window 1000 points wide: the cover with glass playback controls takes the left 60 percent, the list of coming songs the rest.*

## Use it

`GlassArrangement` is for two parts of one screen: a video and its comments, a cover and its queue, a
canvas and its inspector. It places a `primary` and a `secondary` child and gives each a safe area
that fits where it stands. It draws nothing: no divider, no background, no glass.

Reach for a [split view](widgets/split-view) when the narrow window should turn into a stack of
pages with a back button, or when a hand should move the line.

`layout` is a `GlassArrangementLayout`. The default splits the room in equal halves in a regular
window and shows only the primary in a compact one. Regular and compact are the window's [size
class](guide/environment) across: tablet and desktop windows are regular from 668 points, a phone
only in a wide landscape.

The types that size a split, such as `GlassSplitProperties`, live in a library of their own:

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
```

## Side by side, or stacked

The same player on a phone:

*Recording: The player on a phone: the cover on top, the list of songs under it.*

A split follows the window's horizontal size class, and `axes` says along which axes it may split:

| `axes` | Regular window | Compact window |
| --- | --- | --- |
| `Axis.horizontal`, the default | side by side, primary leading | one child alone |
| `Axis.vertical` | the primary alone | stacked, primary on top |

Give both for side by side in the one and stacked in the other, which hides neither child.

**It is the window that counts** An arrangement in a narrow part of a wide window still splits. Wrap it in a
  `GlassEnvironmentOverride` with a compact size class where it should follow its own width. The
  columns of a [split view](widgets/split-view) already give their content the class of their width.

On a fold that stands half open, or a hinge, side by side means on either side of the crease: the
children take the two halves, whatever widths you set, and nothing of them lies on the fold.

### Which child stays alone

In a split along the horizontal axis, the child with the higher `layoutPriority` does, and the primary
on a tie. A vertical one always keeps the primary. The hidden child keeps its state, is laid out at
zero size, paints nothing, takes no touch and is skipped by screen readers.

```dart
const GlassArrangementLayout.split(
  secondary: GlassSplitProperties(layoutPriority: 1),
)
```

A child can ask what became of it. `GlassArrangement.maybeStateOf` gives its `GlassArrangementState`,
and rebuilds the child only when that changes. A player can stop drawing its animated cover while
nobody sees it:

```dart
Builder(
  builder: (context) {
    final shown = GlassArrangement.maybeStateOf(context)?.shown ?? true;
    return TickerMode(enabled: shown, child: const Player());
  },
)
```

## Set the widths

`GlassSplitProperties` holds a `width` for side by side and a `height` for stacked, each a
`GlassDimensionRange` with a minimum, a preferred length and a maximum. Set it on one child and the
other takes the rest. If both have one, the primary's counts. A range without a preferred length
starts from half.

*Recording: A photo editor with an inspector 340 points wide at the right. A finger drags the warmth slider and the photo warms.*

A length is a `GlassDimension`:

- `GlassDimension.fractional` is a share of the arrangement, 0.6 for 60 percent.
- `GlassDimension.absolute` is in points.
- `GlassDimension.intrinsic` is the child's own width or height. A list or anything else that scrolls
  has none, and asking for it fails an assertion.
- `GlassDimension.automatic` leaves it to the arrangement: equal halves.

The preferred length is held under the maximum first and over the minimum last, so the minimum wins
where they disagree.

### Give a child a bar

Give each child a `GlassPageScaffold` with a `GlassNavigationBar`, or a `GlassToolbar`, as you would a
page. Side by side or stacked, each bar stands over its own child, with its title and its buttons. The
first of them has the back button where the arrangement is a page pushed on another.

A child alone in a compact window has the page to itself, and its bar is the page's: push a page and the
buttons turn into those of the next one. As the window changes the bars go over with their children, in
the same frame.

To push pages inside one child, put a `Navigator` around it: they stay over that part and share a bar
there.

In an overlay both children fill the page and share its one bar, so give a bar to one of them.

## One over the other

`GlassArrangementLayout.overlay` gives both children the whole room, the primary on top. Touches the
primary does not take go through to the secondary.

*Recording: A glass card with the way to a cove lies over a full size photo of the coast.*

A new `layout` takes effect in the frame you set it, without an animation, as iOS does it. Both
children keep their state.

## Panes: a safe area for each part

Split a screen with a plain `Row` and each half still thinks it reaches both sides of the window. A
list in the left half pads its right side for a notch that is at the far end of the screen.

`GlassPane` tells a part which sides it reaches. In the picture the orange is what each half pads:

*Recording: Two rows of two boxes. In a plain Row each box pads both its sides. In GlassPanes only the outer sides are padded and the boxes meet in the middle.*

The children of a `GlassArrangement` are panes already. Use the widget where you place the parts
yourself. A pane places nothing; it corrects what its child reads:

- the safe area of `MediaQuery`,
- the keyboard, which a pane above the bottom edge does not see,
- the window buttons of an iPad window and the bar column of an iPhone Duo,
- where its bars start.

It doesn't change `MediaQuery.sizeOf`, which gives the size of the window in the children of an
arrangement too. Ask a `LayoutBuilder` for the size of the part.

`covered` is what lies over a side of the pane, such as a sidebar you draw over it. The child's safe
area is at least that wide there.

With a frame at hand, `GlassPane.frame` works the sides out from it. `within` is the size of the box
the frame lies in. This pane also writes the frame's size into the child's `MediaQuery`, and the
display features, such as a fold, in the child's own coordinates:

```dart
Positioned.fromRect(
  rect: frame,
  child: GlassPane.frame(frame, within: window, child: detail),
)
```

## Place children by the same law

`resolveGlassArrangement` is the rule without the widget. It takes a layout and a size and returns
`GlassArrangementFrames`, for a render object of your own or a test:

```dart
final frames = resolveGlassArrangement(
  const GlassArrangementLayout.split(
    primary: GlassSplitProperties(
      width: GlassDimensionRange(preferred: GlassDimension.fractional(0.4)),
    ),
  ),
  size: const Size(1000, 680),
  regularWidth: true,
);
expect(frames.primary, const Rect.fromLTWH(0, 0, 400, 680));
```

`primary` or `secondary` is null for a child the layout hides, and `primaryOnTop` is true in an
overlay. Pass `textDirection` to put the primary on the right in a right-to-left language, as the
widget does by itself, and `intrinsic` to answer for `GlassDimension.intrinsic`, which is 0 without it.

## Reference
