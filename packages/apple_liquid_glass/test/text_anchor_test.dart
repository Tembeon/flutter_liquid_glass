import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A page to write on.
class const _Note({
  required final String text,
  final bool scrollsItself = false,
}) extends StatefulWidget {
  @override
  State<_Note> createState() => _NoteState();
}

class _NoteState() extends State<_Note> {
  late final text = TextEditingController(text: widget.text);
  final focus = FocusNode();
  final picked = <String>[];
  PresentationRoute<void>? names;

  void complete(TextRange? range, {bool isDismissible = false}) =>
      showPresentation(
        context,
        names = glassPopoverRoute<void>(
          context: context,
          anchor: GlassAnchor.text(focus, range: range),
          adaptation: GlassPopoverAdaptation.none,
          permittedArrowDirections: {GlassPopoverArrowDirection.up},
          modal: false,
          takesFocus: false,
          isDismissible: isDismissible,
          builder: (context) => SizedBox(
            width: 200,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final name in ['Mira', 'Milo'])
                  GlassListRow(
                    title: Text(name),
                    onPressed: () => picked.add(name),
                  ),
              ],
            ),
          ),
        ),
      ).ignore();

  @override
  void dispose() {
    text.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    resizeToAvoidBottomInset: false,
    navigationBar: const GlassNavigationBar(title: Text('Note')),
    child: widget.scrollsItself
        ? SafeArea(
            child: GlassTextView(controller: text, focusNode: focus),
          )
        : GlassKeyboardBar(
            bar: const SizedBox(height: 44, child: Text('Bold')),
            child: ListView(
              children: [
                GlassTextField(
                  controller: text,
                  focusNode: focus,
                  maxLines: null,
                ),
              ],
            ),
          ),
  );
}

Future<_NoteState> _open(
  WidgetTester tester,
  String text, {
  bool scrollsItself = false,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(
    GlassTestApp(
      home: _Note(text: text, scrollsItself: scrollsItself),
    ),
  );
  await tester.settleMotion();
  return tester.state<_NoteState>(find.byType(_Note));
}

RenderEditable _render(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText)).renderEditable;

Rect _boxOf(WidgetTester tester, TextRange range) {
  final render = _render(tester);
  final box = render
      .getBoxesForSelection(
        TextSelection(baseOffset: range.start, extentOffset: range.end),
      )
      .first;
  return MatrixUtils.transformRect(render.getTransformTo(null), box.toRect());
}

void _type(WidgetTester tester, String text) {
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    ),
  );
}

