import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child, Brightness brightness) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => GlassScope(
    renderer: const FlatGlassRenderer(),
    traits: GlassTraitsOverrideData(brightness: brightness),
    child: child!,
  ),
  home: Center(child: child),
);

// The colour of the one capsule [of] draws: a wheel's band, or a compact
// picker's label.
Color _capsule(WidgetTester tester, Finder of) {
  final colors = [
    for (final box in tester.widgetList<DecoratedBox>(
      find.descendant(of: of, matching: find.byType(DecoratedBox)),
    ))
      if (box.decoration case ShapeDecoration(
        shape: StadiumBorder(),
        :final color?,
      ))
        color,
  ];
  expect(colors, hasLength(1));
  return colors.single;
}

final _wheels = <String, Widget>{
  'GlassPicker': GlassPicker(
    columns: [
      GlassPickerColumn(
        titles: const ['A', 'B', 'C'],
        value: 1,
        onChanged: (_) {},
      ),
    ],
  ),
  'GlassTimePicker': GlassTimePicker(
    value: DateTime(2026, 10, 3, 9, 41),
    onChanged: (_) {},
  ),
  'GlassCountDownPicker': GlassCountDownPicker(
    value: const Duration(hours: 1, minutes: 30),
    onChanged: (_) {},
  ),
  'GlassMonthYearPicker': GlassMonthYearPicker(
    value: DateTime(2026, 10),
    onChanged: (_) {},
  ),
};

void main() {
  setUp(MotionClock.debugReset);

  // Picker passport, "Wheel geometry from UIKit's code", and date picker
  // passport, "Spec - month and year wheels": the band is quaternary system
  // fill, 0x14747480 light and 0x2E767680 dark.
  for (final MapEntry(key: name, value: picker) in _wheels.entries) {
    for (final (brightness, band) in [
      (Brightness.light, const Color(0x14747480)),
      (Brightness.dark, const Color(0x2E767680)),
    ]) {
      testWidgets('$name draws its band in quaternary system fill, '
          '${brightness.name}', (tester) async {
        await tester.pumpWidget(_app(picker, brightness));
        expect(
          _capsule(tester, find.byWidget(picker)),
          isSameColorAs(band),
        );
      });
    }
  }

  // Date picker passport, "Spec - compact labels": the label's capsule is
  // tertiary system fill.
  for (final (brightness, fill) in [
    (Brightness.light, const Color(0x1F767680)),
    (Brightness.dark, const Color(0x3D767680)),
  ]) {
    testWidgets('a compact date picker draws its label in tertiary system '
        'fill, ${brightness.name}', (tester) async {
      await tester.pumpWidget(
        _app(
          GlassCompactDatePicker(
            value: DateTime(2026, 10, 3, 9, 41),
            onChanged: (_) {},
          ),
          brightness,
        ),
      );
      expect(
        _capsule(tester, find.byType(GlassCompactDatePicker)),
        isSameColorAs(fill),
      );
    });
  }
}
