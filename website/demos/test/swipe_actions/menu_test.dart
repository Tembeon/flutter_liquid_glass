import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/swipe_actions/menu.dart';

void main() {
  setUp(MotionClock.debugReset);

  final letter = find.byWidgetPredicate(
    (widget) => widget is SnoozeRow && widget.from == 'Bo Lind',
  );

  Future<void> pump(WidgetTester tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const GlassTestApp(home: SnoozePage()));
  }

  Future<void> pick(WidgetTester tester, String time) async {
    await tester.tapAt(tester.getCenter(find.bySemanticsLabel(time)));
    await tester.settleMotion();
  }

  testWidgets('the menu opens out of the action, and a time takes the letter', (
    tester,
  ) async {
    await pump(tester);
    await tester.pickGlassSwipeAction(letter, 'Snooze');
    expect(letter, findsOneWidget);
    await pick(tester, 'Tomorrow');
    expect(letter, findsNothing);
  });

  testWidgets('a menu closed without a time closes the row', (tester) async {
    await pump(tester);
    await tester.pickGlassSwipeAction(letter, 'Snooze');
    await tester.tapAt(const Offset(40, 760));
    await tester.settleMotion();
    expect(letter, findsOneWidget);
    expect(find.text('Snooze').hitTestable(), findsNothing);
  });

  testWidgets('a full swipe asks as well', (tester) async {
    await pump(tester);
    for (final (time, stays) in [(null, true), ('Next week', false)]) {
      await tester.timedDrag(
        find.text('Bo Lind'),
        const Offset(-360, 0),
        const Duration(milliseconds: 400),
      );
      await tester.settleMotion();
      expect(find.bySemanticsLabel('Tomorrow'), findsOneWidget);
      if (time == null) {
        await tester.tapAt(const Offset(40, 760));
        await tester.settleMotion();
      } else {
        await pick(tester, time);
      }
      expect(letter, stays ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('a screen reader snoozes without a swipe', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    final row = find.semantics.byPredicate(
      (node) => node.label.startsWith('Bo Lind'),
    );
    tester.semantics.customAction(
      row,
      const CustomSemanticsAction(label: 'Snooze'),
    );
    await tester.settleMotion();
    await tester.pickGlassAlertAction('Tomorrow');
    expect(letter, findsNothing);
    semantics.dispose();
  });
}
