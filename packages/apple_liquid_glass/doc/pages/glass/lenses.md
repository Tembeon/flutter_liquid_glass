---
title: Lenses and magnifiers
words: magnifier, loupe, zoom lens, RawMagnifier
names: FlatGlassMagnifier, GlassLensContentLaw, GlassLensShadowLaw, GlassLensShadows, GlassLoupe, GlassMagnifier, GlassMagnifierDetails, LiquidGlassLensContent
---

# Lenses and magnifiers

Glass that lifts off what it covers and bends it. The lens under a selection, the thumbs of a switch and a slider, and a loupe that magnifies the page.

*Recording: A finger drags a round reading glass over a page of letters. The letters under it are larger, and they bend and split into colors at its rim.*

```dart
final _center = MotionValue(const Offset(230, 150));

@override
Widget build(BuildContext context) => GestureDetector(
  behavior: HitTestBehavior.opaque,
  dragStartBehavior: DragStartBehavior.down,
  onPanUpdate: (drag) => withSpring(
    Spring.interactive,
    () => _center.target += drag.delta,
    tracking: true,
  ),
  child: GlassLoupe(
    at: _center,
    open: const AlwaysStoppedAnimation(1),
    zoom: 1.7,
    size: const Size.square(184),
    lift: 0,
    shape: const LiquidOval(),
    child: const SizedBox.expand(),
  ),
);
```

The whole demo: [`lenses/reading_glass.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/lenses/reading_glass.dart).

A lens is a glass body with two states. At rest it is a platter, like the white thumb of a switch.
Lifted, it is clear glass that bends what lies under it. `GlassFrame.lift` takes it from one to the
other: 0 rests, 1 is lifted, and a spring may run past either end. Only the loupe has no rest: keep
its `lift` at 1, because at 0 it is a white platter over your text, and open it with
`GlassFrame.opacity`.

The platter takes the tint of its glass. Without one it is white, and that of a selection is a
translucent gray in dark, as in UIKit.

Bending takes liquid glass. Fake glass draws a lifted lens clear and lit, and flat glass as a
see-through platter with a rim, so a lens has to make sense by its place alone.

## Pick a lens

*Recording: Four lenses over colored stripes. A slider lifts them together: the platters of the selection and the two thumbs turn into clear glass that bends the stripes, and the loupe fades in as glass.*

```dart
late final _lifting = MotionSelection(() => GlassFrame(lift: _lift.value));
late final _opening = MotionSelection(
  () => GlassFrame(lift: 1, opacity: _lift.value),
);

Widget _sample(String name, GlassLens lens, Size size) => Column(
  mainAxisSize: MainAxisSize.min,
  spacing: 10,
  children: [
    CustomPaint(
      painter: const _Stripes(),
      child: SizedBox(
        width: 108,
        height: 90,
        child: Center(
          child: GlassSurface.live(
            role: GlassRole.lens,
            lens: lens,
            frame: lens.kind == GlassLensKind.loupe ? _opening : _lifting,
            child: SizedBox.fromSize(size: size),
          ),
        ),
      ),
    ),
    Text(name, style: const TextStyle(fontSize: 12)),
  ],
);
```

The whole demo: [`lenses/kinds.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/lenses/kinds.dart).

Give a surface `role: GlassRole.lens` and a `GlassLens`. Each one is measured from the control it is
named after:

Values of `GlassLensKind`:

- `selection`: The selection lens UIKit lifts out of a held tab bar or segmented control: lifted, it bends what lies under it, pulls in its surroundings and parts colors at its rim.
- `switchThumb`: A held switch's thumb: its glass bends and frosts what lies under it strongly as it starts to lift and is clear once lifted, pulling in its surroundings as a selection does.
- `sliderThumb`: A held slider's thumb: a small lens, as `switchThumb` is, that pulls nothing in.
- `loupe`: The loupe a text field raises over its caret: glass of its own that bends what lies under it straight in at its rim, pulls nothing in and parts colors at its rim. Draw it at `GlassFrame.lift` 1: its frame's `GlassFrame.opacity` is how far it is open.

- `GlassLensKind.small` is true for the two thumbs. Their glass is strongest right after it leaves the
  platter, then clears.
- `GlassLensKind.pulls` is true for a selection and a switch's thumb. They show a little of what lies
  outside their edge.

`GlassLens.restingShadow` is the shadow of the resting platter. It spreads as the lens lifts, until
glass has taken the platter's place.

## Choose something with it

*Recording: A strip of four photos, the chosen one bright and the others dimmed. A finger drags a glass lens from the first to the last and back, and each photo brightens and curves at the rim as the lens crosses it.*

```dart
Widget build(BuildContext context) => SizedBox(
  width: 340,
  child: RawGlassSelector(
    itemCount: _shots.length,
    selectedIndex: _shot,
    onChanged: (shot) => setState(() => _shot = shot),
    semanticLabel: 'Photo',
    itemLabels: [for (final (name, _) in _shots) name],
    layout: const SegmentedSelectorLayout(
      metrics: GlassSegmentedControlMetrics(height: 76, inset: 0, padding: 0),
    ),
    itemBuilder: (context, item) => ClipRRect(
      borderRadius: BorderRadius.horizontal(
        left: item.index == 0 ? _end : Radius.zero,
        right: item.index == _shots.length - 1 ? _end : Radius.zero,
      ),
      child: Image(
        image: _shots[item.index].$2.image,
        fit: BoxFit.cover,
        width: 85,
        height: 76,
        color: item.states.contains(WidgetState.selected)
            ? null
            : const Color(0x66000000),
        colorBlendMode: BlendMode.srcATop,
      ),
    ),
    builder: (context, details) => Stack(
      children: [
        Positioned.fill(
          child: GlassSurface.live(
            frame: details.body,
            child: const SizedBox.expand(),
          ),
        ),
        details.items(
          lens: GlassSurface.live(
            role: GlassRole.lens,
            lensContent: details.lensContent,
            frame: details.lens,
            child: const SizedBox.expand(),
          ),
        ),
      ],
    ),
  ),
);
```

