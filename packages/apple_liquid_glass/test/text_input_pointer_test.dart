import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => GlassTestApp(
  home: Center(child: SizedBox(width: 300, child: child)),
);

// Either field with a clear button, over the same input.
final _fields = <String, Widget Function(_Input input, {MouseCursor? cursor})>{
  'text field': (input, {cursor}) => GlassTextField(
    controller: input.controller,
    focusNode: input.focus,
    mouseCursor: cursor,
    clearButtonMode: GlassClearButtonMode.always,
    style: const GlassTextFieldStyle(
      borderStyle: GlassTextFieldBorderStyle.roundedRect,
    ),
  ),
  'search field': (input, {cursor}) => GlassSearchField(
    controller: input.controller,
    focusNode: input.focus,
    mouseCursor: cursor,
  ),
};

class _Input() {
  final controller = TextEditingController(text: 'glass');
  final focus = FocusNode();

  void dispose() {
    controller.dispose();
    focus.dispose();
  }
}

// A point of the field above and before its text.
Offset _inset(WidgetTester tester) =>
    tester.getTopLeft(find.byType(EditableText)) - const Offset(4, 4);

void main() {
  for (final MapEntry(key: name, value: field) in _fields.entries) {
    testWidgets(
      'a click on the inset of a focused $name or on its clear button leaves '
      'it focused, and one elsewhere does not',
      (tester) async {
        final input = _Input();
        addTearDown(input.dispose);
        await tester.pumpWidget(_app(field(input)));
        Future<void> click(Offset at) async {
          await tester.tapAt(at, kind: PointerDeviceKind.mouse);
          await tester.pump(const Duration(milliseconds: 500));
        }

        await click(tester.getCenter(find.byType(EditableText)));
        expect(input.focus.hasFocus, isTrue);
        await click(_inset(tester));
        expect(input.focus.hasFocus, isTrue);
        await click(tester.getCenter(find.byType(GlassClearButton)));
        expect((input.controller.text, input.focus.hasFocus), ('', true));
        await click(const Offset(10, 10));
        expect(input.focus.hasFocus, isFalse);
      },
      variant: TargetPlatformVariant.desktop(),
    );

    testWidgets(
      'a tap on the inset of a focused $name shows the keyboard the user put '
      'away, as one on its text does',
      (tester) async {
        final input = _Input();
        addTearDown(input.dispose);
        await tester.pumpWidget(_app(field(input)));
        for (final at in [
          tester.getCenter(find.byType(EditableText)),
          _inset(tester),
        ]) {
          input.focus.requestFocus();
          await tester.pump();
          tester.testTextInput.hide();
          await tester.tapAt(at);
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.testTextInput.isVisible, isTrue, reason: '$at');
        }
      },
      variant: TargetPlatformVariant.mobile(),
    );

    testWidgets('a mouse over the text of a $name shows the cursor the field '
        'is given', (tester) async {
      final input = _Input();
      addTearDown(input.dispose);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      for (final (given, shown) in [
        (null, SystemMouseCursors.text),
        (SystemMouseCursors.click, SystemMouseCursors.click),
      ]) {
        await tester.pumpWidget(_app(field(input, cursor: given)));
        await mouse.moveTo(tester.getCenter(find.byType(EditableText)));
        await tester.pump();
        expect(
          RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
          shown,
        );
      }
    });
  }
}
