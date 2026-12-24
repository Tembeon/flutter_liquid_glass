---
title: Testing an app
words: widget test, WidgetTester, pumpAndSettle, unit test
---

# Testing an app

Drive a screen the way a finger does, wait until its springs rest, and check what a user would see.

`apple_liquid_glass_test` helps you write widget tests for an app on `apple_liquid_glass`. It taps,
drags and swipes the widgets as a finger does, waits until their springs have come to rest, and finds
the parts they draw themselves.

*Recording: A finger turns on the switch of the Basil row, swipes the Mint row open, taps Remove, and removes the row in the alert that asks.*

The page most tests here run on. Its code is what they test.

## Write a first test

The package goes beside `flutter_test`. It is not on pub.dev yet, so it comes from Git, and if your
`pubspec.yaml` is the one from [Install](guide/install#add-the-packages), it is there already:

```yaml title="pubspec.yaml"
dev_dependencies:
  flutter_test:
    sdk: flutter
  apple_liquid_glass_test: any

dependency_overrides:
  apple_liquid_glass_test:
    git:
      url: https://github.com/Tembeon/flutter_liquid_glass.git
      ref: main
      path: packages/apple_liquid_glass_test
```

The override stands beside the two for `apple_liquid_glass` and `liquid_glass_renderer`. Give all three
the same `ref`.

This test does what the recording does, and `flutter test` runs it with no flags. Only a test that
draws [liquid glass](testing/goldens#pick-the-glass) needs two:

```dart title="test/beds_test.dart" {6,9-10,12-14}
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('a bed goes once the alert agrees', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const GlassTestApp(home: BedsPage()));

    await tester.toggleGlassSwitch(find.byType(GlassSwitch).at(1));
    await tester.pickGlassSwipeAction(find.glassListRow('Mint'), 'Remove');
    await tester.pickGlassAlertAction('Remove');

    expect(find.glassListRow('Mint'), findsNothing);
  });
}
```

- `setUp(MotionClock.debugReset)` starts each test on a fresh motion clock. The clock belongs to the
  process. Without the reset, a spring that is still moving or the end of a toast's stay carries over
  from the test before.
- `GlassTestWindows.iPhone` lays the view out as an iPhone, safe areas included. Without it a test
  runs in flutter_test's 800 x 600 box, which no phone has. [Every setting, every
  window](testing/accessibility#windows) lists the others.
- `GlassTestApp` is a small app around the page. [Choose the shell](#choose-the-shell) says what is in
  it.
- Each action waits until the screen rests, so there is no `pump` between them.

To reset the clock for every file at once, put it in the package's test configuration:

```dart title="test/flutter_test_config.dart"
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  setUp(MotionClock.debugReset);
  await testMain();
}
```

## Choose the shell

`GlassTestApp` is a small app around one page: a `WidgetsApp` that pushes every route as a
`GlassPageRoute`, under a `GlassTestScope`, which is a `GlassScope` that draws its glass flat. Flat
glass reads nothing of the GPU, so the pixels are the same on every machine. Layout, motion, input
and semantics are those of any app.

`builder` wraps every page under the scope and above the navigator, so a sheet or a menu the page
shows takes the wrap too. A page that shows toasts needs a `GlassToaster` there, since `showGlassToast`
throws without one:

```dart
await tester.pumpWidget(
  GlassTestApp(
    builder: (context, page) => GlassToaster(child: page!),
    home: const BedsPage(),
  ),
);
```

`GlassTestApp` lists no localization delegates, so the widgets in it speak English. Pump your own
app where the test is about its routes, its languages or its `GlassScope`:

```dart
testWidgets('the app opens on its beds', (tester) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(const GardenApp());
  await tester.settleMotion();

  await tester.selectGlassTab('Plants');
  expect(find.byType(PlantsPage), findsOneWidget);
});
```

`GardenApp` stands for your app here. It has two tabs, Beds and Plants, under a plain `GlassScope`.

Under `flutter test` a `GlassScope` reads none of the machine's settings. It takes the traits you give
it and the defaults of a fresh phone for the rest.

## Act as a finger

`GlassTester` adds an action to `WidgetTester` for nearly everything a user does to the widgets. An
action finds its target where the screen shows it, sends the touches of a finger, and waits with
[`settleMotion`](testing/motion). When the target is missing, it fails with a sentence, such as `The menu
shows no entry Weekdays among Daily, Weekly.` It also fails where a finger would do nothing: on a control
that is disabled, scrolled away or under something else, and on a finder of several controls. The failure
names the control and what is in the way. For a switch under an alert it reads:

```text
A finger does not reach GlassSwitch at Offset(334.5, 87.2): the page, sheet, menu
or alert over it that shows "Remove Mint?" takes the touch. Close that first.
```

Bring a control on screen with `GlassTester.scrollGlassTo`. flutter_test's `ensureVisible` leaves it at
the edge of the list, which on a page with glass bars lies under a bar. A long menu and a long alert are
scrolled for you.

A test that expects an action to fail gives `expectLater` a closure, since the action may touch the
screen before it fails:

```dart
testWidgets('nobody edits the beds from here', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: BedsPage()));

  await expectLater(
    () => tester.deleteGlassRow(find.glassListRow('Mint')),
    throwsFlutterError,
  );
});
```

`tap(find.text(...))` works on a `GlassButton`, and stops working in these places:

- **The same title stands twice.** While the alert is up, `Remove` is the title of the row's action
  and of the alert's. `pickGlassAlertAction` looks inside the topmost dialog.
- **Something else takes the touch.** A bar draws its items itself and hears their taps, a menu draws
  its entries as one.
- **The gesture has a shape.** A slider ignores the first points of a drag, a menu that a finger
  holds open picks nothing until the finger has left the button, and a sheet reads the speed you let
  go at.

### A mouse in place of the finger

`GlassTester.glassPointer` sets the pointer of every action after it. With a mouse they click and drag
with one mouse, open a context menu by its secondary button, and scroll by its wheel. A pull for a
refresh and a loupe fail, as a mouse does neither. The next test starts with a finger again.

```dart
testWidgets('the beds work with a mouse', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: BedsPage()));
  tester.glassPointer = PointerDeviceKind.mouse;

  await tester.scrollGlassTo(find.byType(GlassSlider));
  await tester.setGlassSlider(find.byType(GlassSlider), 6);
  expect(find.text('6 litres a bed'), findsOneWidget);
});
```

`PointerDeviceKind` comes from `package:flutter/gestures.dart`.

### Controls

Three verbs return in the names below: `select` chooses among stops, `set` gives a continuous value,
`pick` performs an entry.

The page under this test holds one of each control, and a line of text that says what they are set to:

```dart
testWidgets('basil gets a schedule of its own', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: SchedulePage()));

  await tester.setGlassSlider(find.byType(GlassSlider), 6);
  await tester.stepGlassStepper(find.byType(GlassStepper));
  await tester.selectGlassSegment(
    find.byType(GlassSegmentedControl<Soil>),
    Soil.clay,
  );
  await tester.selectGlassDate(
    find.byType(GlassDatePicker),
    DateTime(2027, 3, 8),
  );

  expect(find.text('6 litres, 2 times a day, clay, from 3/8'), findsOneWidget);
});
```

The first argument finds the control or a widget around it. A control shows what your app passes
back, so an action that repeats itself until the value is right fails when `onChanged` never reaches
the value.

### Text and search

```dart
testWidgets('a new bed joins the list', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: BedsPage()));

  await tester.tapGlassBarItem(const ValueKey('add'));
  await tester.submitGlassText(find.byType(GlassTextField), 'Rosemary');

  expect(find.glassListRow('Rosemary'), findsOneWidget);
});
```

### Lists

```dart
testWidgets('a swiped row closes and keeps its bed', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: BedsPage()));
  final mint = find.glassListRow('Mint');

  await tester.swipeGlassRow(mint);
  expect(find.text('Remove').hitTestable(), findsOneWidget);

  await tester.closeGlassSwipeActions(mint);
  expect(find.text('Remove').hitTestable(), findsNothing);
  expect(mint, findsOneWidget);
});
```

A row may be named by anything in it, such as its title. The controls a list shows while it edits are
there only under a `GlassListEditing` that is on, and the actions on them say so when they are
missing.

### Bars, tabs and pages

```dart
testWidgets('a plant opens, and a swipe goes back', (tester) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(const GardenApp());
  await tester.selectGlassTab('plants');

  await tester.tap(find.glassListRow('Basil'));
  await tester.settleMotion();
  expect(find.byType(PlantPage), findsOneWidget);

  await tester.swipeGlassPageBack();
  expect(find.byType(PlantPage), findsNothing);
});
```

The push starts with flutter_test's own `tap`, which waits for nothing, so the test calls `settleMotion`
after it.

### Menus, alerts and sheets

```dart
testWidgets('the plants sort by light', (tester) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(const GlassTestApp(home: PlantsPage()));

  await tester.pickGlassMenuItem(
    find.glassBarItem(const ValueKey('sort')),
    'Light',
    submenus: ['Sort by'],
  );

  final basil = tester.getTopLeft(find.glassListRow('Basil'));
  final mint = tester.getTopLeft(find.glassListRow('Mint'));
  expect(basil.dy, lessThan(mint.dy));
});
```

The finder of a sheet action names anything inside the sheet, such as its title.

## Find what the widgets draw

The same word often stands in several places: a tab's title is also the title of its page. These
finders ask for the part.

## Look inside a glass container

The islands of a `GlassContainer` hand their glass to it, and it draws them apart, as one body, or
still fading out. `GlassContainerProbing.probeGlassContainer` lists the bodies it draws now:

```dart
testWidgets('water and light share one body of glass', (tester) async {
  await tester.pumpWidget(
    const GlassTestApp(
      home: Center(
        child: GlassContainer(
          key: ValueKey('care'),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GlassIsland(id: 'water', union: 'care', child: Text('Water')),
              GlassIsland(id: 'light', union: 'care', child: Text('Light')),
              SizedBox(width: 24),
              GlassIsland(id: 'more', child: Text('More')),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.settleMotion();

  final probe = tester.probeGlassContainer(
    find.byKey(const ValueKey('care')),
  );
  expect(probe.unions, hasLength(1));
  expect(probe.islands.map((body) => body.id), ['more']);
});
```

A probe is the container at one moment, so make another after a pump. It reads what the container
means to draw: a clip or an opacity above it is not in there. The bars of a page hold their items in
containers too, so name yours with a key. `GlassContainerProbing.probeGlassContainers` takes every
container the finder finds.
`GlassContainerProbe.island` gives the body of one island, or null while a union draws it.

Each `GlassContainerBody` says where it is and how far it has come:

Its `kind` is a `GlassContainerBodyKind`: `island`, `union`, or `leaving` for an island that is gone
from the tree and still fades out where it was.

## Reference
