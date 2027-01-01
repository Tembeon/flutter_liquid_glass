import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/text_caret.dart';

final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);

Widget _app(Widget child, {MotionHapticRecorder? haptics}) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => Directionality(
    textDirection: TextDirection.ltr,
    child: GlassTestScope(
      child: MotionHapticScope(
        player: haptics ?? MotionHapticRecorder(),
        child: child!,
      ),
    ),
  ),
  home: Center(child: SizedBox(width: 300, child: child)),
);

final _lens = find.byWidgetPredicate(
  (widget) => widget is GlassSurface && widget.role == GlassRole.lens,
);

EditableTextState _text(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText));

int _offsetAt(WidgetTester tester, Offset global) =>
    _text(tester).renderEditable.getPositionForPoint(global).offset;

// Focuses the field with the caret under [at], and waits out the double tap.
Future<void> _caretAt(WidgetTester tester, Offset at) async {
  await tester.tapAt(at);
  await tester.pumpAndSettle();
  await tester.pump(const Duration(seconds: 1));
}

// Touches [at] and runs the frame the touch wakes the motion clock for, so
// later pumps count from the touch.
Future<TestGesture> _touch(WidgetTester tester, Offset at) async {
  final gesture = await tester.startGesture(at);
  await tester.pump();
  return gesture;
}

Future<TextEditingController> _field(
  WidgetTester tester, {
  MotionHapticRecorder? haptics,
  String text = 'Hello wide world',
}) async {
  final controller = TextEditingController(text: text);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    _app(GlassTextField(controller: controller), haptics: haptics),
  );
  return controller;
}

// What UIKit's keyboard tells of a finger that holds its space bar and moves.
Future<void> _spaceBar(WidgetTester tester, String state, Offset by) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.textInput.name,
      SystemChannels.textInput.codec.encodeMethodCall(
        MethodCall('TextInputClient.updateFloatingCursor', <Object?>[
          -1,
          'FloatingCursorDragState.$state',
          {'X': by.dx, 'Y': by.dy},
        ]),
      ),
      (_) {},
    );

