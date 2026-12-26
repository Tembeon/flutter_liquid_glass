import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/tab_bar.dart';

// A list that grows from the bottom, as a chat's: its first row lies at the
// bottom, and the top of what it shows at its far end. Bars answer to where the
// content stands under them, whichever way its offset counts.
void main() {
  const rows = 40;
  const rowHeight = 50.0;

  Widget page(ScrollController scroll, {required bool reverse}) => GlassTestApp(
    home: GlassPageScaffold(
      navigationBar: const GlassNavigationBar(largeTitle: Text('Notes')),
      child: GlassContentScroll(
        child: ListView(
          key: ValueKey(reverse),
          controller: scroll,
          reverse: reverse,
          children: [
            for (var i = 0; i < rows; i++) const SizedBox(height: rowHeight),
          ],
        ),
      ),
    ),
  );

  // The offset that brings the content [down] from its top.
  void scrollTo(ScrollController scroll, double down) {
    final position = scroll.position;
    scroll.jumpTo(
      position.axisDirection == AxisDirection.up
          ? position.maxScrollExtent - down
          : down,
    );
  }

  // Where each title of the bar shows, and how strongly.
  List<(Rect, double)> titles(WidgetTester tester) => [
    for (final element in find.text('Notes').evaluate())
      () {
        final title = find.byElementPredicate((e) => identical(e, element));
        var opacity = 1.0;
        for (final fade in tester.widgetList<Opacity>(
          find.ancestor(of: title, matching: find.byType(Opacity)),
        )) {
          opacity *= fade.opacity;
        }
        return (tester.getRect(title), opacity);
      }(),
  ];

  testWidgets('a large title goes with the content of a reversed list as with '
      'that of any other', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final shown = <bool, List<List<(Rect, double)>>>{};
    for (final reverse in [false, true]) {
      await tester.pumpWidget(page(scroll, reverse: reverse));
      await tester.settleMotion();
      shown[reverse] = [];
      for (final down in [0.0, 12.0, 30.0, 52.0, 400.0]) {
        scrollTo(scroll, down);
        await tester.pump();
        await tester.settleMotion();
        shown[reverse]!.add(titles(tester));
      }
    }
    expect(shown[true], shown[false]);
    expect(shown[false]!.first, isNot(shown[false]!.last));
  });

  testWidgets('a finger that leaves the large title of a reversed list half '
      'away settles it as over any other', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final rests = <bool, List<double>>{};
    for (final reverse in [false, true]) {
      await tester.pumpWidget(page(scroll, reverse: reverse));
      await tester.settleMotion();
      rests[reverse] = [];
      for (final by in [15.0, 40.0]) {
        scrollTo(scroll, 0);
        await tester.pump();
        final finger = await tester.startGesture(const Offset(200, 600));
        await finger.moveBy(const Offset(0, -20));
        for (var moved = 0.0; moved < by; moved += 5) {
          await tester.pump(const Duration(milliseconds: 100));
          await finger.moveBy(const Offset(0, -5));
        }
        await tester.pump(const Duration(milliseconds: 200));
        await finger.up();
        await tester.settleMotion();
        final position = scroll.position;
        rests[reverse]!.add(
          (reverse
                  ? position.maxScrollExtent - position.pixels
                  : position.pixels)
              .roundToDouble(),
        );
      }
    }
    expect(rests[true], rests[false]);
  });

  testWidgets('a tab bar minimizes as the content of a reversed list goes up, '
      'as over any other', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final widths = <bool, List<double>>{};
    for (final reverse in [false, true]) {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          key: ValueKey(reverse),
          home: GlassTabScaffold(
            minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
            tabs: [
              for (final name in ['One', 'Two'])
                GlassTab(
                  id: name,
                  label: Text(name),
                  icon: const SizedBox.square(dimension: 20),
                  builder: (context) => GlassContentScroll(
                    child: ListView(
                      controller: name == 'One' ? scroll : null,
                      reverse: reverse,
                      children: [
                        for (var i = 0; i < rows; i++)
                          const SizedBox(height: rowHeight),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
      await tester.settleMotion();
      scrollTo(scroll, 500);
      await tester.pump();
      double width() => tabBarBody(tester).width;
      widths[reverse] = [width()];
      for (final by in [-30.0, 30.0]) {
        await tester.timedDragFrom(
          const Offset(200, 400),
          Offset(0, by * 6),
          const Duration(milliseconds: 400),
        );
        await tester.settleMotion();
        widths[reverse]!.add(width());
      }
    }
    expect(widths[true], widths[false]);
  });
}
