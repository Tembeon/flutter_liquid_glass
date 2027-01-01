import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/windows.dart';

Widget _app(Widget child) => MediaQuery(
  data: const MediaQueryData(size: Size(402, 874)),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassTestScope(child: child),
  ),
);

/// What drags the pages.
final _drags = ValueVariant(const {
  PointerDeviceKind.touch,
  PointerDeviceKind.mouse,
});

/// The steps of a swipe on a trackpad and of the way it runs out, a frame
/// apart, as shares of the whole.
final List<double> _swipe = () {
  const steps = <double>[
    2,
    8,
    18,
    30,
    36,
    34,
    30,
    26,
    22,
    19,
    16,
    14,
    12,
    10,
    8,
    7,
    6,
    5,
    4,
    3.5,
    3,
    2.5,
    2,
    2,
    1.5, //
    1.5, 1, 1, 1, 1, 1, .5, .5, .5, .5, .5,
  ];
  final whole = steps.reduce((a, b) => a + b);
  return [for (final step in steps) step / whole];
}();

/// The page whose dot the control draws as the current one.
int _dot(WidgetTester tester) => tester
    .widget<GlassPageControlIndicators>(find.byType(GlassPageControlIndicators))
    .details
    .pose
    .value
    .page;

/// Pumps [frames] frames of 16 ms and gives the dot each one shows.
Future<List<int>> _dots(WidgetTester tester, int frames) async => [
  for (var i = 0; i < frames; i++)
    await tester
        .pump(const Duration(milliseconds: 16))
        .then((_) => _dot(tester)),
];

/// Shows [count] pages; the controller they turn on.
Future<PageController> _pumpPages(
  WidgetTester tester, {
  int count = 5,
  TextDirection direction = TextDirection.ltr,
  ValueChanged<int>? onPageChanged,
}) async {
  iPhoneWithoutSafeArea.apply(tester);
  final controller = PageController();
  addTearDown(controller.dispose);
  await _show(
    tester,
    controller,
    count,
    direction: direction,
    onPageChanged: onPageChanged,
  );
  return controller;
}

Future<void> _show(
  WidgetTester tester,
  PageController controller,
  int count, {
  TextDirection direction = TextDirection.ltr,
  ValueChanged<int>? onPageChanged,
}) => tester.pumpWidget(
  _app(
    Directionality(
      textDirection: direction,
      child: GlassPageView(
        controller: controller,
        onPageChanged: onPageChanged,
        children: [
          for (var i = 0; i < count; i++) SizedBox.expand(key: ValueKey(i)),
        ],
      ),
    ),
  ),
);

Rect _controlRect(WidgetTester tester) =>
    tester.getRect(find.byType(GlassPageControl));

Offset _next(WidgetTester tester) =>
    _controlRect(tester).centerRight - const Offset(6, 0);

Offset _previous(WidgetTester tester) =>
    _controlRect(tester).centerLeft + const Offset(6, 0);

