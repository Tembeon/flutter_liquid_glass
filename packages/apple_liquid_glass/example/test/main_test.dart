import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/main.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('the short program opens its sheet, shows its toast and '
      'turns its switch', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const NotesApp());
    await tester.settleMotion();
    expect(find.text('Groceries'), findsOneWidget);

    await tester.tap(find.text('Open the sheet'));
    await tester.settleMotion();
    expect(find.text('A sheet'), findsOneWidget);
    await tester.selectGlassSheetDetent(
      find.text('A sheet'),
      GlassSheetDetent.large,
    );
    await tester.dragGlassSheetAway(find.text('A sheet'));
    expect(find.text('A sheet'), findsNothing);

    await tester.tap(find.byIcon(CupertinoIcons.add));
    await tester.pumpMotionFrames(30);
    expect(find.text('Added'), findsOneWidget);
    await tester.pump(GlassToaster.duration);
    await tester.settleMotion();
    expect(find.text('Added'), findsNothing);

    final sync = find.byType(GlassSwitch);
    await tester.toggleGlassSwitch(sync);
    expect(tester.widget<GlassSwitch>(sync).value, isFalse);

    await tester.selectGlassTab('archive');
    expect(find.text('Nothing archived yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the button of the short program keeps the margins of the list '
      'over it at the largest text size', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 53 / 17;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const NotesApp());
    await tester.settleMotion();
    final button = tester.getRect(find.byType(GlassButton));
    expect(button.left, greaterThanOrEqualTo(16));
    expect(button.right, lessThanOrEqualTo(402 - 16));
  });
}
