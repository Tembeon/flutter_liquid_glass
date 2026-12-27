import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A month and a day, whose rows follow the month.
class const _Date({required final int day, super.key}) extends StatefulWidget {
  @override
  State<_Date> createState() => _DateState();
}

class _DateState() extends State<_Date> {
  static const _names = ['January', 'February', 'March', 'April'];
  static const _days = [31, 28, 31, 30];

  int month = 0;
  late int day = widget.day;
  final told = <String>[];

  void turnTo(int next) => setState(() {
    month = next;
    day = math.min(day, _days[next] - 1);
  });

  @override
  Widget build(BuildContext context) => GlassPicker(
    columns: [
      GlassPickerColumn(
        titles: _names,
        value: month,
        onChanged: (next) {
          told.add(_names[next]);
          turnTo(next);
        },
      ),
      GlassPickerColumn(
        titles: [for (var i = 1; i <= _days[month]; i++) '$i'],
        value: day,
        onChanged: (next) {
          told.add('${next + 1}');
          setState(() => day = next);
        },
      ),
    ],
  );
}

void main() {
  final wheels = find.byType(RawGlassWheel);

  Future<_DateState> show(WidgetTester tester, {required int day}) async {
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: _Date(key: UniqueKey(), day: day),
        ),
      ),
    );
    return tester.state(find.byType(_Date));
  }

  List<int> shown(WidgetTester tester) => [
    for (final wheel in tester.widgetList<ListWheelScrollView>(
      find.byType(ListWheelScrollView),
    ))
      (wheel.controller! as FixedExtentScrollController).selectedItem,
  ];

  testWidgets('two wheels let go of together end on a date that is there', (
    tester,
  ) async {
    final date = await show(tester, day: 28);
    final fingers = [
      for (final index in [0, 1])
        await tester.startGesture(
          tester.getCenter(wheels.at(index)),
          pointer: index + 1,
        ),
    ];
    for (var i = 0; i < 10; i++) {
      for (final finger in fingers) {
        await finger.moveBy(const Offset(0, -5));
      }
      await tester.pump(glassPumpStep);
    }
    for (final finger in fingers) {
      await finger.up();
    }
    await tester.settleMotion();
    expect(date.told, ['February']);
    expect((date.month, date.day), (1, 27));
    expect(shown(tester), [1, 27]);
  });

  testWidgets('a wheel whose last rows go while it glides ends on one that is '
      'there, whenever they go', (tester) async {
    Future<int> glide({int? changeAt}) async {
      final date = await show(tester, day: 20);
      await tester.fling(wheels.at(1), const Offset(0, -80), 800);
      var frames = 0;
      while (date.told.isEmpty && tester.binding.hasScheduledFrame) {
        if (frames++ == changeAt) date.turnTo(1);
        await tester.pump(glassPumpStep);
      }
      await tester.settleMotion();
      expect(shown(tester), [date.month, date.day], reason: 'at $changeAt');
      expect(date.day, changeAt == null ? greaterThan(27) : lessThan(28));
      return frames;
    }

    final frames = await glide();
    for (var at = 0; at < frames; at++) {
      await glide(changeAt: at);
    }
  });
}