void main() {
  testWidgets(
    'a press within 40 of the caret grabs it after 0.07 s without a haptic, '
    'and the caret keeps the finger offset from it',
    (tester) async {
      final haptics = MotionHapticRecorder();
      final controller = await _field(tester, haptics: haptics);
      final text = tester.getRect(find.byType(EditableText));
      await _caretAt(tester, text.centerLeft + const Offset(40, 0));
      final caret = caretRect(tester).center;
      final gesture = await _touch(tester, caret + const Offset(12, 0));
      await tester.pump(const Duration(milliseconds: 60));
      expect(_lens, findsNothing);
      await tester.pump(const Duration(milliseconds: 20));
      expect(_lens, findsOneWidget);
      expect(haptics.played, isEmpty);

      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      final aligned = _offsetAt(tester, caret + const Offset(30, 0));
      expect(controller.selection.baseOffset, aligned);
      expect(aligned, isNot(_offsetAt(tester, caret + const Offset(42, 0))));

      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(_text(tester).selectionOverlay?.toolbarIsVisible, isFalse);
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.selection.baseOffset, aligned);
      expect(controller.selection.isCollapsed, isTrue);
      expect(_text(tester).selectionOverlay?.toolbarIsVisible, isTrue);
      await tester.pumpAndSettle();
      expect(_lens, findsNothing);
    },
    variant: _ios,
  );

  testWidgets(
    'a still press by the caret, as short as a slow tap, leaves the caret '
    'where it was, shows the edit menu 0.2 s after the release and is no '
    'tap of the field',
    (tester) async {
      var taps = 0;
      final controller = TextEditingController(text: 'Hello wide world');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(GlassTextField(controller: controller, onTap: () => taps++)),
      );
      final text = tester.getRect(find.byType(EditableText));
      await _caretAt(tester, text.centerLeft + const Offset(40, 0));
      final caret = controller.selection;
      taps = 0;
      final gesture = await _touch(
        tester,
        caretRect(tester).center + const Offset(20, 0),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.up();
      await tester.pump();
      expect(controller.selection.baseOffset, caret.baseOffset);
      await tester.pump(const Duration(milliseconds: 150));
      expect(_text(tester).selectionOverlay?.toolbarIsVisible, isFalse);
      await tester.pump(const Duration(milliseconds: 100));
      expect(_text(tester).selectionOverlay?.toolbarIsVisible, isTrue);
      await tester.pumpAndSettle();
      expect(controller.selection.baseOffset, caret.baseOffset);
      expect(taps, 0);
    },
    variant: _ios,
  );

  testWidgets(
    'a press within 40 of the caret rect but not of its center waits 0.5 s, '
    'grabs the caret and plays a selection haptic',
    (tester) async {
      final haptics = MotionHapticRecorder();
      final controller = TextEditingController(
        text: 'First line\nSecond line\nThird line',
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          SizedBox(height: 160, child: GlassTextView(controller: controller)),
          haptics: haptics,
        ),
      );
      final text = tester.getRect(find.byType(EditableText));
      await _caretAt(tester, text.topLeft + const Offset(40, 55));
      final caret = caretRect(tester);
      final start = Offset(caret.center.dx + 30, caret.top - 20);
      expect((start - caret.center).distance, greaterThan(40));
      final gesture = await _touch(tester, start);
      await tester.pump(const Duration(milliseconds: 450));
      expect(_lens, findsNothing);
      await tester.pump(const Duration(milliseconds: 60));
      expect(_lens, findsOneWidget);
      expect(haptics.played, [MotionHaptic.selection]);
      await gesture.moveBy(const Offset(10, 0));
      await tester.pump();
      expect(
        controller.selection.baseOffset,
        _offsetAt(tester, caret.center + const Offset(10, 0)),
      );
      await gesture.up();
      await tester.pumpAndSettle();
    },
    variant: _ios,
  );

  testWidgets(
    'a press away from the caret waits 0.5 s, plays a selection haptic and '
    'takes the caret under the finger',
    (tester) async {
      final haptics = MotionHapticRecorder();
      final controller = await _field(tester, haptics: haptics);
      final text = tester.getRect(find.byType(EditableText));
      await _caretAt(tester, text.centerRight - const Offset(2, 0));
      final finger = text.centerLeft + const Offset(30, 0);
      final gesture = await _touch(tester, finger);
      await tester.pump(const Duration(milliseconds: 450));
      expect(_lens, findsNothing);
      expect(haptics.played, isEmpty);
      await tester.pump(const Duration(milliseconds: 60));
      expect(_lens, findsOneWidget);
      expect(haptics.played, [MotionHaptic.selection]);
      expect(controller.selection.baseOffset, _offsetAt(tester, finger));
      expect(controller.selection.isCollapsed, isTrue);

      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(
        controller.selection.baseOffset,
        _offsetAt(tester, finger + const Offset(40, 0)),
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_lens, findsNothing);
      expect(haptics.played, hasLength(1));
    },
    variant: _ios,
  );

  testWidgets(
    'an unfocused field takes a press after 0.5 s, focused and with the '
    'caret under the finger',
    (tester) async {
      final controller = await _field(tester);
      final text = tester.getRect(find.byType(EditableText));
      final finger = text.centerLeft + const Offset(30, 0);
      final gesture = await _touch(tester, finger);
      await tester.pump(const Duration(milliseconds: 450));
      expect(_lens, findsNothing);
      await tester.pump(const Duration(milliseconds: 60));
      expect(_lens, findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_text(tester).widget.focusNode.hasFocus, isTrue);
      expect(controller.selection.baseOffset, _offsetAt(tester, finger));
      expect(controller.selection.isCollapsed, isTrue);
    },
    variant: _ios,
  );

  for (final (travel, raises) in const [(7.0, true), (9.0, false)]) {
    testWidgets(
      'a finger that travels $travel before the delay '
      '${raises ? 'still raises' : 'raises no'} loupe',
      (tester) async {
        await _field(tester);
        final text = tester.getRect(find.byType(EditableText));
        await _caretAt(tester, text.centerRight - const Offset(2, 0));
        final gesture = await _touch(
          tester,
          text.centerLeft + const Offset(30, 0),
        );
        await tester.pump(const Duration(milliseconds: 200));
        await gesture.moveBy(Offset(travel, 0));
        await tester.pump(const Duration(milliseconds: 400));
        expect(_lens, raises ? findsOneWidget : findsNothing);
        await gesture.up();
        await tester.pumpAndSettle();
      },
      variant: _ios,
    );
  }

  testWidgets('the keyboard of a field that a press focuses comes up as the '
      'finger lifts, or the touch is taken', (tester) async {
    for (final taken in [false, true]) {
      await tester.pumpWidget(const SizedBox());
      await _field(tester);
      final text = tester.getRect(find.byType(EditableText));
      final finger = await _touch(
        tester,
        text.centerLeft + const Offset(100, 0),
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.testTextInput.isVisible, isFalse);
      }
      expect(_text(tester).widget.focusNode.hasFocus, isTrue);
      expect(_lens, findsOneWidget);
      await finger.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(tester.testTextInput.isVisible, isFalse);
      await (taken ? finger.cancel() : finger.up());
      await tester.pump();
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);
    }
  }, variant: _ios);

  testWidgets('a press on another field leaves the keyboard up', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [GlassTextField(), GlassTextField()],
        ),
      ),
    );
    await tester.tap(find.byType(GlassTextField).first);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();

    final finger = await _touch(
      tester,
      tester.getCenter(find.byType(EditableText).last),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.testTextInput.isVisible, isTrue);
    }
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText).last)
          .focusNode
          .hasFocus,
      isTrue,
    );
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
  }, variant: _ios);

  testWidgets(
    'the second tap of a double tap by the caret waits the long delay',
    (tester) async {
      await _field(tester);
      final text = tester.getRect(find.byType(EditableText));
      await _caretAt(tester, text.centerLeft + const Offset(40, 0));
      final caret = caretRect(tester).center;
      await tester.tapAt(caret);
      await tester.pump(const Duration(milliseconds: 100));
      final gesture = await _touch(tester, caret);
      await tester.pump(const Duration(milliseconds: 150));
      expect(_lens, findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
    },
    variant: _ios,
  );

  testWidgets(
    'the caret stays on its line until the finger is 39 below where it '
    'pressed, then follows 39 above it',
    (tester) async {
      final controller = TextEditingController(
        text: 'First line\nSecond line\nThird line\nFourth line',
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          SizedBox(height: 160, child: GlassTextView(controller: controller)),
        ),
      );
      final text = tester.getRect(find.byType(EditableText));
      await _caretAt(tester, text.topRight + const Offset(-2, 11));
      final finger = text.topLeft + const Offset(30, 11);
      final gesture = await _touch(tester, finger);
      await tester.pump(const Duration(milliseconds: 520));
      final firstLine = caretRect(tester);
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump();
      expect(caretRect(tester).center.dy, closeTo(firstLine.center.dy, 0.01));
      await gesture.moveBy(Offset(0, 9 + firstLine.height + 4));
      await tester.pump();
      expect(
        caretRect(tester).center.dy,
        greaterThan(firstLine.center.dy + firstLine.height / 2),
      );
      expect(
        controller.selection.baseOffset,
        _offsetAt(tester, finger + Offset(0, firstLine.height + 4)),
      );
      await gesture.up();
      await tester.pumpAndSettle();
    },
    variant: _ios,
  );

  testWidgets(
    'the real caret hides while the press moves it and is back once the '
    'floating cursor has glided onto it',
    (tester) async {
      await _field(tester);
      final text = tester.getRect(find.byType(EditableText));
      await _caretAt(tester, text.centerLeft + const Offset(40, 0));
      final shown = _text(tester).renderEditable.backgroundCursorColor;
      final gesture = await _touch(tester, caretRect(tester).center);
      await tester.pump(const Duration(milliseconds: 80));
      expect(_text(tester).renderEditable.backgroundCursorColor?.a, 0);
      await gesture.up();
      await tester.pump();
      expect(_text(tester).renderEditable.backgroundCursorColor?.a, 0);
      await tester.pump(const Duration(milliseconds: 200));
      expect(_text(tester).renderEditable.backgroundCursorColor, shown);
      await tester.pumpAndSettle();
    },
    variant: _ios,
  );

  testWidgets(
    'a press on a ranged selection raises no loupe',
    (tester) async {
      final controller = await _field(tester);
      final text = tester.getRect(find.byType(EditableText));
      await _caretAt(tester, text.centerLeft + const Offset(40, 0));
      controller.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 10,
      );
      await tester.pump();
      final gesture = await _touch(
        tester,
        text.centerLeft + const Offset(20, 0),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(_lens, findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
    },
    variant: _ios,
  );

  testWidgets(
    'a press the app gives a selection under lets its floating cursor go, and '
    'one on a field disabled under it ends with it',
    (tester) async {
      const word = TextSelection(baseOffset: 0, extentOffset: 5);
      final controller = await _field(tester);
      final text = tester.getRect(find.byType(EditableText));
      Future<TestGesture> pressed() async {
        controller.selection = const TextSelection.collapsed(offset: 0);
        await tester.pump();
        await _caretAt(tester, text.centerLeft + const Offset(40, 0));
        final gesture = await _touch(tester, caretRect(tester).center);
        await tester.pump(const Duration(milliseconds: 80));
        expect(_text(tester).renderEditable.floatingCursorOn, isTrue);
        controller.selection = word;
        await tester.pump();
        return gesture;
      }

      await (await pressed()).cancel();
      await tester.pumpAndSettle();
      expect(_text(tester).renderEditable.floatingCursorOn, isFalse);
      expect(controller.selection, word);

      final gesture = await pressed();
      await tester.pumpWidget(
        _app(GlassTextField(controller: controller, enabled: false)),
      );
      await tester.pumpAndSettle();
      expect(_text(tester).renderEditable.floatingCursorOn, isFalse);
      expect(_text(tester).widget.backgroundCursorColor.a, 1);
      await gesture.up();
      await tester.pumpAndSettle();
    },
    variant: _ios,
  );

  testWidgets(
    'a field that loses the focus under a press, or right after it, leaves it '
    'where it went, and the keyboard stays down',
    (tester) async {
      final controller = TextEditingController(text: 'Hello wide world');
      final focus = FocusNode();
      final other = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      addTearDown(other.dispose);
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GlassTextField(controller: controller, focusNode: focus),
              Focus(focusNode: other, child: const SizedBox(height: 40)),
            ],
          ),
        ),
      );
      final text = tester.getRect(find.byType(EditableText));
      for (final (lifts, takes) in [
        (true, other.requestFocus),
        (false, other.requestFocus),
        (true, focus.unfocus),
        (false, focus.unfocus),
      ]) {
        await _caretAt(tester, text.centerLeft + const Offset(40, 0));
        final finger = await _touch(tester, caretRect(tester).center);
        await tester.pump(const Duration(milliseconds: 200));
        final render = _text(tester).renderEditable;
        expect(render.floatingCursorOn, isTrue);
        if (lifts) await finger.up();
        takes();
        await tester.pump();
        expect(render.floatingCursorOn, isFalse);
        for (var i = 0; i < 50; i++) {
          await tester.pump(const Duration(milliseconds: 10));
          expect(focus.hasFocus, isFalse);
          expect(tester.testTextInput.isVisible, isFalse);
        }
        if (!lifts) await finger.up();
        await tester.pumpAndSettle();
        expect(focus.hasFocus, isFalse);
        expect(_text(tester).widget.backgroundCursorColor.a, 1);
      }
    },
    variant: _ios,
  );

  testWidgets(
    'the cursor a hold on the space bar moves goes with the focus of its field '
    'and with its input',
    (tester) async {
      final controller = TextEditingController(text: 'Hello wide world');
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      Widget app({bool enabled = true, bool readOnly = false}) => _app(
        GlassTextField(
          controller: controller,
          focusNode: focus,
          enabled: enabled,
          readOnly: readOnly,
        ),
      );
      for (final ends in <Future<void> Function()>[
        () async => focus.unfocus(),
        () => tester.pumpWidget(app(enabled: false)),
        () => tester.pumpWidget(app(readOnly: true)),
      ]) {
        await tester.pumpWidget(app());
        final text = tester.getRect(find.byType(EditableText));
        await _caretAt(tester, text.centerLeft + const Offset(40, 0));
        final caret = _text(tester).textEditingValue.selection;
        await _spaceBar(tester, 'start', Offset.zero);
        await _spaceBar(tester, 'update', const Offset(60, 0));
        await tester.pump();
        final render = _text(tester).renderEditable;
        expect(render.floatingCursorOn, isTrue);

        await ends();
        await tester.pump();
        expect(render.floatingCursorOn, isFalse);
        await tester.pump(const Duration(seconds: 1));
        expect(render.floatingCursorOn, isFalse);
        expect(_text(tester).textEditingValue.selection, caret);
        expect(tester.testTextInput.isVisible, isFalse);
      }
    },
    variant: _ios,
  );

  testWidgets(
    'a hold on the space bar moves the caret of a field no finger selects in, '
    'and goes on as the field is built anew',
    (tester) async {
      final controller = TextEditingController(text: 'Hello wide world');
      addTearDown(controller.dispose);
      Future<void> pumpField() => tester.pumpWidget(
        _app(
          GlassTextField(
            controller: controller,
            enableInteractiveSelection: false,
          ),
        ),
      );
      await pumpField();
      final text = tester.getRect(find.byType(EditableText));
      await _caretAt(tester, text.centerLeft + const Offset(40, 0));
      controller.selection = const TextSelection.collapsed(offset: 2);
      await tester.pump();
      await _spaceBar(tester, 'start', Offset.zero);
      await _spaceBar(tester, 'update', const Offset(30, 0));
      await pumpField();
      expect(_text(tester).renderEditable.floatingCursorOn, isTrue);
      await _spaceBar(tester, 'update', const Offset(60, 0));
      await tester.pump();
      await _spaceBar(tester, 'end', Offset.zero);
      await tester.pumpAndSettle();
      expect(controller.selection.extentOffset, greaterThan(2));
    },
    variant: _ios,
  );

  testWidgets(
    'what is typed or moved right after a press keeps its caret, and no edit '
    'menu comes over it',
    (tester) async {
      final controller = await _field(tester);
      final text = tester.getRect(find.byType(EditableText));
      Future<void> press() async {
        await _caretAt(tester, text.centerLeft + const Offset(40, 0));
        final finger = await _touch(tester, caretRect(tester).center);
        await tester.pump(const Duration(milliseconds: 200));
        await finger.up();
        await tester.pump(const Duration(milliseconds: 50));
      }

      Future<void> settle(TextSelection caret) async {
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 10));
          expect(controller.selection.baseOffset, caret.baseOffset);
          expect(_text(tester).selectionOverlay?.toolbarIsVisible, isFalse);
        }
        expect(_text(tester).renderEditable.floatingCursorOn, isFalse);
        expect(_text(tester).widget.backgroundCursorColor.a, 1);
      }

      await press();
      tester.testTextInput.enterText('Hello wide world!');
      await settle(const TextSelection.collapsed(offset: 17));

      await press();
      final from = controller.selection.baseOffset;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await settle(TextSelection.collapsed(offset: from + 1));
    },
    variant: _ios,
  );

  testWidgets(
    'a still press on the caret closes the edit menu that is up, however short '
    'it is, and the next opens it',
    (tester) async {
      await _field(tester);
      final text = tester.getRect(find.byType(EditableText));
      await _caretAt(tester, text.centerLeft + const Offset(40, 0));
      for (final (held, up) in [
        (100, true),
        (100, false),
        (30, true),
        (100, false),
        (30, true),
        (30, false),
      ]) {
        final finger = await _touch(tester, caretRect(tester).center);
        await tester.pump(Duration(milliseconds: held));
        await finger.up();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(_text(tester).selectionOverlay?.toolbarIsVisible, up);
      }
    },
    variant: _ios,
  );

  testWidgets(
    "a hold on a Mac's field moves the caret under a floating cursor, which "
    'goes as the finger lifts, the touch is taken or the field loses the '
    'focus or is disabled',
    (tester) async {
      final controller = TextEditingController(text: 'Hello wide world');
      addTearDown(controller.dispose);
      Widget app({bool enabled = true}) =>
          _app(GlassTextField(controller: controller, enabled: enabled));
      for (final end in <Future<void> Function(TestGesture)>[
        (finger) => finger.up(),
        (finger) => finger.cancel(),
        (finger) async {
          FocusManager.instance.primaryFocus!.unfocus();
          await tester.pump();
          await finger.moveBy(const Offset(20, 0));
          await tester.pump(const Duration(milliseconds: 500));
          await finger.up();
        },
        (finger) async {
          await tester.pumpWidget(app(enabled: false));
          await tester.pump(const Duration(milliseconds: 500));
          await finger.cancel();
        },
      ]) {
        await tester.pumpWidget(app());
        final text = tester.getRect(find.byType(EditableText));
        await _caretAt(tester, text.centerLeft + const Offset(40, 0));
        final finger = await _touch(tester, text.centerLeft);
        await tester.pump(const Duration(milliseconds: 600));
        final render = _text(tester).renderEditable;
        expect(render.floatingCursorOn, isTrue);
        await end(finger);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(render.floatingCursorOn, isFalse);
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
