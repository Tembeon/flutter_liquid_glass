import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/text_caret.dart';

final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);
const _touch = TargetPlatformVariant({.iOS, .android});

final _lens = find.byWidgetPredicate(
  (widget) => widget is GlassSurface && widget.role == GlassRole.lens,
);

final _handles = find.descendant(
  of: find.byWidgetPredicate(
    (widget) => '${widget.runtimeType}' == '_SelectionHandleOverlay',
  ),
  matching: find.byType(RawGestureDetector),
);

Offset _loupe(WidgetTester tester) =>
    tester.widget<GlassSurface>(_lens).frame!.value.rect!.center;

int _line(TextEditingController text) =>
    '\n'.allMatches(text.text.substring(0, text.selection.extentOffset)).length;

/// A field in a list that [scroll] moves.
class const _Page({
  required final TextEditingController text,
  final ScrollController? scroll,
  final bool view = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassTestApp(
    home: ListView(
      controller: scroll,
      children: [
        const SizedBox(height: 400),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SizedBox(
            width: 360,
            height: view ? 300 : null,
            child: view
                ? GlassTextView(controller: text)
                : GlassTextField(controller: text),
          ),
        ),
        const SizedBox(height: 4000),
      ],
    ),
  );
}

void main() {
  late TextEditingController text;
  late ScrollController scroll;

  setUp(() {
    text = TextEditingController(text: 'Hello wide world of glass');
    scroll = ScrollController();
  });
  tearDown(() {
    text.dispose();
    scroll.dispose();
  });

  Offset at(WidgetTester tester, int offset) {
    final render = tester
        .state<EditableTextState>(find.byType(EditableText))
        .renderEditable;
    return render.localToGlobal(
      render.getLocalRectForCaret(TextPosition(offset: offset)).center,
    );
  }

  Future<TestGesture> pressed(WidgetTester tester, int offset) async {
    final finger = await tester.startGesture(at(tester, offset));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(seconds: 1));
    return finger;
  }

  Future<void> selectWord(WidgetTester tester, int offset) async {
    for (var i = 0; i < 2; i++) {
      await tester.tapAt(at(tester, offset));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(_handles, findsNWidgets(2));
  }

  Future<void> scrollBy(WidgetTester tester, double by) async {
    for (var i = 0; i < 10; i++) {
      scroll.jumpTo(scroll.offset + by / 10);
      await tester.pump(glassPumpStep);
      expect(
        _loupe(tester).dy,
        closeTo(caretRect(tester).center.dy - 75, 1),
        reason: 'frame $i',
      );
    }
  }

  testWidgets('the loupe stands over the caret of a field that scrolls under '
      'the finger, in each frame, and the finger drags on from there', (
    tester,
  ) async {
    await tester.pumpWidget(_Page(text: text, scroll: scroll));
    final finger = await pressed(tester, 8);
    await scrollBy(tester, 120);
    final caret = text.selection;

    await finger.moveBy(const Offset(1, 3));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(text.selection, caret);
    expect(_lens, findsOneWidget);
    expect(_loupe(tester).dy, closeTo(caretRect(tester).center.dy - 75, 0.5));

    await finger.moveBy(const Offset(0, 35));
    await tester.pumpAndSettle();
    expect(_lens, findsNothing);
    await finger.up();
    await tester.pumpAndSettle();
  }, variant: _ios);

  testWidgets('the loupe of a dragged handle goes with its field', (
    tester,
  ) async {
    await tester.pumpWidget(_Page(text: text, scroll: scroll));
    await selectWord(tester, 8);
    final finger = await tester.startGesture(tester.getCenter(_handles.last));
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(const Offset(6, 0));
      await tester.pump(glassPumpStep);
    }
    await tester.pump(const Duration(seconds: 1));
    await scrollBy(tester, 120);
    await finger.up();
    await tester.pumpAndSettle();
    expect(_lens, findsNothing);
  }, variant: _touch);

  testWidgets('a caret pressed in a text view stays on its line as the view '
      'moves under the finger, and leaves it as the finger does', (
    tester,
  ) async {
    text.text = [for (var i = 0; i < 9; i++) 'line $i'].join('\n');
    await tester.pumpWidget(_Page(text: text, scroll: scroll, view: true));
    final finger = await pressed(tester, 17);
    expect(_line(text), 2);
    await scrollBy(tester, 90);

    await finger.moveBy(const Offset(4, 4));
    await tester.pump();
    expect(_line(text), 2);
    await finger.moveBy(const Offset(0, -7));
    await tester.pump();
    expect(_line(text), 2);
    final line = caretRect(tester).height;
    await finger.moveBy(Offset(0, 40 + line));
    await tester.pump();
    expect(_line(text), 3);
    await finger.up();
    await tester.pumpAndSettle();
  }, variant: _ios);

  testWidgets('the loupe goes to where the caret is once its text is laid out '
      'anew under a finger at rest', (tester) async {
    Widget page(TextAlign align) => GlassTestApp(
      home: Center(
        child: SizedBox(
          width: 360,
          child: GlassTextField(controller: text, textAlign: align),
        ),
      ),
    );
    text.text = 'Hello wide';
    await tester.pumpWidget(page(TextAlign.start));
    final finger = await pressed(tester, 8);
    final was = caretRect(tester).center;
    final off = _loupe(tester).dx - was.dx;

    await tester.pumpWidget(page(TextAlign.center));
    await tester.pump(const Duration(seconds: 1));
    expect(caretRect(tester).center.dx, greaterThan(was.dx + 40));
    expect(_loupe(tester).dx, closeTo(caretRect(tester).center.dx + off, 0.5));
    await finger.up();
    await tester.pumpAndSettle();
  }, variant: _ios);

  testWidgets('the loupe stays over the caret of a field that shrinks into a '
      'corner under the finger, as one on a sheet between its heights', (
    tester,
  ) async {
    Widget page(double scale) => GlassTestApp(
      home: Center(
        child: Transform.scale(
          scale: scale,
          alignment: Alignment.bottomRight,
          child: SizedBox(width: 360, child: GlassTextField(controller: text)),
        ),
      ),
    );
    await tester.pumpWidget(page(1));
    final finger = await pressed(tester, 8);
    final was = caretRect(tester).center;
    final off = _loupe(tester) - was;
    for (var i = 1; i <= 10; i++) {
      await tester.pumpWidget(page(1 - i / 50), duration: glassPumpStep);
      final now = _loupe(tester) - caretRect(tester).center;
      expect((now - off).distance, lessThan(0.5), reason: 'frame $i');
    }
    expect((caretRect(tester).center - was).distance, greaterThan(20));
    await finger.up();
    await tester.pumpAndSettle();
  }, variant: _ios);

  testWidgets('the loupe of a handle dragged past the other one closes into '
      'the end that was dragged', (tester) async {
    await tester.pumpWidget(_Page(text: text));
    await selectWord(tester, 8);
    final fixed = text.selection.end;
    final finger = await tester.startGesture(tester.getCenter(_handles.first));
    for (var i = 0; i < 24; i++) {
      await finger.moveBy(const Offset(6, 0));
      await tester.pump(glassPumpStep);
    }
    await tester.pump(const Duration(seconds: 1));
    expect(text.selection.baseOffset, fixed);
    expect(text.selection.extentOffset, greaterThan(fixed + 2));
    await finger.up();
    late Offset last;
    for (var i = 0; _lens.evaluate().isNotEmpty; i++) {
      expect(i, lessThan(60));
      last = _loupe(tester);
      await tester.pump(glassPumpStep);
    }
    expect((last - caretRect(tester).center).distance, lessThan(4));
    await tester.pumpAndSettle();
  }, variant: _ios);

  testWidgets('no loupe stays behind a field that a list scrolls away', (
    tester,
  ) async {
    await tester.pumpWidget(_Page(text: text, scroll: scroll));
    final finger = await pressed(tester, 8);
    scroll.jumpTo(3000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(_lens, findsNothing);
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }, variant: _touch);
}
