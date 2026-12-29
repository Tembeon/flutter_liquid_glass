import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/components/bench.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/gallery.dart';

Finder _onStage(String text) => find.descendant(
  of: find.byKey(BenchPage.stageKey),
  matching: find.text(text),
);

Future<void> _pick(WidgetTester tester, String row, String item) async {
  final finger = await tester.startGesture(tester.getCenter(_onStage(row)));
  await frames(tester);
  await finger.up();
  await frames(tester);
  await tester.tap(find.text(item));
  await frames(tester, 90);
  expect(tester.takeException(), isNull, reason: '$item of $row');
}

void main() {
  testWidgets('the sidebar on the bench folds its groups by hand and from a '
      "header's menu, and a row's menu moves and removes it", (tester) async {
    await launchGallery(tester, iPad: true);
    await openComponent(tester, 'Tab sidebar');

    double top(String row) => tester.getTopLeft(_onStage(row)).dy;
    expect(top('Rooms'), lessThan(top('Kitchen')));
    expect(top('Kitchen'), lessThan(top('Bedroom')));

    await _pick(tester, 'Bedroom', 'Move to the Top');
    expect(top('Bedroom'), lessThan(top('Kitchen')));

    await _pick(tester, 'Kitchen', 'Remove');
    expect(_onStage('Kitchen'), findsNothing);
    await _pick(tester, 'Rooms', 'Bring Back All');
    expect(top('Kitchen'), lessThan(top('Bedroom')));

    await tester.tap(_onStage('Rooms'));
    await frames(tester);
    expect(_onStage('Kitchen'), findsNothing);
    expect(_onStage('Thirsty'), findsOneWidget);
    await _pick(tester, 'Care', 'Collapse All Groups');
    expect(_onStage('Thirsty'), findsNothing);
    expect(_onStage('Care'), findsOneWidget);
  });

  testWidgets('its knobs take away the menus and the chevrons', (tester) async {
    await launchGallery(tester, iPad: true);
    await openComponent(tester, 'Tab sidebar');
    await turnKnob(tester, 'A menu on every row');
    final finger = await tester.startGesture(
      tester.getCenter(_onStage('Bedroom')),
    );
    await frames(tester);
    await finger.up();
    await frames(tester);
    expect(find.text('Move to the Top'), findsNothing);

    await turnKnob(tester, 'Headers collapse their groups');
    await tester.tap(_onStage('Rooms'), warnIfMissed: false);
    await frames(tester);
    expect(_onStage('Kitchen'), findsOneWidget);

    await turnKnob(tester, 'Folded into a rail');
    final sidebar = find.descendant(
      of: find.byKey(BenchPage.stageKey),
      matching: find.byType(GlassTabSidebar),
    );
    expect(tester.getSize(sidebar).width, lessThan(100));
  });
}