The whole demo: [`lenses/film_strip.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/lenses/film_strip.dart).

[`image`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L14) is in a file beside this one.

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

```dart
final _at = MotionValue(Offset.zero);
final _open = MotionValue<double>(0);

late final List<Interaction> _interactions = [
  FollowInteraction.callbacks(
    onMoved: (t, position) {
      // The loupe slides along the curve, wherever the finger is over it.
      _at.target = Offset(position.dx, _heightAt(position.dx));
      withSpring(Spring.snappy, () => _open.target = 1);
    },
    onLeft: (t) => withSpring(Spring.snappy, () => _open.target = 0),
    role: InteractionRole.control,
  ),
];

@override
Widget build(BuildContext context) => InputRegion(
  interactions: _interactions,
  child: GlassLoupe(
    at: _at,
    open: _open,
    child: CustomPaint(
      size: _chart,
      painter: _Tide(GlassTheme.tintOf(context)),
    ),
  ),
);
```

The whole demo: [`lenses/loupe.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/lenses/loupe.dart).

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

- `LiquidGlassLensContent` goes around whatever you build for a lens. It reports the bend for the
  selected content, and costs one offscreen pass the size of the lens while it is lifted.
- `GlassLensShadows` goes on top. It draws the shadows of a lifted lens and nothing at rest.
- `FlatGlassMagnifier` draws a `GlassMagnifierDetails` with a plain `BackdropFilter`. For another one, the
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

Parameters of `GlassLoupe`:

- `at`: `ValueListenable<Offset>`, required. The spot it enlarges, in `child`'s coordinates.
- `open`: `ValueListenable<double>`, required. How far it is open: 0 gone, 1 open.
- `child`: `Widget`, required. The content the spot is in.
- `zoom`: `double`, by default `1.8`. How many times larger it shows the spot.
- `size`: `Size`, by default `TextLoupeMotion.size`. The size of the open loupe.
- `lift`: `double`, by default `TextLoupeMotion.lift`. How far above the spot the middle of the open loupe stands; 0 lays it over the spot, as a reading glass.
- `shape`: `LiquidShape?`. The loupe's shape: a capsule when null.

### GlassMagnifier

Parameters of `GlassMagnifier`:

- `frame`: `MotionSelection<GlassFrame>`, required. The frames of the body.
- `lens`: `MotionSelection<Matrix4>`, required. The magnification, in the coordinates of the view: a point of the page goes where it shows in the magnifier.
- `origin`: `Offset`, by default `Offset.zero`. Where the box `frame`'s frames are laid out in lies in the view, which `lens` counts.

### GlassMagnifierDetails

Fields of `GlassMagnifierDetails`:

- `frame`: `MotionSelection<GlassFrame>`. The frames of the body the magnifier fills.
- `lens`: `MotionSelection<Matrix4>`. The magnification, in the coordinates of the view: a point of the screen goes where it shows in the magnifier.
- `origin`: `Offset`. Where the box `frame`'s frames are laid out in lies in the view, which `lens` counts.
- `filter`: `ImageFilter`. The filter that magnifies and fades what lies under the body now.
- `reach`: `double`. How far past the body as drawn, in logical pixels, `filter` reads what lies under it now: the distance from the body to where `lens` takes its pixels from, both in the view, and the 2 pixels around each of them it samples.
- `clipper`: `CustomClipper<Path>`. Clips to the body of `frame`, following it.

- FlatGlassMagnifier: The flat renderer's magnifier: a backdrop filter of its own, whose magnification counts from the view's corner wherever it stands, in a row of a list too.
- GlassLensContentLaw: How a lifted lens shows what it selects, as iOS 27 does.
- GlassLensShadowLaw: The shadows iOS 27 gives a lifted lens: a ring shadow and a weak inner shadow, and no drop shadow.
- GlassLensShadows: Draws the shadows of the lifted lens `details` describes over its glass (`GlassLensShadowLaw`), in the brightness of the `GlassTraits` where it builds. It paints nothing at rest.
- GlassLoupe: A loupe over content of an app's own: a chart, a map, a photo, a line of small print. It shows the spot `at` in `child` enlarged, under the loupe's glass and clear of the finger.
- GlassMagnifier: What lies under `frame`'s body magnified as `lens` maps it, drawn by the renderer above (`GlassRenderer.buildMagnifier`).
- GlassMagnifierDetails: What a renderer needs to draw a magnifier: what lies under the body of `frame` at the place `lens` maps there, clipped to the body and faded with its `GlassFrame.drawnOpacity`.
- LiquidGlassLensContent: Bends what a control selects over the lifted lens `details` describes (`GlassLensContentLaw`) wherever liquid glass draws, and builds `child` as it is.
