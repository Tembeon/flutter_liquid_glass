import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/blocks/filter_chips.dart';

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('filters narrow the list and clear at once', (tester) async {
    await tester.pumpWidget(const GlassTestApp(home: CabinsPage()));
    expect(find.byType(CabinRow), findsNWidgets(5));

    await tester.tap(find.text('By the lake'));
    await tester.settleMotion();
    expect(find.byType(CabinRow), findsNWidgets(3));
    expect(find.text('3 free this weekend'), findsOneWidget);

    await tester.pickGlassMenuItem(find.text('Any price'), 'Up to 150');
    await tester.settleMotion();
    expect(find.byType(CabinRow), findsNWidgets(2));

    await tester.tap(find.bySemanticsLabel('Clear 2 filters'));
    await tester.settleMotion();
    expect(find.byType(CabinRow), findsNWidgets(5));
    expect(find.byIcon(CupertinoIcons.xmark), findsNothing);
  });
}
