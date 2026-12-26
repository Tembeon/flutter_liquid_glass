---
name: apple-liquid-glass-motion
description: >-
  Use when something should move, spring, follow a finger, drag, fling, morph,
  fly between places, be dragged into another list or react to a press in a Flutter app that has
  apple_liquid_glass in its pubspec.yaml, in place of AnimationController,
  AnimatedContainer, GestureDetector drags or Hero. Also for overlays of your
  own, haptics, Reduce Motion, an animation that jumps, restarts or drops its
  speed, and tests of motion frame by frame. Covers MotionPosed, MotionReaction,
  MotionLayout, SliverMotionDragList, MotionDropTarget, MotionValue, withSpring, Spring, MotionTransition, InputRegion, DragInteraction, Motion,
  Presentation, Matched and ManualMotionClock.
---

# Motion

The package has its own motion libraries, which its widgets are built on. They
are newer than what you were trained on. Look names up in the installed docs
before you write them, in the app's root (the first run takes up to half a
minute, later ones a second):

```sh
dart run apple_liquid_glass:docs show motion/values
dart run apple_liquid_glass:docs api MotionTransition Spring
dart run apple_liquid_glass:docs search "follow a finger and snap"
```

| To | Read |
| --- | --- |
| animate a value, pick a spring | `motion/values`, `motion/springs` |
| move, fade or scale a widget, shake it, let it pulse | `motion/transitions` |
| animate a layout, a list, a widget that changes places | `motion/layout`, `motion/matched` |
| drag and drop: a board, rows into folders, chips into a field | `motion/drag-and-drop` |
| a collapsing header, a parallax, a carousel | `motion/scroll` |
| take presses, drags, holds, keys | `motion/gestures`, `motion/input`, `motion/keyboard` |
| project a fling, resist past an end, snap | `motion/follow` |
| build a whole control, step by step | `motion/own-control` |
| show an overlay on a motion of your own | `motion/presentations`, `motion/motions` |
| roll digits, swap text or symbols | `motion/text-and-symbols` |
| use the exact motion of a switch, sheet or menu | `motion/laws` |
| test it | `testing/motion` |

The main import has the part most apps need. `TimingCurve`, `InputRegion`, the
interactions, `Motion`, `Presentation`, `Matched`, `MotionDriven`,
`SliverMotionList`, `MotionContentTransition`, `MotionNumericText` and
`ScrollHandoffController` come from `package:apple_liquid_glass/motion.dart`,
the `Raw*` cores from `package:apple_liquid_glass/raw.dart`, the test clock from
`package:apple_liquid_glass/motion/testing.dart`.

## Start with the widget that does it

Most motion needs no value of your own. These take what the build says, keep
their speed when it changes on the way, and build nothing per frame:

| What happens | Widget |
| --- | --- |
| a state changes how something looks | `MotionPosed(pose: ...)`, with `from` to enter and `onEnd` to leave the tree once faded |
| a number, color or size from a parent or stream moves | `MotionValueBuilder(value: ...)` |
| something happened: a shake, a bounce, a haptic | `MotionReaction(trigger: ..., effect: ...)` |
| something goes on: loading, playing | `MotionIdle(active: ..., keyframes: ...)` |
| content is replaced, a number changes | `MotionContentTransition`, `MotionNumericText` |
| content grows and pushes what is below | `MotionSize` |
| a tile of a grid gets larger or smaller | `MotionItemSize` around it |
| children come, go and change places | `MotionLayout`, `SliverMotionList` |
| a list comes in one row after another | the same, with `LayoutPlanner.flip(appears: true, stagger: 0.05)` |
| an item looks different by its place in a scroll view | `MotionScrollPosed(poseAt: ...)` |
| a drag of a list moves the card, player or page around it | `ScrollHandoffController.drag(drag)` as the list's controller |
| one thing goes from one place to another | `Matched` |
| a cheer or a coin flies from a button to a count, the button stays | `showMotionFlight(context, from: ..., to: ..., child: ...)` |
| a person carries things between lists | `SliverMotionDragList(items: ..., onDrop: ...)`, `MotionDragLayout` for a grid |
| a person carries rows between sections of a glass list | `GlassSliverListSection(ids: ..., drag: GlassListDrag<T>(onDrop: ...))` |
| a held thing opens the tab, segment or row it rests on | `MotionSpringLoading<T>` around them; `GlassTab(drop: GlassTabDrop(...))` takes it |
| a person puts a thing into a folder, onto a tab | `MotionDragSource(item: ...)` onto `MotionDropTarget(label: ..., onDrop: ...)` |

`MotionValueBuilder` and `MotionSize` grow calm by the `reduced` spring you give
them, the others by themselves. Take a `MotionValue` when a finger drives it or
several widgets draw it.

## How it works

- A value that moves is a `MotionValue<T>`. Setting its `target` jumps, which is
  right while a finger drives it. Setting it inside `withSpring(spring, () =>
  ...)` animates.
- A value sent elsewhere in flight goes on from where it is, at the speed it
  has. So never set it back to a start value, stop it first or wait for the
  last animation. A plain `TimingCurve` does lose the speed.
