import 'package:apple_liquid_glass/src/motion/widgets/keyboard_use.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('changes tells of a key, a pointer and a highlight mode that '
      'changes whether the keyboard is in use', (tester) async {
    final heard = <bool>[];
    void listener() => heard.add(KeyboardUse.inUse);
    KeyboardUse.changes.addListener(listener);
    addTearDown(() {
      KeyboardUse.changes.removeListener(listener);
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic;
    });
    await tester.pumpWidget(const SizedBox.shrink());

    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    expect(heard, [true]);
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTouch;
    expect(heard, [true, false]);

    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
    heard.clear();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    expect(heard.last, isTrue);
    await tester.tapAt(Offset.zero);
    expect(heard.last, isFalse);
  });

  testWidgets('a listener another one takes out as changes tells is not told, '
      'and one that throws does not stop the next', (tester) async {
    final heard = <String>[];
    void last() => heard.add('last');
    void taken() => heard.add('taken');
    void first() {
      heard.add('first');
      KeyboardUse.changes.removeListener(taken);
      throw StateError('a listener fails');
    }

    for (final listener in [first, taken, last]) {
      KeyboardUse.changes.addListener(listener);
    }
    addTearDown(() {
      KeyboardUse.changes
        ..removeListener(first)
        ..removeListener(last);
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic;
    });
    await tester.pumpWidget(const SizedBox.shrink());

    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    expect(tester.takeException(), isStateError);
    expect(heard, ['first', 'last']);
  });
}
