import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// The date pickers have one size, as UIKit's. In a place wider than it, as
// a row that stretches gives them, they stand in the middle of it, and in a
// narrower one, as a card on a 320 point window, they are drawn smaller.

final _day = DateTime(2026, 9, 16, 9, 41);

final _pickers = <String, (Size, Widget)>{
  'the calendar': (
    const Size(320, 332),
    GlassDatePicker(value: _day, today: _day, onChanged: (_) {}),
  ),
  'the time wheels': (
    const Size(232, 204),
    GlassTimePicker(value: _day, onChanged: (_) {}),
  ),
  'the count-down wheels': (
    const Size(320, 216),
    GlassCountDownPicker(
      value: const Duration(hours: 1, minutes: 30),
      onChanged: (_) {},
    ),
  ),
  'the month and year wheels': (
    const Size(288, 216),
    GlassMonthYearPicker(value: _day, onChanged: (_) {}),
  ),
};

Future<void> _pump(WidgetTester tester, Widget child, {double? width}) =>
    tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFFFFFFFF),
        builder: (context, _) => GlassTestScope(
          child: Center(
            child: width == null ? child : SizedBox(width: width, child: child),
          ),
        ),
      ),
    );

// Where the picker draws its texts.
Rect _drawn(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((text) => tester.getRect(find.byWidget(text)))
    .reduce((all, one) => all.expandToInclude(one));

void main() {
  for (final MapEntry(key: name, value: (size, picker)) in _pickers.entries) {
    testWidgets('$name keep their size where they have room, and stand in '
        'the middle of a wider place', (tester) async {
      await _pump(tester, picker);
      final type = find.byWidget(picker);
      expect(tester.getSize(type), size);
      final alone = _drawn(tester).shift(-tester.getTopLeft(type));

      await _pump(tester, picker, width: 500);
      expect(tester.getSize(type), Size(500, size.height));
      final stretched = _drawn(tester).shift(-tester.getTopLeft(type));
      final side = (500 - size.width) / 2;
      expect(stretched.left, moreOrLessEquals(side + alone.left));
      expect(stretched.right, moreOrLessEquals(side + alone.right));
    });

    testWidgets('$name fit a place narrower than they are', (tester) async {
      await _pump(tester, picker, width: 200);
      expect(tester.takeException(), isNull);
      final box = tester.getRect(find.byWidget(picker));
      final drawn = _drawn(tester);
      expect(drawn.left, greaterThanOrEqualTo(box.left));
      expect(drawn.right, lessThanOrEqualTo(box.right));
      expect(box.height, lessThan(size.height));
    });
  }

  testWidgets('the calendar a compact picker opens fits the narrowest window', (
    tester,
  ) async {
    const GlassTestWindow('320 x 568', size: Size(320, 568)).apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassCompactDatePicker(value: _day, onChanged: (_) {}),
        ),
      ),
    );
    await tester.tapAt(tester.getCenter(find.byType(GlassCompactDatePicker)));
    await tester.settleMotion();
    final calendar = tester.getRect(find.byType(GlassDatePicker));
    expect(calendar.left, greaterThanOrEqualTo(16));
    expect(calendar.right, lessThanOrEqualTo(320 - 16));
    // The last day of a week is there to tap.
    await tester.tapAt(tester.getCenter(find.text('19')));
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
  });
}
