import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets("a calendar's days stand in the middle of their weekday's "
      'column in either reading direction', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        Directionality(
          textDirection: direction,
          child: GlassTestScope(
            child: Center(
              child: GlassDatePicker(
                value: DateTime(2026, 10, 3),
                today: DateTime(2026, 10, 3),
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      for (final (weekday, day) in [
        ('SUN', '4'),
        ('WED', '7'),
        ('SAT', '10'),
      ]) {
        expect(
          tester.getCenter(find.text(day)).dx,
          moreOrLessEquals(
            tester.getCenter(find.text(weekday)).dx,
            epsilon: 0.01,
          ),
          reason: '$weekday, $direction',
        );
      }
    }
  });
}
