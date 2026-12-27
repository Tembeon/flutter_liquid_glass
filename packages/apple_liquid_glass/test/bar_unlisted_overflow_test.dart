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
        'leaves it out with no overflow button, ${direction.name}', (
      tester,
    ) async {
      await pump(
        tester,
        toolbar: around(status(80)),
        textDirection: direction,
      );
      expect(shows('Status'), isTrue);
      final compose = tester.getRect(find.bySemanticsLabel('Compose'));

      await pump(
        tester,
        toolbar: around(status(300)),
        textDirection: direction,
      );
      expect(shows('More'), isFalse);
      expect(shows('Filter'), isTrue);
      expect(tester.getRect(find.bySemanticsLabel('Compose')), compose);
      expect(shows('Status'), isFalse);

      await pump(
        tester,
        toolbar: around(status(80)),
        textDirection: direction,
      );
      expect(shows('Status'), isTrue);
    });
  }

  testWidgets('a navigation bar with no room for a custom item that has no '
      'row leaves it out with no overflow button, and what is left stands at '
      'its end', (tester) async {
    await pump(tester, trailing: [icon('Edit')]);
    final edit = tester.getRect(find.bySemanticsLabel('Edit'));

    await pump(tester, trailing: [icon('Edit'), status(360)]);
    expect(shows('More'), isFalse);
    expect(tester.getRect(find.bySemanticsLabel('Edit')), edit);
    expect(shows('Status'), isFalse);
  });

  testWidgets('a leading item with no row and no room leaves a navigation bar '
      'with no overflow button', (tester) async {
    await pump(tester, leading: [status(300)]);
    expect(shows('Status'), isTrue);
    await pump(tester, leading: [status(400)]);
    expect(shows('More'), isFalse);
    expect(shows('Status'), isFalse);
  });

  testWidgets('the overflow button comes and goes with the row the app gives '
      'an item that has no room', (tester) async {
    for (final toolbar in [false, true]) {
      Future<void> pumpWith(GlassMenuEntry? row) => pump(
        tester,
        toolbar: toolbar ? around(status(300, row: row)) : null,
        trailing: toolbar ? null : [icon('Edit'), status(360, row: row)],
      );

      await pumpWith(null);
      expect(shows('More'), isFalse);

      var picked = 0;
      await pumpWith(GlassMenuItem(title: 'Status', onPressed: () => picked++));
      expect(shows('More'), isTrue);
      await tester.pickGlassMenuItem(find.bySemanticsLabel('More'), 'Status');
      expect(picked, 1);

      await pumpWith(null);
      expect(shows('More'), isFalse);
    }
  });

  testWidgets('an item that has a row brings the overflow button beside one '
      'that has none', (tester) async {
    await pump(
      tester,
      trailing: [
        for (var i = 0; i < 7; i++) icon('Item $i'),
        status(60),
      ],
    );
    expect(shows('More'), isTrue);
    expect(shows('Item 6'), isFalse);
  });
}
