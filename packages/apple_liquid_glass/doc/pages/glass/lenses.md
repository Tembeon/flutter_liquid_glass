---
title: Lenses and magnifiers
words: magnifier, loupe, zoom lens, RawMagnifier
---

# Lenses and magnifiers

Glass that lifts off what it covers and bends it. The lens under a selection, the thumbs of a switch and a slider, and a loupe that magnifies the page.

*Recording: A finger drags a round reading glass over a page of letters. The letters under it are larger, and they bend and split into colors at its rim.*

A lens is a glass body with two states. At rest it is an opaque platter, like the white thumb of a
switch. Lifted, it is clear glass that bends what lies under it. `GlassFrame.lift` takes it from one
to the other: 0 rests, 1 is lifted, and a spring may run past either end. Only the loupe has no rest:
keep its `lift` at 1, because at 0 it is a white platter over your text, and open it with
`GlassFrame.opacity`.

Bending takes liquid glass. Fake glass draws a lifted lens clear and lit, and flat glass as a
see-through platter with a rim, so a lens has to make sense by its place alone.

## Pick a lens

*Recording: Four lenses over colored stripes. A slider lifts them together: the platters of the selection and the two thumbs turn into clear glass that bends the stripes, and the loupe fades in as glass.*

Give a surface `role: GlassRole.lens` and a `GlassLens`. Each one is measured from the control it is
named after:

- `GlassLensKind.small` is true for the two thumbs. Their glass is strongest right after it leaves the
  platter, then clears.
- `GlassLensKind.pulls` is true for a selection and a switch's thumb. They show a little of what lies
  outside their edge.

`GlassLens.restingShadow` is the shadow of the resting platter. It spreads as the lens lifts, until
glass has taken the platter's place.

## Choose something with it

*Recording: A strip of four photos, the chosen one bright and the others dimmed. A finger drags a glass lens from the first to the last and back, and each photo brightens and curves at the rim as the lens crosses it.*

`RawGlassSelector` owns the part that is hard to get right: where the lens is, how it lifts, stretches
and lands, and which item it picked. You bring the items and the glass. A strip of photos, a row of
paint colors or a dial of hours all work the same way.

What a lens selects is drawn twice, dim under the glass and bright over it. The bright copy has to
bend at the rim as well, or it looks pasted on. That is what `lensContent` is for: the renderer puts
a `GlassLensContent` into it, and the selector paints the chosen item through that. Pass
`details.lensContent` on to the lens, as the strip does, and the photo curls at the edge. Only a
selection lens under full liquid glass reports a bend. A thumb, fake glass and flat glass leave it
empty, and the item is painted as it is.

To move a lens yourself, [Controls and lenses](motion/laws-controls) has the motion on its own, as
`LensMotion` and `SmallLensMotion`.

## Magnify your content

*Recording: A thin blue tide curve. A finger lands on it, a glass capsule springs up above the finger and shows the curve there enlarged. It slides along with the finger and shrinks back as the finger leaves.*

`GlassLoupe` lays a loupe over a chart, a map or a photo. `at` is the spot, in the content's own coordinates,
and `open` goes from 0 to 1 as it grows out of the spot. Both are listenables, so nothing is built while a
finger moves, and at 0 there is no loupe at all.

It stands above the finger, stays inside the window, and shows the right spot in a page that scrolls.
`zoom`, `size` and `shape` are yours to choose. With a `lift` of 0 it lies on the spot, as the reading glass
at the top of this page does.

The loupe is drawn over its child and past the child's edges. A clip around it cuts it off, and what is
painted later covers it, so leave it room or put it further up in the page.

## Draw the magnified picture yourself

`GlassLoupe` is two parts. `GlassMagnifier` is the one that enlarges: it shows what was painted before it
through a matrix, cut to the body of a frame. For a rim or a shape of motion of your own, lay it down and
draw over it, both from the same frame. The [brass loupe](widgets/edit-menu#change-the-loupe) of a text
field does.

Two things decide whether it lands where you expect:

- **Order.** It sees only what is painted before it. Put it after the page and before the glass.
- **Coordinates.** The matrix works in the coordinates of the whole view, and the frame in those of
  the box. Where the box begins elsewhere than the view, count the matrix from there, and hand that point
  over as `origin`.

Give the frame a `rect`, which also says how far around the glass the magnifier has to read. Without
one it reads nothing outside its own box, too little for a loupe that shows a spot beside itself.

Text fields have theirs built in: `GlassTextLoupe`, on the same two pieces. See
[Text fields](widgets/text-field).

## Draw a lens in your own renderer

A [renderer of your own](glass/custom-renderer) can keep the package's lens or part of it.

- `LiquidLensContent` goes around whatever you build for a lens. It reports the bend for the
  selected content, and costs one offscreen pass the size of the lens while it is lifted.
- `GlassLensShadows` goes on top. It draws the shadows of a lifted lens and nothing at rest.
- `FlatMagnifier` draws a `GlassMagnifierDetails` with a plain `BackdropFilter`. For another one, the
  details have the `filter`, the `clipper` that follows the body, and `reach`, how far outside the
  body the filter reads.

The laws behind the first two are there as numbers. `GlassLensContentLaw.bends` answers, for the short
side of a lens and its lift, how far content moves away from the rim and how deep that reaches. On a
lens 70 points high the outermost pixel shows what lies 14 points further in, and 11.2 points inside
the rim everything is in place. The answer is a list of `LiquidGlassContentBend`s, the one nearest to
the eye first.

`GlassLensShadowLaw` has two shadows. A ring lies 8 points below the outline and is 4 points wide,
and a weak inner shadow falls in from above:

| | Ring, light | Ring, dark | Inner shadow |
| --- | --- | --- | --- |
| Selection | 10 % | 10 % | 6 % |
| Thumbs | 15 % | 40 % | 6 % |
| Loupe | none | none | 6.5 % |

`GlassLensShadowLaw.ringOpacity` gives the ring's column, `GlassLensShadowLaw.ringAt` and
`GlassLensShadowLaw.innerAt` how strong each one is at a depth.

## Accessibility

- **Reduce Transparency.** A lifted lens stays glass and stops bending. The selected content still
  curves a little at the rim, as it does on iOS.
- **A magnifier is a picture.** Screen readers and touches go to the page under it, so nothing in it
  needs a label. Offer another way to read small print too: text that follows the system's text
  size.
- **A lens you drag** needs a way in without dragging. `RawGlassSelector` brings arrow keys and
  actions for screen readers. On your own control, add them.

## Reference

### GlassLoupe

### GlassMagnifier

### GlassMagnifierDetails
