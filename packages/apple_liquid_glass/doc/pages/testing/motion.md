---
title: Motion under test
names: MotionHapticCall, MotionHapticEvent, MotionHapticRecorder
---

# Motion under test

Wait for springs, stop them half way, run them on a clock of your own, and hold what a frame costs.

Under `flutter test` time stands still until the test pumps a frame. A pump with a duration moves the
clock on by that much and draws once. So a test decides which moments of a motion exist, and this page
is about choosing them. `TimingCurve` and `MotionHaptic` in the samples below come from
`package:apple_liquid_glass/motion.dart`, everything else from the two main imports.

## Wait for the springs

A spring has no duration. It rests when its own rule says so, some frames after it was let go.
`GlassTester.settleMotion` pumps frames of 16 ms (`glassPumpStep`) until nothing asks for a frame and
every motion value has rested, and stays so for 400 ms. The actions of `GlassTester` end with it, all
but the one that [holds a page half way](#look-at-the-middle).

`pumpAndSettle` is the habit to drop here, for two reasons.

**It steps by 100 ms.** It draws the sheet above in 7 positions, and the first step crosses 250 of its
459 points. Whatever the page does on the way, such as a bar that changes when the sheet passes it,
happens in one jump or not at all.

**It returns too early.** It pumps until no frame is scheduled. A bar that fills over minutes schedules
none between two of its steps, and a spring that waits out a delay schedules none either, so
`pumpAndSettle` takes the wait for the end:

```dart {16-17,19-20}
testWidgets('the note fades in after its delay', (tester) async {
  final opacity = MotionValue<double>(0);
  await tester.pumpWidget(
    GlassTestApp(
      home: MotionTransition(opacity: opacity, child: const Text('Saved')),
    ),
  );

  opacity.animate(
    MotionClock.instance.now,
    1,
    animation: const Spring.response(0.3),
    delay: 0.6,
  );

  await tester.pumpAndSettle();
  expect(opacity.value, 0);

  await tester.settleMotion();
  expect(opacity.value, 1);
});
```

`settleMotion` asks the clock (`MotionClock.isSettled`), which knows about the delay. The quiet 400 ms
at the end let a tap tell itself from a double tap. A toast's stay is longer than that and is not
waited out, so a toast is still on screen when `settleMotion` returns.

It returns how many frames the motion took, the quiet stretch aside. It fails after 10 s of test time,
because a motion that never rests is a bug, and names what the last frames built and painted.

Motion that has no end on purpose is left out: an activity indicator, an active
[`MotionIdle`](motion/transitions#keep-something-moving), keyframes or a symbol effect that repeats
forever. Nobody waits for it on a device either. So the actions of `GlassTester` drive a screen with a
spinner or typing dots like any other:

```dart {13}
testWidgets('a switch answers while the beds load', (tester) async {
  var warm = false;
  await tester.pumpWidget(
    GlassTestApp(
      home: Column(
        children: [
          const GlassActivityIndicator(),
          GlassSwitch(value: warm, onChanged: (on) => warm = on),
        ],
      ),
    ),
  );
  await tester.toggleGlassSwitch(find.byType(GlassSwitch));
  expect(warm, isTrue);
});
```

While `settleMotion` waits, such a motion moves only in the frames something else draws. It goes on
after. What the spinner stands for is not waited out: when a fake source takes a second to answer, pump
that second, then settle.

A motion of your own that never ends says so with `MotionPart.isEndless`. An `AnimationController` that
repeats has no way to, so `settleMotion` still fails on one. Use a `MotionIdle` in its place, or step the
screen with `pumpMotionFrames`.

## Look at the middle

`GlassTester.pumpMotionFrames` pumps a number of frames and returns, whatever still moves. Six frames
into its rise, the sheet is on its way:

```dart {8-9}
testWidgets('the sheet rises from below', (tester) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(const GlassTestApp(home: BedsPage()));
  await tester.settleMotion();
  double top() => tester.getTopLeft(find.byType(GlassTextField)).dy;

  await tester.tap(find.glassBarItem(const ValueKey('add')));
  await tester.pumpMotionFrames(6);
  final rising = top();

  await tester.settleMotion();
  expect(rising, greaterThan(top()));
});
```

A motion that a finger holds has no end of its own. `GlassTester.startGlassPageBackSwipe` takes a page
part of the way back and gives you the finger:

*Recording: A finger pulls the page of a plant half way back and holds it there, with the list showing beside it, then lets go.*

What GlassTester.startGlassPageBackSwipe(0.5) holds on to: two pages, two titles, one bar between them.

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const PlantsPage({super.key}) extends StatelessWidget {
  static const _plants = {
    'Basil': 'Full sun, water every day',
    'Fern': 'Shade, water twice a week',
    'Mint': 'Half shade, water every day',
  };

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: const GlassNavigationBar(largeTitle: Text('Plants')),
    child: ListView(
      children: [
        GlassListSection(
          children: [
            for (final MapEntry(key: name, value: care) in _plants.entries)
              GlassListRow(
                title: Text(name),
                accessories: const [GlassListAccessory.disclosureIndicator()],
                onPressed: () => Navigator.push(
                  context,
                  GlassPageRoute<void>(
                    title: name,
                    builder: (context) => PlantPage(name, care),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class const PlantPage(final String name, final String care, {super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: GlassNavigationBar(
      title: Text(name),
      trailing: [
        GlassBarButton(
          icon: const Icon(CupertinoIcons.heart),
          semanticLabel: 'Favorite',
          onPressed: () {},
        ),
      ],
    ),
    child: ListView(
      children: [
        GlassListSection(
          header: const Text('Care'),
          children: [GlassListRow(title: Text(care))],
        ),
      ],
    ),
  );
}
```

```dart {8,12}
testWidgets('half way back, both pages show', (tester) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(const GlassTestApp(home: PlantsPage()));
  await tester.tap(find.glassListRow('Basil'));
  await tester.settleMotion();
  expect(find.byType(PlantsPage), findsNothing);

  final finger = await tester.startGlassPageBackSwipe(0.5);
  expect(find.byType(PlantsPage), findsOneWidget);
  expect(tester.getTopLeft(find.byType(PlantPage)).dx, closeTo(201, 1));

  await finger.cancel();
  await tester.settleMotion();
  expect(tester.getTopLeft(find.byType(PlantPage)).dx, 0);
});
```

At rest the list below is offstage and a finder skips it. Half way back both pages are on screen, and
the page of the plant stands at 201 of the window's 402 points.

Two more actions hand their gesture back: `GlassTester.raiseGlassLoupe` the finger that holds the
loupe over a text field, and `GlassTester.showGlassTooltip` the mouse that rests on a child. Move the
gesture and pump to go on. Lift a finger before the test ends. The mouse leaves by itself.

## Move a finger by hand

The actions of `GlassTester` and Flutter's `fling` are enough for most drags. With a `TestGesture` of your own,
three things decide what speed a release reports:

- Pump a frame after each move, and give the events a `timeStamp` that goes along. Without one they all happen
  at zero.
- Let the motion that the finger moves say so: `Motion.holds` is true while the finger is down. A motion that is
  only set, and never springs, counts as resting, and under a test's clock time then stands still between
  two moves. The speed comes out wrong, and a finger that rests never counts as `heldStill`.
- `settleMotion` and `expectGlassGolden` wait for a motion that holds, so lift the finger first. To look at the
  middle of the drag, pump frames and read what you need.

## Run a clock of your own

Motions run on a `MotionClock`. By default that is the binding's, which moves with test time, for
every motion at once. To step one tree frame by frame, give it a `ManualMotionClock`:

```dart {2-3,6,17}
testWidgets('the note crosses 100 points in a second', (tester) async {
  final clock = ManualMotionClock();
  final offset = MotionValue(Offset.zero, clock: clock);
  await tester.pumpWidget(
    MotionClockScope(
      clock: clock,
      child: GlassTestApp(
        home: MotionTransition(offset: offset, child: const Text('Saved')),
      ),
    ),
  );

  withAnimation(
    const TimingCurve.linear(duration: 1),
    () => offset.target = const Offset(100, 0),
  );
  await tester.runMotionClock(clock, const Duration(milliseconds: 500));
  expect(offset.value.dx, closeTo(50, 1));

  await tester.runMotionClock(clock, const Duration(milliseconds: 600));
  await tester.expectOnMotionClock(clock, 'once it has arrived');
});
```

This is a tool for widgets you draw yourself, where a stray `AnimationController` would run past the
clock. The actions of `GlassTester` and `settleMotion` move the binding's clock and never yours. Until
you have run yours to rest, from the first pump on, they fail and name `runMotionClock`.
`debugDrawnClocks`, from `package:apple_liquid_glass/motion/testing.dart`, answers the same question as
`drawnClocks` for one render object.

## Check the haptics

A test plays no haptics. `MotionHapticRecorder` takes the place of the player and writes down what
your controls ask for:

```dart {2,5,11}
testWidgets('a bed answers with a light tap', (tester) async {
  final haptics = MotionHapticRecorder();
  await tester.pumpWidget(
    MotionHapticScope(
      player: haptics,
      child: const GlassTestApp(home: BedsPage()),
    ),
  );

  await tester.toggleGlassSwitch(find.byType(GlassSwitch).first);
  expect(haptics.played, [MotionHaptic.lightImpact]);
});
```

`MotionHapticRecorder.played` is the haptics in order. `MotionHapticRecorder.events` is every call, a
`MotionHapticEvent` each: its `call` is a `MotionHapticCall` (`touchBegan`, `prepare` or `play`), with
the haptic, its intensity, and the time on the `clock` you gave the recorder.
`MotionHapticRecorder.clear` forgets them, for the second half of a test.

## Hold what a frame costs

A screen that keeps drawing passes every other test, and warms the phone while nobody touches it. Two
checks catch the two usual causes. They count frames and widgets and never time, so the counts are the
same on every machine.

**A screen at rest draws nothing.** `GlassFrameWorkTester.expectFramesRest` waits for the motion to run
out, then watches for two seconds:

```dart
testWidgets('the beds page rests', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: BedsPage()));
  await tester.expectFramesRest();
});
```

An animation that runs on where no one sees it fails here, a `MotionIdle` too, and the failure names what the last frames
built and painted. Give `framesPerSecond` to a screen that moves on purpose: 20 for an activity
indicator, 2 for a focused text field, whose caret blinks.

**A drag builds what it changes.** `GlassFrameWorkTester.watchFrameWork` runs an action and counts what
each frame built again:

```dart
testWidgets('the litres build their own section', (tester) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(const GlassTestApp(home: BedsPage()));
  await tester.settleMotion();

  final work = await tester.watchFrameWork(
    () => tester.setGlassSlider(find.byType(GlassSlider), 8),
  );
  expect(work.mostRebuilt, lessThan(100), reason: '$work');
});
```

The first version of the beds page kept the litres in the state of the page. On that version the test
fails, and the `reason` begins like this:

```text
76 frames
Built again, at most 338 widgets a frame, from:
  22 x BedsPage
```

The slider called `setState` on the page, so each step of the thumb built the bar and every row again.
With the litres in a section of their own, a frame builds 42 widgets at most. A drag on a control
builds some tens of widgets a frame. Hundreds mean that a page builds with it.

- `frames`: `int`. The frames drawn.
- `mostRebuilt`: `int`. The most widgets one frame built again: a widget built for the first time, such as a row that scrolls in, does not count.
- `rebuiltFrom`: `Map<String, int>`. The widgets a frame began to build again at, most often first, with how many times each did: where a `setState` ran, or what an inherited widget or a listenable reached. Everything else that was built again was built under one of them.
- `repainted`: `Map<String, int>`. The layers painted again, most often first, with how many times each was: a repaint boundary, then the widgets around it. Glass over a layer reads its backdrop again when the layer paints.

## Hold what the glass costs

Glass that turns, or a row that got a button of glass, looks right on your phone and drops frames on a slower
one. `GlassCostTester.watchGlassCost` runs an action and counts what the glass of its frames asks of the GPU:

```dart
testWidgets('the beds scroll under one read a bar', (tester) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(const MyApp());
  await tester.settleMotion();

  final cost = await tester.watchGlassCost(
    () => tester.drag(find.byType(ListView), const Offset(0, -200)),
  );
  expect(cost.backdropReads, 0, reason: '$cost');
  expect(cost.passes, lessThanOrEqualTo(7), reason: '$cost');
});
```

Run it with `flutter test --enable-impeller`, because the passes are Impeller's. Pump your own app: the glass
of a `GlassTestApp` is flat and costs nothing. In both cases the test fails and says so. When a count is too
high, the `reason` shows the frame that took the most, and [Keeping it fast](guide/performance) says what
its lines mean.

- `passes`: `int`. The most passes a frame took for its glass: textures the GPU drew into before it could go on. An image that glass reads for many frames is drawn aside once, and `worstFrame` tells of it, not this.
- `reads`: `int`. The most areas of the page a frame's glass read, one for each cluster of glass where neighbors share.
- `backdropReads`: `int`. The most reads of a frame that took the whole screen, which is 0 on a page whose glass can be drawn from copies.
- `worstFrame`: `String`. The report of the frame that took the most passes, as `debugPrintLiquidGlassFrameReports` prints it.

## Reference

- MotionHapticCall: Which of a `MotionHapticPlayer`'s calls a `MotionHapticEvent` records.
- MotionHapticEvent: One call a `MotionHapticRecorder` received.
- MotionHapticRecorder: A `MotionHapticPlayer` that plays nothing and records each call it receives, in order: what a test checks its controls play.
