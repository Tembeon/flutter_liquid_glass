import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _touch = TargetPlatformVariant({.iOS, .android});
const _iOS = TargetPlatformVariant({.iOS});
const _wide = TextSelection(baseOffset: 6, extentOffset: 10);

final _handles = find.byWidgetPredicate(
  (widget) =>
      widget is CustomPaint && '${widget.painter.runtimeType}' == '_Lollipop',
);

final _fields =
    <String, Widget Function(TextEditingController text, FocusNode focus)>{
      'text field': (text, focus) => GlassTextField(
        controller: text,
        focusNode: focus,
        style: const GlassTextFieldStyle(
          borderStyle: GlassTextFieldBorderStyle.roundedRect,
        ),
      ),
      'text view': (text, focus) =>
          GlassTextView(controller: text, focusNode: focus),
      'search field': (text, focus) =>
          GlassSearchField(controller: text, focusNode: focus),
    };

final class _Misspells() implements SpellCheckService {
  @override
  Future<List<SuggestionSpan>?> fetchSpellCheckSuggestions(
    Locale locale,
    String text,
  ) async => const [
    SuggestionSpan(TextRange(start: 6, end: 10), ['white']),
  ];
}

EditableTextState _text(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText));

bool _menuShows(WidgetTester tester) =>
    _text(tester).selectionOverlay?.toolbarIsVisible ?? false;

/// The point of the [letter] a [part] of its width from where it starts.
Offset _on(WidgetTester tester, int letter, [double part = 0.5]) {
  final text = _text(tester).renderEditable;
  final box = text
      .getBoxesForSelection(
        TextSelection(baseOffset: letter, extentOffset: letter + 1),
      )
      .single;
  return text.localToGlobal(
    Offset(
      box.start + (box.end - box.start) * part,
      (box.top + box.bottom) / 2,
    ),
  );
}

