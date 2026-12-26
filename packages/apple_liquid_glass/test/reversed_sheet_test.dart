import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A chat in a sheet: a list that grows from the bottom hands its drags on as
// any other does, down from the top of its content.
void main() {
  const sheet = Key('chat');

  Future<ScrollPosition> open(
    WidgetTester tester, {
    required bool reverse,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        key: ValueKey(reverse),
        home: Builder(
          builder: (context) => Center(
            child: GlassButton(
              onPressed: () => showGlassSheet<void>(
                context: context,
                builder: (context) => SizedBox.expand(
                  key: sheet,
                  child: ListView(
                    reverse: reverse,
                    children: [
                      for (var i = 0; i < 40; i++)
                        SizedBox(height: 50, child: Text('$i')),
                    ],
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.settleMotion();
    return tester.state<ScrollableState>(find.byType(Scrollable)).position;
  }

  // Where the sheet's top stands under a finger that went by [by], and how far
  // the content has gone.
  Future<(double, double)> dragged(
    WidgetTester tester,
    ScrollPosition position,
    double by,
  ) async {
    final top = tester.getTopLeft(find.byKey(sheet)).dy;
    final at = position.pixels;
    final finger = await tester.startGesture(const Offset(200, 500));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(Offset(0, by / 10));
      await tester.pump(glassPumpStep);
    }
    final moved = (
      tester.getTopLeft(find.byKey(sheet)).dy - top,
      (position.pixels - at).abs(),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await finger.cancel();
    await tester.settleMotion();
    return moved;
  }

  testWidgets('a finger that goes up at the bottom of a reversed list leaves '
      'the sheet where it is', (tester) async {
    final position = await open(tester, reverse: true);
    final (sheetBy, _) = await dragged(tester, position, -100);
    expect(sheetBy, moreOrLessEquals(0, epsilon: 0.5));
  });

  testWidgets('a finger that goes down there scrolls the list', (
    tester,
  ) async {
    final position = await open(tester, reverse: true);
    final (sheetBy, listBy) = await dragged(tester, position, 100);
    expect(sheetBy, moreOrLessEquals(0, epsilon: 0.5));
    expect(listBy, greaterThan(50));
  });

  testWidgets('a finger that goes down at the top of the content pulls the '
      'sheet, whichever way the list runs', (tester) async {
    final by = <double>[];
    for (final reverse in [false, true]) {
      final position = await open(tester, reverse: reverse);
      if (reverse) position.jumpTo(position.maxScrollExtent);
      await tester.settleMotion();
      by.add((await dragged(tester, position, 100)).$1);
      await tester.pumpWidget(const SizedBox());
    }
    expect(by.first, greaterThan(50));
    expect(by.last, moreOrLessEquals(by.first, epsilon: 0.5));
  });

  testWidgets('a flick down from the top of the content sends the sheet away, '
      'one up does not, whichever way the list runs', (tester) async {
    for (final reverse in [false, true]) {
      final position = await open(tester, reverse: reverse);
      if (reverse) position.jumpTo(position.maxScrollExtent);
      await tester.settleMotion();
      await tester.flingFrom(
        const Offset(200, 500),
        const Offset(0, -80),
        1500,
      );
      await tester.settleMotion();
      expect(find.byKey(sheet), findsOneWidget);
      position.jumpTo(reverse ? position.maxScrollExtent : 0);
      await tester.settleMotion();
      await tester.flingFrom(const Offset(200, 400), const Offset(0, 80), 1500);
      await tester.settleMotion();
      expect(find.byKey(sheet), findsNothing, reason: 'reverse: $reverse');
    }
  });
}
