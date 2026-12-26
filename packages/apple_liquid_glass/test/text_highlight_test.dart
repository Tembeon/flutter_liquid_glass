import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

RenderEditable _render(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText)).renderEditable;

/// The boxes drawn under the text, and their colors.
List<(Rect, Color)> _boxes(WidgetTester tester) {
  final boxes = <(Rect, Color)>[];
  expect(
    _render(tester),
    paints..everything((method, arguments) {
      if ((method, arguments)
          case (
            #drawRect,
            [final Rect rect, final Paint paint],
          )
          when paint.color.a > 0) {
        boxes.add((rect, paint.color));
      }
      return true;
    }),
  );
  return boxes;
}

void main() {
  late TextEditingController text;
  late FocusNode focus;

  Future<void> pump(WidgetTester tester) async {
    text = TextEditingController(text: 'Hello wide wrold');
    addTearDown(text.dispose);
    focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: SizedBox(
            width: 300,
            child: GlassTextField(controller: text, focusNode: focus),
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
  }

  testWidgets('the word iOS is about to correct is marked in the color of a '
      'selection until it is typed on', (tester) async {
    await pump(tester);
    tester.testTextInput.enterText('Hello wide wrold');
    await tester.pump();
    expect(_boxes(tester), isEmpty);
    // What the platform sends as the keyboard offers a correction.
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.textInput.name,
      SystemChannels.textInput.codec.encodeMethodCall(
        const MethodCall('TextInputClient.showAutocorrectionPromptRect', [
          -1,
          11,
          16,
        ]),
      ),
      (_) {},
    );
    await tester.pump();
    final (box, color) = _boxes(tester).single;
    final word = _render(tester)
        .getBoxesForSelection(
          const TextSelection(baseOffset: 11, extentOffset: 16),
        )
        .single;
    expect(box.left, closeTo(word.left, 0.1));
    expect(box.right, closeTo(word.right, 0.1));
    expect(color, isSameColorAs(_render(tester).selectionColor!));
    tester.testTextInput.enterText('Hello wide world ');
    await tester.pump();
    expect(_boxes(tester), isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a selection shows while its field has the focus', (
    tester,
  ) async {
    await pump(tester);
    text.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    await tester.pump();
    expect(_boxes(tester), hasLength(1));
    focus.unfocus();
    await tester.pump();
    await tester.pump();
    expect(_boxes(tester), isEmpty);
    text.selection = const TextSelection(baseOffset: 0, extentOffset: 10);
    await tester.pump();
    expect(_boxes(tester), isEmpty);
    expect(text.selection.end, 10);
  }, variant: TargetPlatformVariant.all());
}
