import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/pickers.dart';

const double _row = 32;

/// One compound picker under test: how it is built on a value, the value it
/// starts on and another one, and the rows of its first and second wheels that
/// show a value.
typedef _Picker<T> = ({
  Widget Function(T value, ValueChanged<T>? onChanged) build,
  T first,
  T other,
  int Function(T value) lead,
  int Function(T value) row,
});

final _Picker<DateTime> _time = (
  build: (value, onChanged) => GlassTimePicker(
    value: value,
    onChanged: onChanged,
    use24HourFormat: true,
  ),
  first: DateTime(2026, 10, 3, 9, 41),
  other: DateTime(2026, 10, 3, 9, 20),
  lead: (value) => value.hour,
  row: (value) => value.minute,
);

final _Picker<Duration> _countDown = (
  build: (value, onChanged) =>
      GlassCountDownPicker(value: value, onChanged: onChanged),
  first: const Duration(hours: 2, minutes: 15),
  other: const Duration(hours: 2, minutes: 40),
  lead: (value) => value.inHours,
  row: (value) => value.inMinutes % 60,
);

final _Picker<DateTime> _monthYear = (
  build: (value, onChanged) =>
      GlassMonthYearPicker(value: value, onChanged: onChanged),
  first: DateTime(2026, 10),
  other: DateTime(2020, 10),
  lead: (value) => value.month - 1,
  row: (value) => value.year - 1,
);

/// The row the second wheel stands on.
int _shown(WidgetTester tester, [int at = 1]) {
  final wheel = find.byType(RawGlassWheel).at(at);
  final view = tester.widget<ListWheelScrollView>(
    find.descendant(of: wheel, matching: find.byType(ListWheelScrollView)),
  );
  return (view.controller! as FixedExtentScrollController).selectedItem %
      tester.widget<RawGlassWheel>(wheel).itemCount;
}

Future<TestGesture> _finger(WidgetTester tester, [int at = 1]) =>
    tester.startGesture(tester.getCenter(find.byType(RawGlassWheel).at(at)));

