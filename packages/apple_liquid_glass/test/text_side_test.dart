import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// The text of a field stands where its placeholder does: the first letter
// typed takes the placeholder's place, and the text lines up with the label
// over it, on either side and in the middle.

const _word = 'Fern';

Rect _placeholder(WidgetTester tester) {
  final paragraph = tester.renderObject<RenderParagraph>(find.text(_word));
  final box = paragraph
      .getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: _word.length),
      )
      .single
      .toRect();
  return box.shift(paragraph.localToGlobal(Offset.zero));
}

Rect _typed(WidgetTester tester) {
  final editable = tester
      .state<EditableTextState>(find.byType(EditableText))
      .renderEditable;
  final box = editable
      .getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: _word.length),
      )
      .single
      .toRect();
  return box.shift(editable.localToGlobal(Offset.zero));
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  required TextDirection direction,
}) => tester.pumpWidget(
  WidgetsApp(
    color: const Color(0xFFFFFFFF),
    builder: (context, _) => Directionality(
      textDirection: direction,
      child: GlassTestScope(
        child: Center(child: SizedBox(width: 300, child: child)),
      ),
    ),
  ),
);

void main() {
  for (final direction in TextDirection.values) {
    for (final align in [TextAlign.start, TextAlign.center, TextAlign.end]) {
      testWidgets('typed text stands where the placeholder stood, '
          '${align.name} in ${direction.name}', (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await _pump(
          tester,
          GlassTextField(
            controller: controller,
            placeholder: _word,
            textAlign: align,
          ),
          direction: direction,
        );
        final placeholder = _placeholder(tester);
        controller.text = _word;
        await tester.pump();
        final typed = _typed(tester);
        expect(typed.left, moreOrLessEquals(placeholder.left, epsilon: 0.01));
        expect(typed.right, moreOrLessEquals(placeholder.right, epsilon: 0.01));
      });
    }

    testWidgets(
      'the text of a search field stands where its placeholder stood, '
      'in ${direction.name}',
      (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await _pump(
          tester,
          GlassSearchField(controller: controller, placeholder: _word),
          direction: direction,
        );
        final placeholder = _placeholder(tester);
        controller.text = _word;
        await tester.pump();
        final typed = _typed(tester);
        expect(typed.left, moreOrLessEquals(placeholder.left, epsilon: 0.01));
        expect(typed.right, moreOrLessEquals(placeholder.right, epsilon: 0.01));
      },
    );
  }
}