void main() {
  late TextEditingController text;
  late FocusNode focus;

  setUp(() {
    text = TextEditingController(text: 'Hello wide world');
    focus = FocusNode();
  });
  tearDown(() {
    text.dispose();
    focus.dispose();
  });

  Future<void> show(
    WidgetTester tester,
    String field, {
    TextDirection textDirection = TextDirection.ltr,
  }) => tester.pumpWidget(
    GlassTestApp(
      textDirection: textDirection,
      home: Center(
        child: SizedBox(width: 500, child: _fields[field]!(text, focus)),
      ),
    ),
  );

  Future<void> doubleTap(WidgetTester tester, Offset at) async {
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 2; i++) {
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  void expectWordSelected(WidgetTester tester, TextSelection word) {
    expect(text.selection, word);
    expect(_handles, findsNWidgets(2));
    expect(_menuShows(tester), isTrue);
  }

  Future<void> selectWideAndLeave(WidgetTester tester) async {
    await doubleTap(tester, _on(tester, 8));
    expectWordSelected(tester, _wide);
    focus.unfocus();
    await tester.pumpAndSettle();
    expect((_menuShows(tester), _handles.evaluate().length), (false, 0));
  }

  for (final field in _fields.keys) {
    testWidgets('a tap that brings a $field its focus back leaves the caret '
        'under the finger, and what was selected is not', (tester) async {
      final ios = defaultTargetPlatform == TargetPlatform.iOS;
      await show(tester, field);
      final end = tester.getRect(find.byType(EditableText)).centerRight;
      for (final (at, atWord, atCharacter) in [
        (_on(tester, 3, 0.2), 5, 3),
        (_on(tester, 6, 0.2), 6, 6),
        (_on(tester, 8, 0.8), 10, 9),
        (_on(tester, 9, 0.8), 11, 10),
        (end - const Offset(4, 0), 16, 16),
      ]) {
        await selectWideAndLeave(tester);
        await tester.tapAt(at);
        await tester.pump();
        final caret = ios ? atWord : atCharacter;
        expect(focus.hasFocus, isTrue);
        expect(text.selection.isCollapsed, isTrue, reason: '$caret');
        expect(text.selection.baseOffset, caret);
        await tester.pumpAndSettle();
        expect(text.selection.baseOffset, caret);
        expect(_menuShows(tester), isFalse);
      }
    }, variant: _touch);

    testWidgets('a double tap that brings a $field its focus back selects the '
        'word selected before, with its handles and the menu', (tester) async {
      await show(tester, field);
      await selectWideAndLeave(tester);
      await doubleTap(tester, _on(tester, 8));
      expectWordSelected(tester, _wide);
    }, variant: _touch);

    testWidgets("on iOS a tap by a word's first letter leaves a $field's caret "
        'before the word, one further on after it, and one at its end before '
        'the next', (tester) async {
      await show(tester, field);
      for (final (letter, part, caret) in [
        (0, 0.2, 0),
        (0, 0.8, 0),
        (1, 0.2, 0),
        (1, 0.8, 5),
        (4, 0.2, 5),
        (4, 0.8, 6),
        (5, 0.2, 6),
        (5, 0.8, 6),
        (6, 0.8, 6),
        (7, 0.2, 6),
        (7, 0.8, 10),
        (9, 0.8, 11),
        (15, 0.8, 16),
      ]) {
        for (final focused in [false, true]) {
          if (!focused) focus.unfocus();
          text.selection = const TextSelection.collapsed(offset: 13);
          await tester.pump(const Duration(seconds: 1));
          expect(focus.hasFocus, focused);
          await tester.tapAt(_on(tester, letter, part));
          await tester.pumpAndSettle();
          expect(
            text.selection.baseOffset,
            caret,
            reason: '$letter + $part, ${focused ? '' : 'not '}focused',
          );
        }
      }
    }, variant: _iOS);
  }

  testWidgets('on iOS a tap beside the end of a line leaves the caret on that '
      'line', (tester) async {
    const wrapped = 'one line of glass and one of more';
    for (final (lines, letter, caret) in [
      ('glass and more \nglass', 14, 15),
      ('glass and more\nglass', 13, 14),
      (wrapped, wrapped.indexOf('more') - 2, wrapped.indexOf('more') - 1),
    ]) {
      focus.unfocus();
      text.text = lines;
      await show(tester, 'text view');
      await tester.pump(const Duration(seconds: 1));
      final line = _on(tester, letter);
      expect(_on(tester, caret + 1).dy, greaterThan(line.dy));
      for (final focused in [false, true]) {
        expect(focus.hasFocus, focused);
        await tester.tapAt(line + const Offset(10, 0));
        await tester.pumpAndSettle();
        final at = text.selection.extent;
        expect(at.offset, inInclusiveRange(caret, caret + 1), reason: lines);
        final render = _text(tester).renderEditable;
        expect(
          render.localToGlobal(render.getLocalRectForCaret(at).center).dy,
          moreOrLessEquals(line.dy, epsilon: 2),
        );
        await tester.pump(const Duration(seconds: 1));
      }
    }
  }, variant: _iOS);

  testWidgets('on iOS a tap at the end of a misspelled word selects it', (
    tester,
  ) async {
    text.clear();
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: SizedBox(
            width: 500,
            child: GlassTextField(
              controller: text,
              focusNode: focus,
              spellCheckConfiguration: SpellCheckConfiguration(
                spellCheckService: _Misspells(),
                misspelledTextStyle: const TextStyle(),
                spellCheckSuggestionsToolbarBuilder: (_, _) => const SizedBox(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'Hello wide world');
    await tester.pumpAndSettle();
    await tester.tapAt(_on(tester, 9, 0.8));
    await tester.pumpAndSettle();
    expect(text.selection, _wide);
  }, variant: _iOS);

  testWidgets('on iOS a tap leaves the caret by a word of the other direction '
      'as by one of its own', (tester) async {
    text.text = '\u05e9\u05dc\u05d5\u05dd glass \u05e2\u05d5\u05dc\u05dd';
    for (final direction in TextDirection.values) {
      await show(tester, 'text field', textDirection: direction);
      for (final (letter, part, caret) in [
        (0, 0.8, 0),
        (2, 0.8, 4),
        (5, 0.8, 5),
        (7, 0.8, 10),
        (11, 0.8, 11),
        (13, 0.8, 15),
      ]) {
        for (final focused in [false, true]) {
          if (!focused) focus.unfocus();
          text.selection = const TextSelection.collapsed(offset: 8);
          await tester.pump(const Duration(seconds: 1));
          await tester.tapAt(_on(tester, letter, part));
          await tester.pumpAndSettle();
          expect(
            text.selection.baseOffset,
            caret,
            reason: '$direction, $letter + $part, focused: $focused',
          );
        }
      }
    }
  }, variant: _iOS);

  testWidgets('a tap around the text of a text field that brings its focus '
      'back leaves the caret at the place in the text nearest to it', (
    tester,
  ) async {
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        GlassTestApp(
          textDirection: direction,
          home: Center(
            child: SizedBox(
              width: 500,
              child: GlassTextField(
                key: ValueKey(direction),
                controller: text,
                focusNode: focus,
                prefix: const SizedBox.square(dimension: 24),
                style: const GlassTextFieldStyle(
                  borderStyle: GlassTextFieldBorderStyle.roundedRect,
                  padding: EdgeInsets.all(20),
                ),
              ),
            ),
          ),
        ),
      );
      final box = tester.getRect(find.byType(GlassTextField));
      final line = tester.getRect(find.byType(EditableText));
      for (final (at, caret) in [
        (Offset(_on(tester, 2, 0.8).dx, box.top + 4), ios ? 5 : 3),
        (Offset(_on(tester, 6, 0.2).dx, box.bottom - 4), 6),
        (Offset(_on(tester, 0).dx - 30, line.center.dy), 0),
        (Offset(box.right - 4, line.center.dy), 16),
      ]) {
        await selectWideAndLeave(tester);
        await tester.tapAt(at);
        await tester.pump();
        expect(focus.hasFocus, isTrue);
        expect(text.selection.isCollapsed, isTrue, reason: '$direction, $at');
        await tester.pumpAndSettle();
        expect(text.selection.baseOffset, caret, reason: '$direction, $at');
      }
    }
  }, variant: _touch);

  testWidgets('a tap around the lines of a text view that brings its focus '
      'back leaves the caret by the line it is beside, and on iOS under the '
      'last one at the end', (tester) async {
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    for (final (lines, padding) in [
      ('Hello wide world\nand more', 40.0),
      ('Hello wide world\nand more', 0.0),
      ('Hello wide world\n', 40.0),
    ]) {
      text.text = lines;
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: SizedBox(
              width: 500,
              height: 300,
              child: GlassTextView(
                key: ValueKey((lines, padding)),
                controller: text,
                focusNode: focus,
                style: GlassTextView.styleFrom(
                  padding: EdgeInsets.all(padding),
                ),
              ),
            ),
          ),
        ),
      );
      final box = tester.getRect(find.byType(GlassTextView));
      final first = _on(tester, 0);
      final render = _text(tester).renderEditable;
      final second = render.localToGlobal(
        render.getLocalRectForCaret(const TextPosition(offset: 17)).center,
      );
      final under = second.dy + (second.dy - first.dy);
      final end = lines.length;
      for (final (at, caret) in [
        if (padding > 0) ...[
          (Offset(box.left + 4, first.dy), 0),
          (Offset(box.left + 4, second.dy), 17),
          (Offset(_on(tester, 8, 0.8).dx, box.top + 4), ios ? 10 : 9),
        ],
        (Offset(box.right - 4, first.dy), 16),
        (Offset(second.dx, under), ios ? end : 17),
        (Offset(second.dx, box.bottom - 4), ios ? end : 17),
        (Offset(box.left + 4, box.bottom - 4), ios ? end : 17),
        (Offset(box.right - 4, box.bottom - 4), end),
      ]) {
        await selectWideAndLeave(tester);
        await tester.tapAt(at);
        await tester.pump();
        expect(focus.hasFocus, isTrue);
        final reason = '${lines.length} letters in $padding, $at';
        expect(text.selection.isCollapsed, isTrue, reason: reason);
        await tester.pumpAndSettle();
        expect(text.selection.baseOffset, caret, reason: reason);
        await tester.pump(const Duration(seconds: 1));
        if (!tester.getRect(find.byType(EditableText)).contains(at)) continue;
        text.selection = const TextSelection.collapsed(offset: 3);
        await tester.pump();
        await tester.tapAt(at);
        await tester.pumpAndSettle();
        expect(text.selection.baseOffset, caret, reason: 'focused, $reason');
      }
    }
  }, variant: _touch);

  for (final field in _fields.keys) {
    testWidgets('a click before the text of a $field that brings its focus '
        'back leaves the caret at its start', (tester) async {
      await show(tester, field);
      text.selection = _wide;
      await tester.tapAt(
        tester.getTopLeft(find.byType(EditableText)) + const Offset(-3, 8),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isTrue);
      expect(text.selection.isCollapsed, isTrue);
      expect(text.selection.baseOffset, 0);
    }, variant: const TargetPlatformVariant({.macOS, .windows, .iOS}));
  }

  testWidgets('a tap on the magnifier that brings a search field its focus '
      'back leaves the caret at the end of the text it is nearest to', (
    tester,
  ) async {
    await show(tester, 'search field');
    await selectWideAndLeave(tester);
    await tester.tapAt(tester.getCenter(find.byType(GlassSearchIcon)));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    expect(text.selection.isCollapsed, isTrue);
    expect(text.selection.baseOffset, 0);
  }, variant: _touch);

  testWidgets('a click that brings a search field its focus back leaves the '
      'caret at the character it is on', (tester) async {
    await show(tester, 'search field');
    await selectWideAndLeave(tester);
    await tester.tapAt(_on(tester, 13, 0.2), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    expect(text.selection.isCollapsed, isTrue);
    expect(text.selection.baseOffset, 13);
  }, variant: _touch);

  testWidgets('a tap that brings a search field its focus back leaves the '
      'caret under the finger in Hebrew', (tester) async {
    text.text = '\u05e9\u05dc\u05d5\u05dd \u05e2\u05d5\u05dc\u05dd';
    await show(tester, 'search field', textDirection: TextDirection.rtl);
    await doubleTap(tester, _on(tester, 6));
    expectWordSelected(
      tester,
      const TextSelection(baseOffset: 5, extentOffset: 9),
    );
    focus.unfocus();
    await tester.pumpAndSettle();
    await tester.tapAt(_on(tester, 2, 0.8));
    await tester.pumpAndSettle();
    expect(text.selection.isCollapsed, isTrue);
    expect(
      text.selection.baseOffset,
      defaultTargetPlatform == TargetPlatform.iOS ? 4 : 3,
    );
  }, variant: _touch);

  testWidgets('a search field that selects nothing keeps its caret as a tap '
      'brings it the focus', (tester) async {
    text.selection = const TextSelection.collapsed(offset: 8);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: SizedBox(
            width: 500,
            child: GlassSearchField(
              controller: text,
              focusNode: focus,
              enableInteractiveSelection: false,
            ),
          ),
        ),
      ),
    );
    await tester.tapAt(_on(tester, 1));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    expect(text.selection, const TextSelection.collapsed(offset: 8));
  }, variant: _touch);
}
