import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(),
    child: GlassTestScope(
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: 370, child: child),
      ),
    ),
  ),
);

const _sizes = [
  'Zero',
  'One',
  'Two',
  'Three',
  'Four',
  'Five',
  'Six',
  'Seven',
  'Eight',
  'Nine',
  'Ten',
  'Eleven',
];

void main() {
  test('a wheel says that its value is one of its rows', () {
    expect(
      () => RawGlassWheel(
        itemCount: 2,
        looping: true,
        value: 2,
        onChanged: null,
        rowBuilder: (_, _) => const SizedBox(),
      ),
      throwsA(
        isA<AssertionError>().having(
          (error) => error.message,
          'message',
          contains('GlassPickerColumn'),
        ),
      ),
    );
  });

  for (final looping in [false, true]) {
    testWidgets('a wheel rests on a row to the point, however it is let go of '
        '(looping: $looping)', (tester) async {
      final scroll = FixedExtentScrollController(initialItem: 5);
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        _app(
          SizedBox(
            height: 216,
            child: RawGlassWheel(
              itemCount: _sizes.length,
              looping: looping,
              value: 5,
              scrollController: scroll,
              onChanged: (_) {},
              rowBuilder: (_, i) => Text(_sizes[i]),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final wheel = tester.getCenter(find.byType(RawGlassWheel));
      final row = tester
          .widget<ListWheelScrollView>(find.byType(ListWheelScrollView))
          .itemExtent;
      for (final (by, speed) in [
        for (var by = 0; by < 40; by += 3) (-20.0 - by, 0.0),
        for (var speed = 100.0; speed < 1500; speed += 170) ...[
          (60.0, speed),
          (-60.0, speed),
        ],
      ]) {
        if (speed == 0) {
          await tester.dragFrom(wheel, Offset(0, by));
        } else {
          await tester.flingFrom(wheel, Offset(0, by), speed);
        }
        await tester.pumpAndSettle();
        final at = scroll.offset / row;
        expect(at, moreOrLessEquals(at.roundToDouble(), epsilon: 1e-6));
      }
    });
  }

  testWidgets('a 370 point picker is 216 tall, its band 352 x 34 at 9, 91, '
      'and its rows sit on the cylinder around it', (tester) async {
    await tester.pumpWidget(
      _app(
        GlassPicker(
          columns: [
            GlassPickerColumn(titles: _sizes, value: 4, onChanged: (_) {}),
          ],
        ),
      ),
    );
    expect(tester.getSize(find.byType(GlassPicker)), const Size(370, 216));
    expect(
      find.byType(GlassWheelFrame),
      paints..something((method, arguments) {
        if (method != #drawRSuperellipse) return false;
        final band = arguments[0] as RSuperellipse;
        return band.outerRect == const Rect.fromLTWH(9, 91, 352, 34) &&
            band.tlRadiusX >= 17;
      }),
    );
    final middle = tester.getCenter(find.text('Four')).dy;
    expect(middle, moreOrLessEquals(108, epsilon: 0.5));
    // Picker passport: the rows next to the band centered 31.3 and 58.2
    // points from its middle, the next 77.6 and 87.1 (the month wheel's),
    // in UIKit's perspective.
    for (final (title, offset) in [
      ('Five', 31.3),
      ('Three', -31.3),
      ('Six', 58.2),
      ('Two', -58.2),
      ('Seven', 77.6),
      ('Eight', 87.1),
    ]) {
      expect(
        tester.getCenter(find.text(title)).dy - middle,
        moreOrLessEquals(offset, epsilon: 0.35),
        reason: title,
      );
    }
    final wheel = tester.widget<ListWheelScrollView>(
      find.byType(ListWheelScrollView),
    );
    expect(wheel.perspective, GlassPickerCylinder.perspective);
    final text = tester.widget<Text>(find.text('Four'));
    expect(text.style!.fontSize, 21);
  });

  testWidgets('three wheels are 114 wide, 5 apart, inside 9 from each side', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        GlassPicker(
          columns: [
            for (var i = 0; i < 3; i++)
              GlassPickerColumn(titles: _sizes, value: 4, onChanged: (_) {}),
          ],
        ),
      ),
    );
    expect(find.byType(RawGlassWheel), findsNWidgets(3));
    final rects = [
      for (final element in find.byType(RawGlassWheel).evaluate())
        tester.getRect(find.byWidget(element.widget)),
    ];
    expect(rects.map((r) => r.left), [9, 128, 247]);
    expect(rects.map((r) => r.width), everyElement(114));
  });

  testWidgets('a finger turns a wheel to a row and it reports it; a column '
      'without onChanged stays', (tester) async {
    var value = 4;
    final picked = <int>[];
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => GlassPicker(
            columns: [
              GlassPickerColumn(
                titles: _sizes,
                value: value,
                onChanged: (next) {
                  picked.add(next);
                  setState(() => value = next);
                },
              ),
            ],
          ),
        ),
      ),
    );
    await tester.drag(find.text('Four'), const Offset(0, -64));
    await tester.pumpAndSettle();
    expect(picked, hasLength(1));
    expect(value, greaterThan(4));

    await tester.pumpWidget(
      _app(
        const GlassPicker(
          columns: [GlassPickerColumn(titles: _sizes, value: 4)],
        ),
      ),
    );
    final before = tester.getCenter(find.text('Four'));
    await tester.drag(find.text('Four'), const Offset(0, -64));
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('Four')), before);
  });

  testWidgets('a column given a width as it turns turns on', (tester) async {
    Widget picker({double? width}) => GlassTestApp(
      home: Center(
        child: GlassPicker(
          columns: [
            GlassPickerColumn(
              titles: _sizes,
              value: 1,
              width: width,
              onChanged: (_) {},
            ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(picker());
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(GlassPicker)),
    );
    await finger.moveBy(const Offset(0, -20));
    await finger.moveBy(const Offset(0, -20));
    await tester.pump();
    double turned() => tester
        .state<ScrollableState>(find.bySubtype<Scrollable>())
        .position
        .pixels;
    final before = turned();
    expect(before, greaterThan(32));
    await tester.pumpWidget(picker(width: 120));
    expect(turned(), before);
    await finger.moveBy(const Offset(0, -20));
    await tester.pump();
    expect(turned(), before + 20);
    await finger.up();
    await tester.settleMotion();
  });

  testWidgets("a column's width is its own; the others share what is left", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const GlassPicker(
          columns: [
            GlassPickerColumn(titles: _sizes, value: 1, width: 100),
            GlassPickerColumn(titles: _sizes, value: 2),
            GlassPickerColumn(titles: _sizes, value: 3),
          ],
        ),
      ),
    );
    final wheels = find.byType(RawGlassWheel);
    expect(
      [
        for (var i = 0; i < 3; i++) tester.getRect(wheels.at(i)).left,
      ],
      [9, 114, 240],
    );
    expect(
      [
        for (var i = 0; i < 3; i++) tester.getSize(wheels.at(i)).width,
      ],
      [100, 121, 121],
    );
  });

  testWidgets('a built row keeps its own size in the band', (tester) async {
    await tester.pumpWidget(
      _app(
        GlassPicker(
          columns: [
            GlassPickerColumn.builder(
              itemCount: 12,
              value: 4,
              onChanged: (_) {},
              rowLabel: (row) => 'Swatch $row',
              itemBuilder: (context, row) => SizedBox(
                key: ValueKey(row),
                width: 200,
                height: 30,
              ),
            ),
          ],
        ),
      ),
    );
    expect(tester.getSize(find.byKey(const ValueKey(4))), const Size(200, 30));
  });
}
