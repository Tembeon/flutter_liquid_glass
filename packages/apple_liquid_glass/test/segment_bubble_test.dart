import 'dart:ui' show Tristate;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _largest = TextScaler.linear(53 / 17);
const _names = ['Day', 'Week', 'Month'];
const _fiveNames = ['One', 'Two', 'Three', 'Four', 'Five'];

List<GlassSegment<int>> _segments({Set<int> disabled = const {}}) => [
  for (final (index, name) in _names.indexed)
    GlassSegment(
      value: index,
      label: Text(name),
      enabled: !disabled.contains(index),
    ),
];

Finder get _control => find.byType(GlassSegmentedControl<int>);
Finder get _bubble => find.byType(RawGlassPopover);

Finder _inBubble(Finder finder) =>
    find.descendant(of: _bubble, matching: finder);

Finder _row(String name) =>
    _inBubble(find.widgetWithText(RawGlassButton, name));

Rect _rowRect(WidgetTester tester, String name) => tester.getRect(_row(name));

Finder get _capsule => _inBubble(
  find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        switch (widget.decoration) {
          ShapeDecoration(shape: StadiumBorder()) => true,
          _ => false,
        },
  ),
);

Offset _segment(WidgetTester tester, int index) {
  final rect = tester.getRect(_control);
  return Offset(
    rect.left + rect.width * (index + 0.5) / 3,
    rect.center.dy,
  );
}

Future<void> _frames(WidgetTester tester, double seconds) =>
    tester.pumpMotionFrames(
      (seconds * Duration.microsecondsPerSecond / glassPumpStep.inMicroseconds)
          .ceil(),
    );

Future<void> _slide(
  WidgetTester tester,
  TestGesture finger,
  Offset from,
  Offset to,
) async {
  for (var step = 1; step <= 10; step++) {
    await finger.moveTo(Offset.lerp(from, to, step / 10)!);
    await tester.pump(glassPumpStep);
  }
}

Future<void> _open(WidgetTester tester, {int at = 0}) async {
  final finger = await tester.startGesture(_segment(tester, at));
  await _frames(tester, 0.8);
  await finger.up();
  await tester.settleMotion();
  expect(_bubble, findsOneWidget);
}

