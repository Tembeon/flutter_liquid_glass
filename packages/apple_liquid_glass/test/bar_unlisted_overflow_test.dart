import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/windows.dart';

void main() {
  GlassBarItem icon(String name) => GlassBarItem(
    icon: const SizedBox.square(dimension: 22),
    semanticLabel: name,
    onPressed: () {},
  );
  GlassBarItem status(double width, {GlassMenuEntry? row}) =>
      GlassBarItem.custom(
        sharesBackground: false,
        menuRepresentation: row,
        child: Semantics(
          label: 'Status',
          child: SizedBox(width: width, height: 20),
        ),
      );

  Future<void> pump(
    WidgetTester tester, {
    List<GlassBarEntry>? leading,
    List<GlassBarEntry>? trailing,
    List<GlassBarEntry>? toolbar,
    TextDirection textDirection = TextDirection.ltr,
  }) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        textDirection: textDirection,
        home: GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Title'),
            leading: leading ?? const [],
            trailing: trailing ?? const [],
          ),
          toolbar: toolbar == null ? null : GlassToolbar(items: toolbar),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.settleMotion();
  }

  bool shows(String label) =>
      find.semantics.byLabel(label).evaluate().isNotEmpty;

  List<GlassBarEntry> around(GlassBarItem item) => [
    icon('Filter'),
    const GlassBarSpacer.flexible(),
    item,
    const GlassBarSpacer.flexible(),
    icon('Compose'),
  ];

  for (final direction in TextDirection.values) {
    testWidgets('a toolbar with no room for a custom item that has no row '
        'has the overflow button in its place, ${direction.name}', (
      tester,
    ) async {
      await pump(
        tester,
        toolbar: around(status(80)),
        textDirection: direction,
      );
      expect(shows('Status'), isTrue);
      expect(shows('More'), isFalse);

      await pump(
        tester,
        toolbar: around(status(300)),
        textDirection: direction,
      );
      expect(shows('More'), isTrue);
      expect(shows('Filter'), isTrue);
      expect(shows('Compose'), isTrue);
      expect(shows('Status'), isFalse);

      await pump(
        tester,
        toolbar: around(status(80)),
        textDirection: direction,
      );
      expect(shows('Status'), isTrue);
      expect(shows('More'), isFalse);
    });
  }

  testWidgets('a navigation bar with no room for a custom item that has no '
      'row has the overflow button in its place', (tester) async {
    await pump(tester, trailing: [icon('Edit'), status(360)]);
    expect(
      tester.getRect(find.bySemanticsLabel('More')).left,
      greaterThan(tester.getRect(find.bySemanticsLabel('Edit')).left),
    );
    expect(shows('Status'), isFalse);
  });

  testWidgets('a leading item with no row and no room leaves the overflow '
      'button in a navigation bar', (tester) async {
    await pump(tester, leading: [status(300)]);
    expect(shows('Status'), isTrue);
    expect(shows('More'), isFalse);
    await pump(tester, leading: [status(400)]);
    expect(shows('More'), isTrue);
    expect(shows('Status'), isFalse);
  });

  testWidgets('the overflow button opens a menu once the app gives an item '
      'that has no room a row', (tester) async {
    for (final toolbar in [false, true]) {
      Future<void> pumpWith(GlassMenuEntry? row) => pump(
        tester,
        toolbar: toolbar ? around(status(300, row: row)) : null,
        trailing: toolbar ? null : [icon('Edit'), status(360, row: row)],
      );

      Future<void> opensNothing() async {
        await tester.tap(find.bySemanticsLabel('More'));
        await tester.pump(const Duration(seconds: 1));
        await tester.settleMotion();
        expect(find.text('Status'), findsNothing);
      }

      await pumpWith(null);
      await opensNothing();

      var picked = 0;
      await pumpWith(GlassMenuItem(title: 'Status', onPressed: () => picked++));
      await tester.pickGlassMenuItem(find.bySemanticsLabel('More'), 'Status');
      expect(picked, 1);

      await pumpWith(null);
      await opensNothing();
    }
  });
}
