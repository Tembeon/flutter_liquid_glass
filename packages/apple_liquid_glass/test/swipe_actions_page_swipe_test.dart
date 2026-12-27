import 'dart:async' show unawaited;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Way = ({double page, double row});

void main() {
  late GlobalKey<NavigatorState> navigator;
  late TextDirection reading;

  Future<void> open(
    WidgetTester tester, {
    TextDirection direction = TextDirection.ltr,
    bool zooms = false,
    bool leading = false,
    bool trailing = false,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    navigator = GlobalKey<NavigatorState>();
    reading = direction;
    final source = MotionSource();
    await tester.pumpWidget(
      GlassTestApp(
        textDirection: direction,
        home: Navigator(
          key: navigator,
          onGenerateRoute: (_) => GlassPageRoute<void>(
            builder: (_) => Center(
              child: GlassZoomSource(source: source, child: const Text('Home')),
            ),
          ),
        ),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          source: zooms ? source : null,
          builder: (_) => ColoredBox(
            color: const Color(0xFFFFFFFF),
            child: ListView(
              children: [
                for (var i = 0; i < 30; i++)
                  GlassSwipeActions(
                    leading: [
                      if (leading)
                        GlassSwipeAction(title: 'Pin $i', onPressed: () {}),
                    ],
                    trailing: [
                      if (trailing)
                        GlassSwipeAction(title: 'Delete $i', onPressed: () {}),
                    ],
                    child: GlassListRow(title: Text('Row $i')),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
  }

  final row = find.text('Row 5');
  double pageLeft(WidgetTester tester) =>
      tester.getTopLeft(find.byType(ListView)).dx;
  double rowLeft(WidgetTester tester) =>
      tester.getTopLeft(row).dx - pageLeft(tester);

  // Drags from the middle of the row by each of [ways] in turn, [step] points
  // a frame, ahead in reading direction, and answers how far the page and the
  // row in it went at most.
  Future<_Way> swipe(
    WidgetTester tester,
    List<double> ways, {
    double step = 12,
  }) async {
    final pageAt = pageLeft(tester);
    final rowAt = rowLeft(tester);
    final middle =
        tester.view.physicalSize.width / tester.view.devicePixelRatio / 2;
    final finger = await tester.startGesture(
      Offset(middle, tester.getCenter(row).dy),
    );
    final ahead = reading == TextDirection.ltr ? 1 : -1;
    var page = 0.0;
    var moved = 0.0;
    for (final way in ways) {
      for (var gone = 0.0; gone < way.abs(); gone += step) {
        await finger.moveBy(Offset(way.sign * ahead * step, 0));
        await tester.pump(const Duration(milliseconds: 16));
        if (row.evaluate().isEmpty) continue;
        final pageBy = (pageLeft(tester) - pageAt).abs();
        final rowBy = (rowLeft(tester) - rowAt).abs();
        if (pageBy > page) page = pageBy;
        if (rowBy > moved) moved = rowBy;
      }
    }
    await finger.up();
    await tester.settleMotion();
    return (page: page, row: moved);
  }

  bool onPage() => navigator.currentState!.canPop();

  for (final zooms in [false, true]) {
    for (final direction in TextDirection.values) {
      testWidgets('over a row with actions on its trailing side alone, a swipe '
          'back takes the ${zooms ? 'zoomed ' : ''}page, however fast, '
          '${direction.name}', (tester) async {
        for (final step in [3.0, 12.0, 26.0, 60.0]) {
          await open(
            tester,
            direction: direction,
            zooms: zooms,
            trailing: true,
          );
          expect(onPage(), isTrue);
          final way = await swipe(tester, [180], step: step);
          expect(onPage(), isFalse, reason: '$step a frame');
          expect(way.page, greaterThan(30), reason: '$step a frame');
          if (!zooms) {
            expect(way.row, moreOrLessEquals(0), reason: '$step a frame');
          }
          await tester.pumpWidget(const SizedBox());
        }
      });
    }
  }

  testWidgets('a row takes the swipes toward a side with actions, and the page '
      'stays', (tester) async {
    for (final direction in TextDirection.values) {
      await open(tester, direction: direction, leading: true, trailing: true);
      final way = await swipe(tester, [180]);
      expect(onPage(), isTrue);
      expect(way.page, 0);
      expect(way.row, greaterThan(50));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('an open row is closed by a swipe back, and once it is, the next '
      'takes the page', (tester) async {
    await open(tester, trailing: true);
    final closed = rowLeft(tester);
    await swipe(tester, [-150]);
    expect(rowLeft(tester), lessThan(closed - 50));
    final way = await swipe(tester, [150]);
    expect(onPage(), isTrue);
    expect(way.page, 0);
    expect(rowLeft(tester), moreOrLessEquals(closed));
    await swipe(tester, [180]);
    expect(onPage(), isFalse);
  });

  testWidgets('a finger that sets out toward the side with no actions opens '
      'none on its way back, and the next one does', (tester) async {
    await open(tester, leading: true);
    final closed = rowLeft(tester);
    expect((await swipe(tester, [-60, 200])).row, moreOrLessEquals(0));
    expect(rowLeft(tester), moreOrLessEquals(closed));
    expect((await swipe(tester, [150])).row, greaterThan(50));
    expect(rowLeft(tester), greaterThan(closed + 50));
  });
}
