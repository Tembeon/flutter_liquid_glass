---
title: Transitions
words: AnimatedSwitcher, AnimatedOpacity, AnimatedScale, AnimatedSlide, AnimatedRotation, FadeTransition, skeleton, shimmer, shake, marquee, running text, scrolling text, ticker
names: MotionHitPolicy, MotionIdle, MotionPose, MotionPosed, MotionReaction, MotionSemanticsPolicy, MotionTransition, MotionTransitionLayer, MotionVeil, MotionVisibility, Presence, PresenceStatus, RectVelocityTransform, SourceGeometryTransform, debugDrawnClocks
---

# Transitions

Move, scale, turn, fade and blur a widget from motion values, with no build, layout or repaint while it moves.

*Recording: A tap on React sends five round reactions up over a photo one after another. They grow, turn upright and sharpen, and go back the same way at the next tap.*

```dart
static const _hidden = MotionPose(
  offset: Offset(0, 46),
  scale: 0.2,
  rotation: -0.9,
  blur: 8,
  opacity: 0,
);

final _presences = [
  for (final _ in _icons)
    Presence(
      openAnimation: const Spring(bounce: 0.45),
    ),
];

late final _poses = [
  for (final presence in _presences)
    presence.select(
      (presence) => MotionPose.lerp(
        _hidden,
        MotionPose.identity,
        presence.progress,
      )!.wornUnder(presence.traits),
    ),
];
var _open = false;

void _toggle() {
  _open = !_open;
  final t = _presences.first.clock.now;
  for (final (i, presence) in _presences.indexed) {
    presence.turn(t, shown: _open, delay: _open ? i * 0.045 : 0);
  }
}
```

The whole demo: [`transitions/reactions.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/transitions/reactions.dart).

`MotionTransition` draws its child with an offset, a scale, a rotation, an opacity and a blur, each
from a listenable you give it. While they move, it updates the layer the child is painted in and
nothing else. The child isn't built, laid out or painted again, so a card full of text moves as
cheaply as an icon. Use it where Flutter has `FadeTransition`, `ScaleTransition` and
`SlideTransition`, and wherever a spring moves more than one of those at a time.

## Let the build say how it looks

A picked cover stands out, a chevron points down, a badge is there or not: the look follows from the state,
and nothing drags it. Give `MotionPosed` the look as a `MotionPose`, and it moves there whenever a build
says another one:

*Recording: Five photo covers in a row. The tapped one rises, tilts and grows while the others step back; tapping another in the middle of it turns both around.*

```dart
Widget _cover(Photo photo) => GestureDetector(
  onTap: () => _pick(photo),
  child: MotionPosed(
    pose: switch (_picked) {
      null => MotionPose.identity,
      final picked when picked == photo => const MotionPose(
        offset: Offset(0, -16),
        scale: 1.18,
        rotation: -0.07,
      ),
      _ => const MotionPose(scale: 0.88, opacity: 0.5),
    },
    animation: Spring.bouncy,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image(
        image: photo.image,
        width: 72,
        height: 96,
        fit: BoxFit.cover,
      ),
    ),
  ),
);
```

The whole demo: [`transitions/picked.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/transitions/picked.dart).

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

There is no value to keep and nothing to start. The state changes in a plain `setState`, or in a parent
that hands down something new, a stream's latest reading for one. A change in the middle goes on from
where the child is, at the speed it has, which `AnimatedScale` and its kin don't do.

