import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/device_time.dart';

const double _row = 40;

Widget _app(Widget child, {MotionHapticPlayer? haptics}) => WidgetsApp(
  color: const Color(0xFF000000),
  builder: (context, _) => Center(
    child: SizedBox(
      width: 100,
      height: 200,
      child: haptics == null
          ? child
          : MotionHapticScope(player: haptics, child: child),
    ),
  ),
);

/// A wheel of [count] rows whose app takes each value it reports, or keeps
/// [start] when [follows] is false; [reports] hears its rests and [rows]
/// each row it comes to, with its laps.
class const _Host({
  required final List<int> reports,
  final List<(int, int)>? rows,
  final int start = 0,
  final int count = 10,
  final bool looping = false,
  final bool follows = true,
  final FocusNode? focusNode,
  final FixedExtentScrollController? scrollController,
  final ValueNotifier<int>? rebuilds,
  final WidgetStatesController? statesController,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Host> createState() => _HostState();
}

class _HostState() extends State<_Host> {
  late int _value = widget.start;

  @override
  void initState() {
    super.initState();
    widget.rebuilds?.addListener(_rebuild);
  }

  @override
  void dispose() {
    widget.rebuilds?.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() => setState(() {});

  @override
  Widget build(BuildContext context) => RawGlassWheel(
    itemCount: widget.count,
    value: _value,
    looping: widget.looping,
    cylinder: const GlassPickerCylinder(height: 200, row: _row),
    focusNode: widget.focusNode,
    scrollController: widget.scrollController,
    statesController: widget.statesController,
    semanticLabel: 'Hour',
    rowLabel: (row) => '$row',
    onChanged: (row) {
      widget.reports.add(row);
      if (widget.follows) setState(() => _value = row);
    },
    onRowChanged: widget.rows == null
        ? null
        : (row, laps) => widget.rows!.add((row, laps)),
    rowBuilder: (context, row) => Text('$row'),
  );
}

FixedExtentScrollController _controller(WidgetTester tester) =>
    tester
            .widget<ListWheelScrollView>(find.byType(ListWheelScrollView))
            .controller!
        as FixedExtentScrollController;

int _shownRow(WidgetTester tester) => _controller(tester).selectedItem;

Future<void> _drag(WidgetTester tester, int rows) async {
  await tester.timedDragFrom(
    tester.getCenter(find.byType(RawGlassWheel)),
    Offset(0, -rows * _row),
    const Duration(seconds: 1),
  );
  await tester.pumpAndSettle();
}

// Moves [finger] [by] points down in frames of 16 ms.
Future<void> _turn(
  WidgetTester tester,
  TestGesture finger, {
  required double by,
}) async {
  for (var i = 0; i < 8; i++) {
    await finger.moveBy(Offset(0, by / 8));
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<FocusNode> _focused(WidgetTester tester) async {
  final focus = FocusNode();
  addTearDown(focus.dispose);
  return focus;
}

Widget _wheelBox(Widget wheel) =>
    Center(child: SizedBox(height: 200, child: wheel));

// A wheel over the page of [controller], which can scroll further.
Widget _page(ScrollController controller, Widget wheel) => WidgetsApp(
  color: const Color(0xFF000000),
  builder: (context, _) => ListView(
    controller: controller,
    children: [
      _wheelBox(wheel),
      const SizedBox(height: 2000),
    ],
  ),
);

// Turns the wheel of a mouse over the rows by the points given, at the time of
// the test.
Future<void> Function(double points) _rolls(
  WidgetTester tester, {
  PointerDeviceKind kind = PointerDeviceKind.mouse,
}) {
  final now = pinDeviceTime(tester);
  final at = tester.getCenter(find.byType(RawGlassWheel));
  return (points) => tester.sendEventToBinding(
    PointerScrollEvent(
      kind: kind,
      position: at,
      scrollDelta: Offset(0, points),
      timeStamp: now(),
    ),
  );
}

// Where a wheel at rest draws the row [rows] below its band.
Offset _drawnRow(WidgetTester tester, int rows) =>
    tester.getCenter(find.byType(RawGlassWheel)) +
    Offset(
      0,
      const GlassPickerCylinder(height: 200, row: _row).offsetOf(rows * _row),
    );

void main() {
  test("a wheel ends at its last row unless told to loop, as a picker's "
      'column does', () {
    final wheel = RawGlassWheel(
      itemCount: 3,
      value: 0,
      onChanged: (_) {},
      rowBuilder: (_, row) => Text('$row'),
    );
    final column = GlassPickerColumn(
      titles: const ['0', '1', '2'],
      value: 0,
      onChanged: (_) {},
    );
    expect(wheel.looping, column.looping);
    expect(wheel.itemCount, column.itemCount);
  });

  testWidgets('a row the parent sets while a finger turns the wheel shows '
      'once the wheel stops', (tester) async {
    Widget wheel(int value) => _app(
      RawGlassWheel(
        itemCount: 10,
        value: value,
        cylinder: const GlassPickerCylinder(height: 200, row: _row),
        semanticLabel: 'Hour',
        rowLabel: (row) => '$row',
        onChanged: (_) {},
        rowBuilder: (context, row) => Text('$row'),
      ),
    );
    await tester.pumpWidget(wheel(0));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(RawGlassWheel)),
    );
    await gesture.moveBy(const Offset(0, -30));
    await tester.pump();
    await tester.pumpWidget(wheel(7));
    await tester.pump();
    expect(_shownRow(tester), isNot(7));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_shownRow(tester), 7);
  });

  testWidgets('a value the app sets animates without reporting the rows it '
      'passes or clicking for them', (tester) async {
    final haptics = MotionHapticRecorder();
    final reports = <int>[];
    Widget wheel(int value) => _app(
      RawGlassWheel(
        itemCount: 10,
        value: value,
        animated: true,
        cylinder: const GlassPickerCylinder(height: 200, row: _row),
        onChanged: reports.add,
        rowBuilder: (context, row) => Text('$row'),
      ),
      haptics: haptics,
    );
    await tester.pumpWidget(wheel(0));
    await tester.pumpWidget(wheel(6));
    await tester.pumpAndSettle();
    expect(_shownRow(tester), 6);
    expect(reports, isEmpty);
    expect(haptics.played, isEmpty);
    await tester.pumpWidget(wheel(5));
    await tester.pumpAndSettle();
    await _drag(tester, 1);
    expect(reports, [6]);
    expect(haptics.played, [MotionHaptic.selection]);
  });

  testWidgets('a wheel caught on its way to a value of the app reports the '
      'row it rests on, as a caught fling does', (tester) async {
    final haptics = MotionHapticRecorder();
    final reports = <int>[];
    final rows = <(int, int)>[];
    Widget wheel(int value) => _app(
      RawGlassWheel(
        itemCount: 10,
        looping: true,
        value: value,
        animated: true,
        cylinder: const GlassPickerCylinder(height: 200, row: _row),
        onChanged: reports.add,
        onRowChanged: (row, laps) => rows.add((row, laps)),
        rowBuilder: (context, row) => Text('$row'),
      ),
      haptics: haptics,
    );
    await tester.pumpWidget(wheel(7));
    // Four rows on, past the end of the lap.
    await tester.pumpWidget(wheel(1));
    await tester.pumpMotionFrames(6);
    final caught = await tester.startGesture(
      tester.getCenter(find.byType(RawGlassWheel)),
    );
    await tester.pumpMotionFrames(6);
    final row = _shownRow(tester);
    expect(row, inInclusiveRange(7, 9));
    expect(rows, [(row, -1)]);
    expect(haptics.played, isEmpty);
    await caught.up();
    await tester.pumpAndSettle();
    expect(reports, [row]);
    // The app did not take it.
    expect(_shownRow(tester) % 10, 1);
  });

  testWidgets('a drag hears each row it crosses with a haptic and reports '
      'the row it rests on once', (tester) async {
    final haptics = MotionHapticRecorder();
    final reports = <int>[];
    final rows = <(int, int)>[];
    await tester.pumpWidget(
      _app(
        _Host(reports: reports, rows: rows),
        haptics: haptics,
      ),
    );
    await _drag(tester, 3);
    expect(rows, [(1, 0), (2, 0), (3, 0)]);
    expect(haptics.played, List.filled(3, MotionHaptic.selection));
    expect(reports, [3]);
    expect(_shownRow(tester), 3);
  });

  testWidgets('a fling caught, dragged on and let go reports once, at '
      'rest', (tester) async {
    final reports = <int>[];
    final rows = <(int, int)>[];
    await tester.pumpWidget(
      _app(_Host(reports: reports, rows: rows, count: 60)),
    );
    final center = tester.getCenter(find.byType(RawGlassWheel));
    await tester.flingFrom(center, const Offset(0, -80), 1500);
    await tester.pumpMotionFrames(6);
    expect(rows, isNotEmpty);
    expect(reports, isEmpty);
    final caught = await tester.startGesture(center);
    await tester.pump(glassPumpStep);
    await caught.moveBy(const Offset(0, -20));
    await tester.pump(glassPumpStep);
    await caught.moveBy(const Offset(0, -60));
    await tester.pump(glassPumpStep);
    expect(reports, isEmpty);
    await caught.up();
    await tester.pumpAndSettle();
    expect(reports, [_shownRow(tester)]);
  });

  testWidgets('a fling caught and held reports nothing until the finger '
      'lifts', (tester) async {
    final reports = <int>[];
    await tester.pumpWidget(_app(_Host(reports: reports, count: 60)));
    final center = tester.getCenter(find.byType(RawGlassWheel));
    await tester.flingFrom(center, const Offset(0, -80), 1500);
    await tester.pumpMotionFrames(6);
    final held = await tester.startGesture(center);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(reports, isEmpty);
    await held.up();
    await tester.pumpAndSettle();
    expect(reports, hasLength(1));
    expect(reports.single, _shownRow(tester));
  });

  group('under a mouse', () {
    testWidgets('a drag turns the wheel as a finger does', (tester) async {
      final reports = <int>[];
      await tester.pumpWidget(_app(_Host(reports: reports, start: 5)));
      final drag = await tester.startGesture(
        tester.getCenter(find.byType(RawGlassWheel)),
        kind: PointerDeviceKind.mouse,
      );
      await _turn(tester, drag, by: -3 * _row);
      await tester.pump(const Duration(milliseconds: 200));
      expect(_controller(tester).offset, closeTo(8 * _row, _row / 2));
      expect(reports, isEmpty);
      await drag.up();
      await tester.pumpAndSettle();
      expect(reports, [8]);
    });

    testWidgets('a click on a row takes the wheel to it', (tester) async {
      final reports = <int>[];
      await tester.pumpWidget(_app(_Host(reports: reports, start: 5)));
      await tester.tapAt(
        _drawnRow(tester, 1),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(reports, [6]);
    });

    for (final (platform, notch) in const [
      (TargetPlatform.macOS, 4.0),
      (TargetPlatform.macOS, 40.0),
      (TargetPlatform.macOS, 400.0),
      (TargetPlatform.linux, 53.0),
      (TargetPlatform.windows, 100.0),
      (TargetPlatform.windows, 100 / 3),
    ]) {
      testWidgets('a notch of ${notch.round()} points turns one row, down and '
          'up, and one after another as many', (tester) async {
        final reports = <int>[];
        await tester.pumpWidget(_app(_Host(reports: reports, count: 60)));
        final roll = _rolls(tester);
        await roll(notch);
        await tester.pumpAndSettle();
        expect(reports, [1]);
        for (var i = 0; i < 5; i++) {
          await roll(notch);
          await tester.pump(const Duration(milliseconds: 120));
          expect(reports, [1]);
        }
        await tester.pumpAndSettle();
        expect(reports, [1, 6]);
        expect(_controller(tester).offset, 6 * _row);
        await roll(-notch);
        await tester.pumpAndSettle();
        expect(reports, [1, 6, 5]);
      }, variant: TargetPlatformVariant.only(platform));
    }

    testWidgets(
      'quick notches of a length the platform gives turn a row each',
      (
        tester,
      ) async {
        final reports = <int>[];
        await tester.pumpWidget(_app(_Host(reports: reports, count: 60)));
        final roll = _rolls(tester);
        for (var i = 0; i < 5; i++) {
          await roll(53);
          await tester.pump(const Duration(milliseconds: 30));
        }
        await tester.pumpAndSettle();
        expect(reports, [5]);
      },
      variant: TargetPlatformVariant.desktop(),
    );

    for (final apart in const [16, 150]) {
      testWidgets('a notch sent in eight parts $apart ms apart turns one row', (
        tester,
      ) async {
        final reports = <int>[];
        await tester.pumpWidget(_app(_Host(reports: reports, count: 60)));
        final roll = _rolls(tester);
        for (var i = 0; i < 3 * 8; i++) {
          await roll(100 / 8);
          await tester.pump(Duration(milliseconds: apart));
        }
        await tester.pumpAndSettle();
        expect(_shownRow(tester), 3);
      }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
    }

    testWidgets('a wheel with no notches turns rows at the pace of a page', (
      tester,
    ) async {
      final reports = <int>[];
      await tester.pumpWidget(_app(_Host(reports: reports, count: 60)));
      final roll = _rolls(tester);
      for (var i = 0; i < 40; i++) {
        await roll(10);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      expect(_shownRow(tester), closeTo(400 / _row, 1));
      expect(reports, hasLength(1));
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('two fingers a platform reports as a wheel turn the rows they '
        'travel', (tester) async {
      final reports = <int>[];
      await tester.pumpWidget(_app(_Host(reports: reports, count: 60)));
      final roll = _rolls(tester, kind: PointerDeviceKind.trackpad);
      for (var i = 0; i < 9; i++) {
        await roll(3 * _row / 9);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      expect(reports, [3]);
      await roll(_row / 4);
      await tester.pumpAndSettle();
      expect(reports, [3]);
    }, variant: TargetPlatformVariant.desktop());

    testWidgets('a notch at the last row scrolls the page, one that goes on '
        'from a turn does not', (tester) async {
      final reports = <int>[];
      final page = ScrollController();
      addTearDown(page.dispose);
      await tester.pumpWidget(_page(page, _Host(reports: reports, start: 8)));
      final roll = _rolls(tester);
      for (var i = 0; i < 6; i++) {
        await roll(40);
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.pumpAndSettle();
      expect(reports, [9]);
      expect(page.offset, 0);
      await roll(40);
      await tester.pumpAndSettle();
      expect(reports, [9]);
      expect(page.offset, 40);
    }, variant: TargetPlatformVariant.desktop());

    testWidgets('a looping wheel turns on past its last row', (tester) async {
      final reports = <int>[];
      await tester.pumpWidget(
        _app(_Host(reports: reports, start: 9, looping: true)),
      );
      await _rolls(tester)(40);
      await tester.pumpAndSettle();
      expect(reports, [0]);
    });

    testWidgets('a wheel its app disabled leaves the notch to the page', (
      tester,
    ) async {
      final page = ScrollController();
      addTearDown(page.dispose);
      await tester.pumpWidget(
        _page(
          page,
          RawGlassWheel(
            itemCount: 10,
            value: 0,
            cylinder: const GlassPickerCylinder(height: 200, row: _row),
            onChanged: null,
            rowBuilder: (context, row) => Text('$row'),
          ),
        ),
      );
      await _rolls(tester)(40);
      await tester.pumpAndSettle();
      expect(_controller(tester).offset, 0);
      expect(page.offset, 40);
    });
  });

  testWidgets('keys step the value, each step reported once at rest', (
    tester,
  ) async {
    final reports = <int>[];
    final focus = await _focused(tester);
    await tester.pumpWidget(
      _app(_Host(reports: reports, start: 5, focusNode: focus)),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(reports, [6]);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(reports, [6, 5]);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    expect(reports.last, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(reports.last, 9);
    expect(_shownRow(tester), 9);
  });

  testWidgets("a key's step takes 0.3 s and reports at its end", (
    tester,
  ) async {
    final reports = <int>[];
    final focus = await _focused(tester);
    await tester.pumpWidget(
      _app(_Host(reports: reports, start: 5, focusNode: focus)),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    expect(reports, isEmpty);
    expect(_controller(tester).offset, lessThan(6 * _row));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pump();
    expect(_controller(tester).offset, 6 * _row);
    expect(reports, [6]);
  });

  testWidgets('Page Up over several rows reports once', (tester) async {
    final reports = <int>[];
    final rows = <(int, int)>[];
    final focus = await _focused(tester);
    await tester.pumpWidget(
      _app(_Host(reports: reports, rows: rows, count: 20, focusNode: focus)),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.pumpAndSettle();
    expect(rows.length, greaterThan(1));
    expect(rows.last, (5, 0));
    expect(reports, [5]);
  });

  testWidgets('a held arrow key steps on and reports once', (tester) async {
    final reports = <int>[];
    final focus = await _focused(tester);
    await tester.pumpWidget(
      _app(_Host(reports: reports, count: 60, focusNode: focus)),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowUp);
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(reports, [6]);
    expect(_shownRow(tester), 6);
  });

  testWidgets('a parent that rebuilds with the old value during a key step '
      'does not pull the wheel back', (tester) async {
    final reports = <int>[];
    final rebuilds = ValueNotifier(0);
    addTearDown(rebuilds.dispose);
    final focus = await _focused(tester);
    await tester.pumpWidget(
      _app(
        _Host(
          reports: reports,
          start: 5,
          follows: false,
          focusNode: focus,
          rebuilds: rebuilds,
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    rebuilds.value++;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_controller(tester).offset, greaterThan(5 * _row));
    await tester.pumpAndSettle();
    expect(reports, [6]);
    expect(_shownRow(tester), 5);
  });

  testWidgets('screen readers increase and decrease the value', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final reports = <int>[];
    await tester.pumpWidget(_app(_Host(reports: reports, start: 3)));
    final wheel = find.bySemanticsLabel('Hour');
    final data = tester.getSemantics(wheel).getSemanticsData();
    expect(data.value, '3');
    expect(data.increasedValue, '4');
    expect(data.decreasedValue, '2');
    tester.semantics.increase(find.semantics.byLabel('Hour'));
    await tester.pumpAndSettle();
    expect(reports, [4]);
    tester.semantics.decrease(find.semantics.byLabel('Hour'));
    await tester.pumpAndSettle();
    expect(reports, [4, 3]);
    expect(tester.getSemantics(wheel).value, '3');
    handle.dispose();
  });

  testWidgets('a wheel whose app keeps its value reports once and turns '
      'back to it', (tester) async {
    final reports = <int>[];
    await tester.pumpWidget(_app(_Host(reports: reports, follows: false)));
    await _drag(tester, 2);
    expect(reports, [2]);
    expect(_shownRow(tester), 0);
  });

  testWidgets('a value the app gives in a turn is what the turn is compared '
      'with: it is not reported back, and a row the finger turns to from it '
      'is', (tester) async {
    Future<List<int>> turned({
      required int count,
      required int value,
      required double by,
    }) async {
      final reports = <int>[];
      Widget wheel({required int count, required int value}) => _app(
        RawGlassWheel(
          itemCount: count,
          looping: true,
          value: value,
          cylinder: const GlassPickerCylinder(height: 200, row: _row),
          onChanged: reports.add,
          rowBuilder: (context, row) => Text('$row'),
        ),
      );
      await tester.pumpWidget(wheel(count: 30, value: 4));
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(RawGlassWheel)),
      );
      await tester.pumpWidget(wheel(count: count, value: value));
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(Offset(0, by * _row / 10));
        await tester.pump(glassPumpStep);
      }
      await tester.pump(const Duration(seconds: 1));
      await finger.up();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      return reports;
    }

    // Other rows, on which the wheel goes to the value at once.
    expect(await turned(count: 12, value: 2, by: 0), isEmpty);
    // The same rows: the wheel stays under the finger until it lifts.
    expect(await turned(count: 30, value: 2, by: 0), isEmpty);
    expect(await turned(count: 30, value: 6, by: -2), isEmpty);
    expect(await turned(count: 30, value: 6, by: -1), [5]);
  });

  testWidgets('a turn that comes back to its row reports nothing', (
    tester,
  ) async {
    final reports = <int>[];
    final rows = <(int, int)>[];
    await tester.pumpWidget(
      _app(_Host(reports: reports, rows: rows, start: 4)),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(RawGlassWheel)),
    );
    for (final dy in [-20.0, -40.0, -20.0, 20.0, 40.0, 20.0]) {
      await gesture.moveBy(Offset(0, dy));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 500));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(rows, isNotEmpty);
    expect(_shownRow(tester), 4);
    expect(reports, isEmpty);
  });

  testWidgets('a turn back to its row is reported where the app has set the '
      'row the finger was on', (tester) async {
    final reports = <int>[];
    Widget wheel(int value) => _app(
      RawGlassWheel(
        itemCount: 10,
        value: value,
        cylinder: const GlassPickerCylinder(height: 200, row: _row),
        onChanged: reports.add,
        rowBuilder: (context, row) => Text('$row'),
      ),
    );
    await tester.pumpWidget(wheel(4));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(RawGlassWheel)),
    );
    await gesture.moveBy(const Offset(0, -30));
    await gesture.moveBy(const Offset(0, -30));
    await tester.pump(const Duration(milliseconds: 50));
    final under = _shownRow(tester);
    expect(under, isNot(4));
    await tester.pumpWidget(wheel(under));
    await gesture.moveBy(const Offset(0, 60));
    await tester.pump(const Duration(milliseconds: 500));
    expect(_shownRow(tester), 4);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(reports, [4]);
  });

  testWidgets("an app's moves on the controller it passes are silent, and a "
      'rebuild returns the wheel to its value', (tester) async {
    final haptics = MotionHapticRecorder();
    final reports = <int>[];
    final rows = <(int, int)>[];
    final rebuilds = ValueNotifier(0);
    addTearDown(rebuilds.dispose);
    final controller = FixedExtentScrollController(initialItem: 7);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        _Host(
          reports: reports,
          rows: rows,
          start: 2,
          scrollController: controller,
          rebuilds: rebuilds,
        ),
        haptics: haptics,
      ),
    );
    await tester.pump();
    expect(controller.selectedItem, 2);
    controller.jumpToItem(8);
    await tester.pump();
    expect(controller.selectedItem, 8);
    unawaited(
      controller.animateToItem(
        4,
        duration: const Duration(milliseconds: 200),
        curve: Curves.linear,
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.selectedItem, 4);
    expect(reports, isEmpty);
    expect(rows, isEmpty);
    expect(haptics.played, isEmpty);
    rebuilds.value++;
    await tester.pumpAndSettle();
    expect(controller.selectedItem, 2);
    expect(reports, isEmpty);
  });

  testWidgets('a controller the app passes stands on the value from the '
      'first frame, and outlives the wheel', (tester) async {
    final controller = FixedExtentScrollController();
    final reports = <int>[];
    await tester.pumpWidget(
      _app(
        _Host(
          reports: reports,
          start: 16,
          count: 20,
          scrollController: controller,
        ),
      ),
    );
    expect(controller.selectedItem, 16);
    expect(
      tester.getCenter(find.text('16')).dy,
      closeTo(tester.getCenter(find.byType(RawGlassWheel)).dy, 0.5),
    );
    await tester.pumpWidget(_app(const SizedBox()));
    expect(controller.hasClients, isFalse);
    await tester.pumpWidget(
      _app(_Host(reports: reports, start: 6, scrollController: controller)),
    );
    expect(controller.selectedItem, 6);
    expect(reports, isEmpty);
    controller.dispose();
  });

  testWidgets('a controller the app swaps in keeps the row the wheel shows', (
    tester,
  ) async {
    final first = FixedExtentScrollController(initialItem: 4);
    final second = FixedExtentScrollController();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    final reports = <int>[];
    await tester.pumpWidget(
      _app(_Host(reports: reports, start: 4, scrollController: first)),
    );
    await tester.pumpWidget(
      _app(_Host(reports: reports, start: 4, scrollController: second)),
    );
    expect(first.hasClients, isFalse);
    expect(second.selectedItem, 4);
    await tester.pumpWidget(
      _app(_Host(reports: reports, start: 4)),
    );
    expect(second.hasClients, isFalse);
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.text('4')).dy,
      closeTo(tester.getCenter(find.byType(RawGlassWheel)).dy, 0.5),
    );
    expect(reports, isEmpty);
  });

  for (final (name, value, enabled) in [
    ('disables it in a turn', 5, false),
    ('sets a value', 9, true),
  ]) {
    testWidgets('a wheel shows its value where its app $name and swaps the '
        'controller in one build', (tester) async {
      final controllers = [
        for (var i = 0; i < 2; i++) FixedExtentScrollController(),
      ];
      for (final controller in controllers) {
        addTearDown(controller.dispose);
      }
      Widget wheel(int controller, int value, {bool enabled = true}) => _app(
        RawGlassWheel(
          itemCount: 30,
          looping: true,
          value: value,
          scrollController: controllers[controller],
          cylinder: const GlassPickerCylinder(height: 200, row: _row),
          onChanged: enabled ? (_) {} : null,
          rowBuilder: (context, row) => Text('$row'),
        ),
      );
      await tester.pumpWidget(wheel(0, 5));
      TestGesture? finger;
      if (!enabled) {
        finger = await tester.startGesture(
          tester.getCenter(find.byType(RawGlassWheel)),
        );
        await finger.moveBy(const Offset(0, -4 * _row));
        await tester.pump(const Duration(milliseconds: 16));
        expect(_shownRow(tester), isNot(5));
      }
      await tester.pumpWidget(wheel(1, value, enabled: enabled));
      await tester.pump(const Duration(milliseconds: 16));
      await finger?.up();
      await tester.pumpAndSettle();
      expect(controllers[1].selectedItem % 30, value);
    });
  }

  testWidgets('a looping wheel has no end: driven 10 000 rows back it shows '
      'the row, and a turn back over its first row counts a lap', (
    tester,
  ) async {
    final reports = <int>[];
    final rows = <(int, int)>[];
    final focus = await _focused(tester);
    final controller = FixedExtentScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        _Host(
          reports: reports,
          rows: rows,
          looping: true,
          focusNode: focus,
          scrollController: controller,
        ),
      ),
    );
    await tester.pump();
    controller.jumpToItem(-10000);
    await tester.pump();
    expect(find.text('0'), findsWidgets);
    expect(controller.selectedItem % 10, 0);
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(controller.selectedItem, -10001);
    expect(rows, [(9, -1)]);
    expect(reports, [9]);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(rows.last, (0, 1));
    expect(reports, [9, 0]);
  });

  testWidgets('a finger dragging the wheel shows dragged until it lifts; a '
      'touch that does not move past the slop does not', (tester) async {
    final states = WidgetStatesController({WidgetState.selected});
    addTearDown(states.dispose);
    final reports = <int>[];
    await tester.pumpWidget(
      _app(_Host(reports: reports, statesController: states)),
    );
    final center = tester.getCenter(find.byType(RawGlassWheel));
    final tap = await tester.startGesture(center);
    await tap.moveBy(const Offset(0, -4));
    await tester.pump();
    expect(states.value, {WidgetState.selected});
    await tap.up();
    await tester.pumpAndSettle();
    final drag = await tester.startGesture(center);
    for (var i = 0; i < 3; i++) {
      await drag.moveBy(const Offset(0, -20));
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(states.value, {WidgetState.selected, WidgetState.dragged});
    await drag.up();
    await tester.pump();
    expect(states.value, {WidgetState.selected});
    await tester.pumpAndSettle();
  });

  for (final (rate, rows, seconds) in const [
    // As measured: a fling that turned a date wheel of 32 point rows by 28
    // of them came to rest 2.59 s after the lift.
    (null, 28, 2.59),
    (ScrollDecelerationRate.fast, 12, 1),
  ]) {
    testWidgets('a fling at 1800 points a second carries the wheel $rows rows '
        'at ${rate == null ? 'its own' : 'the $rate'} deceleration', (
      tester,
    ) async {
      const row = 32.0;
      await tester.pumpWidget(
        _app(
          rate == null
              ? RawGlassWheel(
                  itemCount: 100,
                  looping: true,
                  value: 0,
                  onChanged: (_) {},
                  rowBuilder: (context, row) => Text('$row'),
                )
              : RawGlassWheel(
                  itemCount: 100,
                  looping: true,
                  value: 0,
                  onChanged: (_) {},
                  decelerationRate: rate,
                  rowBuilder: (context, row) => Text('$row'),
                ),
        ),
      );
      await tester.flingFrom(
        tester.getCenter(find.byType(RawGlassWheel)),
        const Offset(0, -60),
        1800,
      );
      final position = _controller(tester).position;
      final lifted = position.pixels;
      var rested = lifted;
      var frames = 0;
      while (position.isScrollingNotifier.value) {
        await tester.pump(const Duration(milliseconds: 10));
        // The app does not take the row, so the wheel goes back at the end.
        if (position.pixels > rested) rested = position.pixels;
        frames++;
      }
      expect((rested - lifted) / row, closeTo(rows, 0.75));
      expect(frames / 100, closeTo(seconds, 0.25));
    });
  }

  for (final looping in [false, true]) {
    testWidgets('a tap on a row of ${looping ? 'a looping' : 'a'} wheel turns '
        'the wheel to it in 0.3 s and tells the app once it rests', (
      tester,
    ) async {
      final haptics = MotionHapticRecorder();
      final reports = <int>[];
      await tester.pumpWidget(
        _app(
          _Host(reports: reports, start: 5, looping: looping),
          haptics: haptics,
        ),
      );
      var row = 5;
      for (final by in [1, -2, -1, 2]) {
        reports.clear();
        haptics.clear();
        final finger = await tester.startGesture(_drawnRow(tester, by));
        await finger.moveBy(const Offset(3, -4));
        await tester.pump(const Duration(milliseconds: 80));
        await finger.up();
        await tester.pump();
        for (var i = 0; i < 28; i++) {
          await tester.pump(const Duration(milliseconds: 10));
        }
        expect(reports, isEmpty);
        await tester.pump(const Duration(milliseconds: 40));
        await tester.pump();
        row += by;
        expect(reports, [row]);
        expect(_shownRow(tester), row);
        expect(haptics.played, List.filled(by.abs(), MotionHaptic.selection));
        await tester.pumpAndSettle();
        expect(reports, [row]);
      }
    });
  }

  testWidgets('a tap around the end of a looping wheel turns it on, and one '
      'past the end of another wheel does nothing', (tester) async {
    for (final looping in [true, false]) {
      final reports = <int>[];
      final rows = <(int, int)>[];
      await tester.pumpWidget(
        _app(
          _Host(
            key: ValueKey(looping),
            reports: reports,
            rows: rows,
            looping: looping,
          ),
        ),
      );
      await tester.tapAt(_drawnRow(tester, -1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(_controller(tester).offset, looping ? lessThan(0) : 0);
      await tester.pumpAndSettle();
      expect(reports, looping ? [9] : isEmpty);
      expect(rows, looping ? [(9, -1)] : isEmpty);
    }
  });

  // As measured on iOS 27.3: a wheel that comes to its first or last row at a
  // speed, how far it goes past it and when it is back within half a point.
  for (final (speed, past, seconds) in const [
    (1000.0, 34.0, 0.68),
    (500.0, 18.0, 0.60),
    (260.0, 8.7, 0.53),
    (240.0, 7.3, 0.52),
    (100.0, 3.7, 0.43),
  ]) {
    testWidgets('a wheel that comes to an end at $speed points a second goes '
        '$past past it and comes back in $seconds s', (tester) async {
      for (final last in [false, true]) {
        await tester.pumpWidget(
          _app(
            _Host(key: ValueKey(last), reports: const [], start: last ? 9 : 0),
          ),
        );
        final position =
            _controller(tester).position as ScrollPositionWithSingleContext;
        final end = position.pixels;
        position.goBallistic(last ? speed : -speed);
        await tester.pump();
        var furthest = 0.0;
        var back = 0;
        for (var i = 1; i <= 1000; i++) {
          await tester.pump(const Duration(milliseconds: 1));
          final off = (position.pixels - end) * (last ? 1 : -1);
          expect(off, greaterThan(-0.01));
          if (off > furthest) furthest = off;
          if (off > 0.5) back = i;
        }
        expect(furthest, closeTo(past, 1.3));
        expect(back / 1000, closeTo(seconds, 0.03));
        expect(position.pixels, end);
      }
    });
  }

  testWidgets('a wheel thrown past its last row tells the app once, as it '
      'comes to rest there', (tester) async {
    final reports = <int>[];
    final rows = <(int, int)>[];
    await tester.pumpWidget(
      _app(_Host(reports: reports, rows: rows, start: 6)),
    );
    await tester.flingFrom(
      tester.getCenter(find.byType(RawGlassWheel)),
      const Offset(0, -60),
      1200,
    );
    final position = _controller(tester).position;
    var furthest = 0.0;
    while (position.isScrollingNotifier.value) {
      expect(reports, isEmpty);
      await tester.pump(const Duration(milliseconds: 8));
      if (position.pixels > furthest) furthest = position.pixels;
    }
    await tester.pump();
    expect(furthest, greaterThan(9 * _row + 25));
    expect(position.pixels, 9 * _row);
    expect(reports, [9]);
    expect(rows, [(7, 0), (8, 0), (9, 0)]);
  });

  testWidgets('a wheel given other rows under the finger stands on its '
      "app's value and reports nothing more", (tester) async {
    final reports = <int>[];
    Widget wheel(int count) => _app(
      RawGlassWheel(
        itemCount: count,
        looping: true,
        value: 5,
        cylinder: const GlassPickerCylinder(height: 200, row: _row),
        onChanged: reports.add,
        rowBuilder: (context, row) => Text('$row'),
      ),
    );
    await tester.pumpWidget(wheel(10));
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(RawGlassWheel)),
    );
    await _turn(tester, finger, by: -96);
    expect(_shownRow(tester), greaterThan(5));
    await tester.pumpWidget(wheel(8));
    await tester.pump(const Duration(seconds: 1));
    await finger.up();
    await tester.pumpAndSettle();
    expect(_shownRow(tester), 5);
    expect(reports, isEmpty);
  });

  group('a wheel its app disables', () {
    // The wheel of an app that hears the rows in [reports] and takes them
    // where it [follows].
    Future<ValueNotifier<bool>> pump(
      WidgetTester tester,
      List<int> reports, {
      bool follows = true,
      WidgetStatesController? states,
    }) async {
      final enabled = ValueNotifier(true);
      addTearDown(enabled.dispose);
      var value = 2;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => ValueListenableBuilder(
              valueListenable: enabled,
              builder: (context, enabled, _) => RawGlassWheel(
                itemCount: 10,
                value: value,
                cylinder: const GlassPickerCylinder(height: 200, row: _row),
                statesController: states,
                onChanged: enabled
                    ? (row) {
                        reports.add(row);
                        if (follows) setState(() => value = row);
                      }
                    : null,
                rowBuilder: (context, row) => Text('$row'),
              ),
            ),
          ),
        ),
      );
      return enabled;
    }

    testWidgets('under a finger follows it on, rests on the nearest row and '
        'reports it once', (tester) async {
      final reports = <int>[];
      final states = WidgetStatesController();
      addTearDown(states.dispose);
      final enabled = await pump(tester, reports, states: states);
      final offset = _controller(tester);
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(RawGlassWheel)),
      );
      await _turn(tester, finger, by: -60);
      final before = offset.offset;
      enabled.value = false;
      await tester.pump();
      expect(offset.offset, before);
      expect(states.value, {WidgetState.disabled});
      await _turn(tester, finger, by: -90);
      expect(offset.offset, moreOrLessEquals(before + 90));
      await tester.pump(const Duration(milliseconds: 300));
      expect(reports, isEmpty);
      await finger.up();
      await tester.pumpAndSettle();
      expect(reports, [(offset.offset / _row).round()]);
      expect(_shownRow(tester), reports.single);
      expect(reports.single, greaterThan(4));

      await tester.dragFrom(
        tester.getCenter(find.byType(RawGlassWheel)),
        const Offset(0, 100),
      );
      await tester.pumpAndSettle();
      expect(reports, hasLength(1));
      expect(_shownRow(tester), reports.single);
    });

    testWidgets('under a finger that has not moved yet turns with it', (
      tester,
    ) async {
      final reports = <int>[];
      final enabled = await pump(tester, reports);
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(RawGlassWheel)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      enabled.value = false;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await _turn(tester, finger, by: -120);
      await tester.pump(const Duration(milliseconds: 300));
      await finger.up();
      await tester.pumpAndSettle();
      expect(reports, [5]);
      expect(_shownRow(tester), 5);
    });

    testWidgets('as it glides glides on, and a touch does not stop it', (
      tester,
    ) async {
      final reports = <int>[];
      final enabled = await pump(tester, reports);
      await tester.flingFrom(
        tester.getCenter(find.byType(RawGlassWheel)),
        const Offset(0, -60),
        400,
      );
      await tester.pump(const Duration(milliseconds: 50));
      enabled.value = false;
      await tester.pump();
      final at = _controller(tester).offset;
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(RawGlassWheel)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(_controller(tester).offset, greaterThan(at));
      await tester.pumpAndSettle();
      expect(reports, [_shownRow(tester)]);
      expect(reports.single, greaterThan(3));
      await finger.up();
      await tester.pumpAndSettle();
      expect(reports, hasLength(1));
    });

    testWidgets('and whose app does not take its last row goes back', (
      tester,
    ) async {
      final reports = <int>[];
      final enabled = await pump(tester, reports, follows: false);
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(RawGlassWheel)),
      );
      await _turn(tester, finger, by: -130);
      enabled.value = false;
      await tester.pump(const Duration(milliseconds: 300));
      await finger.up();
      await tester.pumpAndSettle();
      expect(reports, [5]);
      expect(_shownRow(tester), 2);
    });

    testWidgets('and enables again under the same finger hears the turn once', (
      tester,
    ) async {
      final reports = <int>[];
      final enabled = await pump(tester, reports);
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(RawGlassWheel)),
      );
      await _turn(tester, finger, by: -60);
      enabled.value = false;
      await tester.pump();
      await _turn(tester, finger, by: -30);
      enabled.value = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(reports, isEmpty);
      await _turn(tester, finger, by: -40);
      await tester.pump(const Duration(milliseconds: 300));
      await finger.up();
      await tester.pumpAndSettle();
      expect(reports, [5]);
      expect(_shownRow(tester), 5);
      await _drag(tester, 2);
      expect(reports, [5, 7]);
    });
  });

  testWidgets('a wheel whose app does not take the tapped row goes back', (
    tester,
  ) async {
    final reports = <int>[];
    await tester.pumpWidget(_app(_Host(reports: reports, follows: false)));
    await tester.tapAt(_drawnRow(tester, 2));
    await tester.pumpAndSettle();
    expect(reports, [2]);
    expect(_shownRow(tester), 0);
  });

  testWidgets('a tap that stops a moving wheel, whoever turned it, picks no '
      'row of its own', (tester) async {
    final reports = <int>[];
    final controller = FixedExtentScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        _Host(reports: reports, count: 60, scrollController: controller),
      ),
    );
    final below = _drawnRow(tester, 2);
    for (final turn in <Future<void> Function()>[
      () => tester.flingFrom(
        tester.getCenter(find.byType(RawGlassWheel)),
        const Offset(0, -80),
        1500,
      ),
      () => tester.tapAt(below),
      () async => unawaited(
        controller.animateToItem(
          controller.selectedItem + 9,
          duration: const Duration(milliseconds: 600),
          curve: Curves.linear,
        ),
      ),
    ]) {
      await turn();
      await tester.pumpMotionFrames(12);
      final stopped = controller.offset / _row;
      expect(stopped - stopped.round(), isNot(closeTo(0, 0.01)));
      await tester.tapAt(below);
      await tester.pumpAndSettle();
      expect((_shownRow(tester) - stopped).abs(), lessThanOrEqualTo(0.5));
    }
  });

  testWidgets('a touch that drags, is joined, taken or cancelled, or comes '
      'from another button is no tap', (tester) async {
    final reports = <int>[];
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => ListView(
          controller: scroll,
          scrollDirection: Axis.horizontal,
          children: [
            SizedBox(width: 100, child: _wheelBox(_Host(reports: reports))),
            const SizedBox(width: 2000),
          ],
        ),
      ),
    );
    final below = _drawnRow(tester, 1);

    final strayed = await tester.startGesture(below);
    await strayed.moveBy(const Offset(12, 0));
    await strayed.moveBy(const Offset(-12, 0));
    await strayed.up();
    await tester.pumpAndSettle();

    final first = await tester.startGesture(below);
    final second = await tester.startGesture(below);
    await first.up();
    await second.up();
    await tester.pumpAndSettle();

    final cancelled = await tester.startGesture(below);
    await cancelled.cancel();
    await tester.pumpAndSettle();

    await tester.tapAt(
      below,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();
    expect(reports, isEmpty);

    await tester.dragFrom(below, const Offset(-60, 0));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    expect(reports, isEmpty);

    await tester.tapAt(_drawnRow(tester, 1), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(reports, [1]);
  });

  testWidgets('a finger that rests on a row for longer than a tap takes and '
      'lifts leaves the wheel where it stands', (tester) async {
    final reports = <int>[];
    await tester.pumpWidget(_app(_Host(reports: reports)));
    var at = Duration.zero;
    for (final (held, expected) in [
      (400, [1]),
      (600, <int>[]),
      (1000, <int>[]),
    ]) {
      reports.clear();
      final from = _shownRow(tester);
      final finger = await tester.createGesture();
      await finger.down(_drawnRow(tester, 1), timeStamp: at);
      await tester.pump(Duration(milliseconds: held));
      at += Duration(milliseconds: held);
      await finger.up(timeStamp: at);
      at += const Duration(seconds: 1);
      await tester.pumpAndSettle();
      expect(reports, expected, reason: '$held ms');
      expect(_shownRow(tester), from + expected.length);
    }
  });

  testWidgets('a tap on the selected row, or on a wheel that is disabled, '
      'does nothing', (tester) async {
    final reports = <int>[];
    final rows = <(int, int)>[];
    await tester.pumpWidget(_app(_Host(reports: reports, rows: rows)));
    await tester.tapAt(_drawnRow(tester, 0));
    await tester.pumpAndSettle();
    expect(reports, isEmpty);
    expect(rows, isEmpty);

    await tester.pumpWidget(
      _app(
        RawGlassWheel(
          itemCount: 10,
          looping: true,
          value: 0,
          onChanged: null,
          rowBuilder: (context, row) => Text('$row'),
        ),
      ),
    );
    await tester.tapAt(_drawnRow(tester, 1));
    await tester.pumpAndSettle();
    expect(_shownRow(tester), 0);
  });
}
