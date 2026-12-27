import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Column() {
  final changed = <int>[];
  final again = <int>[];
  late GlassSelectorDetails details;
  late StateSetter _set;
  int? selected = 0;
  int count = 3;
  bool autofocus = false;
  SelectorLayout layout = const TabColumnSelectorLayout();

  void change(VoidCallback fn) => _set(fn);

  Widget app({TextDirection direction = TextDirection.ltr}) => WidgetsApp(
    color: const Color(0xFFFFFFFF),
    builder: (context, _) => Directionality(
      textDirection: direction,
      child: GlassScope(
        renderer: const FlatGlassRenderer(),
        child: Center(
          child: StatefulBuilder(
            builder: (context, set) {
              _set = set;
              return RawGlassSelector(
                autofocus: autofocus,
                layout: layout,
                itemCount: count,
                selectedIndex: selected,
                onChanged: (index) => set(() {
                  selected = index;
                  changed.add(index);
                }),
                onReselected: again.add,
                itemLabels: [for (var i = 0; i < count; i++) 'Tab $i'],
                itemBuilder: (context, item) => SizedBox(
                  key: ValueKey('item ${item.index}'),
                  width: 24,
                  height: 24,
                ),
                builder: (context, details) {
                  this.details = details;
                  return details.items();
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

  testWidgets('a finger carries the lens up and down, longer the way it goes, '
      'and selects where it lifts', (tester) async {
    final column = _Column();
    await tester.pumpWidget(column.app());
    await tester.settleMotion();
    final box = boxOf(tester);
    final gesture = await tester.startGesture(
      box.topLeft + const Offset(24, 31),
    );
    await run(tester, 0.3);
    final lifted = column.details.lens.value;
    expect(lifted.lift, greaterThan(0.9));
    expect(
      lifted.rect!.height - lifted.rect!.width,
      moreOrLessEquals(14, epsilon: 0.5),
    );
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, 10));
      await tester.pump(glassPumpStep);
    }
    await run(tester, 0.4);
    expect(
      column.details.lens.value.rect!.center,
      within(distance: 8, from: const Offset(24, 131)),
    );
    await gesture.up();
    await tester.settleMotion();
    expect(column.changed, [2]);
  });

  testWidgets('the bar leans the way the finger pulls it', (tester) async {
    final column = _Column();
    await tester.pumpWidget(column.app());
    await tester.settleMotion();
    final rest = tester.getCenter(item(0));
    final box = boxOf(tester);
    final gesture = await tester.startGesture(
      box.topLeft + const Offset(24, 31),
    );
    await gesture.moveBy(const Offset(-60, 0));
    await run(tester, 0.4);
    expect(tester.getCenter(item(0)).dx, lessThan(rest.dx - 0.2));
    await gesture.moveBy(const Offset(60, 160));
    await run(tester, 0.4);
    expect(tester.getCenter(item(1)).dy, greaterThan(box.center.dy + 0.2));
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
