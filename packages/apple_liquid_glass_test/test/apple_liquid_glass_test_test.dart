import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, page) => GlassTestScope(child: page!),
  home: Center(child: SizedBox(width: 360, child: child)),
);

Future<String?> _failureOf(Future<void> wait) async {
  try {
    await wait;
  } on TestFailure catch (failure) {
    return failure.message;
  }
  return null;
}

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('settleMotion pumps real frames until the springs rest', (
    tester,
  ) async {
    var on = false;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, set) => Center(
            child: GlassSwitch(
              value: on,
              onChanged: (value) => set(() => on = value),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(GlassSwitch));
    final frames = await tester.settleMotion();
    expect(frames, greaterThan(5));
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(on, isTrue);
  });

  testWidgets('settleMotion waits for a motion that waits out a delay '
      'without asking for frames', (tester) async {
    final opacity = MotionValue<double>(0);
    await tester.pumpWidget(
      _app(
        MotionTransition(
          opacity: opacity,
          child: const SizedBox.square(dimension: 50),
        ),
      ),
    );
    opacity.animate(
      MotionClock.instance.now,
      1,
      animation: const Spring.response(0.3),
      delay: 0.6,
    );
    await tester.settleMotion();
    expect(opacity.value, 1);
    expect(MotionClock.instance.isIdle, isTrue);
  });

  testWidgets('a tree under a manual clock moves only as the test runs that '
      'clock, and the checks tell when it strays onto the binding clock', (
    tester,
  ) async {
    final clock = ManualMotionClock();
    final offset = MotionValue(Offset.zero, clock: clock);
    final stray = MotionValue<double>(1);
    Widget tree({required bool strays}) => MotionClockScope(
      clock: clock,
      child: _app(
        MotionTransition(
          offset: offset,
          opacity: strays ? stray : null,
          child: const SizedBox.square(dimension: 50),
        ),
      ),
    );
    await tester.pumpWidget(tree(strays: false));
    withAnimation(
      const TimingCurve.linear(duration: 1),
      () => offset.target = const Offset(100, 0),
    );
    await tester.runMotionClock(clock, const Duration(milliseconds: 500));
    expect(offset.value.dx, closeTo(50, 2));
    expect(tester.drawnClocks, contains(same(clock)));
    await tester.runMotionClock(clock, const Duration(milliseconds: 600));
    await tester.expectOnMotionClock(clock, 'at rest');

    await tester.pumpWidget(tree(strays: true));
    expect(
      await _failureOf(tester.expectOnMotionClock(clock, 'straying')),
      contains('another clock'),
    );
  });

  testWidgets('settleMotion fails at once, naming runMotionClock, when the '
      "binding's clock is a manual one with motion on its way", (
    tester,
  ) async {
    final clock = MotionClock.instance = ManualMotionClock();
    final opacity = MotionValue<double>(0);
    await tester.pumpWidget(
      _app(
        MotionTransition(
          opacity: opacity,
          child: const SizedBox.square(dimension: 50),
        ),
      ),
    );
    opacity.animate(clock.now, 1, animation: const Spring.response(0.3));
    expect(
      await _failureOf(tester.settleMotion(timeout: glassPumpStep * 4)),
      contains('runMotionClock'),
    );
  });

  testWidgets('settleMotion fails, naming runMotionClock, when the tree '
      'moves on the manual clock of a scope that nothing ran', (tester) async {
    final clock = ManualMotionClock();
    final offset = MotionValue(Offset.zero, clock: clock);
    await tester.pumpWidget(
      MotionClockScope(
        clock: clock,
        child: _app(
          MotionTransition(
            offset: offset,
            child: const SizedBox.square(dimension: 50),
          ),
        ),
      ),
    );
    withAnimation(
      const TimingCurve.linear(duration: 1),
      () => offset.target = const Offset(100, 0),
    );
    expect(
      await _failureOf(tester.settleMotion()),
      contains('runMotionClock'),
    );
  });

  testWidgets('runMotionClock steps the frames of the clock it runs, to the '
      'end of the frame its duration ends in', (tester) async {
    for (final (rate, duration, frames) in [
      (120.0, const Duration(milliseconds: 5), 1),
      (60.0, const Duration(milliseconds: 5), 1),
      (120.0, const Duration(milliseconds: 16), 2),
      (120.0, const Duration(microseconds: 16667), 2),
      (120.0, const Duration(milliseconds: 500), 60),
    ]) {
      final clock = ManualMotionClock(frameRate: rate);
      await tester.runMotionClock(clock, duration);
      expect(
        clock.now,
        closeTo(frames / rate, 1e-9),
        reason: '$duration at $rate Hz',
      );
    }
  });

  testWidgets('settleMotion waits out a tap that waits to tell itself from '
      'a double tap', (tester) async {
    final heard = <String>[];
    final interactions = [
      TapInteraction(
        count: 2,
        onTap: (t) => heard.add('two'),
      ).exclusively(TapInteraction(onTap: (t) => heard.add('one'))),
    ];
    await tester.pumpWidget(
      _app(
        InputRegion(
          interactions: interactions,
          child: const SizedBox.square(key: Key('taps'), dimension: 50),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('taps')));
    await tester.settleMotion();
    expect(heard, ['one']);
  });

  testWidgets('toggleGlassSwitch and stepGlassStepper act as a finger does', (
    tester,
  ) async {
    var on = false;
    var count = 1.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, set) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GlassSwitch(
                value: on,
                onChanged: (value) => set(() => on = value),
              ),
              GlassStepper(
                value: count,
                onChanged: (value) => set(() => count = value),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.toggleGlassSwitch(find.byType(GlassSwitch));
    expect(on, isTrue);
    await tester.stepGlassStepper(find.byType(GlassStepper));
    expect(count, 2);
    await tester.stepGlassStepper(find.byType(GlassStepper), up: false);
    expect(count, 1);
  });

  testWidgets("a haptic recorder above the test scope hears a switch's "
      'toggle, over the platform player the scope gives', (tester) async {
    final haptics = MotionHapticRecorder();
    await tester.pumpWidget(
      MotionHapticScope(
        player: haptics,
        child: _app(GlassSwitch(value: false, onChanged: (_) {})),
      ),
    );
    await tester.toggleGlassSwitch(find.byType(GlassSwitch));
    expect(haptics.played, [MotionHaptic.lightImpact]);
  });

  testWidgets('pickGlassSwipeAction opens a row and taps its action', (
    tester,
  ) async {
    final actions = <String>[];
    await tester.pumpWidget(
      _app(
        GlassListSection(
          children: [
            GlassSwipeActions(
              trailing: [
                GlassSwipeAction(
                  title: 'Flag',
                  onPressed: () => actions.add('flag'),
                ),
              ],
              child: const GlassListRow(title: Text('Fern')),
            ),
          ],
        ),
      ),
    );
    await tester.pickGlassSwipeAction(find.text('Fern'), 'Flag');
    expect(actions, ['flag']);
  });

  testWidgets('pickGlassSwipeAction opens a row of a raw core and taps its '
      'action', (tester) async {
    final actions = <int>[];
    await tester.pumpWidget(
      _app(
        RawGlassSwipeActions(
          trailing: [
            GlassSwipeAction(title: 'Pin', onPressed: () => actions.add(0)),
          ],
          actionBuilder: (context, details) =>
              const SizedBox(width: 80, child: Text('Pin')),
          child: const SizedBox(
            width: double.infinity,
            height: 44,
            child: Text('Fern'),
          ),
        ),
      ),
    );
    await tester.pickGlassSwipeAction(find.text('Fern'), 'Pin');
    expect(actions, [0]);
  });

  testWidgets('selectGlassDate picks on the calendar it is given, not on '
      'another on screen', (tester) async {
    tester.view.physicalSize = const Size(1024 * 3, 1366 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    var first = DateTime(2026, 10, 14);
    var second = DateTime(2026, 10, 14);
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, set) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GlassDatePicker(
                value: first,
                today: DateTime(2026, 10, 14),
                onChanged: (value) => set(() => first = value),
              ),
              GlassDatePicker(
                key: const Key('second'),
                value: second,
                today: DateTime(2026, 10, 14),
                onChanged: (value) => set(() => second = value),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.selectGlassDate(
      find.byKey(const Key('second')),
      DateTime(2026, 11, 3),
    );
    expect(second, DateTime(2026, 11, 3));
    expect(first, DateTime(2026, 10, 14));
  });

  test("GlassTestScope is a GlassScope with the root's own defaults that "
      'draws flat', () {
    const scope = GlassTestScope(
      themeSpring: Spring.snappy,
      barColumnBehavior: GlassBarColumnBehavior.automatic,
      child: SizedBox(),
    );
    const root = GlassScope(child: SizedBox());
    expect(scope.themeSpring, Spring.snappy);
    expect(scope.barColumnBehavior, GlassBarColumnBehavior.automatic);
    expect(scope.renderer, isA<FlatGlassRenderer>());
    const defaults = GlassTestScope(child: SizedBox());
    expect(defaults.themeSpring, root.themeSpring);
    expect(defaults.theme, root.theme);
    expect(defaults.traits, root.traits);
  });

  testWidgets('pickGlassSwipeAction opens a row whose actions take most of '
      'it, as a quick finger does', (tester) async {
    final actions = <String>[];
    await tester.pumpWidget(
      _app(
        GlassListSection(
          children: [
            GlassSwipeActions(
              trailing: [
                for (final title in ['Alpha1', 'Bravo2', 'Charl3'])
                  GlassSwipeAction(
                    title: title,
                    onPressed: () => actions.add(title),
                  ),
              ],
              child: const GlassListRow(title: Text('Fern')),
            ),
          ],
        ),
      ),
    );
    await tester.pickGlassSwipeAction(find.text('Fern'), 'Charl3');
    expect(actions, ['Charl3']);
  });

  testWidgets('enterGlassText types into a text field', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(GlassTextField(controller: controller, placeholder: 'Name')),
    );
    await tester.enterGlassText(find.byType(GlassTextField), 'Moss');
    expect(controller.text, 'Moss');
  });

  testWidgets('pickGlassMenuItem opens a menu and picks an entry', (
    tester,
  ) async {
    var room = 'Kitchen';
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, set) => Center(
            child: GlassPopUpButton<String>(
              value: room,
              menuChildren: const [
                GlassPopUpItem(value: 'Kitchen', title: 'Kitchen'),
                GlassPopUpItem(value: 'Balcony', title: 'Balcony'),
              ],
              onChanged: (value) => set(() => room = value),
            ),
          ),
        ),
      ),
    );
    await tester.pickGlassMenuItem(find.text('Kitchen'), 'Balcony');
    expect(room, 'Balcony');
  });

  testWidgets('setGlassSlider drags the thumb to a value', (tester) async {
    var volume = 0.2;
    var stops = 0.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, set) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GlassSlider(
                key: const Key('volume'),
                value: volume,
                onChanged: (value) => set(() => volume = value),
              ),
              GlassSlider(
                key: const Key('stops'),
                value: stops,
                ticks: 5,
                onChanged: (value) => set(() => stops = value),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.setGlassSlider(find.byKey(const Key('volume')), 0.7);
    expect(volume, moreOrLessEquals(0.7, epsilon: 0.02));
    await tester.setGlassSlider(find.byKey(const Key('volume')), 0.1);
    expect(volume, moreOrLessEquals(0.1, epsilon: 0.02));
    await tester.setGlassSlider(find.byKey(const Key('stops')), 0.75);
    expect(stops, 0.75);
  });

  testWidgets('selectGlassWheelRow turns a wheel to a row', (tester) async {
    var row = 3;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, set) => SizedBox(
            height: 216,
            child: RawGlassWheel(
              count: 30,
              value: row,
              onChanged: (value) => set(() => row = value),
              cylinder: const GlassPickerCylinder(height: 216, row: 34),
              rowBuilder: (context, row) => Center(child: Text('$row')),
            ),
          ),
        ),
      ),
    );
    await tester.selectGlassWheelRow(find.byType(RawGlassWheel), 9);
    expect(row, 9);
    await tester.selectGlassWheelRow(find.byType(RawGlassWheel), 1);
    expect(row, 1);
  });

  testWidgets('selectGlassDate turns the calendar to a month and picks a day', (
    tester,
  ) async {
    var day = DateTime(2026, 10, 14);
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, set) => GlassDatePicker(
            value: day,
            today: DateTime(2026, 10, 14),
            onChanged: (value) => set(() => day = value),
          ),
        ),
      ),
    );
    await tester.selectGlassDate(
      find.byType(GlassDatePicker),
      DateTime(2027, 1, 9),
    );
    expect(day, DateTime(2027, 1, 9));
    await tester.selectGlassDate(
      find.byType(GlassDatePicker),
      DateTime(2026, 11, 30),
    );
    expect(day, DateTime(2026, 11, 30));
  });

  testWidgets('selectGlassSheetDetent cycles a sheet to a detent with its '
      'grabber', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402 * 3, 874 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => GestureDetector(
            onTap: () => showGlassSheet<void>(
              context,
              detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
              builder: (context) => const Text('Filters'),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.settleMotion();
    final sheet = GlassSheet.of(tester.element(find.text('Filters')));
    expect(sheet.detent, GlassSheetDetent.medium);
    await tester.selectGlassSheetDetent(
      find.text('Filters'),
      GlassSheetDetent.large,
    );
    expect(sheet.detent, GlassSheetDetent.large);
    await tester.selectGlassSheetDetent(
      find.text('Filters'),
      GlassSheetDetent.medium,
    );
    expect(sheet.detent, GlassSheetDetent.medium);
  });

  testWidgets('find.glassBarItem finds a bar item by its key, and '
      'tapGlassBarItem taps it', (tester) async {
    var shared = 0;
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Notes'),
            trailing: [
              GlassBarItem(
                key: const ValueKey('share'),
                icon: const SizedBox.square(dimension: 20),
                semanticLabel: 'Share',
                onPressed: () => shared++,
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.settleMotion();
    expect(find.glassBarItem(const ValueKey('share')), findsOneWidget);
    expect(find.glassBarItem(const ValueKey('edit')), findsNothing);
    await tester.tapGlassBarItem(const ValueKey('share'));
    expect(shared, 1);
  });
}
