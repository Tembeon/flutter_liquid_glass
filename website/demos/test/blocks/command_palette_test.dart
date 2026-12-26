import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/blocks/command_palette.dart';

void main() {
  setUp(MotionClock.debugReset);

  late List<String> ran;

  Future<void> open(WidgetTester tester) async {
    ran = [];
    await tester.pumpWidget(
      GlassTestApp(
        home: Builder(
          builder: (context) => Center(
            child: GlassButton(
              child: const Text('Open'),
              onPressed: () => showCommandPalette(context, [
                for (final name in ['New note', 'New folder', 'Lock note'])
                  Command(name, CupertinoIcons.doc, () => ran.add(name)),
              ]),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.settleMotion();
  }

  testWidgets('types, steps and runs without a mouse', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(EditableText), 'note');
    await tester.settleMotion();
    expect(find.byType(CommandRow), findsNWidgets(2));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.settleMotion();
    expect(ran, ['Lock note']);
    expect(find.byType(Palette), findsNothing);
  });

  testWidgets('the arrows go round', (tester) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.settleMotion();
    expect(ran, ['Lock note']);
  });

  testWidgets('Escape closes it and runs nothing', (tester) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(find.byType(Palette), findsNothing);
    expect(ran, isEmpty);
  });

  testWidgets('says that nothing was found', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(EditableText), 'zebra');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.settleMotion();
    expect(find.text('Nothing by that name'), findsOneWidget);
    expect(ran, isEmpty);
  });
}
