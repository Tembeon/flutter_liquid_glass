# apple_liquid_glass_test

Test helpers for apps built with `apple_liquid_glass`.

Add it beside `flutter_test`:

```yaml
dev_dependencies:
  apple_liquid_glass_test: ^1.0.0-dev.1
  flutter_test:
    sdk: flutter
```

It gives a `WidgetTester` the actions a user takes on the package's widgets, finders for what
they draw, and a wait for their motion:

- `settleMotion()` pumps real frames until nothing has asked for one and every motion value on
  the binding's clock has rested for its quiet stretch, so every spring has come to rest by its
  own rule, a spring given a delay has run, and a gesture's timers have run out (a toast's stay
  is not waited out); it fails if a motion never rests, and at once if the motion runs on a
  `ManualMotionClock`. `pumpAndSettle` steps by 100 ms, which a spring crosses in large jumps.
- A tree on a `ManualMotionClock` (re-exported here) under a `MotionClockScope` moves only as
  the test runs it: `runMotionClock(clock, duration)` steps that clock by its own frames,
  `expectOnMotionClock(clock, moment)` fails when the tree asks the binding for frames or draws
  from a motion on another clock, and `drawnFromMotion` lists what it draws from.
- Controls: `toggleGlassSwitch`, `stepGlassStepper`, `setGlassSlider`, `selectGlassSegment`,
  `selectGlassPage` (page control), `selectGlassWheelRow`, `selectGlassDate`, `enterGlassText`,
  `clearGlassField`, `swipeGlassRow` and `pickGlassSwipeAction`.
- Bars and pages: `tapGlassBarItem`, `selectGlassTab` (a tab bar, a tab sidebar, or a sidebar
  hidden behind its button), `toggleGlassSidebar` (a tab scaffold's, a tab sidebar's or a
  split view's), `scrollGlassContent` (a finger's scroll under the bars) and `pullGlassRefresh`.
- Presentations: `pickGlassMenuItem` and `pickGlassContextMenuItem` (both through submenus),
  `openGlassContextMenu` (press and hold), `pickGlassAlertAction` (alerts and action sheets),
  `dismissGlassPresentation` (what a tap outside dismisses: a popover, an action sheet, a menu,
  a compact date picker, a sheet over dimming), `dismissGlassToast` and `selectGlassSheetDetent`.
- Each acts as a finger and the keyboard do, then waits for the motion; only
  `dismissGlassPresentation` acts as a screen reader does, through the dismissal the dimming
  offers, which a tap outside makes too.
- `find.glassBarItem(key)` finds a navigation bar or toolbar item by its `GlassBarItem.key`,
  `find.glassTab(tab)` a tab by its id or title, in a tab bar or a tab sidebar, and
  `find.glassListRow(row)` a list row by its value or title. `find.semantics.glassMenuItem(title)`
  finds a menu entry as a screen reader hears it, apart from the anchor or a preview showing
  the same title.
- `GlassTestScope` is a `GlassScope` on the flat renderer, so goldens draw the same on every
  machine: liquid glass reads the GPU, the flat renderer does not.

```dart
testWidgets('an alarm turns on, then goes', (tester) async {
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, page) => GlassTestScope(child: page!),
      home: const AlarmPage(),
    ),
  );
  await tester.selectGlassTab('Alarms');
  await tester.toggleGlassSwitch(find.byType(GlassSwitch));
  await tester.pickGlassContextMenuItem(find.text('7:00'), 'Delete');
  await tester.pickGlassAlertAction('Delete Alarm');
  expect(find.text('7:00'), findsNothing);
});
```