void main() {
  final picked = <int>[];
  final again = <int>[];
  setUp(() {
    picked.clear();
    again.clear();
  });

  Widget app({
    int? initial = 0,
    List<GlassSegment<int>>? segments,
    Alignment alignment = Alignment.center,
    TextScaler textScaler = _largest,
    double width = 300,
    bool enabled = true,
    TextDirection direction = TextDirection.ltr,
    GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),
    GlassSegmentedControlStyle? style,
    Widget Function(Widget control)? around,
  }) {
    var value = initial;
    final control = StatefulBuilder(
      builder: (context, setState) => SizedBox(
        width: width,
        child: GlassSegmentedControl<int>(
          segments: segments ?? _segments(),
          value: value,
          semanticLabel: 'Span',
          style: style,
          onChanged: enabled
              ? (next) {
                  picked.add(next);
                  setState(() => value = next);
                }
              : null,
          onReselected: enabled ? again.add : null,
        ),
      ),
    );
    return GlassTestApp(
      key: UniqueKey(),
      traits: traits,
      textDirection: direction,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: child!,
      ),
      home: Align(
        alignment: alignment,
        child: around?.call(control) ?? control,
      ),
    );
  }

  Rect list(WidgetTester tester) =>
      tester.getRect(_inBubble(find.byType(ListView)));

  testWidgets('a held control opens its segments in a bubble with the arrow at '
      'its middle, 0.57 seconds from contact', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    for (var at = 0; at < 3; at++) {
      await tester.pumpWidget(app());
      await tester.settleMotion();
      final finger = await tester.startGesture(_segment(tester, at));
      await _frames(tester, 0.55);
      expect(_bubble, findsNothing);
      await _frames(tester, 0.04);
      expect(_bubble, findsOneWidget);
      await tester.settleMotion();
      final control = tester.getRect(_control);
      final rows = [for (final name in _names) _rowRect(tester, name)];
      for (final rect in rows) {
        expect(rect.center.dx, moreOrLessEquals(control.center.dx));
      }
      expect(rows.last.bottom, moreOrLessEquals(control.top - 13));
      expect(rows[1].top, rows[0].bottom);
      expect(rows[2].top, rows[1].bottom);
      expect(
        tester.getRect(_capsule),
        rectMoreOrLessEquals(
          const EdgeInsets.symmetric(
            horizontal: 28 / 3,
            vertical: 14 / 3,
          ).deflateRect(rows[0]),
        ),
      );
      await finger.up();
      await tester.settleMotion();
      expect(_bubble, findsOneWidget);
      expect(picked, isEmpty);
    }
  });

  testWidgets('the rows are as tall as a line of body text and 16 points, and '
      'as wide as the widest title, selected, and 41', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    for (final (body, height) in [(28.0, 50.0), (40.0, 64.0), (53.0, 80.0)]) {
      await tester.pumpWidget(app(textScaler: TextScaler.linear(body / 17)));
      await tester.settleMotion();
      await _open(tester);
      final widest = tester.widget<Text>(_inBubble(find.text('Month')));
      expect(widest.style!.fontSize, 17);
      expect(widest.style!.fontWeight, FontWeight.w400);
      expect(
        tester.widget<Text>(_inBubble(find.text('Day'))).style!.fontWeight,
        FontWeight.w600,
      );
      final painter = TextPainter(
        text: TextSpan(
          style: widest.style!.copyWith(fontWeight: FontWeight.w600),
          text: 'Month',
        ),
        textScaler: TextScaler.linear(body / 17),
        textDirection: TextDirection.ltr,
      )..layout();
      for (final name in _names) {
        final size = _rowRect(tester, name).size;
        expect(size.height, height);
        expect(size.width, moreOrLessEquals(painter.width + 41, epsilon: 0.1));
      }
      painter.dispose();
    }
  });

  testWidgets('the bubble stands below the control where there is no room '
      'above, and in the window at its side', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(app(alignment: const Alignment(0, -0.6)));
    await tester.settleMotion();
    await _open(tester);
    final control = tester.getRect(_control);
    expect(_rowRect(tester, 'Day').top, moreOrLessEquals(control.bottom + 13));

    await tester.pumpWidget(app(alignment: Alignment.centerRight, width: 150));
    await tester.settleMotion();
    await _open(tester);
    expect(_rowRect(tester, 'Day').right, moreOrLessEquals(402 - 28));
  });

  testWidgets("the bubble of a control at the window's side stands 28 points "
      'from it at every size', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    for (final text in const [28, 40, 53]) {
      for (final width in const [90.0, 200.0]) {
        for (final side in const [
          Alignment.centerLeft,
          Alignment.centerRight,
        ]) {
          await tester.pumpWidget(
            app(
              textScaler: TextScaler.linear(text / 17),
              alignment: side,
              width: width,
            ),
          );
          await tester.settleMotion();
          await _open(tester, at: 1);
          final row = _rowRect(tester, 'Month');
          final edge = side == Alignment.centerLeft
              ? row.left
              : 402 - row.right;
          expect(
            edge,
            moreOrLessEquals(28),
            reason: '$text points of text over a control $width wide',
          );
        }
      }
    }
  });

  testWidgets('it grows out of the tip of its arrow in 0.17 seconds from 0.55 '
      'of its size, and only fades under Reduce Motion', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    for (final reduceMotion in [false, true]) {
      await tester.pumpWidget(
        app(traits: GlassTraitsOverrideData(reduceMotion: reduceMotion)),
      );
      await tester.settleMotion();
      final finger = await tester.startGesture(_segment(tester, 1));
      while (_bubble.evaluate().isEmpty) {
        await tester.pump(glassPumpStep);
      }
      final shares = <double>[];
      for (var i = 0; i < 24; i++) {
        final box = tester.renderObject<RenderBox>(_row('Day'));
        final edge = box.localToGlobal(Offset(box.size.width, 0));
        shares.add(
          (edge - box.localToGlobal(Offset.zero)).distance / box.size.width,
        );
        await tester.pump(glassPumpStep);
      }
      if (reduceMotion) {
        expect(shares, everyElement(moreOrLessEquals(1)));
      } else {
        expect(shares.first, inInclusiveRange(0.54, 0.6));
        for (final (index, share) in shares.indexed.skip(1)) {
          expect(share, greaterThanOrEqualTo(shares[index - 1] - 1e-9));
        }
        expect(shares[9], lessThan(1));
        expect(shares[11], moreOrLessEquals(1));
        expect(shares.last, moreOrLessEquals(1));
      }
      await finger.up();
      await tester.settleMotion();
    }
  });

  testWidgets('the finger that opened it has nothing more to say', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(app());
    await tester.settleMotion();
    final at = _segment(tester, 0);
    final finger = await tester.startGesture(at);
    await _frames(tester, 0.8);
    await _slide(tester, finger, at, _segment(tester, 2));
    final row = _rowRect(tester, 'Week').center;
    await _slide(tester, finger, _segment(tester, 2), row);
    expect(
      tester.getRect(_capsule).center,
      _rowRect(tester, 'Day').center,
    );
    await finger.up();
    await _frames(tester, 13);
    expect(_bubble, findsOneWidget);
    expect(picked, isEmpty);
    expect(again, isEmpty);
  });

  testWidgets('a tap on a row selects its segment as it lifts and closes, and '
      'one anywhere else only closes', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(app());
    await tester.settleMotion();

    await _open(tester);
    final row = _rowRect(tester, 'Week');
    final finger = await tester.startGesture(row.center);
    await _frames(tester, 0.1);
    expect(picked, isEmpty);
    await finger.up();
    expect(picked, [1]);
    await tester.pump(glassPumpStep);
    expect(
      tester.getRect(_capsule).center.dy,
      greaterThan(_rowRect(tester, 'Day').bottom),
    );
    await tester.settleMotion();
    expect(_bubble, findsNothing);

    await _open(tester);
    expect(
      tester.getRect(_capsule).center,
      _rowRect(tester, 'Week').center,
    );
    await tester.tapAt(_segment(tester, 2));
    await tester.settleMotion();
    expect(_bubble, findsNothing);

    await _open(tester);
    await tester.tapAt(const Offset(20, 800));
    await tester.settleMotion();
    expect(_bubble, findsNothing);
    expect(picked, [1]);
    expect(again, isEmpty);

    await _open(tester);
    await tester.tapAt(_rowRect(tester, 'Week').center);
    await tester.settleMotion();
    expect(_bubble, findsNothing);
    expect(picked, [1]);
    expect(again, [1]);
  });

  testWidgets('a finger that slides from one row to another does nothing', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(app());
    await tester.settleMotion();
    await _open(tester);
    final from = _rowRect(tester, 'Day').center;
    final to = _rowRect(tester, 'Month').center;
    final finger = await tester.startGesture(from);
    await _slide(tester, finger, from, to);
    await finger.up();
    await tester.settleMotion();
    expect(_bubble, findsOneWidget);
    expect(picked, isEmpty);
    expect(again, isEmpty);
  });

  testWidgets('a disabled segment is pale in the bubble, opens it and selects '
      'nothing', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(app(segments: _segments(disabled: {1})));
    await tester.settleMotion();
    await _open(tester, at: 1);
    Color color(String name) =>
        tester.widget<Text>(_inBubble(find.text(name))).style!.color!;
    expect(color('Day').a, 1);
    expect(color('Week').a, moreOrLessEquals(0.3, epsilon: 0.005));
    await tester.tapAt(_rowRect(tester, 'Week').center);
    await tester.settleMotion();
    expect(_bubble, findsOneWidget);
    expect(picked, isEmpty);
  });

  testWidgets('a segment with an icon has it in its row, grown with the text', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    const star = IconData(0x2605);
    await tester.pumpWidget(
      app(
        segments: const [
          GlassSegment(value: 0, label: Text('Day')),
          GlassSegment(
            value: 1,
            label: Icon(star, size: 20),
            semanticLabel: 'Star',
          ),
        ],
      ),
    );
    await tester.settleMotion();
    await _open(tester);
    final drawn = tester.getRect(_inBubble(find.byIcon(star)));
    expect(drawn.width, moreOrLessEquals(53 * 1.19, epsilon: 0.1));
    expect(drawn.center.dy - _rowRect(tester, 'Day').center.dy, 80);
    await tester.tapAt(drawn.center);
    await tester.settleMotion();
    expect(picked, [1]);
  });

  testWidgets('an image grows from its size in its segment, by the text size, '
      'and its row and the bubble with it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    const sizes = [Size(20, 20), Size(40, 24), Size(16, 30)];
    for (final (text, scale) in [
      (28, 1.5),
      (33, 1.8),
      (40, 2.2),
      (47, 2.5),
      (53, 3.0),
    ]) {
      await tester.pumpWidget(
        app(
          textScaler: TextScaler.linear(text / 17),
          segments: [
            for (final (index, size) in sizes.indexed)
              GlassSegment(
                value: index,
                label: SizedBox.fromSize(key: ValueKey(size), size: size),
              ),
          ],
        ),
      );
      await tester.settleMotion();
      await _open(tester);
      final bubble = list(tester);
      expect(bubble.width, moreOrLessEquals(40 * scale + 40));
      var top = bubble.top;
      for (final size in sizes) {
        final drawn = tester.getRect(_inBubble(find.byKey(ValueKey(size))));
        expect(drawn.width, moreOrLessEquals(size.width * scale));
        expect(drawn.height, moreOrLessEquals(size.height * scale));
        final height = size.height * scale + 16;
        expect(drawn.center.dx, moreOrLessEquals(bubble.center.dx));
        expect(drawn.center.dy, moreOrLessEquals(top + height / 2));
        top += height;
      }
      expect(bubble.bottom, moreOrLessEquals(top));
    }
  });

  testWidgets('an image that takes another size meanwhile does in the open '
      'bubble', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final side = ValueNotifier<double>(0);
    addTearDown(side.dispose);
    await tester.pumpWidget(
      app(
        segments: [
          const GlassSegment(value: 0, label: Text('Day')),
          GlassSegment(
            value: 1,
            label: ValueListenableBuilder(
              valueListenable: side,
              builder: (context, side, _) => SizedBox.square(
                key: const Key('image'),
                dimension: side,
              ),
            ),
          ),
        ],
      ),
    );
    await tester.settleMotion();
    await _open(tester);
    side.value = 20;
    await tester.settleMotion();
    expect(
      tester.getSize(_inBubble(find.byKey(const Key('image')))),
      const Size.square(20),
    );
    expect(
      tester.getRect(_inBubble(find.byKey(const Key('image')))).size,
      const Size.square(60),
    );
    expect(list(tester).height, moreOrLessEquals(80 + 76));
  });

  testWidgets('a label of several widgets grows as it stands in its segment', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    for (final selected in [0, 1]) {
      await tester.pumpWidget(
        app(
          initial: selected,
          segments: [
            const GlassSegment(value: 0, label: Text('Day')),
            GlassSegment(
              value: 1,
              label: Builder(
                builder: (context) => const Row(
                  key: Key('label'),
                  mainAxisSize: MainAxisSize.min,
                  children: [Icon(IconData(0x2605), size: 14), Text('Week')],
                ),
              ),
            ),
          ],
        ),
      );
      await tester.settleMotion();
      final own = tester.getSize(
        find
            .descendant(
              of: _control,
              matching: find.byKey(const Key('label')),
            )
            .first,
      );
      await _open(tester);
      final drawn = tester.getRect(_inBubble(find.byKey(const Key('label'))));
      expect(drawn.width, moreOrLessEquals(own.width * 3));
      expect(drawn.height, moreOrLessEquals(own.height * 3));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('text that gets smaller under an open bubble leaves an image no '
      'smaller than in its segment', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final text = ValueNotifier<double>(53);
    addTearDown(text.dispose);
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: text,
        builder: (context, text, _) => GlassTestApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(text / 17)),
            child: child!,
          ),
          home: Center(
            child: GlassSegmentedControl<int>(
              segments: const [
                GlassSegment(value: 0, label: Text('Day')),
                GlassSegment(
                  value: 1,
                  label: SizedBox.square(key: Key('image'), dimension: 20),
                ),
              ],
              value: 0,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    await _open(tester);
    for (final (size, side) in [(28, 30), (17, 20), (14, 20), (53, 60)]) {
      text.value = size.toDouble();
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(_inBubble(find.byKey(const Key('image')))).width,
        moreOrLessEquals(side.toDouble()),
        reason: '$size points of text',
      );
    }
  });

  testWidgets('a control whose segments act as buttons shows the pressed one, '
      'and its row presses it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: _largest),
          child: child!,
        ),
        home: Center(
          child: SizedBox(
            width: 300,
            child: GlassSegmentedControl<int>.momentary(
              segments: _segments(),
              onChanged: picked.add,
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    await _open(tester, at: 2);
    expect(picked, [2]);
    expect(
      tester.getRect(_capsule).center,
      _rowRect(tester, 'Month').center,
    );
    await tester.tapAt(_rowRect(tester, 'Day').center);
    await tester.settleMotion();
    expect(_bubble, findsNothing);
    expect(picked, [2, 0]);
  });

  testWidgets('at other text sizes, disabled, with no navigator, and where the '
      'finger moves first, no bubble opens', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(app(textScaler: const TextScaler.linear(23 / 17)));
    await tester.settleMotion();
    var finger = await tester.startGesture(_segment(tester, 1));
    await _frames(tester, 1);
    expect(_bubble, findsNothing);
    await finger.up();
    await tester.settleMotion();
    expect(picked, [1]);

    picked.clear();
    await tester.pumpWidget(app(enabled: false));
    await tester.settleMotion();
    finger = await tester.startGesture(_segment(tester, 1));
    await _frames(tester, 1);
    expect(_bubble, findsNothing);
    await finger.up();

    await tester.pumpWidget(app());
    await tester.settleMotion();
    final at = _segment(tester, 0);
    finger = await tester.startGesture(at);
    await _slide(tester, finger, at, _segment(tester, 2));
    await _frames(tester, 1);
    expect(_bubble, findsNothing);
    await finger.up();
    await tester.settleMotion();
    expect(picked, [2]);

    picked.clear();
    await tester.pumpWidget(
      app(
        around: (control) => ListView(
          children: [
            const SizedBox(height: 300),
            control,
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    final start = _segment(tester, 1);
    finger = await tester.startGesture(start);
    await _slide(tester, finger, start, start - const Offset(0, 80));
    await _frames(tester, 1);
    expect(_bubble, findsNothing);
    await finger.up();
    await tester.settleMotion();
    expect(picked, isEmpty);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(textScaler: _largest),
          child: Center(
            child: SizedBox(
              width: 300,
              child: GlassSegmentedControl<int>(
                segments: _segments(),
                value: 0,
                onChanged: picked.add,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    finger = await tester.startGesture(_segment(tester, 1));
    await _frames(tester, 1);
    await finger.up();
    await tester.settleMotion();
    expect(picked, [1]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('what the app changes meanwhile shows in the open bubble, and '
      'one whose control is gone selects nothing', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final names = ValueNotifier<List<String>?>(const ['Day', 'Week']);
    addTearDown(names.dispose);
    await tester.pumpWidget(
      app(
        around: (_) => ValueListenableBuilder(
          valueListenable: names,
          builder: (context, names, _) => names == null
              ? const SizedBox.shrink()
              : SizedBox(
                  width: 300,
                  child: GlassSegmentedControl<int>(
                    segments: [
                      for (final (index, name) in names.indexed)
                        GlassSegment(value: index, label: Text(name)),
                    ],
                    value: 0,
                    onChanged: picked.add,
                  ),
                ),
        ),
      ),
    );
    await tester.settleMotion();
    await _open(tester);
    names.value = const ['Day', 'Month', 'Year'];
    await tester.settleMotion();
    expect(_row('Week'), findsNothing);
    expect(_row('Month'), findsOneWidget);
    expect(_row('Year'), findsOneWidget);

    names.value = null;
    await tester.settleMotion();
    if (_bubble.evaluate().isNotEmpty) {
      await tester.tapAt(_rowRect(tester, 'Month').center);
      await tester.settleMotion();
    }
    expect(_bubble, findsNothing);
    expect(picked, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a choice that leaves the page pops the page', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(app());
    await tester.settleMotion();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      GlassPageRoute<void>(
        builder: (context) => Center(
          child: SizedBox(
            width: 300,
            child: GlassSegmentedControl<int>(
              segments: _segments(),
              value: 0,
              onChanged: (_) => Navigator.pop(context),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final control = tester.getRect(_control.last);
    final finger = await tester.startGesture(control.center);
    await _frames(tester, 0.8);
    await finger.up();
    await tester.settleMotion();
    await tester.tapAt(_rowRect(tester, 'Month').center);
    await tester.settleMotion();
    expect(_bubble, findsNothing);
    expect(navigator.canPop(), isFalse);
  });

  List<GlassSegment<int>> five() => [
    for (final (index, name) in _fiveNames.indexed)
      GlassSegment(value: index, label: Text(name)),
  ];
  Widget high({int? initial = 0}) => app(
    segments: five(),
    initial: initial,
    alignment: Alignment.topCenter,
    around: (control) =>
        Padding(padding: const EdgeInsets.only(top: 92), child: control),
  );
  testWidgets('rows that do not all fit keep their height and scroll, down to '
      '8 points from the bottom of the window', (tester) async {
    GlassTestWindows.duoCoverLandscapeCameraLeft.apply(tester);
    await tester.pumpWidget(high());
    await tester.settleMotion();
    final control = tester.getRect(_control);
    await _open(tester);
    expect(list(tester).top, moreOrLessEquals(control.bottom + 13));
    expect(list(tester).bottom, 466 - 8);
    expect(_rowRect(tester, 'One').top, list(tester).top);
    for (final name in _fiveNames) {
      expect(_rowRect(tester, name).height, 80);
    }

    final from = _rowRect(tester, 'Three').center;
    final finger = await tester.startGesture(from);
    await _slide(tester, finger, from, from - const Offset(0, 200));
    await _frames(tester, 0.2);
    await finger.up();
    await tester.settleMotion();
    expect(_bubble, findsOneWidget);
    expect(picked, isEmpty);
    expect(
      _rowRect(tester, 'Five').bottom,
      moreOrLessEquals(list(tester).bottom),
    );
    await tester.tapAt(_rowRect(tester, 'Five').center);
    await tester.settleMotion();
    expect(_bubble, findsNothing);
    expect(picked, [4]);
  });

  testWidgets('rows that do not all fit open with the middle of the selected '
      'one in sight, from the first frame', (tester) async {
    GlassTestWindows.duoCoverLandscapeCameraLeft.apply(tester);
    for (final (selected, scrolled) in [
      (0, 0),
      (2, 0),
      (3, 0),
      (4, 39),
      (null, 0),
    ]) {
      await tester.pumpWidget(high(initial: selected));
      await tester.settleMotion();
      final finger = await tester.startGesture(_segment(tester, 1));
      while (_bubble.evaluate().isEmpty) {
        await tester.pump(glassPumpStep);
      }
      double offset() => tester
          .widget<ListView>(_inBubble(find.byType(ListView)))
          .controller!
          .offset;
      expect(offset(), moreOrLessEquals(scrolled.toDouble()));
      await finger.up();
      await tester.settleMotion();
      expect(offset(), moreOrLessEquals(scrolled.toDouble()));
    }
  });

  testWidgets('the bubble keeps clear of a keyboard', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    tester.view.viewInsets = FakeViewPadding(
      bottom: 336 * tester.view.devicePixelRatio,
    );
    await tester.pumpWidget(app(alignment: const Alignment(0, -0.6)));
    await tester.settleMotion();
    await _open(tester);
    expect(_rowRect(tester, 'Month').bottom, lessThanOrEqualTo(874 - 336));
  });

  testWidgets('long titles keep to the width of the window', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    const long = 'The whole of last year';
    await tester.pumpWidget(
      app(
        segments: const [
          GlassSegment(value: 0, label: Text(long)),
          GlassSegment(value: 1, label: Text('Now')),
        ],
      ),
    );
    await tester.settleMotion();
    await _open(tester);
    final row = _rowRect(tester, long);
    expect(row.left, greaterThanOrEqualTo(28));
    expect(row.right, lessThanOrEqualTo(402 - 28));
    expect(
      tester.getRect(_inBubble(find.text(long))).width,
      lessThan(row.width),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the capsule and the titles take the colors of the control', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    const thumb = Color(0xFF0A84FF);
    const text = Color(0xFF123456);
    await tester.pumpWidget(
      app(
        style: GlassSegmentedControl.styleFrom(
          thumbColor: thumb,
          foregroundColor: text,
        ),
      ),
    );
    await tester.settleMotion();
    await _open(tester);
    expect(
      (tester.widget<DecoratedBox>(_capsule).decoration as ShapeDecoration)
          .color,
      thumb,
    );
    expect(
      tester.widget<Text>(_inBubble(find.text('Week'))).style!.color,
      text,
    );
  });

  testWidgets('a screen reader hears the bubble as the control, its rows as '
      'the segments, and no long press on these', (tester) async {
    final semantics = tester.ensureSemantics();
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(app());
    await tester.settleMotion();
    for (final name in _names) {
      final data = find.semantics
          .byLabel(name)
          .evaluate()
          .single
          .getSemanticsData();
      expect(data.hasAction(SemanticsAction.longPress), isFalse);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
    }
    await _open(tester);
    for (final name in _names) {
      final data = find.semantics
          .byLabel(name)
          .evaluate()
          .single
          .getSemanticsData();
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.flagsCollection.isButton, isTrue);
      expect(
        data.flagsCollection.isSelected,
        name == 'Day' ? Tristate.isTrue : Tristate.isFalse,
      );
    }
    semantics.dispose();
  });
}
