# apple_liquid_glass_test

Test helpers for apps built with `apple_liquid_glass`.

Add it beside `flutter_test`:

```yaml
dev_dependencies:
  apple_liquid_glass_test: ^1.0.0-dev.1
  flutter_test:
    sdk: flutter
```

It gives a `WidgetTester` the actions a user takes on the package's widgets, and a wait for
their motion:

- `settleMotion()` pumps real frames until nothing has asked for one for 0.4 s, so every
  spring has come to rest by its own rule and a gesture's timers have run out, and fails if a
  motion never rests. `pumpAndSettle` steps by 100 ms, which a spring crosses in large jumps.
- `toggleGlassSwitch`, `stepGlassStepper`, `setGlassSlider`, `pickGlassWheelRow`,
  `pickGlassDate`, `pickGlassMenuItem`, `swipeGlassRow`, `pickGlassSwipeAction`,
  `stepGlassSheetTo`, `tapGlassBarItem` and `typeIntoGlassField` act as a finger and the
  keyboard do, then wait for the motion.
- `find.glassBarItem(key)` finds a navigation bar or toolbar item by its `GlassBarItem.key`.
- `GlassTestScope` is a `GlassScope` on the flat renderer, so goldens draw the same on every
  machine: liquid glass reads the GPU, the flat renderer does not.

```dart
testWidgets('the alarm turns on', (tester) async {
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, page) => GlassTestScope(child: page!),
      home: const AlarmPage(),
    ),
  );
  await tester.toggleGlassSwitch(find.byType(GlassSwitch));
  expect(find.text('On'), findsOneWidget);
});
```
