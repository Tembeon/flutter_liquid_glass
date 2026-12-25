import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/blocks/draft.dart';

void main() {
  setUp(MotionClock.debugReset);

  Finder field(String placeholder) => find.byWidgetPredicate(
    (widget) => widget is GlassTextField && widget.placeholder == placeholder,
  );

  Future<void> write(WidgetTester tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const GlassTestApp(home: DraftInbox()));
    await tester.tapGlassBarItem('New letter');
    await tester.enterText(field('Subject'), 'A new roof');
    await tester.enterText(field('Write something'), 'Dear Ada');
    await tester.settleMotion();
  }

  testWidgets('a letter folds into the toolbar and opens with its text', (
    tester,
  ) async {
    await write(tester);
    await tester.tapGlassBarItem('Fold');
    expect(find.byType(DraftSheet), findsNothing);

    await tester.tapGlassBarItem('A new roof');
    expect(find.text('Dear Ada'), findsOneWidget);
  });

  testWidgets('a letter pulled down folds as well, and nothing jumps', (
    tester,
  ) async {
    await write(tester);
    await tester.dragGlassSheetAway(find.byType(DraftSheet));
    expect(find.byType(DraftSheet), findsNothing);
    expect(find.glassBarItem('A new roof'), findsOneWidget);
  });

  testWidgets('a letter that is sent, or has nothing in it, leaves no draft', (
    tester,
  ) async {
    await write(tester);
    await tester.tapGlassBarItem('Send');
    expect(find.glassBarItem('A new roof'), findsNothing);

    await tester.tapGlassBarItem('New letter');
    expect(find.text('Dear Ada'), findsNothing);
    await tester.tapGlassBarItem('Fold');
    await tester.tapGlassBarItem('New letter');
    expect(find.byType(DraftSheet), findsOneWidget);
  });
}
