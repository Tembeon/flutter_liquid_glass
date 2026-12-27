import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);

/// A list in the middle of its way, 300 by 600 at the top left, with a button
/// of 80 by 80 in its bottom right corner.
final class _Page() {
  final scroll = ScrollController(initialScrollOffset: 1000);
  final heard = <String>[];

  static const button = Offset(260, 560);
  static const list = Offset(100, 300);

  Widget get overlay => Align(
    alignment: Alignment.bottomRight,
    child: InputRegion(
      interactions: [PressInteraction(onTap: (_) => heard.add('button'))],
      child: const SizedBox.square(dimension: 80),
    ),
  );

  Widget get rows => ListView.builder(
    controller: scroll,
    itemExtent: 50,
    itemBuilder: (context, i) => MouseRegion(
      onEnter: (_) => heard.add('over $i'),
      child: InputRegion(
        interactions: [PressInteraction(onTap: (_) => heard.add('row $i'))],
        child: const SizedBox.expand(),
      ),
    ),
  );

  Future<void> show(WidgetTester tester, Widget child) async {
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 300, height: 600, child: child),
        ),
      ),
    );
  }

  Future<void> wheel(WidgetTester tester, Offset at, double by) async {
    await tester.sendEventToBinding(
      PointerScrollEvent(position: at, scrollDelta: Offset(0, by)),
    );
    await tester.pump();
  }

  /// Pans two fingers by [by] and says where the list was after each of ten
  /// moves.
  Future<List<double>> pan(WidgetTester tester, Offset at, double by) async {
    scroll.jumpTo(1000);
    await tester.pump();
    final gesture = await tester.createGesture(
      kind: PointerDeviceKind.trackpad,
    );
    await gesture.panZoomStart(at);
    final way = <double>[];
    for (var i = 1; i <= 10; i++) {
      await gesture.panZoomUpdate(
        at,
        pan: Offset(0, by * i / 10),
        timeStamp: _frame * i,
      );
      await tester.pump(_frame);
      way.add(scroll.offset);
    }
    await gesture.panZoomUpdate(
      at,
      pan: Offset(0, by),
      timeStamp: const Duration(seconds: 1),
    );
    await gesture.panZoomEnd(timeStamp: const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    return way;
  }
}

void main() {
  testWidgets('the wheel and two fingers over the overlay scroll the list, '
      'as they do beside it', (tester) async {
    final page = _Page();
    await page.show(
      tester,
      ScrollThrough(overlay: page.overlay, child: page.rows),
    );
    await page.wheel(tester, _Page.button, 60);
    expect(page.scroll.offset, 1060);

    final beside = await page.pan(tester, _Page.list, -120);
    final over = await page.pan(tester, _Page.button, -120);
    expect(over, beside);
    expect(over.last, greaterThan(1100));
    expect(page.heard, isEmpty);
  });

  testWidgets('a touch, a click and a mouse over the overlay are its own', (
    tester,
  ) async {
    final page = _Page();
    await page.show(
      tester,
      ScrollThrough(overlay: page.overlay, child: page.rows),
    );
    await tester.tapAt(_Page.button);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: _Page.button);
    await tester.pump();
    await mouse.down(_Page.button);
    await mouse.up();
    expect(page.heard, ['button', 'button']);

    await tester.dragFrom(_Page.button, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(page.scroll.offset, 1000);
  });

  testWidgets('beside the overlay the list hears everything', (tester) async {
    final page = _Page();
    await page.show(
      tester,
      ScrollThrough(overlay: page.overlay, child: page.rows),
    );
    await tester.tapAt(_Page.list);
    expect(page.heard, ['row 26']);
    await tester.dragFrom(_Page.list, const Offset(0, -200));
    await tester.pump();
    expect(page.scroll.offset, greaterThan(1150));
  });

  testWidgets('a drag around it leaves two fingers over the overlay to the '
      'list from the first point', (tester) async {
    final page = _Page();
    var pulled = 0;
    await page.show(
      tester,
      InputRegion(
        interactions: [
          DragInteraction(
            contendsWithControls: true,
            trackpadPans: true,
            onStart: (_) => pulled++,
          ),
        ],
        child: ScrollThrough(overlay: page.overlay, child: page.rows),
      ),
    );
    final beside = await page.pan(tester, _Page.list, -120);
    expect(await page.pan(tester, _Page.button, -120), beside);
    expect(pulled, 0);
  });

  testWidgets('one inside another passes the scrolling on, moved and scaled '
      'as the list is', (tester) async {
    final page = _Page();
    PointerScrollEvent? last;
    await page.show(
      tester,
      ScrollThrough(
        overlay: page.overlay,
        child: Transform.translate(
          offset: const Offset(10, 20),
          child: ScrollThrough(
            overlay: page.overlay,
            child: Transform.scale(
              scale: 2,
              alignment: Alignment.topLeft,
              child: Listener(
                onPointerSignal: (event) => last = event as PointerScrollEvent,
                child: page.rows,
              ),
            ),
          ),
        ),
      ),
    );
    await page.wheel(tester, _Page.button, 60);
    expect(page.scroll.offset, isNot(1000));
    expect(last!.localPosition, const Offset(125, 270));
  });

  testWidgets('it is as large as what scrolls, and the overlay fills it', (
    tester,
  ) async {
    const overlay = Key('overlay');
    await tester.pumpWidget(
      const Center(
        child: ScrollThrough(
          overlay: SizedBox(key: overlay),
          child: SizedBox(width: 120, height: 90),
        ),
      ),
    );
    expect(tester.getSize(find.byType(ScrollThrough)), const Size(120, 90));
    expect(tester.getSize(find.byKey(overlay)), const Size(120, 90));
  });
}
