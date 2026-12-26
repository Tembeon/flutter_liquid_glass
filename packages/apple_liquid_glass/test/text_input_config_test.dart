import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

enum _Kind() {
  field,
  view,
  search;

  Widget of({
    TextEditingController? controller,
    ContentInsertionConfiguration? content,
    bool learns = true,
    List<Locale>? locales,
    bool selects = true,
    bool? showCursor,
    bool readOnly = false,
    int? maxLength,
    MaxLengthEnforcement? enforcement,
  }) => switch (this) {
    field => GlassTextField(
      controller: controller,
      contentInsertionConfiguration: content,
      enableIMEPersonalizedLearning: learns,
      hintLocales: locales,
      enableInteractiveSelection: selects,
      showCursor: showCursor,
      readOnly: readOnly,
      maxLength: maxLength,
      maxLengthEnforcement: enforcement,
    ),
    view => SizedBox(
      height: 100,
      child: GlassTextView(
        controller: controller,
        contentInsertionConfiguration: content,
        enableIMEPersonalizedLearning: learns,
        hintLocales: locales,
        enableInteractiveSelection: selects,
        showCursor: showCursor,
        readOnly: readOnly,
        maxLength: maxLength,
        maxLengthEnforcement: enforcement,
      ),
    ),
    search => GlassSearchField(
      controller: controller,
      contentInsertionConfiguration: content,
      enableIMEPersonalizedLearning: learns,
      hintLocales: locales,
      enableInteractiveSelection: selects,
      showCursor: showCursor,
      readOnly: readOnly,
      maxLength: maxLength,
      maxLengthEnforcement: enforcement,
    ),
  };
}

EditableTextState _text(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText));

Future<void> _show(WidgetTester tester, Widget field) =>
    tester.pumpWidget(GlassTestApp(home: Center(child: field)));

void main() {
  for (final kind in _Kind.values) {
    testWidgets('a ${kind.name} tells the keyboard not to learn, its languages '
        'and what it may put in, and hears a picture', (tester) async {
      final heard = <String>[];
      await _show(
        tester,
        kind.of(
          learns: false,
          locales: const [Locale('ja')],
          content: ContentInsertionConfiguration(
            allowedMimeTypes: const ['image/png'],
            onContentInserted: (content) => heard.add(content.uri),
          ),
        ),
      );
      _text(tester).requestKeyboard();
      await tester.pump();
      final client = tester.testTextInput.setClientArgs!;
      expect(client['enableIMEPersonalizedLearning'], isFalse);
      expect(client['contentCommitMimeTypes'], ['image/png']);
      expect(client['hintLocales'], ['ja']);
      _text(tester).insertContent(
        const KeyboardInsertedContent(
          mimeType: 'image/png',
          uri: 'content://1',
        ),
      );
      expect(heard, ['content://1']);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('a ${kind.name} without selection takes the focus and typing, '
        'and neither selects, raises a loupe nor opens a menu', (tester) async {
      final controller = TextEditingController(text: 'some words');
      addTearDown(controller.dispose);
      await _show(tester, kind.of(controller: controller, selects: false));
      final at =
          tester.getTopLeft(find.byType(EditableText)) + const Offset(20, 9);
      await tester.tapAt(at);
      await tester.settleMotion();
      expect(_text(tester).widget.focusNode.hasFocus, isTrue);
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(at);
      await tester.settleMotion();
      final hold = await tester.startGesture(at);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(GlassTextLoupe), findsNothing);
      expect(_text(tester).renderEditable.floatingCursorOn, isFalse);
      await hold.up();
      await tester.settleMotion();
      expect(controller.selection.isCollapsed, isTrue);
      expect(find.byType(GlassEditMenu), findsNothing);
      tester.testTextInput.enterText('typed');
      await tester.pump();
      expect(controller.text, 'typed');
    }, variant: const TargetPlatformVariant({.iOS, .android}));

    testWidgets('the caret of a read-only ${kind.name} shows where the app '
        'says, and an edited one hides it', (tester) async {
      Future<bool> shows({required bool readOnly, bool? cursor}) async {
        await _show(
          tester,
          kind.of(readOnly: readOnly, showCursor: cursor),
        );
        _text(tester).widget.focusNode.requestFocus();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        return _text(tester).cursorCurrentlyVisible &&
            _text(tester).renderEditable.showCursor.value;
      }

      expect(await shows(readOnly: false), isTrue);
      expect(await shows(readOnly: false, cursor: false), isFalse);
      expect(await shows(readOnly: true), isFalse);
      expect(await shows(readOnly: true, cursor: true), isTrue);
    });

    testWidgets('a ${kind.name} holds its length as the app says', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      for (final (enforcement, kept) in [
        (MaxLengthEnforcement.none, 'かなです'),
        (MaxLengthEnforcement.enforced, 'かな'),
        (MaxLengthEnforcement.truncateAfterCompositionEnds, 'かなです'),
      ]) {
        controller.clear();
        await _show(
          tester,
          kind.of(
            controller: controller,
            maxLength: 2,
            enforcement: enforcement,
          ),
        );
        _text(tester).requestKeyboard();
        await tester.pump();
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'かなです',
            selection: TextSelection.collapsed(offset: 4),
            composing: TextRange(start: 0, end: 4),
          ),
        );
        await tester.pump();
        expect(controller.text, kept, reason: '$enforcement');
      }
    });
  }

  testWidgets('a password shows the character it is given', (tester) async {
    final controller = TextEditingController(text: 'abc');
    addTearDown(controller.dispose);
    await _show(
      tester,
      GlassTextField(
        controller: controller,
        obscureText: true,
        obscuringCharacter: '*',
      ),
    );
    expect(_text(tester).renderEditable.text!.toPlainText(), '***');
  });

  testWidgets('a scroll view brings the caret into view with the room its '
      'field asks for', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Future<double> offsetFor(EdgeInsets padding) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(const SizedBox());
      await _show(
        tester,
        SizedBox(
          height: 200,
          child: SingleChildScrollView(
            controller: scroll,
            child: Column(
              children: [
                const SizedBox(height: 400),
                GlassTextField(focusNode: focus, scrollPadding: padding),
                const SizedBox(height: 400),
              ],
            ),
          ),
        ),
      );
      focus.requestFocus();
      await tester.pumpAndSettle();
      return scroll.offset;
    }

    final near = await offsetFor(const EdgeInsets.only(bottom: 40));
    final far = await offsetFor(const EdgeInsets.only(bottom: 100));
    expect(far - near, moreOrLessEquals(60, epsilon: 1));
  });
}