- `from` lets the child enter: the first build draws it in that pose, and it moves to `pose` from there.
- `delay` holds a change back, for the second and third of a few that enter together. For the children of
  a list, let [the layout](motion/layout#bring-the-first-ones-in-one-after-another) do it.
- `onEnd` says that the child has come to rest in its pose, the entrance included. Take what has faded
  out of the tree there: `onEnd: () => setState(() => _there = _shown)`. A change turned around on the
  way has no end of its own, so what comes back in the middle of its fade stays.
- A `withSpring` around the `setState` replaces the `animation`, and `withoutAnimation` jumps.
- Under Reduce Motion the child stands in the new pose at once and only its opacity changes on the way. A
  chevron that turned still points down.

When a finger moves it, or one value drives several things, keep the value yourself and draw it with
`MotionTransition`.

## Answer a change with a movement

Sometimes nothing about the look has changed, but something has happened: a password was wrong, a thing went
into the bag. `MotionReaction` plays a movement when its `trigger` is another one than in the build before,
and a haptic with it:

*Recording: A tapped heart fills and bounces. Each tap on Add to bag makes the bag beside it crouch, hop and land.*

```dart
static const _hop = MotionKeyframes(
  duration: 0.6,
  mode: KeyframeMode.cubic,
  stops: [
    KeyframeStop(0, MotionPose.identity),
    KeyframeStop(0.15, MotionPose(scale: 0.88)),
    KeyframeStop(
      0.45,
      MotionPose(offset: Offset(0, -22), rotation: 0.12, scale: 1.08),
    ),
    KeyframeStop(0.75, MotionPose(scale: 0.94)),
    KeyframeStop(1, MotionPose.identity),
  ],
);

Widget _heart() => MotionReaction(
  trigger: _liked,
  when: (before, liked) => liked,
  effect: const BounceSymbolEffect(),
  haptic: MotionHaptic.lightImpact,
  child: _Icon(
    _liked ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
    color: _liked ? GlassColors.systemPink : GlassColors.secondaryLabel,
  ),
);

Widget _shoppingBag() => MotionReaction.keyframes(
  trigger: _bag,
  keyframes: _hop,
  haptic: MotionHaptic.success,
  alignment: Alignment.bottomCenter,
  child: const _Icon(CupertinoIcons.bag_fill, color: GlassColors.systemBlue),
);
```

The whole demo: [`transitions/bag.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/transitions/bag.dart).

- `effect` is a ready movement: a `BounceSymbolEffect`, a `WiggleSymbolEffect` for a shake or a
  `RotateSymbolEffect`, on any widget, not only an icon. The effects that last, such as a
  `PulseSymbolEffect`, are for a [`MotionSymbol`](motion/text-and-symbols).
- `MotionReaction.keyframes` plays one of your own, as `MotionKeyframes` of poses. It has to end in
  `MotionPose.identity`, and a debug build tells you when it doesn't.
- `when` picks the changes that count. The heart above bounces for a like and keeps still when it is taken
  back.
- A second change doesn't cut the first off. Keyframes add to those still going, and an `effect` waits for the
  one before it. With three under way, a further change plays only its haptic.

The first build plays nothing. For something that can happen twice in a row, such as a wrong password, count:
`trigger: attempts` changes each time, where a flag that is already set doesn't.

Under Reduce Motion only the opacity of the movement is left. Most have none, so the haptic is what remains;
say what happened in words as well.

## Keep something moving

A placeholder that pulses, a balloon that drifts, a record that turns: `MotionIdle` plays one cycle of
keyframes over and over. Here it holds the place of a card that is still loading, and a
[`MotionContentTransition`](motion/text-and-symbols#swap-one-thing-for-another) puts the card there:

*Recording: A gray placeholder of a photo and two lines pulses until a tap blurs it into the card of a walk along the cliffs.*

```dart
static const _pulse = MotionKeyframes(
  duration: 0.8,
  autoreverses: true,
  curve: Curves.easeInOut,
  stops: [
    KeyframeStop(0, MotionPose.identity),
    KeyframeStop(1, MotionPose(opacity: 0.4)),
  ],
);

Widget _card() => MotionContentTransition(
  child: _loaded
      ? const _Details(key: ValueKey('details'))
      : const MotionIdle(
          key: ValueKey('placeholder'),
          keyframes: _pulse,
          child: _Placeholder(),
        ),
);
```

The whole demo: [`transitions/loading.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/transitions/loading.dart).

The cycle has to lead back to its start. Give the first and the last stop the same pose, or set
`autoreverses`, or end in a rotation of `2 * pi`; a debug build tells you when the child would jump.

With `active` you stop and start it. It eases to rest from where it is, back to the nearest whole turn if it
turned, and eases in from rest again.

An endless animation costs a frame of the whole screen for each of its own. `MotionIdle` stands still while
nobody can see it, in a row that has scrolled away or under another page, and an inactive one asks for
nothing. Under Reduce Motion only the opacity of the cycle plays: the placeholder still pulses, the balloon
stands.

### A title that runs

A marquee, for the name of a song that is longer than its line, is the title twice in a row that nobody can
scroll. The row moves by half its own width and starts over where the second copy stands on the place of the
first, so you never measure the text. `MotionIdle` would refuse the jump back, so play the keyframes yourself:

```dart
class RunningTitle extends StatefulWidget {
  const RunningTitle(this.title, {super.key});

  final String title;

  @override
  State<RunningTitle> createState() => _RunningTitleState();
}

class _RunningTitleState extends State<RunningTitle> {
  late final _run = KeyframeValue<MotionPose>(
    clock: MotionClockScope.of(context),
    startTime: MotionClockScope.of(context).now,
    keyframes: const MotionKeyframes(
      duration: 9,
      repeatCount: double.infinity,
      stops: [
        KeyframeStop(0, MotionPose.identity),
        KeyframeStop(0.2, MotionPose.identity),
        KeyframeStop(1, MotionPose(offsetFraction: Offset(-0.5, 0))),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (GlassTraits.of(context).reduceMotion) {
      return Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis);
    }
    final once = Padding(
      padding: const EdgeInsetsDirectional.only(end: 40),
      child: Text(widget.title, maxLines: 1, softWrap: false),
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: VisibleTickerMode(
        child: MotionTransition(
          pose: _run,
          child: Row(children: [once, ExcludeSemantics(child: once)]),
        ),
      ),
    );
  }
}
```

It always moves: show it for a title you know to be long, and a plain `Text` for the others. In a
right-to-left language the row runs the other way, to an `offsetFraction` of 0.5.

## Move a widget

Give it the properties that change and leave out the rest. A property that isn't set, or stands at
its neutral value, costs nothing: an opacity of 1 makes no opacity layer.

```dart
MotionTransition(
  offset: place,
  scale: lift,
  opacity: shown,
  child: card,
)
```

Scale and rotation turn about `alignment`, the center unless you say so. `rotation` is in radians,
`blur` is a sigma in logical pixels. `translateX` and `translateY` add to the offset, and `scaleX`
and `scaleY` to the scale, for a drag along one axis with a value of its own.

Any `ValueListenable` will do: a `MotionValue`, a `MotionSelection` that works one out from several,
a `KeyframeValue`, an `Animation` of Flutter's own. Blur is the one property to be careful with: the
GPU filters the child again in every frame in which the sigma isn't 0.

## Put a look in one value

A `MotionPose` is an offset, a scale, a rotation, an opacity and a blur together. Describe how
something looks while it is away, and let `MotionPose.lerp` find everything between that and
`MotionPose.identity`, where the widget looks as built. The reactions above do it with one hidden
pose for five icons.

`offsetFraction` moves by a share of the child's own size, so `Offset(0, 1)` is one height down
whatever the height is. `compose` puts one pose on top of another: moves and turns add, scales and
opacities multiply, and blurs combine. A `MotionTransition` given a `pose` and single values wears
both that way.

A pose doesn't know about Reduce Motion. `wornUnder` answers what is left of it for a person who
asked for less, which is the opacity, and the reactions pass every pose through it.

## Know whether it is there

What comes and goes has four states, and the interesting bugs live in the two between. `Presence`
keeps them for you: `open` and `leave` send its `progress` to 1 and to 0, from wherever it is, each
on an animation of its own. `turn` picks one of the two:

```dart
final presence = Presence(
  openAnimation: Spring.bouncy,
  leaveAnimation: Spring.smooth,
);
var open = false;

void toggle() {
  open = !open;
  presence.turn(presence.clock.now, shown: open);
}
```

Its commands take the time first. Without a `leaveAnimation` it leaves on the `openAnimation`. Under
Reduce Motion both give way to their calmer alternatives, if they have one: see
[Reduce Motion](motion/reduce-motion).

`status` names the state:

Values of `PresenceStatus`:

- `hidden`: At rest at 0.
- `opening`: Heading to 1.
- `shown`: At rest at 1.
- `leaving`: Heading to 0.

`isShown` and `isHidden` are true only once it has come to rest. A toggle that asks `isShown` ignores
a tap while the thing is still opening, which is why the one above keeps a `bool`. What they are good
for is building something only while there is something to see:

```dart
late final gone = presence.select((presence) => presence.isHidden);

Widget build(BuildContext context) => ValueListenableBuilder(
  valueListenable: gone,
  builder: (context, gone, _) => gone ? const SizedBox.shrink() : panel,
);
```

This builds twice in a whole visit, once as the panel comes and once when it has left.

`progress` runs past 1 on a bouncy spring, which is what a scale wants. `opacity` is the same number
kept from 0 to 1. For a gesture that pulls the thing out by hand, `hold` puts the progress under the
finger. It doesn't decide where the thing ends: when the finger lifts, pass its speed on with
`setVelocity` and call `open` or `leave`. `snap` skips the animation.

`Presence` is a `Motion`, so a larger one can own it: see
[Motions as pure classes](motion/motions).

## Let the neighbors make room

`width` and `height` are different. They take part in the layout of the parent, which moves the
siblings in every frame:

*Recording: A boarding pass opens at a tap and shows its bar code, pushing the two lines below it down. A second tap closes it.*

```dart
final _height = MotionValue<double>(70);
late final _details = MotionSelection(
  () => Ramp.fraction(_height.value, 90, 190),
);

void _toggle() => withSpring(
  Spring.snappy,
  () => _height.target = _height.target == 70 ? 190 : 70,
);

@override
Widget build(BuildContext context) => Column(
  mainAxisSize: MainAxisSize.min,
  spacing: 10,
  children: [
    GestureDetector(
      onTap: _toggle,
      child: MotionTransition(
        height: _height,
        borderRadius: BorderRadius.circular(20),
        child: _Pass(details: _details),
      ),
    ),
    const _Stub('Gate opens at 18:05'),
    const _Stub('Seat 14A, window'),
  ],
);
```

The whole demo: [`transitions/boarding_pass.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/transitions/boarding_pass.dart).

A `MotionValue` knows where it is going, so the child is laid out once, at that size, and clipped to
the size the value has now, with `borderRadius` for the corners of the clip. Any other listenable
only knows its present value, and the child is laid out at it in every frame.

What shrinks is laid out small from the start, while the clip is still large. The pass above keeps
its full height in an `OverflowBox` and lets the clip cut it.

Width and height are the one part of a transition that costs a layout per frame. For a change of a
whole layout use a [MotionLayout](motion/layout), and for a child whose size you don't know a
[`MotionSize`](motion/layout#let-a-box-grow-with-its-content).

## Touches and screen readers

While it moves, the child takes touches where it is drawn. `hitPolicy` changes that:

Values of `MotionHitPolicy`:

- `drawn`: Where it is drawn, as `RenderTransform` hits its child: a press lands on what is under the finger.
- `model`: Where its values head: the place and look it rests at once they arrive, as UIKit hit-tests a view's model layer while it animates. A value with no target of its own, such as a selection, counts where it is drawn.
- `none`: Nowhere until it rests, and a press where it is drawn reaches nothing under it either, as UIKit drops a touch on a view that animates without `allowUserInteraction`. Its ancestors still hear it, as they hear a press an `AbsorbPointer` takes.

A screen reader hears of the child once it has come to rest, so its focus doesn't chase a moving
frame; `semanticsPolicy` can ask for every frame. A child whose opacity has gone to 0 is left out for
screen readers, and under one percent it takes no touches. You don't have to unmount it for that.

Inside a muted `TickerMode`, such as a page under another one, the child stays as it is and catches
up when the page comes back.

## Show and hide in place

`MotionVisibility` turns a subtree on and off from a `ValueListenable<bool>`. The child stays built
and laid out, with its state, and a change costs a paint. Choose it over an `if` in the build when
the thing flips often, such as a clear button in a field:

```dart
MotionVisibility(
  visible: hasText,
  child: const ClearButton(),
)
```

Hidden, it isn't painted, read or touched. Each has a switch: `maintainPaint`,
`maintainInteractivity` and `maintainSemantics`. The child keeps its place in the layout, a text
field in it keeps the focus, and its animations run on. It switches at once; to fade, use a
`MotionTransition` with an `opacity`.

## Drive more than a layer

Paddings, colors and decorations aren't part of a layer. [MotionDriven](motion/values#draw-it)
updates them on the render object that draws them.

A render object of your own can wear the same looks through a `MotionTransitionLayer`: `update` it
with a transform, a clip, an opacity and a blur, and it makes only the engine layers it needs.
`SourceGeometryTransform` and `RectVelocityTransform` carry a rectangle and its speed through such a
transform, for a flight that starts in one coordinate space and ends in another.

A render object that fades, blurs or clips a child with layers of its own says so by `MotionVeil`:
`MotionVeil.fadeOf` answers how much of the child it draws, as `applyPaintTransform` answers where, and
`MotionVeil.blursOrClips` whether anything else comes between. What grew out of a source in that child
then goes back into it as faint as the child is, and flat glass that fuses with its neighbors draws the
common body in there. The library's own transitions and pages answer it, and Flutter's `Opacity`,
`FadeTransition` and their slivers are known without it.

## Reference

### MotionPosed

Parameters of `MotionPosed`:

- `pose`: `MotionPose`, required. How `child` looks once it has come to rest.
- `from`: `MotionPose?`. The look the child enters from, or null for one that is there from the start.
- `animation`: `MotionAnimation`, by default `Spring.smooth`. The `MotionAnimation` a change made outside a transaction runs on.
- `delay`: `double`, by default `0`. Seconds a change waits before it sets out, the entrance included.
- `alignment`: `AlignmentGeometry`, by default `Alignment.center`. The point the child scales and turns about.
- `hitPolicy`: `MotionHitPolicy`, by default `MotionHitPolicy.drawn`. Where the child takes touches while it moves: by default where it is drawn.
- `semanticsPolicy`: `MotionSemanticsPolicy`, by default `MotionSemanticsPolicy.atRest`. When accessibility reads the child while it moves: by default once it rests.
- `onEnd`: `VoidCallback?`. Called each time `child` has come to rest in `pose`, the entrance included, at the end of that frame.
- `child`: `Widget?`. The widget below this widget in the tree.

### MotionReaction

Parameters of `MotionReaction`:

- `trigger`: `T`, required. What the movement answers to: another value, compared by `==`, plays it.
- `effect`: `DiscreteSymbolEffect`, required. The ready movement played; null in a `MotionReaction.keyframes`.
- `when`: `bool Function(T before, T now)?`. Whether a change from one trigger to the next plays, every change when null: `when: (before, liked) => liked` leaves an unlike still.
- `haptic`: `MotionHaptic?`. The haptic played with the movement, none when null.
- `alignment`: `AlignmentGeometry`, by default `Alignment.center`. The point the child scales and turns about.
- `child`: `Widget?`. The widget below this widget in the tree.

### MotionIdle

Parameters of `MotionIdle`:

- `keyframes`: `MotionKeyframes<MotionPose>`, required. One cycle of the movement.
- `active`: `bool`, by default `true`. Whether the child moves, or rests.
- `alignment`: `AlignmentGeometry`, by default `Alignment.center`. The point the child scales and turns about.
- `child`: `Widget?`. The widget below this widget in the tree.

### MotionTransition

Parameters of `MotionTransition`:

- `offset`: `ValueListenable<Offset>?`. The translation of the child.
- `translateX`: `ValueListenable<double>?`. A horizontal translation added to `offset`.
- `translateY`: `ValueListenable<double>?`. A vertical translation added to `offset`.
- `scale`: `ValueListenable<double>?`. A uniform scale about `alignment`.
- `scaleX`: `ValueListenable<double>?`. A horizontal scale about `alignment`, on top of `scale`.
- `scaleY`: `ValueListenable<double>?`. A vertical scale about `alignment`, on top of `scale`.
- `rotation`: `ValueListenable<double>?`. A rotation about `alignment`, in radians.
- `alignment`: `AlignmentGeometry`, by default `Alignment.center`. The pivot point for `scale`, `scaleX`, `scaleY`, and `rotation`.
- `opacity`: `ValueListenable<double>?`. The opacity, from 0 to 1.
- `blur`: `ValueListenable<double>?`. The blur sigma, in logical pixels.
- `pose`: `ValueListenable<MotionPose>?`. A whole look, worn on top of the single values; its pivot is `alignment` and its `offsetFraction` is of this widget's size.
- `width`: `ValueListenable<double>?`. The width this widget takes in its parent's layout.
- `height`: `ValueListenable<double>?`. The height this widget takes in its parent's layout.
- `borderRadius`: `BorderRadiusGeometry?`. The corners of the clip, which applies when this is set or when `width` or `height` size the widget.
- `hitPolicy`: `MotionHitPolicy`, by default `MotionHitPolicy.drawn`. Where the child takes touches while its values move: by default where it is drawn, as `RenderTransform` hits its child. Under `MotionHitPolicy.model` a `MotionValue` counts at its target; any other listenable, a selection of one included, counts where it is drawn.
- `semanticsPolicy`: `MotionSemanticsPolicy`, by default `MotionSemanticsPolicy.atRest`. When accessibility reads the child while its values move: by default once they rest.
- `child`: `Widget?`. The widget below this widget in the tree.

### MotionPose

Fields of `MotionPose`:

- `offset`: `Offset`. A move, in logical pixels.
- `offsetFraction`: `Offset`. A move in fractions of the content's own size, added to `offset`: `Offset(0, -1)` moves content up by its height.
- `scale`: `double`. A uniform scale about the pivot.
- `rotation`: `double`. A turn about the pivot, in radians.
- `opacity`: `double`. The opacity, from 0 to 1.
- `blur`: `double`. The blur sigma, in logical pixels.
- `isIdentity`: `bool`. Whether this pose changes nothing.

- MotionHitPolicy: Where content that moves takes touches while it moves.
- MotionIdle: Moves `child` through `keyframes` over and over while `active`: a placeholder that pulses until its content is there, a balloon that drifts, a record that turns while it plays.
- MotionPose: How a piece of content looks at one moment of a motion: moved, scaled and turned about a pivot of its own box, faded and blurred.
- MotionPosed: Draws `child` in the `pose` the build gives it, and moves it there whenever a build gives it another one.
- MotionReaction: Plays a movement on `child`, and a `haptic` with it, each time a build gives it another `trigger`: a field that shakes at a wrong password, a heart that bounces when it is liked, a price that hops when it drops.
- MotionSemanticsPolicy: When accessibility reads content that moves.
- MotionTransition: Moves, scales, rotates, fades, blurs, clips and sizes its child from listenable values without building, laying out or repainting the child.
- MotionTransitionLayer: The composited layer of a box that draws its child where a motion puts it: one layer that adds a transform, a clip, an opacity and a blur to the scene, each only while it is not identity, and keeps each engine layer for retained rendering.
- MotionVeil: A render object that draws a child through a fade, a blur or a clip of its own.
- MotionVisibility: Shows or hides [`child`](https://api.flutter.dev/flutter/widgets/SingleChildRenderObjectWidget/child.html) as a listenable value changes, without building.
- Presence: A progress from 0 (hidden) to 1 (shown) on an open animation and a leave animation, turning from where it stands, a spring with its velocity.
- PresenceStatus: Where a `Presence` stands.
- RectVelocityTransform: A `RectVelocity` in the coordinates of a transform.
- SourceGeometryTransform: A `SourceGeometry` in the coordinates of a transform.
- debugDrawnClocks: The clocks of the motions `box` draws its child from now, when it draws its child where a motion puts it: a `MotionTransition`, a child of a `MotionContentTransition`, an item of a `MotionLayout` or a `SliverMotionList`, or a `Matched` while the identity flies into it or cross-fades into or out of it. Any other render object answers none, as does every one in a release build.
