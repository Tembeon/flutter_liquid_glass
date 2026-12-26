import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/safe_area_bar/note.dart';

void main() {
  setUp(MotionClock.debugReset);

  late GlassTestKeyboard keyboard;

  Future<NoteEditorState> pump(WidgetTester tester) async {
    GlassTestWindows.iPhone.apply(tester);
    keyboard = GlassTestKeyboard();
    await tester.pumpWidget(
      GlassTestApp(keyboardReader: keyboard, home: const NoteEditor()),
    );
    final note = tester.state<NoteEditorState>(find.byType(NoteEditor));
    note.focus.requestFocus();
    await tester.pump();
    note.note.selection = TextSelection.collapsed(
      offset: note.note.text.length,
    );
    await tester.raiseGlassKeyboard(keyboard, height: 336);
    return note;
  }

  Future<void> type(WidgetTester tester, String more) async {
    final now = tester
        .state<EditableTextState>(find.byType(EditableText))
        .textEditingValue;
    final text = now.text + more;
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      ),
    );
    await tester.settleMotion();
  }

  testWidgets('a name is completed with the keyboard up', (tester) async {
    final note = await pump(tester);
    await type(tester, '@');
    expect(find.text('Ada'), findsOneWidget);
    await type(tester, 'mi');
    expect(find.text('Ada'), findsNothing);
    await tester.tap(find.text('Milo'));
    await tester.settleMotion();
    expect(note.note.text, endsWith('Keys are with @Milo '));
    expect(find.text('Mira'), findsNothing);
    expect(note.focus.hasFocus, isTrue);
  });

  testWidgets('the arrows, Return and Escape belong to the names while they '
      'show', (tester) async {
    final note = await pump(tester);
    await type(tester, '@mi');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.settleMotion();
    expect(note.note.text, endsWith('@Milo '));

    await type(tester, '@m');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await type(tester, 'i');
    expect(find.text('Mira'), findsNothing, reason: 'it was sent away');
  });

  testWidgets('a style lands on the line of the caret, and the bar stays as '
      'the panel comes and goes', (tester) async {
    final note = await pump(tester);
    double bar() => tester.getRect(find.bySemanticsLabel('Undo')).top;
    final seat = bar();
    await tester.tap(find.bySemanticsLabel('Styles'));
    await tester.lowerGlassKeyboard(keyboard);
    expect(bar(), seat);
    await tester.tap(find.text('Heading'));
    await tester.settleMotion();
    expect(note.note.text, endsWith('\n## Keys are with '));
    await tester.tap(find.text('Body'));
    await tester.settleMotion();
    expect(note.note.text, endsWith('\nKeys are with '));
    await tester.tap(find.bySemanticsLabel('Keyboard'));
    await tester.raiseGlassKeyboard(keyboard, height: 336);
    expect(bar(), seat);
    expect(find.text('Heading'), findsNothing);
  });

  testWidgets('what is composed keeps its underline and its line its size', (
    tester,
  ) async {
    final note = await pump(tester);
    note.note.value = const TextEditingValue(
      text: '# にほんご',
      selection: TextSelection.collapsed(offset: 6),
      composing: TextRange(start: 2, end: 6),
    );
    await tester.pump();
    final spans = <TextSpan>[];
    note.note
        .buildTextSpan(
          context: tester.element(find.byType(EditableText)),
          withComposing: true,
        )
        .visitChildren((span) {
          if (span is TextSpan && span.text != null) spans.add(span);
          return true;
        });
    expect(spans.last.text, 'にほんご');
    expect(spans.last.style!.decoration, TextDecoration.underline);
    expect(spans.last.style!.fontSize, LineStyle.title.size);
    await tester.tap(find.bySemanticsLabel('Styles'));
    await tester.settleMotion();
    expect(note.note.value.composing, const TextRange(start: 2, end: 6));
  });
}
