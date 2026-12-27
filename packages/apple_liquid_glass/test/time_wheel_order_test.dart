// A screen reader and Tab go through the wheels of a time from the hours on,
// right to left too, where the hours keep the left of the minutes.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final direction in TextDirection.values) {
    for (final twentyFour in [true, false]) {
      final names = ['Hour', 'Minute', if (!twentyFour) 'AM/PM'];
      final of = '${twentyFour ? 24 : 12} hours, ${direction.name}';

      final picker = GlassTestApp(
        home: Directionality(
          textDirection: direction,
          child: Center(
            child: GlassTimePicker(
              value: DateTime(2026, 10, 3, 9, 41),
              use24HourFormat: twentyFour,
              onChanged: (_) {},
            ),
          ),
        ),
      );

      testWidgets('a screen reader reads the hours first, $of', (tester) async {
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(picker);
        await tester.settleMotion();
        expect([
          for (final node in tester.semantics.simulatedAccessibilityTraversal())
            if (node.getSemanticsData().label case final label
                when label.isNotEmpty)
              label,
        ], names);
        semantics.dispose();
      });

      testWidgets('Tab goes to the hours first, $of', (tester) async {
        await tester.pumpWidget(picker);
        await tester.settleMotion();
        final stops = <String?>[];
        for (final _ in names) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          stops.add(
            FocusManager.instance.primaryFocus!.context!
                .findAncestorWidgetOfExactType<RawGlassWheel>()
                ?.semanticLabel,
          );
        }
        expect(stops, names);
      });
    }
  }
}
