import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/blocks/token_field.dart';

void main() {
  setUp(MotionClock.debugReset);

  late List<String> tokens;

  Future<void> pump(WidgetTester tester) async {
    tokens = ['Noa'];
    await tester.pumpWidget(
      GlassTestApp(
        home: StatefulBuilder(
          builder: (context, setState) => Center(
            child: TokenField(
              label: 'To',
              tokens: tokens,
              onChanged: (to) => setState(() => tokens = to),
            ),
          ),
        ),
      ),
    );
    await tester.showKeyboard(find.byType(EditableText));
  }

  testWidgets('a comma and Return make tokens', (tester) async {
    await pump(tester);
    tester.testTextInput.enterText('\u200BIda,');
    await tester.settleMotion();
    expect(tokens, ['Noa', 'Ida']);

    tester.testTextInput.enterText('\u200BPim');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.settleMotion();
    expect(tokens, ['Noa', 'Ida', 'Pim']);
  });

  testWidgets('one name makes one token', (tester) async {
    await pump(tester);
    tester.testTextInput.enterText('\u200BNoa,');
    await tester.settleMotion();
    expect(tokens, ['Noa']);
  });

  testWidgets('backspace marks the last token, then deletes it', (
    tester,
  ) async {
    await pump(tester);
    tester.testTextInput.enterText('');
    await tester.settleMotion();
    expect(tokens, ['Noa']);
    expect(tester.widget<Token>(find.byType(Token)).isMarked, isTrue);

    tester.testTextInput.enterText('');
    await tester.settleMotion();
    expect(tokens, isEmpty);
  });

  testWidgets('typing takes the mark away', (tester) async {
    await pump(tester);
    tester.testTextInput.enterText('');
    await tester.settleMotion();
    tester.testTextInput.enterText('\u200BI');
    await tester.settleMotion();
    expect(tester.widget<Token>(find.byType(Token)).isMarked, isFalse);
    expect(tokens, ['Noa']);
  });
}
