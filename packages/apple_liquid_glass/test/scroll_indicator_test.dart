import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart' show InputRegion;
import 'package:apple_liquid_glass/src/widgets/controls/scroll_indicator.dart'
    show RenderGlassScrollIndicator;
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'motion/fixtures/work_meter.dart';
import 'support/device_time.dart';
import 'support/windows.dart';

Widget _app(Widget child, {BorderRadius? corners}) => MediaQuery(
  data: MediaQueryData(
    size: const Size(402, 874),
    devicePixelRatio: 3,
    padding: const EdgeInsets.only(top: 62, bottom: 34),
    displayCornerRadii: corners,
  ),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassTestScope(child: child),
  ),
);

PreferredSizeWidget _bar(double height) => PreferredSize(
  preferredSize: Size.fromHeight(height),
  child: SizedBox(height: height),
);

// 6000 points of rows: under the iPhone's 62 and 34 point insets the scroll
// range is the scroll API passport's 5222 ("Vertical track").
Widget _rows({ScrollController? controller, int count = 120}) => ListView(
  controller: controller,
  children: [
    for (var i = 0; i < count; i++) SizedBox(height: 50, child: Text('Row $i')),
  ],
);

Widget _page({
  ScrollController? controller,
  PreferredSizeWidget? navigationBar,
  Object? flashTrigger,
  int count = 120,
  Key? key,
}) => GlassPageScaffold(
  navigationBar: navigationBar,
  child: GlassContentScroll(
    indicatorsFlashTrigger: flashTrigger,
    child: KeyedSubtree(
      key: key,
      child: _rows(controller: controller, count: count),
    ),
  ),
);

RenderGlassScrollIndicator _indicator(WidgetTester tester) =>
    tester.renderObject(find.byType(GlassScrollIndicator).first);

Future<void> _wait(WidgetTester tester, double seconds) async {
  for (var left = seconds; left > 1e-9; left -= 0.016) {
    await tester.pump(glassPumpStep);
  }
}

Future<TestGesture> _scroll(WidgetTester tester, double by) async {
  final gesture = await tester.startGesture(const Offset(200, 500));
  for (var i = 0; i < 10; i++) {
    await gesture.moveBy(Offset(0, -by / 10));
    await tester.pump(glassPumpStep);
  }
  return gesture;
}

double _band(WidgetTester tester, AxisDirection edge) {
  final band = tester
      .widgetList<GlassScrollEdgeBand>(find.byType(GlassScrollEdgeBand))
      .firstWhere((band) => band.details.edge == edge);
  return tester.getSize(find.byWidget(band.paint)).height;
}

