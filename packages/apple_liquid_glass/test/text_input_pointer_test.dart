import 'dart:math';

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
final _fields =
    <
      String,
      Widget Function(_Input input, {MouseCursor? cursor, bool enabled})
    >{
      'text field': (input, {cursor, enabled = true}) => GlassTextField(
        controller: input.controller,
        focusNode: input.focus,
        mouseCursor: cursor,
        enabled: enabled,
        clearButtonMode: GlassClearButtonMode.always,
        style: const GlassTextFieldStyle(
          borderStyle: GlassTextFieldBorderStyle.roundedRect,
        ),
      ),
      'search field': (input, {cursor, enabled = true}) => GlassSearchField(
        controller: input.controller,
        focusNode: input.focus,
        mouseCursor: cursor,
        enabled: enabled,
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
      'whatever two fingers do on a $name, nothing throws and a tap then '
      'places the caret in it',
      (tester) async {
        for (var seed = 0; seed < 120; seed++) {
          final random = Random(seed);
          final input = _Input();
          await tester.pumpWidget(_app(field(input)));
          final box = tester.getRect(find.byType(EditableText)).inflate(12);
          Offset at() =>
              box.topLeft +
              Offset(
                random.nextDouble() * box.width,
                random.nextDouble() * box.height,
              );
          final fingers = <TestGesture>[];
          final log = <String>[];
          for (var step = 0; step < 16; step++) {
            final finger = fingers.isEmpty
                ? null
                : fingers[random.nextInt(fingers.length)];
            switch (random.nextInt(6)) {
              case 0 || 1 when fingers.length < 2:
                fingers.add(await tester.startGesture(at()));
                log.add('down');
              case 2 when finger != null:
                fingers.remove(finger);
                final cancels = random.nextInt(4) == 0;
                await (cancels ? finger.cancel() : finger.up());
                log.add(cancels ? 'cancel' : 'up');
              case 3 when finger != null:
                await finger.moveBy(
                  Offset(
                    random.nextDouble() * 60 - 30,
                    random.nextDouble() * 20 - 10,
                  ),
                );
                log.add('move');
              default:
                final wait = random.nextBool() ? 16 : 600;
                await tester.pump(Duration(milliseconds: wait));
                log.add('$wait ms');
            }
            expect(tester.takeException(), isNull, reason: 'seed $seed: $log');
          }
          for (final finger in fingers) {
            await finger.up();
          }
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull, reason: 'seed $seed: $log');
          await tester.tapAt(tester.getCenter(find.byType(EditableText)));
          await tester.pump(const Duration(seconds: 1));
          expect(input.focus.hasFocus, isTrue, reason: 'seed $seed: $log');
          expect(input.controller.selection.isValid, isTrue);
          await tester.pumpWidget(const SizedBox());
          input.dispose();
        }
      },
      variant: TargetPlatformVariant.mobile(),
    );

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

    testWidgets(
      "a mouse's first press on the text of a $name places the caret, drags a "
      'selection over it, and with its other button selects the word',
      (tester) async {
        Future<_Input> press(int buttons, Offset by) async {
          final input = _Input();
          addTearDown(input.dispose);
          await tester.pumpWidget(
            _app(KeyedSubtree(key: UniqueKey(), child: field(input))),
          );
          final text = tester
              .state<EditableTextState>(find.byType(EditableText))
              .renderEditable;
          final first = text.getLocalRectForCaret(
            const TextPosition(offset: 1),
          );
          final mouse = await tester.startGesture(
            text.localToGlobal(first.center),
            kind: PointerDeviceKind.mouse,
            buttons: buttons,
          );
          await tester.pump(const Duration(milliseconds: 20));
          await mouse.moveBy(by / 2);
          await tester.pump(const Duration(milliseconds: 20));
          await mouse.moveBy(by / 2);
          await tester.pump(const Duration(milliseconds: 20));
          await mouse.up();
          await mouse.removePointer();
          await tester.pump(const Duration(milliseconds: 500));
          expect(input.focus.hasFocus, isTrue);
          return input;
        }

        final clicked = await press(kPrimaryButton, Offset.zero);
        expect(clicked.controller.selection.isCollapsed, isTrue);
        expect(clicked.controller.selection.baseOffset, 1);
        final dragged = await press(kPrimaryButton, const Offset(300, 0));
        expect(
          dragged.controller.selection,
          const TextSelection(baseOffset: 1, extentOffset: 5),
        );
        final menu = await press(kSecondaryButton, Offset.zero);
        expect(
          menu.controller.selection,
          const TextSelection(baseOffset: 0, extentOffset: 5),
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );

    testWidgets(
      "an assistive technology's focus on a $name focuses its text, and a "
      'disabled one takes none',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final input = _Input();
        addTearDown(input.dispose);
        final text = find.semantics.byFlag(SemanticsFlag.isTextField);
        await tester.pumpWidget(_app(field(input)));
        tester.semantics.performAction(text, SemanticsAction.focus);
        await tester.pump();
        expect(input.focus.hasFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
        await tester.pumpWidget(_app(field(input, enabled: false)));
        await tester.pump();
        expect(input.focus.hasFocus, isFalse);
        expect(
          text.evaluate().single.getSemanticsData().hasAction(
            SemanticsAction.focus,
          ),
          isFalse,
        );
        semantics.dispose();
      },
      variant: TargetPlatformVariant.mobile(),
    );
  }
}
