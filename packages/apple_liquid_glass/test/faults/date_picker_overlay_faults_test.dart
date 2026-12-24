import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter_test/flutter_test.dart';

import '../conformance/harness.dart' show Held;
import 'harness.dart';

void main() {
  testFaults(
    Subject(
      'A compact date picker left open',
      build: (app) => Held<DateTime>(
        probe: app,
        initial: DateTime(2026, 10, 3),
        builder: (context, value, set) => GlassCompactDatePicker(
          value: value,
          today: DateTime(2026, 10, 3),
          onChanged: set,
        ),
      ),
      uses: {
        'a day': (tester) async {
          if (find.text('15').evaluate().isEmpty) {
            await tester.tapAt(
              tester.getCenter(find.byType(GlassCompactDatePicker)),
            );
            await tester.pumpMotionFrames(80);
          }
          await tester.tapAt(tester.getCenter(find.text('15').last));
        },
      },
    ),
  );
}
