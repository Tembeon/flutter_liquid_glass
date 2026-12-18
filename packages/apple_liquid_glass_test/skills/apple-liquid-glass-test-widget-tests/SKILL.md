---
name: apple-liquid-glass-test-widget-tests
description: >-
  Use when writing or fixing widget tests or goldens for an app built on
  apple_liquid_glass with the apple_liquid_glass_test package (GlassTestApp,
  GlassTester actions such as toggleGlassSwitch or pickGlassMenuItem,
  settleMotion, expectGlassGolden, GlassTestWindows,
  GlassAccessibilitySettings, MotionClockTester): how to pump a screen, act
  on glass widgets as a user does, wait for springs, and take goldens that
  draw the same on every machine.
---

# Widget tests for apps on apple_liquid_glass

`apple_liquid_glass_test` goes in `dev_dependencies` beside `flutter_test`.
It acts on the package's widgets as a user does and waits for their motion
by its own rule.

## Rules

- Reset the motion clock before each test: `setUp(MotionClock.debugReset)`.
  The clock is the process's; without the reset, values still moving and
  actions they scheduled (a toast's stay) carry over from the test before.
- Pump a screen in `GlassTestApp(home: ...)`: a `WidgetsApp` that pushes
  pages as `GlassPageRoute`s under a `GlassTestScope`, which draws glass
  flat. Its `builder` wraps every page, presentations included. Pump the
  app itself only to test its own routes, localizations or `GlassScope`.
- Act through `GlassTester` (an extension on `WidgetTester`), not raw taps
  and drags: `toggleGlassSwitch`, `setGlassSlider`, `selectGlassSegment`,
  `enterGlassText`, `swipeGlassRow`, `deleteGlassRow`, `tapGlassBarItem`,
  `selectGlassTab`, `popGlassPage`, `swipeGlassPageBack`,
  `pickGlassMenuItem`, `pickGlassContextMenuItem`, `pickGlassAlertAction`,
  `dismissGlassPresentation`, `dragGlassSheet`, and the rest. Each one
  ends settled.
- After a raw action, wait with `await tester.settleMotion()`, not
  `pumpAndSettle`: it pumps until every motion value has rested, while
  `pumpAndSettle` steps by 100 ms, which a spring crosses in large jumps.
  `pumpMotionFrames(n)` steps exact frames.
- Find what the glass widgets draw with `find.glassBarItem(key)`,
  `find.glassTab(tab)`, `find.glassListRow(row)` and
  `find.semantics.glassMenuItem(title)`, which keep apart the same text
  drawn elsewhere.
- Lay the view out as a device with a `GlassTestWindows` entry
  (`GlassTestWindows.iPhone.apply(tester)`, iPads, the iPhone Duo's cover
  and inner screens); it resets at the test's end.
- Run a screen under every Dynamic Type size and accessibility trait with
  `GlassAccessibilitySettings.all`, each wrapped through its `wrap` in the
  app's `builder`.
- Goldens: `await tester.expectGlassGolden(finder, 'goldens/x.png')`. It
  waits for shaders, for what glass loads off the frame and for motion to
  rest, then compares the scene cut to the widget. Under `GlassTestApp` the
  glass is flat, so a golden draws the same on every machine. A file that
  pumps liquid glass awaits `precacheGlass()` in `setUpAll`.
- A tree on its own `ManualMotionClock` under a `MotionClockScope` runs with
  `runMotionClock(clock, duration)`; `expectOnMotionClock` fails when part
  of it moves on another clock.
- `probeGlassContainer()` reads the glass bodies a `GlassContainer` draws.
- A keyboard is a `GlassTestKeyboard` passed as the app's
  `keyboardReader`, moved with `raiseGlassKeyboard` and
  `lowerGlassKeyboard`.

## Examples

A flow through a screen. Every sample here imports these three:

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

A golden on an iPhone's window:

```dart
void main() {
  setUp(MotionClock.debugReset);

  testWidgets('the alarms page', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const GlassTestApp(home: AlarmPage()));
    await tester.expectGlassGolden(
      find.byType(AlarmPage),
      'goldens/alarms.png',
    );
  });
}
```

The same screen under every accessibility setting:

```dart
void main() {
  setUp(MotionClock.debugReset);

  for (final setting in GlassAccessibilitySettings.all) {
    testWidgets('alarms lay out at ${setting.name}', (tester) async {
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
