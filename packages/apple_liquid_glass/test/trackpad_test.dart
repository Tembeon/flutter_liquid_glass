import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'presentations/support.dart';
import 'support/trackpad.dart';

const _page = Key('page');

Future<void> _push(
  WidgetTester tester,
  Widget page, {
  TextDirection direction = TextDirection.ltr,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    GlassTestApp(
      navigatorKey: navigator,
      textDirection: direction,
      home: const SizedBox.expand(child: Text('Home')),
    ),
  );
  navigator.currentState!.push(
    GlassPageRoute<void>(
      builder: (context) => KeyedSubtree(key: _page, child: page),
    ),
  );
  await tester.settleMotion();
}

Widget _rows(int count, {ScrollController? controller, Widget? first}) =>
    ListView(
      controller: controller,
      children: [
        ?first,
        for (var i = 0; i < count; i++)
          SizedBox(height: 60, child: Text('Row $i')),
      ],
    );

void main() {
  group('a page', () {
    for (final direction in TextDirection.values) {
      testWidgets('is swiped back from anywhere on it, ${direction.name}', (
        tester,
      ) async {
        final back = direction == TextDirection.ltr ? 1.0 : -1.0;
        await _push(tester, const SizedBox.expand(), direction: direction);
        final fingers = await TrackpadFingers.down(
          tester,
          const Offset(201, 400),
        );
        await fingers.moveBy(Offset(150 * back, 0));
        final left = tester.getRect(find.byKey(_page)).left * back;
        expect(left, moreOrLessEquals(120, epsilon: 2));
        await fingers.lift();
        await tester.settleMotion();
        expect(find.byKey(_page), findsNothing);
      });
    }

    testWidgets('returns from a short slow swipe, the pointer on its edge '
        'being no finger there', (tester) async {
      await _push(tester, const SizedBox.expand());
      final fingers = await TrackpadFingers.down(tester, const Offset(5, 400));
      await fingers.moveBy(const Offset(28, 0));
      expect(tester.getRect(find.byKey(_page)).left, 0);
      await fingers.moveBy(const Offset(28, 0), steps: 40);
      expect(tester.getRect(find.byKey(_page)).left, greaterThan(20));
      await fingers.moveBy(Offset.zero, steps: 5);
      await fingers.lift();
      await tester.settleMotion();
      expect(tester.getRect(find.byKey(_page)).left, 0);
    });

    testWidgets('leaves a pan along its list to the list, from its first '
        'points on', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await _push(tester, _rows(40, controller: scroll));
      final fingers = await TrackpadFingers.down(
        tester,
        const Offset(201, 400),
      );
      await fingers.moveBy(const Offset(0, -12), steps: 6);
      expect(scroll.offset, greaterThanOrEqualTo(6));
      await fingers.moveBy(const Offset(200, 0));
      await fingers.lift();
      await tester.settleMotion();
      expect(find.byKey(_page), findsOneWidget);
    });

    testWidgets('leaves a pan along pages that turn to them', (tester) async {
      await _push(
        tester,
        const GlassPageView(children: [Text('One'), Text('Two')]),
      );
      await trackpadPan(tester, const Offset(201, 400), const Offset(-300, 0));
      expect(tester.getTopLeft(find.text('Two')).dx, moreOrLessEquals(0));
      await trackpadPan(tester, const Offset(201, 400), const Offset(300, 0));
      expect(tester.getTopLeft(find.text('One')).dx, moreOrLessEquals(0));
      expect(find.byKey(_page), findsOneWidget);
    });
  });

  testWidgets('a row swipes open and shut, and stays shut under a pan along '
      'its list', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await _push(
      tester,
      _rows(
        40,
        controller: scroll,
        first: GlassSwipeActions(
          trailing: [
            GlassSwipeAction(title: 'Flag', onPressed: () {}),
          ],
          child: const GlassListRow(title: Text('Message')),
        ),
      ),
    );
    final row = tester.getCenter(find.text('Message'));
    final shut = tester.getTopLeft(find.text('Message')).dx;
    await trackpadPan(tester, row, const Offset(-120, 0));
    expect(tester.getTopLeft(find.text('Message')).dx, lessThan(shut - 50));
    await trackpadPan(tester, row, const Offset(120, 0));
    expect(tester.getTopLeft(find.text('Message')).dx, shut);
    expect(find.byKey(_page), findsOneWidget);
    final fingers = await TrackpadFingers.down(tester, row);
    await fingers.moveBy(const Offset(-3, -12), steps: 6);
    expect(scroll.offset, greaterThanOrEqualTo(6));
    await fingers.moveBy(const Offset(-120, 0));
    expect(tester.getTopLeft(find.text('Message')).dx, shut);
    await fingers.lift();
    await tester.settleMotion();
  });

  group('a sheet', () {
    Future<void> present(WidgetTester tester, WidgetBuilder builder) {
      GlassTestWindows.iPhone.apply(tester);
      return presentSheet(
        tester,
        (context) => showGlassSheet<void>(
          context: context,
          detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
          builder: builder,
        ),
      );
    }

    testWidgets('follows a pan, rests at the next detent and is swiped away', (
      tester,
    ) async {
      await present(tester, sheetContent);
      final medium = sheetRect(tester).top;
      final fingers = await TrackpadFingers.down(
        tester,
        Offset(201, medium + 100),
      );
      await fingers.moveBy(const Offset(0, -60));
      expect(sheetRect(tester).top, moreOrLessEquals(medium - 50, epsilon: 8));
      await fingers.moveBy(const Offset(0, -240));
      await fingers.lift();
      await tester.settleMotion();
      expect(sheetRect(tester).top, lessThan(100));
      await trackpadPan(tester, const Offset(201, 200), const Offset(0, 700));
      expect(find.byKey(sheetContentKey), findsNothing);
    });

    testWidgets('scrolls its list at once, and moves by a pan down at the '
        "list's top", (tester) async {
      await present(
        tester,
        (context) => ListView.builder(
          key: sheetContentKey,
          controller: GlassSheet.scrollControllerOf(context),
          itemCount: 50,
          itemBuilder: (context, i) =>
              SizedBox(height: 50, child: Text('row $i')),
        ),
      );
      const at = Offset(201, 600);
      await trackpadPan(tester, at, const Offset(0, -400));
      final large = sheetRect(tester).top;
      expect(large, lessThan(100));
      final list = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      final from = list.pixels;
      final fingers = await TrackpadFingers.down(tester, at);
      await fingers.moveBy(const Offset(0, -12), steps: 6);
      expect(list.pixels, greaterThanOrEqualTo(from + 6));
      await fingers.lift();
      await tester.settleMotion();
      list.jumpTo(0);
      await tester.pump();
      final down = await TrackpadFingers.down(tester, at);
      await down.moveBy(const Offset(0, 100));
      expect(sheetRect(tester).top, greaterThan(large + 50));
      expect(list.pixels, 0);
      await down.lift();
      await tester.settleMotion();
    });
  });

  testWidgets('a zoomed page follows a pan and goes back into its source', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: Center(
          child: GlassZoomSource(
            source: link,
            child: const SizedBox(width: 100, height: 100),
          ),
        ),
      ),
    );
    Future<void> push(Widget page) async {
      navigator.currentState!.push(
        GlassPageRoute<void>(
          source: link,
          builder: (context) => KeyedSubtree(key: _page, child: page),
        ),
      );
      await tester.settleMotion();
    }

    await push(const SizedBox.expand());
    final fingers = await TrackpadFingers.down(tester, const Offset(201, 300));
    await fingers.moveBy(const Offset(60, 0));
    expect(tester.getRect(find.byKey(_page)).width, lessThan(395));
    await fingers.moveBy(const Offset(200, 0));
    await fingers.lift();
    await tester.settleMotion();
    expect(find.byKey(_page), findsNothing);

    await push(_rows(40));
    await trackpadPan(tester, const Offset(201, 300), const Offset(260, 0));
    expect(find.byKey(_page), findsNothing);
  });

  testWidgets("a calendar's months turn", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassDatePicker(
            value: DateTime(2026, 5, 15),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.settleMotion();
    expect(find.textContaining('May'), findsWidgets);
    await trackpadPan(
      tester,
      tester.getCenter(find.text('15').first),
      const Offset(-250, 0),
    );
    expect(find.textContaining('June'), findsWidgets);
  });

  testWidgets('a toast is swiped away', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(
      GlassTestApp(
        builder: (context, child) => GlassToaster(child: child!),
        home: const SizedBox.expand(key: _page),
      ),
    );
    final toast = showGlassToast(
      context: tester.element(find.byKey(_page)),
      duration: null,
      toast: const GlassToast(title: Text('Copied')),
    );
    await tester.pumpMotionFrames(90);
    final fingers = await TrackpadFingers.down(
      tester,
      tester.getCenter(find.text('Copied')),
    );
    await fingers.moveBy(const Offset(0, -80));
    await fingers.lift();
    expect(toast.isShown, isFalse);
    await tester.pumpMotionFrames(90);
  });

  testWidgets('a pull starts a refresh under the fingers', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    var refreshes = 0;
    await tester.pumpWidget(
      GlassTestApp(
        home: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            GlassSliverRefreshControl(onRefresh: () async => refreshes++),
            const SliverToBoxAdapter(child: SizedBox(height: 2000)),
          ],
        ),
      ),
    );
    final fingers = await TrackpadFingers.down(tester, const Offset(201, 300));
    await fingers.moveBy(const Offset(0, 200));
    expect(refreshes, 0);
    await fingers.moveBy(const Offset(0, 500));
    expect(refreshes, 1);
    await fingers.lift();
    await tester.settleMotion();
    // A flick lifts before the pull is long enough, and bounces past it.
    final flick = await TrackpadFingers.down(tester, const Offset(201, 300));
    await flick.moveBy(const Offset(0, 200), steps: 2);
    await flick.lift();
    await tester.settleMotion();
    expect(refreshes, 1);
  });

  testWidgets('a row held by its grip stays under the mouse while two fingers '
      'scroll its list, and a pan that begins on a grip scrolls too', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final ids = [for (var i = 0; i < 40; i++) i];
    final moves = <(int, int)>[];
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassListEditing(
          editing: true,
          child: CustomScrollView(
            slivers: [
              GlassSliverListSection(
                ids: ids,
                itemCount: ids.length,
                onReorderItem: (from, to) => moves.add((from, to)),
                itemBuilder: (context, i) => GlassListRow(
                  key: ValueKey(i),
                  id: i,
                  title: Text('Row $i'),
                  accessories: const [GlassListAccessory.reorder()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final row = find.byKey(const ValueKey(3));
    final grip = tester.getCenter(
      find.descendant(of: row, matching: find.byType(RawGlassReorderHandle)),
    );
    final list = tester.state<ScrollableState>(find.byType(Scrollable));
    await trackpadPan(tester, grip, const Offset(0, -60));
    expect(list.position.pixels, greaterThan(50));
    expect(moves, isEmpty);
    list.position.jumpTo(0);
    await tester.pump();

    final mouse = await tester.startGesture(
      grip,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    final fingers = await TrackpadFingers.down(tester, grip);
    await fingers.moveBy(const Offset(0, -200));
    expect(list.position.pixels, moreOrLessEquals(200));
    expect(tester.getCenter(row).dy, moreOrLessEquals(grip.dy, epsilon: 1));
    await fingers.lift();
    await tester.pumpMotionFrames(60);
    expect(list.position.pixels, greaterThan(200), reason: 'momentum');
    expect(tester.getCenter(row).dy, moreOrLessEquals(grip.dy, epsilon: 1));
    await mouse.up();
    await tester.settleMotion();
    expect(moves.single.$1, 3);
    expect(moves.single.$2, greaterThan(3));
  });

  testWidgets('controls hear nothing of a pan', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final log = <String>[];
    await tester.pumpWidget(
      GlassTestApp(
        home: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            GlassButton(
              onPressed: () => log.add('button'),
              child: const Text('Button'),
            ),
            GlassSlider(value: 0.5, onChanged: (_) => log.add('slider')),
            GlassSwitch(value: false, onChanged: (_) => log.add('switch')),
            GlassStepper(value: 1, onChanged: (_) => log.add('stepper')),
            GlassSegmentedControl<int>(
              segments: const [
                GlassSegment(value: 0, label: Text('A')),
                GlassSegment(value: 1, label: Text('B')),
              ],
              groupValue: 0,
              onChanged: (_) => log.add('segments'),
            ),
          ],
        ),
      ),
    );
    for (final control in [
      GlassButton,
      GlassSlider,
      GlassSwitch,
      GlassStepper,
      GlassSegmentedControl<int>,
    ]) {
      final at = tester.getCenter(find.byType(control));
      for (final by in const [Offset(60, 0), Offset(0, 60), Offset.zero]) {
        await trackpadPan(tester, at, by);
      }
    }
    expect(log, isEmpty);
  });
}
