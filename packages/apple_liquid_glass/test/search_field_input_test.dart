import 'dart:ui' show Tristate;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'presentations/support.dart' show focusedLabel;
import 'support/tap_extension.dart';

Widget _app(Widget child) => GlassTestApp(
  home: Center(child: SizedBox(width: 340, child: child)),
);

void main() {
  testWidgets('the clear button reads as enabled, and a tap at the edge '
      'of its target clears', (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = TextEditingController(text: 'glass');
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(GlassSearchField(controller: controller)));
    final clear = find.bySemanticsLabel('Clear text');
    expect(
      tester.getSemantics(clear).getSemanticsData().flagsCollection.isEnabled,
      Tristate.isTrue,
    );
    await expectTapExtension(
      tester,
      clear,
      () => controller.text.isEmpty ? 1 : 0,
      beyond: false,
    );
    semantics.dispose();
  });

  testWidgets('Space and Enter on the clear button report the cleared '
      'text', (tester) async {
    for (final key in [LogicalKeyboardKey.space, LogicalKeyboardKey.enter]) {
      final controller = TextEditingController(text: 'glass');
      addTearDown(controller.dispose);
      final changes = <String>[];
      await tester.pumpWidget(
        _app(
          GlassSearchField(
            key: ValueKey(key),
            controller: controller,
            onChanged: changes.add,
          ),
        ),
      );
      String? reached;
      for (var i = 0; i < 4 && reached != 'Clear text'; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        reached = focusedLabel(tester);
      }
      await tester.sendKeyEvent(key);
      await tester.settleMotion();
      expect(controller.text, isEmpty, reason: '$key');
      expect(changes, [''], reason: '$key');
    }
  });

  testWidgets('the app passes the states the field writes to', (
    tester,
  ) async {
    final states = WidgetStatesController();
    addTearDown(states.dispose);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      _app(GlassSearchField(statesController: states, focusNode: focus)),
    );
    expect(states.value, isNot(contains(WidgetState.focused)));
    focus.requestFocus();
    await tester.pump();
    expect(states.value, contains(WidgetState.focused));
    await tester.pumpWidget(
      _app(
        GlassSearchField(
          statesController: states,
          focusNode: focus,
          enabled: false,
        ),
      ),
    );
    expect(states.value, contains(WidgetState.disabled));
  });

  testWidgets('the keyboard, read only and the taps reach the editable text '
      'as a text field passes them', (tester) async {
    final controller = TextEditingController(text: 'glass');
    addTearDown(controller.dispose);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var taps = 0;
    var cleared = 0;
    await tester.pumpWidget(
      _app(
        GlassSearchField(
          controller: controller,
          keyboardType: TextInputType.url,
          readOnly: true,
          maxLength: 8,
          textCapitalization: TextCapitalization.none,
          keyboardAppearance: Brightness.dark,
          scrollController: scroll,
          onTap: () => taps++,
          onChanged: (_) => cleared++,
        ),
      ),
    );
    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(editable.keyboardType, TextInputType.url);
    expect(editable.readOnly, isTrue);
    expect(editable.textCapitalization, TextCapitalization.none);
    expect(editable.keyboardAppearance, Brightness.dark);
    expect(editable.scrollController, same(scroll));
    expect(
      editable.inputFormatters!.whereType<LengthLimitingTextInputFormatter>(),
      [isA<LengthLimitingTextInputFormatter>()],
    );
    expect(editable.autocorrect, isFalse);
    await tester.tapAt(tester.getCenter(find.byType(EditableText)));
    await tester.settleMotion();
    await tester.tapAt(tester.getCenter(find.byType(GlassSearchIcon)));
    await tester.settleMotion();
    expect(taps, 2);
    await tester.tap(find.bySemanticsLabel('Clear text'), warnIfMissed: false);
    await tester.settleMotion();
    expect((controller.text, cleared), ('glass', 0));
  });

  testWidgets(
    'a finger held on a search field that another focuses goes on and '
    'selects nothing',
    (tester) async {
      final controller = TextEditingController(text: 'glass and more');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: SizedBox(
              width: 300,
              child: GlassSearchField(controller: controller),
            ),
          ),
        ),
      );
      final text = tester.getRect(find.byType(EditableText));
      final held = await tester.startGesture(
        text.centerLeft + const Offset(30, 0),
      );
      await tester.pump(const Duration(milliseconds: 600));
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .widget
          .focusNode
          .requestFocus();
      await tester.pump();
      await tester.pump();
      final caret = controller.selection;
      await held.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(controller.selection, caret);
      await held.up();
      await tester.settleMotion();
    },
    variant: const TargetPlatformVariant({.macOS, .android}),
  );

  testWidgets('a drag with Shift down goes on where something else gives the '
      'field the focus in the middle of it, and selects nothing', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'liquid glass');
    addTearDown(controller.dispose);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      _app(GlassSearchField(controller: controller, focusNode: focus)),
    );
    Future<void> drag(TestGesture finger) async {
      for (var i = 0; i < 4; i++) {
        await finger.moveBy(const Offset(12, 0));
        await tester.pump(glassPumpStep);
      }
    }

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    final finger = await tester.startGesture(
      tester.getTopLeft(find.byType(EditableText)) + const Offset(20, 8),
    );
    await drag(finger);
    focus.requestFocus();
    await tester.pump();
    // A desktop selects the whole text as the field gets the focus.
    final selected = controller.selection;
    await drag(finger);
    expect(tester.takeException(), isNull);
    expect(controller.selection, selected);
    await finger.up();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.settleMotion();
    expect(focus.hasFocus, isTrue);
  }, variant: TargetPlatformVariant.all());
}
