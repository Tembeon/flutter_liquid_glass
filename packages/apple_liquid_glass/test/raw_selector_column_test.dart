import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Column() {
  final changed = <int>[];
  final again = <int>[];
  final look = GlobalKey();
  late GlassSelectorDetails details;
  late ValueListenable<double> opening;
  late StateSetter _set;
  int? selected = 0;
  int count = 3;
  bool autofocus = false;
  Set<int> disabled = const {};
  bool reduceMotion = false;
  SelectorLayout layout = const TabColumnSelectorLayout();

  void change(VoidCallback fn) => _set(fn);

  // The bar and the lens in the window, as large as they are drawn there.
  Rect get bar => _drawn(details.body.value.rect);
  Rect get lens => _drawn(details.lens.value.rect);

  Rect _drawn(Rect? rect) {
    final box = look.currentContext!.findRenderObject()! as RenderBox;
    return MatrixUtils.transformRect(
      box.getTransformTo(null),
      rect ?? Offset.zero & box.size,
    );
  }

  Widget app({TextDirection direction = TextDirection.ltr}) => WidgetsApp(
    color: const Color(0xFFFFFFFF),
    builder: (context, _) => Directionality(
      textDirection: direction,
      child: GlassScope(
        renderer: const FlatGlassRenderer(),
        traits: GlassTraitsOverrideData(reduceMotion: reduceMotion),
        child: Center(
          child: StatefulBuilder(
            builder: (context, set) {
              _set = set;
              return RawGlassSelector(
                autofocus: autofocus,
                layout: layout,
                itemCount: count,
                selectedIndex: selected,
                disabledItems: disabled,
                onChanged: (index) => set(() {
                  selected = index;
                  changed.add(index);
                }),
                onReselected: again.add,
                itemLabels: [for (var i = 0; i < count; i++) 'Tab $i'],
                itemBuilder: (context, item) {
                  opening = item.opening;
                  return SizedBox(
                    key: ValueKey('item ${item.index}'),
                    width: 24,
                    height: 24,
                  );
                },
                builder: (context, details) {
                  this.details = details;
                  return SizedBox(key: look, child: details.items());
                },
              );
            },
          ),
        ),
      ),
    ),
  );
}