void main() {
  testWidgets('a content scroll shows the indicator over its scroll view '
      'while it scrolls and hides it a second after it stops, over half a '
      'second (scroll API passport, "Scroll indicators")', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(_app(_page()));
    final indicator = _indicator(tester);
    expect(indicator.motion.opacity, 0);
    expect(indicator, paintsExactlyCountTimes(#drawRRect, 0));

    final gesture = await _scroll(tester, 200);
    expect(indicator.motion.opacity, greaterThan(0));
    await _wait(tester, 0.5);
    await gesture.up();
    await tester.pump(glassPumpStep);
    expect(indicator.motion.opacity, 1);
    expect(indicator, paints..rrect());

    await _wait(tester, 0.9);
    expect(indicator.motion.opacity, 1);
    await _wait(tester, 0.3);
    expect(indicator.motion.opacity, inExclusiveRange(0, 1));
    await _wait(tester, 0.4);
    expect(indicator.motion.opacity, 0);
    expect(indicator, paintsExactlyCountTimes(#drawRRect, 0));
  });

  for (final (what, count) in [
    ('is replaced', 120),
    ('gets content that fits it', 4),
  ]) {
    testWidgets('the indicator of a scroll view that $what as it scrolls fades '
        'as after any scroll', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      Widget page(int count, Object key) => _app(
        GlassPageScaffold(
          child: GlassContentScroll(
            child: KeyedSubtree(
              key: ValueKey(key),
              child: _rows(controller: controller, count: count),
            ),
          ),
        ),
      );
      await tester.pumpWidget(page(120, 'first'));
      await tester.pump();
      controller
          .animateTo(
            400,
            duration: const Duration(seconds: 2),
            curve: Curves.linear,
          )
          .ignore();
      await _wait(tester, 1);
      expect(_indicator(tester).motion.opacity, 1);
      await tester.pumpWidget(page(count, count == 120 ? 'second' : 'first'));
      await _wait(tester, 4);
      expect(_indicator(tester).motion.opacity, 0);
    });
  }

  testWidgets('a press on the indicator is an ordinary pan until the '
      'indicator shows whole and rests; then a press held 0.115 s grabs it, '
      'and the content follows it point for point', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final now = pinDeviceTime(tester);
    await tester.pumpWidget(_app(_page(controller: controller)));
    final indicator = _indicator(tester);

    final hidden = indicator.thumb!;
    final pan = await tester.createGesture();
    await pan.down(hidden.center, timeStamp: now());
    await _wait(tester, 0.3);
    expect(indicator.motion.isExpanded, isFalse);
    for (var i = 0; i < 6; i++) {
      await pan.moveBy(const Offset(0, -10), timeStamp: now());
      await tester.pump(glassPumpStep);
    }
    expect(controller.offset, inInclusiveRange(30, 60));
    expect(indicator.motion.isExpanded, isFalse);
    await _wait(tester, 0.6);
    await pan.up(timeStamp: now());
    await _wait(tester, 0.3);
    expect(indicator.motion.grabbableAt(indicator.motion.clock.now), isTrue);

    final from = controller.offset;
    final thumb = indicator.thumb!;
    final grab = await tester.createGesture();
    await grab.down(thumb.center, timeStamp: now());
    await _wait(tester, 0.08);
    expect(indicator.motion.isExpanded, isFalse);
    await _wait(tester, 0.2);
    expect(indicator.motion.isExpanded, isTrue);
    expect(indicator.motion.thickness, greaterThan(7));
    expect(controller.offset, from);

    for (var i = 0; i < 5; i++) {
      await grab.moveBy(const Offset(0, 10), timeStamp: now());
      await tester.pump(glassPumpStep);
    }
    expect(indicator.thumb!.top - thumb.top, closeTo(50, 0.01));
    expect(controller.offset - from, closeTo(50 * indicator.scrubRatio, 1 / 6));
    expect(indicator.scrubRatio, closeTo(8.1935, 1e-4));
    await _wait(tester, 0.1);
    await grab.up(timeStamp: now());
    await _wait(tester, 0.5);
    expect(controller.offset - from, closeTo(50 * indicator.scrubRatio, 1 / 6));
    expect(indicator.motion.thickness, closeTo(3, 0.05));
  });

  testWidgets('an indicator let go while the finger moves lets the content go '
      'on at the speed it had under it', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final now = pinDeviceTime(tester);
    await tester.pumpWidget(_app(_page(controller: controller)));
    final indicator = _indicator(tester);
    for (final (from, by) in [(1000.0, 4.0), (4000.0, -4.0)]) {
      controller.jumpTo(from);
      final pan = await _scroll(tester, 60);
      await _wait(tester, 0.6);
      await pan.up();
      await _wait(tester, 0.3);
      final grab = await tester.createGesture();
      await grab.down(indicator.thumb!.center, timeStamp: now());
      await _wait(tester, 0.3);
      expect(indicator.motion.isExpanded, isTrue);
      for (var i = 0; i < 5; i++) {
        await grab.moveBy(Offset(0, by), timeStamp: now());
        await tester.pump(glassPumpStep);
      }
      final left = controller.offset;
      await grab.up(timeStamp: now());
      final speed = by / 0.016 * indicator.scrubRatio;
      // ignore: invalid_use_of_protected_member, the speed the content has
      expect(controller.position.activity!.velocity, closeTo(speed, 1));
      await tester.pumpAndSettle();
      expect((controller.offset - left) / by, greaterThan(100));
    }
  });

  for (final (what, change) in <(String, Widget Function(ScrollController))>[
    (
      'whose rows fit for a while',
      (controller) => _page(controller: controller, count: 4),
    ),
    (
      'put in place of another',
      (controller) => _page(controller: controller, key: const ValueKey(1)),
    ),
  ]) {
    testWidgets('the indicator goes once a scroll ends in a list $what', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(_page(controller: controller)));
      await tester.settleMotion();
      final finger = await tester.startGesture(const Offset(200, 600));
      for (var i = 0; i < 20; i++) {
        await finger.moveBy(const Offset(0, -10));
        await tester.pump(glassPumpStep);
      }
      expect(_indicator(tester).motion.opacity, greaterThan(0.5));
      await tester.pumpWidget(_app(change(controller)));
      await tester.pump(glassPumpStep);
      await finger.up();
      await _wait(tester, 1);
      await tester.pumpWidget(_app(_page(controller: controller)));
      await _wait(tester, 3);
      expect(controller.position.maxScrollExtent, greaterThan(0));
      expect(_indicator(tester).motion.opacity, 0);
    });
  }

  testWidgets('the indicator fades under a finger that holds it still and '
      'shows again at its first move', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final now = pinDeviceTime(tester);
    await tester.pumpWidget(_app(_page(controller: controller)));
    final indicator = _indicator(tester);
    final pan = await _scroll(tester, 60);
    await _wait(tester, 0.6);
    await pan.up();
    await _wait(tester, 0.3);
    final from = controller.offset;
    final grab = await tester.createGesture();
    await grab.down(indicator.thumb!.center, timeStamp: now());
    await _wait(tester, 0.2);
    expect(indicator.motion.isExpanded, isTrue);
    expect(indicator.motion.opacity, 1);
    await _wait(tester, 1);
    expect(indicator.motion.opacity, 0);
    expect(controller.offset, from);
    await grab.moveBy(const Offset(0, 10), timeStamp: now());
    await tester.pump(glassPumpStep);
    expect(indicator.motion.opacity, 1);
    expect(controller.offset, greaterThan(from + 50));
    await _wait(tester, 0.1);
    await grab.up(timeStamp: now());
    await _wait(tester, 0.9);
    expect(indicator.motion.opacity, 1);
    await _wait(tester, 0.7);
    expect(indicator.motion.opacity, 0);
  });

  testWidgets('a page that goes while a finger scrubs its indicator goes '
      'without an error', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final now = pinDeviceTime(tester);
    await tester.pumpWidget(_app(_page(controller: controller)));
    final indicator = _indicator(tester);
    final pan = await _scroll(tester, 60);
    await _wait(tester, 0.6);
    await pan.up();
    await _wait(tester, 0.3);
    expect(indicator.motion.grabbableAt(indicator.motion.clock.now), isTrue);
    final grab = await tester.createGesture();
    await grab.down(indicator.thumb!.center, timeStamp: now());
    await _wait(tester, 0.3);
    for (var i = 0; i < 3; i++) {
      await grab.moveBy(const Offset(0, 10), timeStamp: now());
      await tester.pump(glassPumpStep);
    }
    expect(controller.offset, greaterThan(100));
    await tester.pumpWidget(_app(const SizedBox()));
    expect(tester.takeException(), isNull);
    await grab.up(timeStamp: now());
  });

  group('a mouse', () {
    Future<TestGesture> mouseAt(WidgetTester tester, Offset at) async {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: at);
      await tester.pump();
      return mouse;
    }

    Future<void> drag(WidgetTester tester, TestGesture mouse, double by) async {
      for (var i = 0; i < 5; i++) {
        await mouse.moveBy(Offset(0, by / 5));
        await tester.pump(glassPumpStep);
      }
    }

    testWidgets('at the edge of the content shows the indicator, wide, and '
        'hides it as it goes', (tester) async {
      iPhoneWithoutSafeArea.apply(tester);
      await tester.pumpWidget(_app(_page()));
      final motion = _indicator(tester).motion;
      final mouse = await mouseAt(tester, const Offset(200, 400));
      await _wait(tester, 1);
      expect(motion.opacity, 0);
      await mouse.moveTo(const Offset(396, 400));
      await _wait(tester, 3);
      expect(motion.opacity, 1);
      expect(motion.thickness, closeTo(8, 0.05));
      await mouse.moveTo(const Offset(380, 400));
      await _wait(tester, 0.6);
      expect(motion.opacity, 0);
      expect(motion.thickness, closeTo(3, 0.05));
    });

    testWidgets('at the edge keeps the indicator past the end of a scroll, and '
        'leaves one under way its own', (tester) async {
      iPhoneWithoutSafeArea.apply(tester);
      await tester.pumpWidget(_app(_page()));
      final motion = _indicator(tester).motion;
      final mouse = await mouseAt(tester, const Offset(396, 400));
      final finger = await _scroll(tester, 200);
      await _wait(tester, 0.5);
      await finger.up();
      await _wait(tester, 3);
      expect(motion.opacity, 1);
      final again = await _scroll(tester, 200);
      await mouse.moveTo(const Offset(200, 100));
      await _wait(tester, 2);
      expect(motion.opacity, 1);
      await again.up();
      await _wait(tester, 3);
      expect(motion.opacity, 0);
    });

    testWidgets('shows no indicator where the content fits', (tester) async {
      iPhoneWithoutSafeArea.apply(tester);
      await tester.pumpWidget(_app(_page(count: 4)));
      await mouseAt(tester, const Offset(396, 400));
      await _wait(tester, 1);
      expect(_indicator(tester).motion.opacity, 0);
    });

    testWidgets('drags the indicator at once, point for point and to the end, '
        'and leaves the content where it lets go', (tester) async {
      iPhoneWithoutSafeArea.apply(tester);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(_page(controller: controller)));
      final indicator = _indicator(tester);
      final thumb = indicator.thumb!;
      final mouse = await mouseAt(tester, thumb.center);
      await mouse.down(thumb.center);
      await drag(tester, mouse, 50);
      expect(indicator.thumb!.top - thumb.top, closeTo(50, 0.01));
      final dragged = controller.offset;
      expect(dragged, closeTo(50 * indicator.scrubRatio, 1 / 6));
      await mouse.up();
      await _wait(tester, 1);
      expect(controller.offset, dragged);

      // It stays with the mouse where that leaves the scroll view, and waits
      // for it at the end of the content.
      await mouse.down(indicator.thumb!.center);
      await drag(tester, mouse, 2000);
      final end = controller.position.maxScrollExtent;
      expect(controller.offset, end);
      await _wait(tester, 3);
      expect(indicator.motion.opacity, 1);
      await drag(tester, mouse, -1000);
      expect(controller.offset, end);
      await drag(tester, mouse, -2000);
      expect(controller.offset, 0);
      await mouse.up();
      await mouse.moveTo(const Offset(200, 400));
      await _wait(tester, 2);
      expect(controller.offset, 0);
      expect(indicator.motion.opacity, 0);
    });

    for (final drags in [false, true]) {
      testWidgets('may see the page go as it '
          '${drags ? 'drags' : 'points at'} the indicator', (tester) async {
        iPhoneWithoutSafeArea.apply(tester);
        await tester.pumpWidget(_app(_page()));
        final thumb = _indicator(tester).thumb!;
        final mouse = await mouseAt(tester, thumb.center);
        if (drags) {
          await mouse.down(thumb.center);
          await drag(tester, mouse, 50);
        }
        await tester.pumpWidget(_app(const SizedBox()));
        await _wait(tester, 2);
        if (drags) await mouse.up();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('leaves a section index over the edge to itself', (
      tester,
    ) async {
      iPhoneWithoutSafeArea.apply(tester);
      final picked = <int>[];
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(
            child: GlassSectionIndex(
              titles: const ['A', 'B', 'C', 'D', 'E'],
              onSelected: picked.add,
              child: _rows(controller: controller),
            ),
          ),
        ),
      );
      final strip = tester.getRect(find.byType(InputRegion).last);
      final mouse = await mouseAt(tester, strip.center);
      await _wait(tester, 1);
      expect(_indicator(tester).motion.opacity, 0);
      await mouse.down(strip.center);
      await drag(tester, mouse, 40);
      await mouse.up();
      expect(picked, isNotEmpty);
      expect(controller.offset, 0);
    });

    testWidgets('leaves content that scrolls for no drag', (tester) async {
      iPhoneWithoutSafeArea.apply(tester);
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(
            child: ListView(
              physics: const NeverScrollableScrollPhysics(),
              children: const [SizedBox(height: 6000)],
            ),
          ),
        ),
      );
      await mouseAt(tester, const Offset(396, 400));
      await _wait(tester, 1);
      expect(_indicator(tester).motion.opacity, 0);
    });

    testWidgets('drags the indicator of a list in a sheet, and the sheet '
        'stays', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(const GlassTestApp(home: SizedBox()));
      unawaited(
        showGlassSheet<void>(
          context: tester.element(find.byType(SizedBox).last),
          builder: (context) => GlassPageScaffold(
            child: _rows(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final indicator = _indicator(tester);
      final top = indicator.localToGlobal(Offset.zero);
      final at = indicator.localToGlobal(indicator.thumb!.center);
      final mouse = await mouseAt(tester, at);
      await mouse.down(at);
      await drag(tester, mouse, 60);
      expect(controller.offset, closeTo(60 * indicator.scrubRatio, 1));
      expect(indicator.localToGlobal(Offset.zero), top);
      await drag(tester, mouse, -200);
      expect(controller.offset, 0);
      expect(indicator.localToGlobal(Offset.zero), top);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(indicator.localToGlobal(Offset.zero), top);
    });

    testWidgets('clicks the row beside the indicator, not the one under it', (
      tester,
    ) async {
      iPhoneWithoutSafeArea.apply(tester);
      final pressed = <int>[];
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(
            child: ListView(
              children: [
                for (var i = 0; i < 120; i++)
                  GlassListRow(
                    title: Text('Row $i'),
                    onPressed: () => pressed.add(i),
                  ),
              ],
            ),
          ),
        ),
      );
      final thumb = _indicator(tester).thumb!;
      final mouse = await mouseAt(tester, thumb.center);
      await mouse.down(thumb.center);
      await mouse.up();
      await _wait(tester, 0.3);
      expect(pressed, isEmpty);
      for (final beside in [
        thumb.centerLeft - const Offset(20, 0),
        thumb.bottomCenter + const Offset(0, 60),
      ]) {
        await mouse.moveTo(beside);
        await mouse.down(beside);
        await mouse.up();
        await _wait(tester, 0.3);
        expect(pressed, hasLength(1), reason: '$beside');
        pressed.clear();
      }
    });

    testWidgets('drags the indicator of a text view and selects none of its '
        'text', (tester) async {
      iPhoneWithoutSafeArea.apply(tester);
      final text = TextEditingController(
        text: [for (var i = 0; i < 200; i++) 'The quick brown fox $i']
            .join(' '),
      );
      addTearDown(text.dispose);
      await tester.pumpWidget(
        _app(
          Overlay(
            initialEntries: [
              OverlayEntry(
                builder: (_) => Center(
                  child: SizedBox(
                    width: 200,
                    height: 200,
                    child: GlassTextView(controller: text),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      final indicator = _indicator(tester);
      final mouse = await mouseAt(
        tester,
        tester.getRect(find.byType(GlassTextView)).centerRight -
            const Offset(5, 0),
      );
      final at = indicator.localToGlobal(indicator.thumb!.center);
      await mouse.moveTo(at);
      final before = text.selection;
      await mouse.down(at);
      await drag(tester, mouse, 40);
      await mouse.up();
      await _wait(tester, 0.3);
      expect(indicator.position!.pixels, greaterThan(100));
      expect(text.selection, before);
    });

    for (final (axis, direction) in [
      (Axis.horizontal, TextDirection.ltr),
      (Axis.horizontal, TextDirection.rtl),
      (Axis.vertical, TextDirection.rtl),
    ]) {
      testWidgets('drags a ${axis.name} indicator ${direction.name}', (
        tester,
      ) async {
        final controller = ScrollController(initialScrollOffset: 1000);
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _app(
            Directionality(
              textDirection: direction,
              child: GlassScrollIndicator(
                controller: controller,
                axis: axis,
                child: ListView(
                  scrollDirection: axis,
                  controller: controller,
                  children: [
                    for (var i = 0; i < 40; i++)
                      const SizedBox.square(dimension: 100),
                  ],
                ),
              ),
            ),
          ),
        );
        final indicator = _indicator(tester);
        final box = tester.getRect(find.byType(GlassScrollIndicator));
        final mouse = await mouseAt(tester, switch (axis) {
          Axis.horizontal => box.bottomCenter - const Offset(0, 5),
          Axis.vertical => box.centerLeft + const Offset(5, 0),
        });
        final thumb = indicator.thumb!;
        await mouse.moveTo(thumb.center);
        await mouse.down(thumb.center);
        const by = Offset(30, 30);
        await mouse.moveBy(by);
        await tester.pump();
        final moved = indicator.thumb!.topLeft - thumb.topLeft;
        expect(
          axis == Axis.horizontal ? moved.dx : moved.dy,
          closeTo(30, 0.01),
        );
        await mouse.up();
      });
    }
  });

  testWidgets("a new trigger value flashes the indicator, as SwiftUI's "
      'scrollIndicatorsFlash(trigger:) does, over content that does not fit', (
    tester,
  ) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(_app(_page(flashTrigger: 0)));
    final indicator = _indicator(tester);
    await _wait(tester, 0.2);
    expect(indicator.motion.opacity, 0);

    await tester.pumpWidget(_app(_page(flashTrigger: 1)));
    await _wait(tester, 0.6);
    expect(indicator.motion.opacity, 1);
    await _wait(tester, 1);
    expect(indicator.motion.opacity, 0);

    await tester.pumpWidget(_app(_page(flashTrigger: 1)));
    await _wait(tester, 0.3);
    expect(indicator.motion.opacity, 0);

    await tester.pumpWidget(_app(_page(flashTrigger: 2, count: 5)));
    await _wait(tester, 0.3);
    expect(_indicator(tester).motion.opacity, 0);
  });

  testWidgets("an indicator of an app's own, built once, flashes before the "
      'content ever scrolled', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final trigger = ValueNotifier(0);
    addTearDown(trigger.dispose);
    await tester.pumpWidget(
      _app(
        GlassScrollIndicator(
          controller: controller,
          flashTrigger: trigger,
          child: _rows(controller: controller),
        ),
      ),
    );
    await tester.pump();

    trigger.value = 1;
    await _wait(tester, 0.7);
    expect(_indicator(tester).motion.opacity, 1);
    await _wait(tester, 1);
    expect(_indicator(tester).motion.opacity, 0);
  });

  testWidgets('the track keeps clear of the bars, the home indicator and the '
      'display corners (scroll API passport, "Vertical track")', (
    tester,
  ) async {
    iPhoneWithoutSafeArea.apply(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(_page(controller: controller)));
    var thumb = _indicator(tester).thumb!;
    expect(thumb.top, 65);
    expect(thumb.height, closeTo(744 * 874 / 6096, 0.01));
    expect(thumb.right, 399);
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    expect(_indicator(tester).thumb!.bottom, closeTo(809, 1e-9));

    await tester.pumpWidget(
      _app(
        _page(controller: controller),
        corners: const BorderRadius.all(Radius.circular(80)),
      ),
    );
    controller.jumpTo(0);
    await tester.pump();
    thumb = _indicator(tester).thumb!;
    expect(thumb.top, 83);

    await tester.pumpWidget(
      _app(_page(controller: controller, navigationBar: _bar(54))),
    );
    controller.jumpTo(0);
    await tester.pump();
    expect(_indicator(tester).thumb!.top, 119);
  });

  testWidgets('a frame of scroll repaints the indicator and rebuilds no '
      'widget', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(_app(_page()));
    final indicator = _indicator(tester);
    final gesture = await _scroll(tester, 100);
    final before = indicator.thumb!.top;
    final meter = await WorkMeter.watch(() async {
      for (var i = 0; i < 5; i++) {
        await gesture.moveBy(const Offset(0, -10));
        await tester.pump(glassPumpStep);
      }
    });
    expect(indicator.thumb!.top, greaterThan(before));
    expect([for (final element in meter.rebuilt) element.widget], isEmpty);
    await gesture.up();
  });

  testWidgets('a nested vertical scroll view gets an indicator of its own, '
      'its track within its own box', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          child: GlassContentScroll(
            child: ListView(
              children: [
                SizedBox(height: 300, child: _rows()),
                for (var i = 0; i < 40; i++) const SizedBox(height: 50),
              ],
            ),
          ),
        ),
      ),
    );
    final indicators = tester
        .renderObjectList<RenderGlassScrollIndicator>(
          find.byType(GlassScrollIndicator),
        )
        .toList();
    expect(indicators, hasLength(2));
    final inner = indicators.last;
    expect(inner.size.height, 300);
    expect(inner.insets, EdgeInsets.zero);
    expect(inner.displayCorners, BorderRadius.zero);
    expect(inner.thumb!.top, 3);
  });

  testWidgets("scroll views that share a controller, as a route's primary "
      'one, each show their own indicator', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    final shared = ScrollController();
    addTearDown(shared.dispose);
    await tester.pumpWidget(
      _app(
        PrimaryScrollController(
          controller: shared,
          child: GlassPageScaffold(
            child: GlassContentScroll(
              child: Row(
                children: [
                  for (final side in ['left', 'right'])
                    Expanded(
                      child: ListView(
                        key: Key(side),
                        primary: true,
                        children: [
                          for (var i = 0; i < 120; i++)
                            const SizedBox(height: 50),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(shared.positions, hasLength(2));
    final indicators = tester
        .renderObjectList<RenderGlassScrollIndicator>(
          find.byType(GlassScrollIndicator),
        )
        .toList();
    expect(indicators, hasLength(2));
    expect(indicators.map((indicator) => indicator.position).toSet(), {
      ...shared.positions,
    });

    await tester.drag(find.byKey(const Key('left')), const Offset(0, -200));
    await tester.pump(glassPumpStep);
    expect(indicators.first.motion.opacity, greaterThan(0));
    expect(indicators.last.motion.opacity, 0);
    expect(indicators.first.thumb!.top, greaterThan(65));
    expect(indicators.last.thumb!.top, 65);
  });

  testWidgets('showsIndicators: false puts no indicator over the scroll '
      'view', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          child: GlassContentScroll(showsIndicators: false, child: _rows()),
        ),
      ),
    );
    expect(find.byType(GlassScrollIndicator), findsNothing);
  });

  testWidgets('a soft band dissolves no farther than 120 points past the '
      'system inset: 120 under a toolbar and a tab bar, 156 inline, 182 '
      'under a bar with a prompt (bars passport, "Scroll edge pocket, '
      'measured layer by layer")', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    const soft = GlassScrollEdgeEffects(
      top: GlassScrollEdgeEffect.soft,
      bottom: GlassScrollEdgeEffect.soft,
    );
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          toolbar: GlassToolbar(
            items: [GlassBarItem(label: const Text('Edit'), onPressed: () {})],
          ),
          child: GlassContentScroll(edgeEffects: soft, child: _rows()),
        ),
      ),
    );
    await tester.pump();
    expect(_band(tester, AxisDirection.down), 120);

    await tester.pumpWidget(
      _app(
        GlassTabScaffold(
          tabs: [
            for (final name in ['One', 'Two'])
              GlassTab(
                id: name,
                icon: const SizedBox.square(dimension: 24),
                label: Text(name),
                builder: (context) => GlassPageScaffold(
                  child: GlassContentScroll(edgeEffects: soft, child: _rows()),
                ),
              ),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(_band(tester, AxisDirection.down), 120);

    for (final (bar, band) in [(54.0, 156.0), (88.0, 182.0)]) {
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(
            navigationBar: _bar(bar),
            child: GlassContentScroll(edgeEffects: soft, child: _rows()),
          ),
        ),
      );
      await tester.pump();
      expect(_band(tester, AxisDirection.up), band);
    }
  });

  testWidgets("while a large title shows, the top band waits for the title "
      "to collapse: today's band, which the status-bar style it wears on "
      'iOS 27 until then would leave at alpha 0 (bars passport, "Scroll '
      'edge pocket, measured layer by layer")', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: const GlassNavigationBar(largeTitle: Text('Inbox')),
          child: GlassContentScroll(child: _rows()),
        ),
      ),
    );
    ValueListenable<double> presence() => tester
        .widgetList<GlassScrollEdgeBand>(find.byType(GlassScrollEdgeBand))
        .firstWhere((band) => band.details.edge == AxisDirection.up)
        .details
        .presence;
    final gesture = await _scroll(tester, 30);
    await _wait(tester, 0.3);
    expect(presence().value, 0);
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump(glassPumpStep);
    }
    await _wait(tester, 0.5);
    expect(presence().value, 1);
    await gesture.up();
  });

  testWidgets("an indicator's color and thickness are its own, then the "
      "theme's, on a page and in a text view too, then iOS's", (tester) async {
    const themed = GlassScrollIndicatorStyle(
      color: GlassDynamicColor.withBrightness(
        color: Color(0xFF00AA00),
        darkColor: Color(0xFF00FF00),
      ),
      thickness: 6,
    );
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Widget own({
      GlassScrollIndicatorStyle? style,
      GlassScrollIndicatorShade shade = GlassScrollIndicatorShade.automatic,
    }) => GlassScrollIndicator(
      controller: scroll,
      style: style,
      shade: shade,
      child: ScrollConfiguration(
        behavior: const ScrollBehavior().copyWith(scrollbars: false),
        child: _rows(controller: scroll),
      ),
    );
    final notes = TextEditingController(text: 'Line\n' * 200);
    addTearDown(notes.dispose);

    Future<(Color?, double)> shown(
      Widget child, {
      GlassScrollIndicatorStyle? theme = themed,
    }) async {
      await tester.pumpWidget(
        _app(
          GlassTheme(
            data: GlassThemeData(styles: [?theme]),
            child: child,
          ),
        ),
      );
      final indicator = _indicator(tester);
      final color = indicator.color;
      return (
        color == null ? null : GlassDynamicColor.plain(color),
        indicator.thumb?.width ?? indicator.thickness,
      );
    }

    expect(await shown(_page(), theme: null), (null, 3));
    const green = Color(0xFF00AA00);
    expect(await shown(_page()), (green, 6));
    expect(await shown(GlassTextView(controller: notes)), (green, 6));
    expect(await shown(own()), (green, 6));
    const red = Color(0xFFAA0000);
    expect(
      await shown(own(style: const GlassScrollIndicatorStyle(color: red))),
      (red, 6),
    );
    expect(
      await shown(own(shade: GlassScrollIndicatorShade.light)),
      (null, 6),
    );
    expect(
      await shown(
        own(
          style: const GlassScrollIndicatorStyle(color: red),
          shade: GlassScrollIndicatorShade.light,
        ),
      ),
      (red, 6),
    );
  });

  testWidgets('a styled indicator draws in its color and swells to its own '
      'thickness under a finger, along the trailing edge', (tester) async {
    for (final direction in TextDirection.values) {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        _app(
          Directionality(
            key: ValueKey(direction),
            textDirection: direction,
            child: GlassScrollIndicator(
              controller: scroll,
              style: const GlassScrollIndicatorStyle(
                color: Color(0xFFAA0000),
                thickness: 5,
                heldThickness: 12,
              ),
              child: ScrollConfiguration(
                behavior: const ScrollBehavior().copyWith(scrollbars: false),
                child: _rows(controller: scroll),
              ),
            ),
          ),
        ),
      );
      await tester.drag(find.byType(ListView), const Offset(0, -200));
      await _wait(tester, 0.6);
      final indicator = _indicator(tester);
      expect(indicator, paints..rrect(color: const Color(0xFFAA0000)));
      final thumb = indicator.thumb!;
      expect(thumb.width, 5);
      expect(
        direction == TextDirection.ltr
            ? indicator.size.width - thumb.right
            : thumb.left,
        3,
      );
      final finger = await tester.startGesture(
        indicator.localToGlobal(thumb.center),
      );
      await _wait(tester, 0.5);
      expect(indicator.thumb!.width, moreOrLessEquals(12, epsilon: 0.1));
      await finger.up();
      await _wait(tester, 3);
    }
  });
}