Future<void> _drag(WidgetTester tester, TestGesture finger, double by) async {
  for (var i = 0; i < 8; i++) {
    await finger.moveBy(Offset(0, by / 8));
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void _tests<T>(String name, _Picker<T> picker) => group(name, () {
  for (final takes in [true, false]) {
    testWidgets('shows the value of an app that sets one in a turn that comes '
        'back to its row and ${takes ? 'takes' : 'refuses'} what it is told', (
      tester,
    ) async {
      var value = picker.first;
      final told = <T>[];
      late StateSetter set;
      await tester.pumpWidget(
        pickerApp(
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return picker.build(value, (picked) {
                told.add(picked);
                if (takes) set(() => value = picked);
              });
            },
          ),
        ),
      );
      final finger = await _finger(tester);
      await _drag(tester, finger, -2.4 * _row);
      expect(_shown(tester), isNot(picker.row(picker.first)));
      set(() => value = picker.other);
      await tester.pump();
      await _drag(tester, finger, 2.4 * _row);
      expect(_shown(tester), picker.row(picker.first));
      await finger.up();
      await settlePicker(tester);
      expect(_shown(tester), picker.row(value));
      expect(told, takes ? [value] : hasLength(1));
    });
  }

  testWidgets('shows what its app has where a wheel turned while the other '
      'came to rest goes back to its row', (tester) async {
    var value = picker.first;
    final told = <T>[];
    await tester.pumpWidget(
      pickerApp(
        StatefulBuilder(
          builder: (context, setState) => picker.build(value, (picked) {
            told.add(picked);
            setState(() => value = picked);
          }),
        ),
      ),
    );
    final before = _shown(tester, 0);
    await tester.fling(
      find.byType(RawGlassWheel).at(1),
      const Offset(0, -90),
      1000,
    );
    final finger = await _finger(tester, 0);
    await _drag(tester, finger, -1.6 * _row);
    await settlePicker(tester);
    expect(told, hasLength(1));
    expect(_shown(tester, 0), isNot(before));
    await _drag(tester, finger, 1.6 * _row);
    await finger.up();
    await settlePicker(tester);
    expect(_shown(tester, 0), before);
    expect(_shown(tester), picker.row(value));
    expect(told, hasLength(2));
    expect(picker.lead(value), before);
  });

  testWidgets('tells the app the row it was caught on while it turned to a '
      'value the app set', (tester) async {
    var value = picker.first;
    final told = <T>[];
    late StateSetter set;
    await tester.pumpWidget(
      pickerApp(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return picker.build(value, (picked) {
              told.add(picked);
              set(() => value = picked);
            });
          },
        ),
      ),
    );
    set(() => value = picker.other);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final finger = await _finger(tester);
    await tester.pump(const Duration(milliseconds: 60));
    final caught = _shown(tester);
    await finger.up();
    await settlePicker(tester);
    expect(_shown(tester), caught);
    expect(picker.row(value), caught);
    expect(told, caught == picker.row(picker.other) ? isEmpty : [value]);
  });

  testWidgets('tells the app once of the value beside its own that was '
      'tapped', (tester) async {
    var value = picker.first;
    final told = <T>[];
    await tester.pumpWidget(
      pickerApp(
        StatefulBuilder(
          builder: (context, setState) => picker.build(value, (picked) {
            told.add(picked);
            setState(() => value = picked);
          }),
        ),
      ),
    );
    final before = _shown(tester);
    await tester.tapAt(
      tester.getCenter(find.byType(RawGlassWheel).at(1)) +
          const Offset(0, _row),
    );
    await settlePicker(tester);
    expect(_shown(tester), before + 1);
    expect(told, [value]);
    expect(picker.row(value), isNot(picker.row(picker.first)));
  });

  for (final takes in [true, false]) {
    testWidgets('disabled in a turn follows the finger on and tells the app '
        'once, that ${takes ? 'takes' : 'refuses'} it', (tester) async {
      var value = picker.first;
      final told = <T>[];
      var enabled = true;
      late StateSetter set;
      await tester.pumpWidget(
        pickerApp(
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return picker.build(
                value,
                enabled
                    ? (picked) {
                        told.add(picked);
                        if (takes) setState(() => value = picked);
                      }
                    : null,
              );
            },
          ),
        ),
      );
      final finger = await _finger(tester);
      await _drag(tester, finger, -2.4 * _row);
      final before = _shown(tester);
      expect(before, isNot(picker.row(picker.first)));
      set(() => enabled = false);
      await tester.pump();
      expect(_shown(tester), before);
      await _drag(tester, finger, -2 * _row);
      expect(_shown(tester), before + 2);
      expect(told, isEmpty);
      await tester.pump(const Duration(milliseconds: 300));
      await finger.up();
      await settlePicker(tester);
      expect(told, hasLength(1));
      expect(picker.row(told.single), before + 2);
      expect(_shown(tester), picker.row(value));

      final late = await _finger(tester);
      await _drag(tester, late, 2 * _row);
      await late.up();
      await settlePicker(tester);
      expect(told, hasLength(1));
      expect(_shown(tester), picker.row(value));
    });
  }
});

void main() {
  testWidgets('AM/PM turned and turned back as the minutes come to rest '
      'leaves the app with the half of the day the wheels show', (
    tester,
  ) async {
    var value = DateTime(2026, 10, 3, 9, 41);
    final told = <DateTime>[];
    await tester.pumpWidget(
      pickerApp(
        StatefulBuilder(
          builder: (context, setState) => GlassTimePicker(
            value: value,
            use24HourFormat: false,
            onChanged: (picked) {
              told.add(picked);
              setState(() => value = picked);
            },
          ),
        ),
      ),
    );
    await tester.fling(
      find.byType(RawGlassWheel).at(1),
      const Offset(0, -90),
      1000,
    );
    final finger = await _finger(tester, 2);
    await _drag(tester, finger, -1.6 * _row);
    await settlePicker(tester);
    expect(told.single.hour, 21);
    await _drag(tester, finger, 1.6 * _row);
    await finger.up();
    await settlePicker(tester);
    expect(_shown(tester, 2), 0);
    expect(_shown(tester), value.minute);
    expect(value.hour, 9);
    expect(told, hasLength(2));
  });

  _tests('GlassTimePicker', _time);
  _tests('GlassCountDownPicker', _countDown);
  _tests('GlassMonthYearPicker', _monthYear);
}
