import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final reverse in [false, true]) {
    testWidgets('Tab and the arrows keep the focused row clear of the bars, '
        '${reverse ? 'a list from the bottom' : 'a list'}', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassTabScaffold(
            tabs: [
              GlassTab(
                id: 'one',
                icon: const SizedBox.square(dimension: 24),
                label: const Text('One'),
                builder: (context) => GlassPageScaffold(
                  navigationBar: const GlassNavigationBar(title: Text('Page')),
                  child: GlassContentScroll(
                    child: ListView.builder(
                      reverse: reverse,
                      itemCount: 60,
                      itemBuilder: (context, i) => GlassListRow(
                        title: Text('Row $i'),
                        onPressed: () {},
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.settleMotion();
      final list = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      final bar = tester.getRect(find.byType(GlassNavigationBar)).bottom;
      final tabs = tester.getRect(find.byType(GlassTabBar)).top;
      Future<void> step(LogicalKeyboardKey key, int times) async {
        for (var i = 0; i < times; i++) {
          await tester.sendKeyEvent(key);
          await tester.pump();
          final row = FocusManager.instance.primaryFocus!.rect;
          expect(row.top, greaterThanOrEqualTo(bar), reason: '$key $i');
          expect(row.bottom, lessThanOrEqualTo(tabs), reason: '$key $i');
        }
      }

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      // Into the list: Tab goes down, so a list from the bottom takes the
      // arrow.
      await step(
        reverse ? LogicalKeyboardKey.arrowUp : LogicalKeyboardKey.tab,
        25,
      );
      final far = list.pixels;
      expect(far, greaterThan(400));
      await step(
        reverse ? LogicalKeyboardKey.arrowDown : LogicalKeyboardKey.arrowUp,
        20,
      );
      expect(list.pixels, lessThan(far - 300));
    });
  }

  testWidgets('a click on a row a bar half covers scrolls nothing', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          navigationBar: const GlassNavigationBar(title: Text('Page')),
          child: GlassContentScroll(
            child: ListView.builder(
              itemCount: 60,
              itemBuilder: (context, i) =>
                  GlassListRow(title: Text('Row $i'), onPressed: () {}),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final list = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    list.jumpTo(80);
    await tester.pump();
    final bar = tester.getRect(find.byType(GlassNavigationBar)).bottom;
    await tester.tapAt(Offset(200, bar + 8), kind: PointerDeviceKind.mouse);
    await tester.settleMotion();
    expect(list.pixels, 80);
  });
}
