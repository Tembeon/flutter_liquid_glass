import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Adds a mark to whatever is typed, so no value it gave stays as it is under
/// it, and puts the caret after it.
final _marks = TextInputFormatter.withFunction((was, now) {
  final text = '${now.text}!';
  return TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
  );
});

void main() {
  for (final (name, field)
      in <
        (
          String,
          Widget Function(
            TextEditingController text,
            UndoHistoryController undo,
          ),
        )
      >[
        (
          'text field',
          (text, undo) => GlassTextField(
            controller: text,
            undoController: undo,
            inputFormatters: [_marks],
            autofocus: true,
          ),
        ),
        (
          'text view',
          (text, undo) => SizedBox(
            height: 100,
            child: GlassTextView(
              controller: text,
              undoController: undo,
              inputFormatters: [_marks],
              autofocus: true,
            ),
          ),
        ),
        (
          'search field',
          (text, undo) => GlassSearchField(
            controller: text,
            undoController: undo,
            inputFormatters: [_marks],
            autofocus: true,
          ),
        ),
      ]) {
    testWidgets('undo and redo bring back in a $name what it had, whatever its '
        'formatter would make of it, and typing goes on through that', (
      tester,
    ) async {
      final text = TextEditingController(text: 'one');
      addTearDown(text.dispose);
      final undo = UndoHistoryController();
      addTearDown(undo.dispose);
      await tester.pumpWidget(
        GlassTestApp(home: Center(child: field(text, undo))),
      );
      // Flutter keeps a value half a second after it came.
      Future<void> kept() => tester.pump(const Duration(seconds: 1));
      Future<void> type(String typed) {
        tester.testTextInput.enterText(typed);
        return kept();
      }

      await kept();
      await type('one two');
      await type('one two three');
      expect(text.text, 'one two three!');
      undo.undo();
      expect(text.text, 'one two!');
      undo.undo();
      expect(text.text, 'one');
      undo.redo();
      expect(text.text, 'one two!');
      undo.redo();
      expect(text.text, 'one two three!');
      undo.undo();
      await tester.pump();
      await type('one two!, four');
      expect(text.text, 'one two!, four!');
    }, variant: TargetPlatformVariant.all());

    testWidgets(
      "the system's undo and redo in a $name do the same, and are let "
      'go of with the focus',
      (tester) async {
        final text = TextEditingController(text: 'one');
        addTearDown(text.dispose);
        final undo = UndoHistoryController();
        addTearDown(undo.dispose);
        await tester.pumpWidget(
          GlassTestApp(home: Center(child: field(text, undo))),
        );
        await tester.pump(const Duration(seconds: 1));
        tester.testTextInput.enterText('one two');
        await tester.pump(const Duration(seconds: 1));
        Future<void> system(UndoDirection direction) async {
          UndoManager.client!.handlePlatformUndo(direction);
          await tester.pump();
        }

        expect(text.text, 'one two!');
        await system(UndoDirection.undo);
        expect(text.text, 'one');
        expect(UndoManager.client!.canRedo, isTrue);
        await system(UndoDirection.redo);
        expect(text.text, 'one two!');
        tester.testTextInput.enterText('one two three');
        await tester.pump();
        expect(text.text, 'one two three!', reason: 'typing is formatted');
        FocusManager.instance.primaryFocus!.unfocus();
        await tester.pump();
        expect(UndoManager.client, isNull);
      },
      variant: TargetPlatformVariant.only(.iOS),
    );

    testWidgets(
      'the undo and redo keys of a $name do the same',
      (
        tester,
      ) async {
        final text = TextEditingController(text: 'one');
        addTearDown(text.dispose);
        final undo = UndoHistoryController();
        addTearDown(undo.dispose);
        await tester.pumpWidget(
          GlassTestApp(home: Center(child: field(text, undo))),
        );
        await tester.pump(const Duration(seconds: 1));
        tester.testTextInput.enterText('one two');
        await tester.pump(const Duration(seconds: 1));
        final command = switch (defaultTargetPlatform) {
          .iOS || .macOS => LogicalKeyboardKey.metaLeft,
          _ => LogicalKeyboardKey.controlLeft,
        };
        Future<void> press({bool shift = false}) async {
          await tester.sendKeyDownEvent(command);
          if (shift) {
            await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          }
          await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
          if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyUpEvent(command);
          await tester.pump();
        }

        expect(text.text, 'one two!');
        await press();
        expect(text.text, 'one');
        await press(shift: true);
        expect(text.text, 'one two!');
      },
      variant: const TargetPlatformVariant({.iOS, .android, .macOS, .windows}),
    );
  }
}
