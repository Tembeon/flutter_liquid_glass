---
name: apple-liquid-glass-test-widget-tests
description: >-
  Use for writing, running or fixing any widget test or golden of a Flutter app
  that has apple_liquid_glass in its pubspec.yaml, also to check a screen you
  just built, and when a tap in a test does nothing, pumpAndSettle hangs or
  skips a motion, a test passes alone and fails among others, or an app draws
  frames or builds widgets with no need to. Covers GlassTestApp, GlassTester
  actions such as toggleGlassSwitch or pickGlassMenuItem, settleMotion,
  expectFramesRest, watchFrameWork, watchGlassCost, GlassContinuityProbe, expectGlassGolden, GlassTestWindows and
  GlassAccessibilitySettings.
---

# Widget tests for apps on apple_liquid_glass

`apple_liquid_glass_test` goes in `dev_dependencies` beside `flutter_test`.

Its actions and finders are extensions on `WidgetTester` and `find`. Don't guess
their names. Print them once from the installed docs, in the app's root (the
first run takes up to half a minute, later ones a second):

```sh
dart run apple_liquid_glass:docs api GlassTester GlassFinders
dart run apple_liquid_glass:docs show testing/overview
dart run apple_liquid_glass:docs search "test a sheet"
```

Most widget pages say how to test the widget: `show widgets/sheet#test-it`.
Goldens are in `testing/goldens`, windows and text sizes in
`testing/accessibility`, motion and cost in `testing/motion`.

## The shape of a test

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('an alarm turns on, then goes', (tester) async {
    await tester.pumpWidget(const GlassTestApp(home: AlarmPage()));
    await tester.toggleGlassSwitch(find.byType(GlassSwitch));
    await tester.pickGlassContextMenuItem(find.text('7:00'), 'Delete');
    await tester.pickGlassAlertAction('Delete Alarm');
    expect(find.text('7:00'), findsNothing);
  });
}
```

- **`MotionClock.debugReset` before each test.** The clock belongs to the
  process. Without the reset, a spring or a toast's stay carries over from the
  test before.
- **`GlassTestApp`** draws glass flat, so a test is fast and a golden is the same
  on every machine. Its `builder` wraps every page, presentations included. Pump
  the app itself only to test its routes, localizations or `GlassScope`.
- **Actions of `GlassTester`, not raw taps.** A tap through a finder can miss: a
  bar draws its items away from where the widget is, and a menu opens on a
  spring. The actions press what is drawn, and end when the motion rests. They
  fail on a control that is disabled, covered or scrolled away, and say which.
  `await tester.scrollGlassTo(finder)` brings one clear of the bars, where
  `ensureVisible` leaves it under one.
- **An expected failure takes a closure**:
  `await expectLater(() => tester.toggleGlassSwitch(f), throwsFlutterError)`.
- **A mouse**: `tester.glassPointer = PointerDeviceKind.mouse` makes every action
  after it click, open context menus by the secondary button and scroll by the
  wheel.
- **`settleMotion()` after a raw action, not `pumpAndSettle()`.** The latter
  steps by 100 ms, and a spring crosses that in large jumps.
  `pumpMotionFrames(n)` stops part of the way. Neither `settleMotion` nor the
  actions wait for a spinner or a `MotionIdle`, nor for the work behind one:
  pump that time.
- **Finders.** `find.glassBarItem(keyOrTitle)`, `find.glassTab(idOrTitle)`,
  `find.glassListRow(row)` and `find.semantics.glassMenuItem(title)` find what is
  drawn. The same text can stand on the page twice: a large title and the title
  folded into the bar.

## What is worth a test

- **What the screen does**, through the actions, as above.
- **It rests.** `await tester.expectFramesRest()` fails when a still screen goes
  on drawing, and names what built and painted. Nothing else shows this: the
  screen looks right and warms the phone. Where something moves on purpose, pass
  its rate, `framesPerSecond: 20` for a `GlassActivityIndicator`.
- **Nothing jumps.** `GlassContinuityProbe(tester)` reads every frame it pumps:
  `await probe.pump(60); expect(probe.takeJumps(), isEmpty);`. Start one change in
  the middle of another. Pump a frame that swaps content with `cut: true`.
- **A drag builds little.** Hold `mostRebuilt` of `tester.watchFrameWork(...)`.
  A control builds some tens of widgets a frame, a page that rebuilds itself
  builds hundreds.
- **Its glass stays cheap.** Hold `passes` and `backdropReads` of
  `tester.watchGlassCost(...)`, on the app's own `GlassScope` and with
  `flutter test --enable-impeller`.
- **Every control has a name.**
  `await expectLater(tester, meetsGuideline(labeledTapTargetGuideline))` finds
  the icon button without a `semanticLabel`.
- **It lays out for everyone.** Pump it under each of
  `GlassAccessibilitySettings.all`, and in the windows of `GlassTestWindows`.

```dart
void main() {
  setUp(MotionClock.debugReset);

  testWidgets('the alarms rest, and a drag builds the slider alone', (
    tester,
  ) async {
    await tester.pumpWidget(const GlassTestApp(home: AlarmPage()));
    await tester.expectFramesRest();

    final work = await tester.watchFrameWork(
      () => tester.setGlassSlider(find.byType(GlassSlider), 0.8),
    );
    expect(work.mostRebuilt, lessThan(100), reason: '$work');
  });

  for (final setting in GlassAccessibilitySettings.all) {
    testWidgets('alarms lay out at ${setting.name}', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        GlassTestApp(
          home: const AlarmPage(),
          builder: (context, child) => setting.wrap(child!),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
```

## Goldens and real glass

- `setUpGlassGoldens(window: GlassTestWindows.iPhone)` at the top of `main`
  loads the app's fonts and the glass, resets the clock, has each test draw
  liquid glass alike whatever ran before it, and takes the debug banner off.
- Take a golden with `await tester.expectGlassGolden(finder, 'goldens/x.png')`.
  `matchesGoldenFile` captures a widget without the page under it, so it shows
  glass over nothing.
- A test of liquid glass passes `renderer: const LiquidGlassRenderer()` to
  `GlassTestApp`, sets its file up with `setUpGlassGoldens`, and runs with
  `flutter test --enable-impeller --enable-flutter-gpu`. Without the flags it
  draws fake glass, and nothing fails until a golden differs. Compare its goldens
  on one OS version, such as one CI image. The GPU plays no part: the tester
  draws on the processor.
