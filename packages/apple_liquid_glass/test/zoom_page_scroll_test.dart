import 'dart:ui' show GestureSettings;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart' show DeviceGestureSettings;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _page = ValueKey<String>('page');
const _window = Rect.fromLTWH(0, 0, 402, 874);

/// Whichever scroll view lies under a finger on a zoomed page, a swipe that it
/// cannot scroll any further along goes to the page, however fast it begins.
void main() {
  Future<void> open(
    WidgetTester tester,
    Widget content, {
    TextDirection textDirection = TextDirection.ltr,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final source = MotionSource();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        textDirection: textDirection,
        home: Center(
          child: GlassZoomSource(
            source: source,
            child: const SizedBox.square(dimension: 100),
          ),
        ),
      ),
    );
    navigator.currentState!.push(
      GlassPageRoute<void>(
        source: source,
        builder: (context) => ColoredBox(
          key: _page,
          color: const Color(0xFFFFFFFF),
          child: content,
        ),
      ),
    );
    await tester.settleMotion();
  }

  ScrollPosition scrolled(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byKey(_page),
          matching: find.bySubtype<Scrollable>(),
        ),
      )
      .position;

  Future<TestGesture> drag(
    WidgetTester tester,
    Offset step, {
    double travel = 120,
    Offset from = const Offset(200, 400),
  }) async {
    final finger = await tester.startGesture(from);
    for (var moved = 0.0; moved < travel; moved += step.distance) {
      await finger.moveBy(step);
      await tester.pump(glassPumpStep);
    }
    return finger;
  }

  final rows = [
    for (var i = 0; i < 40; i++) SizedBox(height: 44, child: Text('Row $i')),
  ];
  final text = [for (var i = 0; i < 80; i++) 'Line $i'].join('\n');

  // 24 points pass the slop of a scroll view in the first move, as a flick
  // does.
  final scrollViews = <String, Widget Function(ScrollController scroll)>{
    'a list': (scroll) => ListView(controller: scroll, children: rows),
    'a list that bounces': (scroll) => ListView(
      controller: scroll,
      physics: const BouncingScrollPhysics(),
      children: rows,
    ),
    'a custom scroll view': (scroll) => CustomScrollView(
      controller: scroll,
      slivers: [SliverList.list(children: rows)],
    ),
    'a box that scrolls': (scroll) => SingleChildScrollView(
      controller: scroll,
      child: Column(children: rows),
    ),
    'a list from the bottom, as of a chat': (scroll) =>
        ListView(controller: scroll, reverse: true, children: rows),
  };
  for (final MapEntry(key: what, value: build) in scrollViews.entries) {
    for (final step in [3.0, 10.0, 24.0]) {
      testWidgets('$what with a controller of its own hands on a swipe down '
          'from its top, $step points a move, and scrolls everywhere else', (
        tester,
      ) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        await open(tester, build(scroll));
        final reversed = scroll.position.axisDirection == AxisDirection.up;
        final top = reversed ? scroll.position.maxScrollExtent : 0.0;
        final under = reversed ? top - 300 : 300.0;

        scroll.jumpTo(under);
        await tester.pump();
        var finger = await drag(tester, Offset(0, step));
        expect(tester.getRect(find.byKey(_page)), _window);
        expect((scroll.offset - top).abs(), lessThan(240));
        await finger.up();
        await tester.settleMotion();

        scroll.jumpTo(top);
        await tester.pump();
        finger = await drag(tester, Offset(0, step));
        expect(tester.getRect(find.byKey(_page)).width, lessThan(395));
        expect(scroll.offset, top, reason: 'the list keeps still');
        await finger.cancel();
        await tester.settleMotion();
        expect(tester.getRect(find.byKey(_page)), _window);

        finger = await drag(tester, Offset(0, -step));
        expect(tester.getRect(find.byKey(_page)), _window);
        expect((scroll.offset - top).abs(), greaterThan(60));
        await finger.up();
        await tester.settleMotion();
      });
    }
  }

  // Android's scroll views start 8 points in, before the page's swipe does.
  for (final step in [1.0, 3.0, 9.0, 24.0]) {
    testWidgets('a list that takes a finger after 8 points hands on a swipe '
        'down from its top, $step points a move', (tester) async {
      tester.view.gestureSettings = const GestureSettings(
        physicalTouchSlop: 8 * 3,
      );
      addTearDown(tester.view.resetGestureSettings);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await open(
        tester,
        ListView(
          controller: scroll,
          physics: const BouncingScrollPhysics(),
          children: rows,
        ),
      );
      expect(
        MediaQuery.of(tester.element(find.byKey(_page))).gestureSettings,
        const DeviceGestureSettings(touchSlop: 8),
      );
      var finger = await drag(tester, Offset(0, step));
      expect(tester.getRect(find.byKey(_page)).width, lessThan(395));
      expect(scroll.offset, 0);
      await finger.cancel();
      await tester.settleMotion();

      finger = await drag(tester, const Offset(0, 1), travel: 9);
      await finger.up();
      await tester.settleMotion();
      expect(tester.getRect(find.byKey(_page)), _window);

      finger = await drag(tester, Offset(0, -step));
      expect(tester.getRect(find.byKey(_page)), _window);
      expect(scroll.offset, greaterThan(60));
      await finger.up();
      await tester.settleMotion();
    });
  }

  for (final step in [3.0, 10.0, 24.0]) {
    testWidgets('a text of many lines hands on a swipe down from its first '
        'line, $step points a move', (tester) async {
      final controller = TextEditingController(text: text);
      addTearDown(controller.dispose);
      await open(
        tester,
        Center(child: GlassTextView(controller: controller)),
      );
      scrolled(tester).jumpTo(0);
      await tester.pump();
      final finger = await drag(tester, Offset(0, step));
      expect(tester.getRect(find.byKey(_page)).width, lessThan(395));
      expect(scrolled(tester).pixels, 0);
      await finger.cancel();
      await tester.settleMotion();
    });
  }

  for (final textDirection in TextDirection.values) {
    for (final step in [3.0, 24.0]) {
      testWidgets('pages side by side hand on a swipe back from the first of '
          'them, $step points a move, and turn from any other, '
          '${textDirection.name}', (tester) async {
        final pages = PageController();
        addTearDown(pages.dispose);
        await open(
          tester,
          PageView(
            controller: pages,
            children: [
              for (var i = 0; i < 3; i++) Center(child: Text('Photo $i')),
            ],
          ),
          textDirection: textDirection,
        );
        final back = Offset(
          textDirection == TextDirection.ltr ? step : -step,
          0,
        );

        pages.jumpToPage(1);
        await tester.pump();
        var finger = await drag(tester, back);
        expect(tester.getRect(find.byKey(_page)), _window);
        expect(pages.page, lessThan(0.8));
        await finger.cancel();
        await tester.settleMotion();

        pages.jumpToPage(0);
        await tester.pump();
        finger = await drag(tester, back);
        expect(tester.getRect(find.byKey(_page)).width, lessThan(395));
        expect(pages.page, 0);
        await finger.cancel();
        await tester.settleMotion();
        expect(tester.getRect(find.byKey(_page)), _window);
      });
    }
  }

  testWidgets('a list within a list hands on a swipe down once both stand at '
      'their top', (tester) async {
    final outer = ScrollController();
    final inner = ScrollController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    await open(
      tester,
      ListView(
        controller: outer,
        children: [
          const SizedBox(height: 100),
          SizedBox(
            height: 700,
            child: ListView(controller: inner, children: rows),
          ),
          ...rows,
        ],
      ),
    );
    for (final (outerAt, innerAt, shrinks) in [
      (0.0, 0.0, true),
      (60.0, 0.0, false),
      (0.0, 60.0, false),
    ]) {
      outer.jumpTo(outerAt);
      inner.jumpTo(innerAt);
      await tester.pump();
      final finger = await drag(tester, const Offset(0, 10));
      expect(
        tester.getRect(find.byKey(_page)).width,
        shrinks ? lessThan(395) : 402,
        reason: 'outer at $outerAt, inner at $innerAt',
      );
      await finger.cancel();
      await tester.settleMotion();
    }
  });

  testWidgets('a list that pulls the card around it keeps a swipe down from '
      'its top', (tester) async {
    var pulled = 0.0;
    final scroll = ScrollHandoffController.drag(
      DragInteraction(
        axis: Axis.vertical,
        onUpdate: (drag) => pulled = drag.translation.dy,
      ),
    );
    addTearDown(scroll.dispose);
    await open(tester, ListView(controller: scroll, children: rows));
    for (final step in [3.0, 24.0]) {
      pulled = 0;
      final finger = await drag(tester, Offset(0, step));
      expect(tester.getRect(find.byKey(_page)), _window);
      expect(pulled, greaterThan(80));
      await finger.up();
      await tester.settleMotion();
    }
  });

  testWidgets('a card that takes the drags of the list in it keeps a swipe '
      'down from its top', (tester) async {
    var pulled = 0.0;
    final handoff = ScrollHandoff.drag(
      DragInteraction(
        axis: Axis.vertical,
        onUpdate: (drag) => pulled = drag.translation.dy,
      ),
    );
    await open(
      tester,
      ScrollHandoffRegion(
        handoff: handoff,
        child: ListView(children: rows),
      ),
    );
    for (final step in [3.0, 24.0]) {
      pulled = 0;
      final finger = await drag(tester, Offset(0, step));
      expect(tester.getRect(find.byKey(_page)), _window);
      expect(pulled, greaterThan(80));
      await finger.up();
      await tester.settleMotion();
    }
  });

  testWidgets('a slider in a list at its top keeps a finger along its track', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var value = 0.2;
    await open(
      tester,
      StatefulBuilder(
        builder: (context, setState) => ListView(
          controller: scroll,
          children: [
            const SizedBox(height: 300),
            Padding(
              padding: const EdgeInsets.all(20),
              child: GlassSlider(
                value: value,
                onChanged: (to) => setState(() => value = to),
              ),
            ),
            ...rows,
          ],
        ),
      ),
    );
    final slider = tester.getRect(find.byType(GlassSlider));
    for (final step in [3.0, 24.0]) {
      final before = value;
      final finger = await drag(
        tester,
        Offset(step, 0),
        from: Offset(slider.left + slider.width * value, slider.center.dy),
      );
      expect(tester.getRect(find.byKey(_page)), _window);
      expect(value, greaterThan(before + 0.1));
      await finger.up();
      await tester.settleMotion();
    }
  });
}