void main() {
  testWidgets('a tap on the dots changes the dot once, at the lift, and the '
      'page turns in 0.32 s', (tester) async {
    final shown = <int>[];
    final controller = await _pumpPages(tester, onPageChanged: shown.add);
    await tester.tapAt(_next(tester));
    await tester.pump();
    expect(_dot(tester), 1);
    expect(await _dots(tester, 10), everyElement(1));
    expect(controller.page, inExclusiveRange(0, 1));
    expect(await _dots(tester, 14), everyElement(1));
    expect(controller.page, 1);
    expect(shown, [1]);
  });

  testWidgets('taps during a turn count on from the page picked, past pages '
      'on the way', (tester) async {
    final controller = await _pumpPages(tester);
    final dots = <int>[];
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(_next(tester));
      dots.addAll(await _dots(tester, 3));
    }
    expect(dots, [1, 1, 1, 2, 2, 2, 3, 3, 3]);
    expect(await _dots(tester, 30), everyElement(3));
    expect(controller.page, 3);
    await tester.tapAt(_next(tester));
    await _dots(tester, 3);
    await tester.tapAt(_previous(tester));
    expect(await _dots(tester, 30), everyElement(3));
    expect(controller.page, 3);
  });

  testWidgets('a scrub along the dots shows each page at once, one per step', (
    tester,
  ) async {
    final shown = <int>[];
    final controller = await _pumpPages(tester, onPageChanged: shown.add);
    final gesture = await tester.startGesture(
      _controlRect(tester).centerLeft + const Offset(19, 0),
    );
    await tester.pump(const Duration(milliseconds: 200));
    for (var i = 1; i <= 3; i++) {
      await gesture.moveBy(const Offset(18, 0));
      await tester.pump();
      expect(controller.page, i);
      expect(_dot(tester), i);
    }
    await gesture.up();
    expect(await _dots(tester, 30), everyElement(3));
    expect(controller.page, 3);
    expect(shown, [1, 2, 3]);
  });

  testWidgets('a mouse that rests on a dot shows its page at once', (
    tester,
  ) async {
    final controller = await _pumpPages(tester);
    final mouse = await tester.startGesture(
      _controlRect(tester).centerRight - const Offset(19, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(const Duration(milliseconds: 160));
    await tester.pump();
    expect(controller.page, 4);
    expect(_dot(tester), 4);
    await mouse.up();
    expect(await _dots(tester, 30), everyElement(4));
  });

  testWidgets('a step of a mouse wheel turns one page', (tester) async {
    final pages = await _pumpPages(tester);
    final mouse = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(tester.getCenter(find.byType(GlassPageView)));
    for (final (step, page) in [(8.0, 1), (100.0, 2), (-8.0, 1)]) {
      await tester.sendEventToBinding(mouse.scroll(Offset(step, 0)));
      await tester.settleMotion();
      expect(pages.page, page, reason: '$step');
    }
  });

  testWidgets('a swipe on a trackpad that comes as steps of a wheel, as on the '
      'web, turns as many pages as it covers, at least one', (tester) async {
    final pages = await _pumpPages(tester);
    final mouse = TestPointer(1, PointerDeviceKind.trackpad)
      ..hover(tester.getCenter(find.byType(GlassPageView)));
    Future<void> swipe(double by) async {
      for (var i = 0; i < _swipe.length; i++) {
        await tester.sendEventToBinding(
          mouse.scroll(Offset(_swipe[i] * by, 0)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.settleMotion();
    }

    for (final (by, page) in [
      (60.0, 1),
      (-60.0, 0),
      (430.0, 1),
      (430.0, 2),
      (-430.0, 1),
      (860.0, 3),
      (-1300.0, 0),
    ]) {
      await swipe(by);
      expect(pages.page, page, reason: 'after $by');
    }
  });

  testWidgets('a turn builds no page that already stands', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    final built = <int>[];
    await tester.pumpWidget(
      _app(
        GlassPageView.builder(
          itemCount: 5,
          itemBuilder: (context, index) {
            built.add(index);
            return Text('$index');
          },
        ),
      ),
    );
    await tester.tapAt(_next(tester));
    await tester.settleMotion();
    await tester.fling(find.text('1'), const Offset(-200, 0), 1000);
    await tester.settleMotion();
    expect(find.text('2'), findsOneWidget);
    expect(built, [0, 1, 2]);
  });

  testWidgets('a finger that catches a turn takes the dot along, and letting '
      'go settles both on one page', (tester) async {
    final controller = await _pumpPages(tester);
    await tester.tapAt(_next(tester));
    await _dots(tester, 6);
    expect(controller.page, inExclusiveRange(0, 0.5));
    final gesture = await tester.startGesture(const Offset(200, 400));
    await _dots(tester, 2);
    expect(_dot(tester), 0);
    await gesture.up();
    await tester.settleMotion();
    expect(_dot(tester), controller.page);
  });

  testWidgets('the app turning the pages during a turn moves the dot there', (
    tester,
  ) async {
    final controller = await _pumpPages(tester);
    await tester.tapAt(_next(tester));
    await _dots(tester, 3);
    controller.jumpToPage(4);
    expect(await _dots(tester, 30), everyElement(4));
    await tester.tapAt(_previous(tester));
    await _dots(tester, 3);
    unawaited(
      controller.animateToPage(
        1,
        duration: const Duration(milliseconds: 100),
        curve: Curves.linear,
      ),
    );
    await tester.settleMotion();
    expect(controller.page, 1);
    expect(_dot(tester), 1);
  });

  testWidgets('pages that go during a turn leave the dot on the page that '
      'shows', (tester) async {
    final controller = await _pumpPages(tester);
    controller.jumpToPage(3);
    await tester.pump();
    await tester.tapAt(_next(tester));
    await _dots(tester, 3);
    await _show(tester, controller, 2);
    await tester.settleMotion();
    expect(controller.page, 1);
    expect(_dot(tester), 1);
    await tester.tapAt(_previous(tester));
    await _dots(tester, 3);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('right to left the dots left of the current one turn on', (
    tester,
  ) async {
    final controller = await _pumpPages(tester, direction: TextDirection.rtl);
    await tester.tapAt(_previous(tester));
    expect(await _dots(tester, 30), everyElement(1));
    expect(controller.page, 1);
  });

  testWidgets('a page control across the foot follows the pages and turns '
      'them', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    final shown = <int>[];
    await tester.pumpWidget(
      _app(
        GlassPageView(
          onPageChanged: shown.add,
          children: const [Text('One'), Text('Two'), Text('Three')],
        ),
      ),
    );
    final control = find.byType(GlassPageControl);
    expect(tester.widget<GlassPageControl>(control).page, 0);
    expect(tester.getRect(control).bottom, 874);
    expect(tester.getCenter(control).dx, 201);
    await tester.fling(find.text('One'), const Offset(-200, 0), 1000);
    await tester.settleMotion();
    expect(shown, [1]);
    expect(tester.widget<GlassPageControl>(control).page, 1);
    final rect = tester.getRect(control);
    await tester.tapAt(rect.centerRight - const Offset(8, 0));
    await tester.settleMotion();
    expect(shown, [1, 2]);
    expect(find.text('Three'), findsOneWidget);
  });

  testWidgets('one page hides the control unless it shows always; never '
      'shows none', (tester) async {
    await tester.pumpWidget(_app(const GlassPageView(children: [Text('One')])));
    expect(find.byType(GlassPageControl), findsNothing);
    await tester.pumpWidget(
      _app(
        const GlassPageView(
          indexDisplay: GlassPageIndexDisplay.always,
          children: [Text('One')],
        ),
      ),
    );
    expect(find.byType(GlassPageControl), findsOneWidget);
    await tester.pumpWidget(
      _app(
        const GlassPageView(
          indexDisplay: GlassPageIndexDisplay.never,
          children: [Text('One'), Text('Two')],
        ),
      ),
    );
    expect(find.byType(GlassPageControl), findsNothing);
  });

  testWidgets('a control that comes or goes leaves the pages as they are', (
    tester,
  ) async {
    iPhoneWithoutSafeArea.apply(tester);
    var built = 0;
    Widget pages(GlassPageIndexDisplay display) => _app(
      GlassPageView(
        indexDisplay: display,
        children: [
          const Text('One'),
          _Counted('Two', onInit: () => built++),
        ],
      ),
    );
    await tester.pumpWidget(pages(GlassPageIndexDisplay.always));
    await tester.fling(find.text('One'), const Offset(-200, 0), 1000);
    await tester.settleMotion();
    expect(find.text('Two').hitTestable(), findsOneWidget);
    for (final display in [
      GlassPageIndexDisplay.never,
      GlassPageIndexDisplay.always,
    ]) {
      await tester.pumpWidget(pages(display));
      expect(find.text('Two').hitTestable(), findsOneWidget);
    }
    expect(built, 1);
    expect(
      tester.widget<GlassPageControl>(find.byType(GlassPageControl)).page,
      1,
    );
  });

  testWidgets('the control stands on the page that shows after pages go and '
      'come back', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    final controller = PageController(initialPage: 4);
    addTearDown(controller.dispose);
    Future<void> show(int count) async {
      await tester.pumpWidget(
        _app(
          GlassPageView(
            controller: controller,
            children: [for (var i = 0; i < count; i++) Text('$i')],
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(
        tester.widget<GlassPageControl>(find.byType(GlassPageControl)).page,
        controller.page!.round(),
      );
    }

    await show(5);
    await show(3);
    expect(controller.page, 2);
    await show(5);
    expect(controller.page, 2);
  });

  testWidgets('pages stand the spacing apart, each as wide as the view', (
    tester,
  ) async {
    iPhoneWithoutSafeArea.apply(tester);
    final controller = PageController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        GlassPageView(
          controller: controller,
          pageSpacing: 20,
          children: const [
            SizedBox.expand(key: Key('one')),
            SizedBox.expand(key: Key('two')),
          ],
        ),
      ),
    );
    expect(tester.getRect(find.byKey(const Key('one'))).width, 402);
    controller.jumpTo(211);
    await tester.pump();
    final one = tester.getRect(find.byKey(const Key('one')));
    final two = tester.getRect(find.byKey(const Key('two')));
    expect(two.left - one.right, 20);
    expect(two.width, 402);
  });

  testWidgets('a drag starts moving the pages 10 points in, then follows '
      'the finger', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(
      _app(
        const GlassPageView(
          children: [
            SizedBox.expand(key: Key('one')),
            SizedBox.expand(key: Key('two')),
          ],
        ),
      ),
    );
    final gesture = await tester.startGesture(
      const Offset(300, 400),
      kind: _drags.currentValue!,
    );
    await gesture.moveBy(const Offset(-9, 0));
    await tester.pump();
    expect(tester.getRect(find.byKey(const Key('one'))).left, 0);
    await gesture.moveBy(const Offset(-1.5, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(-20, 0));
    await tester.pump();
    expect(
      tester.getRect(find.byKey(const Key('one'))).left,
      closeTo(-(30.5 - 10), 0.6),
    );
    await gesture.up();
  }, variant: _drags);

  testWidgets('vertical pages turn up and down and show no page control', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const GlassPageView(
          scrollDirection: Axis.vertical,
          children: [Text('One'), Text('Two')],
        ),
      ),
    );
    expect(find.byType(GlassPageControl), findsNothing);
    await tester.fling(
      find.text('One'),
      const Offset(0, -200),
      1000,
      deviceKind: _drags.currentValue!,
    );
    await tester.settleMotion();
    expect(find.text('Two'), findsOneWidget);
    expect(find.text('One'), findsNothing);
  }, variant: _drags);

  testWidgets('the builder form builds pages as they come near and counts '
      'them in its control', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    final built = <int>{};
    Widget view(int count) => _app(
      GlassPageView.builder(
        itemCount: count,
        itemBuilder: (context, index) {
          built.add(index);
          return Text('Page $index');
        },
      ),
    );
    await tester.pumpWidget(view(30));
    expect(find.text('Page 0'), findsOneWidget);
    expect(built, isNot(contains(29)));
    expect(built.length, lessThan(4));
    final control = find.byType(GlassPageControl);
    expect(tester.widget<GlassPageControl>(control).count, 30);
    await tester.tapAt(
      tester.getRect(control).centerRight - const Offset(8, 0),
    );
    await tester.settleMotion();
    expect(find.text('Page 1'), findsOneWidget);
    expect(built, isNot(contains(29)));
    await tester.pumpWidget(view(1));
    expect(find.byType(GlassPageControl), findsNothing);
  });

  group('pages inside a page', () {
    // Page 1 of the outer three holds pages of its own along [inner].
    Future<(PageController, PageController)> pump(
      WidgetTester tester, {
      int outerPage = 1,
      int innerPage = 0,
      Axis inner = Axis.horizontal,
      TextDirection direction = TextDirection.ltr,
    }) async {
      iPhoneWithoutSafeArea.apply(tester);
      final outside = PageController(initialPage: outerPage);
      final inside = PageController(initialPage: innerPage);
      addTearDown(outside.dispose);
      addTearDown(inside.dispose);
      final nested = GlassPageView(
        controller: inside,
        scrollDirection: inner,
        children: [for (var i = 0; i < 3; i++) const SizedBox.expand()],
      );
      await tester.pumpWidget(
        _app(
          Directionality(
            textDirection: direction,
            child: GlassPageView(
              controller: outside,
              children: [
                for (var i = 0; i < 3; i++)
                  if (i == outerPage) nested else const SizedBox.expand(),
              ],
            ),
          ),
        ),
      );
      return (outside, inside);
    }

    // Moves the finger along [path] in steps of 16 ms and lifts it, at the
    // speed of its last steps.
    Future<void> swipe(WidgetTester tester, List<Offset> path) async {
      final finger = await tester.startGesture(
        const Offset(200, 400),
        kind: _drags.currentValue!,
      );
      var at = Duration.zero;
      for (final step in path) {
        at += const Duration(milliseconds: 16);
        await finger.moveBy(step, timeStamp: at);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up(timeStamp: at);
      await tester.pumpAndSettle();
    }

    List<Offset> steps(double dx, {int count = 6}) => [
      for (var i = 0; i < count; i++) Offset(dx, 0),
    ];

    testWidgets('a fling off their last or first page turns the outer pages', (
      tester,
    ) async {
      for (final (from, dx, to) in [(2, -20.0, 2), (0, 20.0, 0)]) {
        for (final direction in TextDirection.values) {
          final (outside, inside) = await pump(
            tester,
            innerPage: from,
            direction: direction,
          );
          final offsets = <double>{};
          inside.addListener(() => offsets.add(inside.offset));
          await swipe(
            tester,
            steps(direction == TextDirection.ltr ? dx : -dx),
          );
          expect(outside.page, to, reason: '$from $direction');
          expect(
            offsets.difference({from * 402.0}),
            isEmpty,
            reason: 'the pages inside stand still',
          );
          await tester.pumpWidget(const SizedBox());
        }
      }
    }, variant: _drags);

    testWidgets('a slow drag off them carries the outer pages with the finger, '
        'back again too, and leaves them on the nearest', (tester) async {
      final (outside, inside) = await pump(tester, innerPage: 2);
      final finger = await tester.startGesture(
        const Offset(300, 400),
        kind: _drags.currentValue!,
      );
      await finger.moveBy(const Offset(-20, 0));
      final begun = outside.offset;
      await finger.moveBy(const Offset(-100, 0));
      expect(outside.offset, begun + 100);
      await finger.moveBy(const Offset(60, 0));
      expect(outside.offset, begun + 40);
      expect(inside.offset, 2 * 402);
      await tester.pump(const Duration(seconds: 1));
      await finger.up();
      await tester.pumpAndSettle();
      expect((outside.page, inside.page), (1, 2));
    }, variant: _drags);

    testWidgets('a drag they can follow turns them, and one that has nowhere '
        'to go pulls them past their end', (tester) async {
      var (outside, inside) = await pump(tester);
      await swipe(tester, steps(-20));
      expect((outside.page, inside.page), (1, 1));
      await swipe(tester, steps(20));
      expect((outside.page, inside.page), (1, 0));
      await tester.pumpWidget(const SizedBox());

      (outside, inside) = await pump(tester, outerPage: 2, innerPage: 2);
      final finger = await tester.startGesture(
        const Offset(300, 400),
        kind: _drags.currentValue!,
      );
      await finger.moveBy(const Offset(-20, 0));
      await finger.moveBy(const Offset(-100, 0));
      expect(outside.page, 2);
      expect(inside.offset, greaterThan(2 * 402));
      await finger.up();
      await tester.pumpAndSettle();
      expect((outside.page, inside.page), (2, 2));
    }, variant: _drags);

    testWidgets('caught on their way back from past their end, they still get '
        'there while the outer pages take the drag', (tester) async {
      final (outside, inside) = await pump(tester, innerPage: 2);
      // Into the pages first, so the drag is theirs, then out past the end.
      var finger = await tester.startGesture(
        const Offset(300, 400),
        kind: _drags.currentValue!,
      );
      await finger.moveBy(const Offset(20, 0));
      await finger.moveBy(const Offset(20, 0));
      await finger.moveBy(const Offset(-200, 0));
      expect(outside.page, 1);
      await finger.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      expect(inside.offset, greaterThan(2 * 402));
      finger = await tester.startGesture(
        const Offset(300, 400),
        kind: _drags.currentValue!,
      );
      await finger.moveBy(const Offset(-20, 0));
      await finger.moveBy(const Offset(-100, 0));
      expect(outside.page, greaterThan(1.2));
      await tester.pump(const Duration(seconds: 1));
      await finger.up();
      await tester.pumpAndSettle();
      expect((outside.page, inside.offset), (1, 2 * 402));
    }, variant: _drags);

    testWidgets('a cancelled drag, and pages that go under the finger, leave '
        'the outer pages on a page', (tester) async {
      final (outside, _) = await pump(tester, innerPage: 2);
      var finger = await tester.startGesture(
        const Offset(300, 400),
        kind: _drags.currentValue!,
      );
      await finger.moveBy(const Offset(-20, 0));
      await finger.moveBy(const Offset(-60, 0));
      await finger.cancel();
      await tester.pumpAndSettle();
      expect(outside.page, 1);

      finger = await tester.startGesture(
        const Offset(300, 400),
        kind: _drags.currentValue!,
      );
      await finger.moveBy(const Offset(-20, 0));
      await finger.moveBy(const Offset(-60, 0));
      expect(outside.page, isNot(1));
      await tester.pumpWidget(
        _app(
          GlassPageView(
            controller: outside,
            children: [for (var i = 0; i < 3; i++) const SizedBox.expand()],
          ),
        ),
      );
      await finger.up();
      await tester.pumpAndSettle();
      expect(outside.page, 1);
    }, variant: _drags);

    testWidgets('pages across the outer ones keep their drags', (tester) async {
      final (outside, inside) = await pump(tester, inner: Axis.vertical);
      await swipe(tester, [
        for (var i = 0; i < 6; i++) const Offset(0, 20),
      ]);
      expect((outside.page, inside.page), (1, 0));
      await swipe(tester, steps(-20));
      expect(outside.page, 2);
    }, variant: _drags);
  });

  group('a mouse on the pages', () {
    Future<PageController> pump(
      WidgetTester tester,
      Widget page, {
      int from = 1,
    }) async {
      final controller = PageController(initialPage: from);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassPageView(
            controller: controller,
            children: [
              for (var i = 0; i < 3; i++)
                Center(child: SizedBox(width: 300, child: page)),
            ],
          ),
        ),
      );
      return controller;
    }

    // Drags from [at] by [by] in steps of [step] points.
    Future<void> drag(
      WidgetTester tester,
      Offset at,
      double by, {
      double step = 5,
    }) async {
      final mouse = await tester.startGesture(
        at,
        kind: PointerDeviceKind.mouse,
      );
      for (var gone = 0.0; gone < by.abs(); gone += step) {
        await mouse.moveBy(Offset(step * by.sign, 0));
        await tester.pump(const Duration(milliseconds: 8));
      }
      await mouse.up();
      await tester.pumpAndSettle();
    }

    testWidgets('goes with them right to left, and on to the next page', (
      tester,
    ) async {
      final controller = await _pumpPages(tester, direction: TextDirection.rtl);
      final mouse = await tester.startGesture(
        const Offset(60, 400),
        kind: PointerDeviceKind.mouse,
      );
      await mouse.moveBy(const Offset(20, 0));
      await tester.pump(const Duration(milliseconds: 16));
      final from = controller.offset;
      await mouse.moveBy(const Offset(50, 0));
      await tester.pump(const Duration(milliseconds: 16));
      expect(controller.offset - from, 50);
      await mouse.moveBy(const Offset(180, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(controller.page, 1);
    });

    for (final step in const [1.0, 12.0]) {
      testWidgets('selects text in moves of $step, and drags beside it', (
        tester,
      ) async {
        final text = TextEditingController(text: 'The quick brown fox jumps');
        addTearDown(text.dispose);
        final pages = await pump(tester, GlassTextField(controller: text));
        final field = find.byType(EditableText).hitTestable();
        await drag(
          tester,
          tester.getTopLeft(field) + const Offset(20, 10),
          100,
          step: step,
        );
        expect(text.selection.isCollapsed, isFalse);
        expect(pages.page, 1);
        await drag(tester, const Offset(300, 100), -120);
        expect(pages.page, 2);
      });
    }

    testWidgets('clicks a button where it stays and drags from it where it '
        'goes', (tester) async {
      var pressed = 0;
      final pages = await pump(
        tester,
        GlassButton(
          onPressed: () => pressed++,
          child: const Text('Go'),
        ),
      );
      final at = tester.getCenter(find.byType(GlassButton).hitTestable());
      await drag(tester, at, 6);
      expect((pressed, pages.page), (1, 1));
      await drag(tester, at, -120);
      expect((pressed, pages.page), (1, 2));
    });

    testWidgets('moves a slider and not the pages', (tester) async {
      var value = 0.5;
      final pages = await pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) => GlassSlider(
            value: value,
            onChanged: (to) => setState(() => value = to),
          ),
        ),
      );
      await drag(
        tester,
        tester.getCenter(find.byType(GlassSlider).hitTestable()),
        100,
      );
      expect(value, greaterThan(0.7));
      expect(pages.page, 1);
    });

    testWidgets('turns them in a page that a swipe closes, which an edge '
        'still does', (tester) async {
      final pages = PageController(initialPage: 1);
      addTearDown(pages.dispose);
      await tester.pumpWidget(
        const GlassTestApp(home: GlassPageScaffold(child: SizedBox.expand())),
      );
      unawaited(
        Navigator.of(tester.element(find.byType(GlassPageScaffold))).push(
          GlassPageRoute<void>(
            builder: (context) => GlassPageView(
              controller: pages,
              children: [
                for (var i = 0; i < 3; i++) const SizedBox.expand(),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await drag(tester, const Offset(200, 300), 150);
      expect(pages.page, 0);
      await drag(tester, const Offset(200, 300), 150);
      expect(pages.page, 0);
      await drag(tester, const Offset(5, 300), 400);
      expect(find.byType(GlassPageView), findsNothing);
    });

    testWidgets('may see them go in the middle of a drag', (tester) async {
      await pump(tester, const SizedBox());
      final mouse = await tester.startGesture(
        const Offset(300, 300),
        kind: PointerDeviceKind.mouse,
      );
      await mouse.moveBy(const Offset(-20, 0));
      await mouse.moveBy(const Offset(-50, 0));
      await tester.pumpWidget(const GlassTestApp(home: SizedBox()));
      await mouse.moveBy(const Offset(-50, 0));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}

class const _Counted(final String text, {required final VoidCallback onInit})
    extends StatefulWidget {
  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState() extends State<_Counted> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => Text(widget.text);
}