void main() {
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  testWidgets(
    'a popover at a mention opens under it, and the user types on '
    'with the keyboard up',
    variant: ios,
    (tester) async {
      final note = await _open(tester, 'Ask @');
      await tester.tap(find.byType(GlassTextField));
      await tester.pump();
      note.text.selection = const TextSelection.collapsed(offset: 5);
      await tester.settleMotion();
      const mention = TextRange(start: 4, end: 5);
      note.complete(mention);
      await tester.settleMotion();
      expect(note.focus.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      final word = _boxOf(tester, mention);
      final row = tester.getRect(find.text('Mira'));
      expect(row.top, greaterThan(word.bottom));

      _type(tester, 'Ask @mi');
      await tester.settleMotion();
      expect(note.text.text, 'Ask @mi');
      expect(tester.getRect(find.text('Mira')), row, reason: 'it stands still');

      await tester.tap(find.text('Mira'));
      await tester.settleMotion();
      expect(note.picked, ['Mira']);
      expect(note.focus.hasFocus, isTrue);

      note.names!.dismiss(DismissTrigger.programmatic);
      await tester.settleMotion();
      expect(find.text('Mira'), findsNothing);
      expect(note.focus.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    },
  );

  testWidgets('the page keeps its accent', (
    tester,
  ) async {
    final note = await _open(tester, 'Ask @');
    note.focus.requestFocus();
    await tester.settleMotion();
    Color accent() =>
        GlassTheme.tintOf(tester.element(find.byType(GlassTextField)));
    final before = accent();
    note.complete(const TextRange(start: 4, end: 5));
    await tester.settleMotion();
    expect(find.text('Mira'), findsOneWidget);
    expect(accent(), before);
  });

  testWidgets('a click in it leaves the text its focus on a desktop', (
    tester,
  ) async {
    final note = await _open(tester, 'Ask @');
    note.focus.requestFocus();
    await tester.pump();
    note.complete(const TextRange(start: 4, end: 5));
    await tester.settleMotion();
    await tester.tap(find.text('Milo'), kind: PointerDeviceKind.mouse);
    await tester.settleMotion();
    expect(note.picked, ['Milo']);
    expect(note.focus.hasFocus, isTrue);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('with no range it follows the caret', variant: ios, (
    tester,
  ) async {
    final note = await _open(tester, 'Ask');
    note.focus.requestFocus();
    await tester.pump();
    note.text.selection = const TextSelection.collapsed(offset: 3);
    final anchor = GlassAnchor.text(note.focus);
    await tester.pump();
    final before = anchor.locate()!;
    _type(tester, 'Ask\nthem');
    await tester.settleMotion();
    final after = anchor.locate()!;
    expect(after.top, closeTo(before.bottom, 6));
    final render = _render(tester);
    expect(
      after,
      MatrixUtils.transformRect(
        render.getTransformTo(null),
        render.getLocalRectForCaret(const TextPosition(offset: 8)),
      ),
    );
  });

  testWidgets(
    'a range over lines is its first, one past the text the end, and '
    'a field that is gone is nowhere',
    variant: ios,
    (tester) async {
      final note = await _open(tester, 'one\ntwo\nthree');
      const first = TextRange(start: 0, end: 3);
      final field = note.focus;
      expect(
        GlassAnchor.text(
          field,
          range: const TextRange(start: 0, end: 13),
        ).locate()!.height,
        _boxOf(tester, first).height,
      );
      expect(
        GlassAnchor.text(
          field,
          range: const TextRange(start: 40, end: 44),
        ).locate()!.top,
        closeTo(_boxOf(tester, const TextRange(start: 8, end: 13)).top, 6),
      );
      expect(
        GlassAnchor.text(field).locate(),
        isNull,
        reason: 'a text not touched yet has no caret',
      );
      await tester.pumpWidget(const SizedBox());
      expect(GlassAnchor.text(field, range: first).locate(), isNull);
    },
  );

  final long = [for (var i = 0; i < 400; i++) 'Line $i of the note'].join('\n');
  for (final scrollsItself in [false, true]) {
    testWidgets(
      'a match far down scrolls clear of the bars, and back up, '
      '${scrollsItself ? 'in the text' : 'in the page'}',
      variant: ios,
      (
        tester,
      ) async {
        final note = await _open(tester, long, scrollsItself: scrollsItself);
        TextRange match(int line) {
          final words = 'Line $line of';
          final at = long.indexOf(words);
          return TextRange(start: at, end: at + words.length);
        }

        final top = tester.getRect(find.byType(GlassNavigationBar)).bottom;
        final bottom = scrollsItself
            ? 874.0 - 34
            : tester.getRect(find.text('Bold')).top;
        for (final line in [300, 12, 399, 0]) {
          revealGlassText(note.focus, match(line));
          await tester.settleMotion();
          final box = _boxOf(tester, match(line));
          expect(box.top, greaterThanOrEqualTo(top), reason: 'line $line');
          expect(box.bottom, lessThanOrEqualTo(bottom), reason: 'line $line');
        }
        expect(note.focus.hasFocus, isFalse);
        expect(note.text.selection.isValid, isFalse);
      },
    );
  }

  testWidgets('what is in view stays', variant: ios, (tester) async {
    final note = await _open(tester, long);
    final before = _boxOf(tester, const TextRange(start: 0, end: 4));
    final at = long.indexOf('Line 10 ');
    revealGlassText(note.focus, TextRange(start: at, end: at + 4));
    await tester.settleMotion();
    expect(_boxOf(tester, const TextRange(start: 0, end: 4)), before);
  });
}
