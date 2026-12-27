import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A phone with nothing across its top stands every bar 24 points down, in a
// column at neither side of the window too, which has no safe area to tell a
// phone on its side by.
void main() {
  Widget page(String name) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: Text(name),
      automaticallyImplyLeading: false,
      trailing: [
        GlassBarItem(
          key: ValueKey(name),
          label: const Text('Add'),
          onPressed: () {},
        ),
      ],
    ),
    child: ListView(
      children: [
        for (var i = 0; i < 20; i++)
          SizedBox(height: 40, child: Text('$name $i')),
      ],
    ),
  );

  double topOf(WidgetTester tester, String name) =>
      tester.getRect(find.text(name)).center.dy;

  for (final direction in TextDirection.values) {
    testWidgets('three columns on a phone on its side have their bars on one '
        'line, and the middle one keeps it as the first goes and comes, '
        '${direction.name}', (tester) async {
      GlassTestWindows.iPhoneProMaxLandscape.apply(tester);
      final split = GlassSplitViewController();
      addTearDown(split.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          textDirection: direction,
          home: GlassSplitView(
            controller: split,
            mode: GlassSplitViewMode.beside,
            primaryWidth: const GlassWidthRange(
              min: 200,
              preferred: 200,
              max: 200,
            ),
            primary: page('Boxes'),
            secondary: GlassSplitView(
              showsSidebarButton: false,
              mode: GlassSplitViewMode.beside,
              primaryWidth: const GlassWidthRange(
                min: 260,
                preferred: 260,
                max: 260,
              ),
              primary: page('Letters'),
              secondary: page('Letter'),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      const line = 24.0 + 22;
      for (final name in ['Boxes', 'Letters', 'Letter']) {
        expect(topOf(tester, name), moreOrLessEquals(line, epsilon: 0.5));
      }
      final row = tester.getRect(find.text('Letters 0')).top;

      Future<void> holds(void Function(GlassSplitViewColumn) move) async {
        move(GlassSplitViewColumn.primary);
        while (tester.binding.hasScheduledFrame) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(
            topOf(tester, 'Letters'),
            moreOrLessEquals(line, epsilon: 0.5),
          );
          expect(tester.getRect(find.text('Letters 0')).top, row);
        }
      }

      await holds(split.hide);
      await holds(split.show);
    });
  }

  testWidgets('a column beside the one iPhone Duo stands its bars in has its '
      'own bar 24 points down', (tester) async {
    GlassTestWindows.duoInner.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassEnvironmentOverride(
          barColumn: const GlassBarColumn(
            side: GlassBarColumnSide.right,
            reservedWidth: 84,
          ),
          child: GlassSplitView(
            mode: GlassSplitViewMode.beside,
            primary: page('Letters'),
            secondary: page('Letter'),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final item = tester.getRect(find.glassBarItem(const ValueKey('Letters')));
    expect(item.center.dy, moreOrLessEquals(24 + 24, epsilon: 0.5));
  });
}
