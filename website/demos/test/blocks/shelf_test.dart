import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/blocks/shelf.dart';

void main() {
  setUp(MotionClock.debugReset);

  Future<void> pump(
    WidgetTester tester, {
    TextDirection direction = TextDirection.ltr,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(textDirection: direction, home: const ShelfPage()),
    );
    await tester.settleMotion();
  }

  int columns(WidgetTester tester) =>
      tester.widget<PinchGrid<Print>>(find.byType(PinchGrid<Print>)).columns;

  Rect cell(WidgetTester tester, int number) => tester.getRect(
    find.byWidgetPredicate((w) => w is PrintCell && w.print.number == number),
  );

  Future<(TestGesture, TestGesture)> fingers(WidgetTester tester) async => (
    await tester.startGesture(const Offset(80, 450), pointer: 11),
    await tester.startGesture(const Offset(320, 450), pointer: 12),
  );

  for (final direction in TextDirection.values) {
    testWidgets('a pinch takes the shelf to three columns without a jump, the '
        'cell between the fingers in its place, and back, ${direction.name}', (
      tester,
    ) async {
      await pump(tester, direction: direction);
      expect(cell(tester, 1).left, direction == TextDirection.ltr ? 0 : 201);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
      await tester.settleMotion();
      // The print between the fingers.
      int held() => tester
          .widgetList<PrintCell>(find.byType(PrintCell))
          .map((cell) => cell.print.number)
          .firstWhere((n) => cell(tester, n).contains(const Offset(200, 450)));
      final probe = GlassContinuityProbe(tester);
      await probe.pump(2);

      Future<void> pinch(double by) async {
        final (left, right) = await fingers(tester);
        for (var i = 0; i < 20; i++) {
          await left.moveBy(Offset(by, 0));
          await right.moveBy(Offset(-by, 0));
          await tester.pump(glassPumpStep);
          probe.sample(driven: 40);
        }
        await left.up();
        await right.up();
        await probe.pump(50);
        expect(probe.takeJumps(), isEmpty);
      }

      for (final (by, count) in [(3.0, 3), (-3.0, 2)]) {
        final print = held();
        final middle = cell(tester, print).center.dy;
        await pinch(by);
        expect(columns(tester), count);
        expect(cell(tester, print).width, closeTo(402 / count, 0.1));
        expect(cell(tester, print).center.dy, closeTo(middle, 1));
      }
    });
  }

  testWidgets('a small pinch springs back, and one the page leaves under is '
      'let go', (tester) async {
    await pump(tester);
    final before = cell(tester, 4);
    var (left, right) = await fingers(tester);
    await left.moveBy(const Offset(22, 0));
    await tester.pump(glassPumpStep);
    await right.moveBy(const Offset(-10, 0));
    await tester.pump(glassPumpStep);
    expect(cell(tester, 4), isNot(before));
    await left.up();
    await right.up();
    await tester.settleMotion();
    expect((columns(tester), cell(tester, 4)), (2, before));

    (left, right) = await fingers(tester);
    await left.moveBy(const Offset(60, 0));
    await tester.pump(glassPumpStep);
    await tester.pumpWidget(const GlassTestApp(home: SizedBox()));
    await left.up();
    await right.up();
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a filter fades the dear prints where they stand and slides the '
      'others together, and few of thousands are built', (tester) async {
    await pump(tester);
    expect(tester.widgetList(find.byType(PrintCell)).length, lessThan(20));
    // A button of a bar fills at once as it is selected.
    final probe = GlassContinuityProbe(tester)
      ..cuts = (jump) => jump.widget.contains('_BarItem');
    await probe.pump(2);
    await tester.tap(find.glassBarItem(r'Under $50'));
    await probe.pump(50);
    expect(probe.takeJumps(), isEmpty);
    final prices = tester
        .widgetList<PrintCell>(find.byType(PrintCell))
        .map((cell) => cell.print.price);
    expect(prices, everyElement(lessThan(50)));
  });
}