- On release, give the finger's speed to the value (`value.velocity =
  details.velocity`) before you spring it. Without it the motion stalls at the
  moment of letting go. A finger that rested before it lifted still reports the
  speed of its last moves: where the speed decides whether something opens or
  closes, take zero when `details.heldStill`.
- Draw a moving value with `MotionTransition`, which moves, scales, turns and
  fades one layer without a build, or with `MotionDriven`. A `setState` in
  every frame builds the page each time.
- Two fingers are a `PinchInteraction` in the region's list, before a
  `DragInteraction`, never a `ScaleGestureRecognizer`. Move what it zooms with
  `pinch.carry`, and put a `CommandInteraction(onAdjust: ...)` beside it for keys
  and screen readers.
- What answers from the moment a finger lands, such as a chart that reads out a
  value, is `FollowInteraction.callbacks`: a drag starts after 10 points.
- A chart that also zooms or scrolls is read by a `PointInteraction`: a finger that
  rests points, a second one makes a span (`other`), a mouse points by resting.
- One finger that turns a dial or a knob is a `TurnInteraction`: `rotation` since
  it landed and `velocity` around the middle, in radians. Never write the
  `atan2` yourself.
- A throw that should rest on a stop (a dial, a ruler, a row of cards) lands on
  the one nearest `Projection.normal.landing(place, velocity)`, inside
  `withAnimation(ScrollDeceleration.normal.glide(), ...)` and not a spring. A
  scroll view does it with `SnapScrollPhysics(extent: ...)`.
- An enlarged spot of a chart, a map or a photo under a finger is `GlassLoupe`.
- An overlay of your own that a finger pulls, throws and catches again is a
  `PresentedProgress` with `hold` and `release`, in a `Presentation` that is
  `catchable`.
- Never build drag and drop from `Draggable` and `DragTarget`, or from a
  `DragInteraction`. Change the data once, in `onDrop`: `drop.outOf(list)` for every
  list the things may come from, then `drop.into(list)` for the one they were dropped
  on. Give each place a `label`, which is what a screen reader offers ("Move to Done"),
  and the room between rows as `margin`, not as padding in `itemBuilder`.
- For Reduce Motion give the spring its calm version, `Spring(reduced: ...)`.
  The value picks it by itself.
- Several values that belong together are one `Motion` subclass, which registers
  its parts with `own` and shows them through `select`.
- An offset is left and right in every language. For a drag that follows the
  reading direction set `DragInteraction.followsTextDirection` and turn the
  offset around where you draw it.
- Glass that moves is `GlassSurface.live(frame: ...)`. Glass that merges, splits
  or turns into other glass is a `GlassContainer` of `GlassIsland`s.

## What keeps a phone drawing

- An animation that never ends is a `MotionIdle`, or goes under
  `VisibleTickerMode`, above the widget whose state holds its controller. Otherwise it runs on in a list row that has
  scrolled away, and every step draws the whole app.
- A painter that repaints by itself (`repaint: value`) goes under a
  `RepaintBoundary`. Otherwise the page repaints with it, and all glass over the
  page is drawn again. A value that a layout moves, such as a lens or a thumb,
  goes in as `repaint: value.inFrame`, else the painter shows it a frame late.
- A value steps only while something listens to it. In a test, listen to it or
  pump the widget that shows it before you settle.

## Examples

A value that springs, and turns around when tapped in flight:

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class Grow extends StatefulWidget {
  const Grow({super.key});

  @override
  State<Grow> createState() => _GrowState();
}

class _GrowState extends State<Grow> {
  static const _spring = Spring(
    duration: 0.5,
    bounce: 0.3,
    reduced: Spring(duration: 0.3),
  );

  final _scale = MotionValue<double>(1);

  void _toggle() =>
      withSpring(_spring, () => _scale.target = _scale.target == 1 ? 1.5 : 1);

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: _toggle,
    child: MotionTransition(
      scale: _scale,
      child: const SizedBox.square(
        dimension: 80,
        child: ColoredBox(color: Color(0xFF007AFF)),
      ),
    ),
  );
}
```

A puck that follows the finger and springs home at the speed it was let go
with:

```dart
import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';

class Puck extends StatefulWidget {
  const Puck({super.key});

  @override
  State<Puck> createState() => _PuckState();
}

class _PuckState extends State<Puck> {
  final _offset = MotionValue(Offset.zero);

  late final _drag = DragInteraction(
    onUpdate: (details) => _offset.target = details.translation,
    onEnd: (details) {
      _offset.velocity = details.velocity;
      _home();
    },
    onCancel: (t) => _home(),
  );

  void _home() =>
      withSpring(Spring.bouncy, () => _offset.target = Offset.zero);

  @override
  Widget build(BuildContext context) => InputRegion(
    interactions: [_drag],
    child: MotionTransition(
      offset: _offset,
      child: const SizedBox.square(
        dimension: 64,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Color(0xFFFF9500),
            shape: BoxShape.circle,
          ),
        ),
      ),
    ),
  );
}
```

A test on a clock that moves only when told to:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';

void main() {
  test('the width springs to 200', () {
    final clock = ManualMotionClock();
    final width = MotionValue<double>(100, clock: clock);
    withSpring(Spring.snappy, () => width.target = 200);

    clock.advanceTo(0.1);
    expect(width.value, greaterThan(100));

    clock.advanceTo(2);
    expect(width.value, closeTo(200, 1));
  });
}
```
