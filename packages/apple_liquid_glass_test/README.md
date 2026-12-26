# apple_liquid_glass_test

Test helpers for apps built with `apple_liquid_glass`.

It goes beside `flutter_test`. Until the beta is on pub.dev it comes from Git,
like `apple_liquid_glass`: [these lines](../apple_liquid_glass/doc/pages/guide/install.md#add-the-packages)
in your `pubspec.yaml` add both.

```dart
setUp(MotionClock.debugReset);

testWidgets('an alarm turns on, then goes', (tester) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(const GlassTestApp(home: AlarmPage()));

  await tester.toggleGlassSwitch(find.byType(GlassSwitch));
  await tester.pickGlassContextMenuItem(find.text('7:00'), 'Delete');
  await tester.pickGlassAlertAction('Delete Alarm');
  expect(find.text('7:00'), findsNothing);
});
```

The motion clock is the process's: reset it before each test, or values still
moving and actions it scheduled (a toast's stay) carry over from the test
before.

It ships a skill for AI coding agents, `apple-liquid-glass-test-widget-tests`:
how to pump a screen, act on the glass widgets and take goldens. Install it,
with `apple_liquid_glass`'s, from your app's root, naming your agent:

```sh
dart run skills@ get --agent claude --all
```

What it gives a test, by group (the API docs list every member):

- `GlassTestApp`, a small app around the page under test: its glass is flat, so
  a golden is the same on every machine, and its routes are the package's. An
  app with routes, languages or a `GlassScope` of its own to test is pumped
  itself.
- `GlassTestWindows` and `GlassAccessibilitySettings`: the windows of an
  iPhone, a foldable and an iPad with their safe areas, and every text size and
  accessibility setting, to pump a screen in each.
- `GlassTester`, actions on the package's widgets as a user takes them:
  controls (`toggleGlassSwitch`, `setGlassSlider`, `selectGlassSegment`, `enterGlassText`, ...),
  list rows (`swipeGlassRow`, `deleteGlassRow`, `reorderGlassRow`, `toggleGlassOutlineRow`, ...),
  drag and drop (`dragGlassItem`, `liftGlassItem`),
  bars and pages (`tapGlassBarItem`, `selectGlassTab`, `popGlassPage`, `swipeGlassPageBack`,
  `openGlassSearch`, `closeGlassSearch`, `scrollGlassContent`, `scrollGlassTo`, ...) and
  presentations (`pickGlassMenuItem`, `pickGlassAlertAction`, `dismissGlassPresentation`, ...).
  `select` chooses a value among stops, `set` a continuous one, and `pick` performs an entry.
  An action that a finger could not do fails, names the control and says what is in the way.
  `glassPointer` hands them a mouse in place of the finger.
- `settleMotion()`, the wait every action ends in: it pumps real frames until nothing has asked
  for one and every motion value on the binding's clock has rested for a quiet stretch, so a
  spring rests by its own rule rather than after a count of frames. `pumpAndSettle` steps by
  100 ms, which a spring crosses in large jumps.
- `expectGlassGolden(finder, key)`, a golden in one call: it waits for the glass's shaders,
  for what glass loads off the frame and for the motion to rest, then compares the view's scene,
  cut to the widget, with `matchesGoldenFile(key)`.
- `setUpGlassGoldens()`, one line at the top of a file of goldens: the app's fonts, the glass, a
  fresh clock, a window and a locale, and no debug banner.
- `GlassFinders` and `GlassSemanticsFinders`: `find.glassBarItem`, `find.glassTab`,
  `find.glassListRow` and `find.semantics.glassMenuItem`, which find what the widgets draw apart
  from the same text elsewhere.
- `MotionClockTester`, for a tree on a `ManualMotionClock` (re-exported here) under a
  `MotionClockScope`: `runMotionClock` steps that clock by its own frames, and
  `expectOnMotionClock` fails when the tree moves on another clock.
- `probeGlassContainer()`: the glass bodies a `GlassContainer` draws now, its islands', its
  unions' and those of islands leaving.
- `expectFramesRest()` and `watchFrameWork()`: whether a screen stops drawing once nothing moves
  on it, and what each frame of a drag builds and paints again, as a `GlassFrameWork`.
  `watchGlassCost()` counts the passes and backdrop reads its glass takes.
- `GlassTestScope`, the `GlassScope` of a `GlassTestApp` alone, for an app widget of your own.

On Flutter 3.47 `flutter_test` checks for running animations right after the
test's body, before its `addTearDown` callbacks: a test that starts a motion of
its own lets it go inside the body. From 3.50 the check runs after the
callbacks.
