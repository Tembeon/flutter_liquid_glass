import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// Holds [key] on what has the focus for a third of a second.
Future<void> _hold(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(key);
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 33));
    await tester.sendKeyRepeatEvent(key);
  }
  await tester.sendKeyUpEvent(key);
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
    group('${key.debugName} held', () {
      testWidgets('presses a button once', (tester) async {
        final focus = FocusNode();
        addTearDown(focus.dispose);
        var presses = 0;
        await tester.pumpWidget(
          GlassApp(
            home: Center(
              child: GlassButton(
                focusNode: focus,
                onPressed: () => presses++,
                child: const Text('Pay'),
              ),
            ),
          ),
        );
        focus.requestFocus();
        await tester.pump();
        await _hold(tester, key);
        expect(presses, 1);
        await _hold(tester, key);
        expect(presses, 2);
      });

      testWidgets('turns a switch once', (tester) async {
        final focus = FocusNode();
        addTearDown(focus.dispose);
        final heard = <bool>[];
        await tester.pumpWidget(
          GlassApp(
            home: StatefulBuilder(
              builder: (context, setState) => Center(
                child: GlassSwitch(
                  focusNode: focus,
                  value: heard.lastOrNull ?? false,
                  onChanged: (value) => setState(() => heard.add(value)),
                ),
              ),
            ),
          ),
        );
        focus.requestFocus();
        await tester.pump();
        await _hold(tester, key);
        expect(heard, [true]);
      });

      testWidgets('opens a row and presses nothing on its page', (
        tester,
      ) async {
        var bought = 0;
        await tester.pumpWidget(
          GlassApp(
            home: Builder(
              builder: (context) => GlassListSection(
                children: [
                  GlassListRow(
                    title: const Text('Coffee'),
                    onPressed: () => Navigator.of(context).push<void>(
                      GlassPageRoute(
                        builder: (context) => Center(
                          child: GlassButton(
                            autofocus: true,
                            onPressed: () => bought++,
                            child: const Text('Buy'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await _hold(tester, key);
        expect(find.text('Buy'), findsOne);
        expect(bought, 0);
      });
    });
  }

  testWidgets('an arrow held goes along the segments', (tester) async {
    var chosen = 0;
    await tester.pumpWidget(
      GlassApp(
        home: StatefulBuilder(
          builder: (context, setState) => Center(
            child: GlassSegmentedControl<int>(
              value: chosen,
              onChanged: (value) => setState(() => chosen = value),
              segments: [
                for (var i = 0; i < 5; i++)
                  GlassSegment(value: i, label: Text('$i')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    for (var i = 0; i < 2; i++) {
      await tester.pump(const Duration(milliseconds: 33));
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(chosen, 3);
  });
}