void main() {
  Rect boxOf(WidgetTester tester) =>
      tester.getRect(find.byType(RawGlassSelector));

  Finder item(int index) => find.byKey(ValueKey('item $index')).first;

  Future<void> run(WidgetTester tester, double seconds) async {
    for (var i = 0; i * glassPumpStep.inMicroseconds < seconds * 1e6; i++) {
      await tester.pump(glassPumpStep);
    }
  }

  testWidgets('the tabs of a column stand 50 apart in a bar 48 wide, the lens '
      'on the button of the selected one, whichever way the words run', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      final column = _Column()..selected = 1;
      await tester.pumpWidget(column.app(direction: direction));
      await tester.settleMotion();
      final box = boxOf(tester);
      expect(box.size, const Size(48, 162), reason: '$direction');
      for (var i = 0; i < 3; i++) {
        expect(
          tester.getCenter(item(i)) - box.topLeft,
          Offset(24, 31 + 50.0 * i),
          reason: '$direction, tab $i',
        );
      }
      expect(
        column.details.lens.value.rect,
        const Rect.fromLTWH(2, 52, 44, 58),
        reason: '$direction',
      );
      column.change(() => column.count = 4);
      await tester.settleMotion();
      expect(boxOf(tester).size, const Size(48, 212), reason: '$direction');
    }
  });

  testWidgets('a tap selects the tab under it and the lens goes down to it, '
      'in the middle of the bar all the way', (tester) async {
    final column = _Column();
    await tester.pumpWidget(column.app());
    await tester.settleMotion();
    final box = boxOf(tester);
    await tester.tapAt(box.topLeft + const Offset(24, 131));
    expect(column.changed, [2]);
    final tops = <double>[];
    for (var i = 0; i < 20; i++) {
      await tester.pump(glassPumpStep);
      final lens = column.details.lens.value.rect!;
      expect(lens.center.dx, moreOrLessEquals(24, epsilon: 1e-9));
      tops.add(lens.center.dy);
    }
    expect(tops.any((at) => at > 40 && at < 120), isTrue, reason: '$tops');
    await tester.settleMotion();
    expect(
      column.details.lens.value.rect,
      const Rect.fromLTWH(2, 102, 44, 58),
    );
    await tester.tapAt(box.topLeft + const Offset(24, 131));
    await tester.settleMotion();
    expect(column.again, [2]);
  });

  testWidgets('under a tap the bar stays closed and the lens slides unlifted, '
      'longer across the way it goes as it stops', (tester) async {
    final column = _Column();
    await tester.pumpWidget(column.app());
    await tester.settleMotion();
    final box = boxOf(tester);
    await tester.tapAt(box.topLeft + const Offset(24, 81));
    var widest = Size.zero;
    for (var i = 0; i < 100; i++) {
      await tester.pump(glassPumpStep);
      final lens = column.details.lens.value;
      expect(lens.lift, 0);
      expect(column.details.body.value.rect, null);
      expect(column.opening.value, 0);
      if (lens.rect!.width > widest.width) widest = lens.rect!.size;
    }
    // The largest squash iOS 27.2 shows on the way, 1.046 x 0.963.
    expect(widest.width / 44, moreOrLessEquals(1.046, epsilon: 0.01));
    expect(widest.height / 58, moreOrLessEquals(0.963, epsilon: 0.01));
    expect(column.changed, [1]);
  });

  testWidgets('a finger that rests on a tab opens the bar as wide and as tall '
      'as on iOS, and carries the lens from there', (tester) async {
    final column = _Column();
    await tester.pumpWidget(column.app());
    await tester.settleMotion();
    final box = boxOf(tester);
    final gesture = await tester.startGesture(
      box.topLeft + const Offset(24, 31),
    );
    await run(tester, 0.2);
    expect(column.opening.value, 0);
    expect(column.details.lens.value.lift, 0);
    var widest = 0.0;
    var tallest = 0.0;
    var last = column.bar;
    for (var i = 0; i < 125; i++) {
      await tester.pump(glassPumpStep);
      final bar = column.bar;
      expect(bar.top, moreOrLessEquals(last.top, epsilon: 4));
      expect(bar.width, moreOrLessEquals(last.width, epsilon: 4));
      last = bar;
      widest = math.max(widest, bar.width);
      tallest = math.max(tallest, bar.height);
    }
    // The largest bar the iOS 27.2 simulator showed under a press, 80.9 x
    // 203.9.
    expect(widest, moreOrLessEquals(80.9, epsilon: 0.5));
    expect(tallest, moreOrLessEquals(203.9, epsilon: 0.7));
    expect(boxOf(tester).size, const Size(48, 162));

    // The bar and the lens iOS holds still, without the swell of the press.
    void held(Rect? drawn, Rect frame) {
      for (final (at, of) in [
        (drawn!.left, frame.left),
        (drawn.top, frame.top),
        (drawn.right, frame.right),
        (drawn.bottom, frame.bottom),
      ]) {
        expect(at, moreOrLessEquals(of, epsilon: 0.6), reason: '$drawn');
      }
    }

    await run(tester, 1);
    held(
      column.details.body.value.rect,
      const Rect.fromLTWH(-12, -20.67, 72, 186.67),
    );
    final lens = column.details.lens.value;
    expect(lens.lift, moreOrLessEquals(1, epsilon: 0.01));
    expect(lens.rect!.width, moreOrLessEquals(84, epsilon: 0.6));
    expect(lens.rect!.height, moreOrLessEquals(84.33, epsilon: 0.6));
    expect(column.opening.value, moreOrLessEquals(1, epsilon: 0.01));

    // 100 points down at 300 points a second.
    for (var i = 0; i < 20; i++) {
      await gesture.moveBy(const Offset(0, 5));
      await tester.pump(const Duration(microseconds: 16667));
    }
    widest = 0;
    for (var i = 0; i < 50; i++) {
      await tester.pump(glassPumpStep);
      widest = math.max(widest, column.lens.width);
    }
    expect(widest, moreOrLessEquals(97.8, epsilon: 1));
    await gesture.up();
    expect(column.changed, [2]);
    await run(tester, 0.8);
    held(
      column.details.body.value.rect ?? Offset.zero & box.size,
      Offset.zero & box.size,
    );
    held(
      column.details.lens.value.rect,
      const Rect.fromLTWH(2, 102, 44, 58),
    );
    await tester.settleMotion();
    expect(column.details.body.value.rect, null);
    expect(column.opening.value, 0);
  });

  testWidgets('a finger that moves 4 points along the tabs opens them at once, '
      'and one that moves across them does not', (tester) async {
    final column = _Column();
    await tester.pumpWidget(column.app());
    await tester.settleMotion();
    final box = boxOf(tester);
    final gesture = await tester.startGesture(
      box.topLeft + const Offset(24, 31),
    );
    await gesture.moveBy(const Offset(-20, 3));
    await tester.pump(glassPumpStep);
    await tester.pump(glassPumpStep);
    expect(column.opening.value, 0);
    await gesture.moveBy(const Offset(0, 1));
    await tester.pump(glassPumpStep);
    await tester.pump(glassPumpStep);
    expect(column.opening.value, greaterThan(0));
    await gesture.up();
    await tester.settleMotion();
    expect(column.changed, isEmpty);
    expect(column.opening.value, 0);
  });

  testWidgets('a finger stays on its tab as the tabs move under it', (
    tester,
  ) async {
    // At the top of the first tab and at the foot of the second, which the
    // opened bar has elsewhere.
    for (final (at, tab, selected) in [(3.0, 0, 2), (105.0, 1, 0)]) {
      final column = _Column()..selected = selected;
      await tester.pumpWidget(column.app());
      await tester.settleMotion();
      final gesture = await tester.startGesture(
        boxOf(tester).topLeft + Offset(24, at),
      );
      await run(tester, 1);
      expect(column.opening.value, greaterThan(0.9));
      await gesture.up();
      await tester.settleMotion();
      expect(column.changed, [tab], reason: 'at $at');
    }
  });

  testWidgets('a touch taken away closes the tabs over the selected one', (
    tester,
  ) async {
    final column = _Column()..disabled = const {1};
    await tester.pumpWidget(column.app());
    await tester.settleMotion();
    final box = boxOf(tester);
    for (final at in [31.0, 81.0]) {
      final gesture = await tester.startGesture(box.topLeft + Offset(24, at));
      await run(tester, 0.4);
      expect(column.opening.value, greaterThan(0.9));
      // A tab that cannot be selected opens the bar and leaves the lens.
      expect(column.details.lens.value.lift, at == 31 ? greaterThan(0.5) : 0);
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump(glassPumpStep);
      await gesture.cancel();
      await tester.settleMotion();
      expect(column.opening.value, 0);
      expect(
        column.details.lens.value.rect,
        const Rect.fromLTWH(2, 2, 44, 58),
      );
    }
    expect(column.changed, isEmpty);
  });

  testWidgets('under Reduce Motion the tabs open and hardly overshoot, and the '
      'lens never lifts', (tester) async {
    final column = _Column()..reduceMotion = true;
    await tester.pumpWidget(column.app());
    await tester.settleMotion();
    final gesture = await tester.startGesture(
      boxOf(tester).topLeft + const Offset(24, 31),
    );
    var most = 0.0;
    for (var i = 0; i < 150; i++) {
      await tester.pump(glassPumpStep);
      most = math.max(most, column.opening.value);
      expect(column.details.lens.value.lift, 0);
    }
    expect(most, inExclusiveRange(1, 1.01));
    await gesture.up();
    await tester.settleMotion();
    expect(column.opening.value, 0);
  });

  testWidgets('the bar leans the way the finger pulls it', (tester) async {
    final column = _Column();
    await tester.pumpWidget(column.app());
    await tester.settleMotion();
    final box = boxOf(tester);
    final gesture = await tester.startGesture(
      box.topLeft + const Offset(24, 31),
    );
    await gesture.moveBy(const Offset(-60, 0));
    await run(tester, 0.2);
    expect(column.bar.center.dx, lessThan(box.center.dx - 0.2));
    await run(tester, 1);
    final open = column.bar.center.dy;
    await gesture.moveBy(const Offset(60, 160));
    await run(tester, 0.4);
    expect(column.bar.center.dy, greaterThan(open + 0.2));
    await gesture.up();
    await tester.settleMotion();
  });

  testWidgets('the arrows go from tab to tab up and down', (tester) async {
    final column = _Column()..autofocus = true;
    await tester.pumpWidget(column.app());
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.settleMotion();
    expect(column.changed, [1, 2, 1]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('a bar that turns on its side starts at its selection', (
    tester,
  ) async {
    final column = _Column()..selected = 2;
    await tester.pumpWidget(column.app());
    await tester.settleMotion();
    column.change(() => column.layout = const TabBarSelectorLayout());
    await tester.pump();
    final lens = column.details.lens.value.rect!;
    expect(lens.center, tester.getCenter(item(2)) - boxOf(tester).topLeft);
    column.change(() => column.layout = const TabColumnSelectorLayout());
    await tester.pump();
    expect(
      column.details.lens.value.rect,
      const Rect.fromLTWH(2, 102, 44, 58),
    );
  });
}
