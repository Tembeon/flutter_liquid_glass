import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

Widget _app({required ValueChanged<DateTime> onChanged, bool shown = true}) =>
    GlassTestApp(
      home: Center(
        child: shown
            ? GlassCompactDatePicker(
                value: DateTime(2026, 10, 3),
                today: DateTime(2026, 10, 3),
                onChanged: onChanged,
              )
            : const SizedBox(),
      ),
    );

bool _selected(WidgetTester tester, String day) => tester
    .getSemantics(find.bySemanticsLabel(RegExp('^$day, ')))
    .getSemanticsData()
    .flagsCollection
    .isSelected
    .toBoolOrNull()!;

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byType(GlassCompactDatePicker));
  await tester.settleMotion();
}

void main() {
  testWidgets('an open picker whose app fails to take a day goes back to the '
      "app's, and offers the day again", (tester) async {
    final handle = tester.ensureSemantics();
    var asked = 0;
    await tester.pumpWidget(
      _app(
        onChanged: (_) {
          asked++;
          throw const InjectedError('changed');
        },
      ),
    );
    await _open(tester);
    for (var i = 1; i <= 2; i++) {
      await tester.tap(find.text('15'));
      await tester.settleMotion();
      expect(tester.takeException(), isA<InjectedError>());
      expect(asked, i);
      expect(_selected(tester, '15'), isFalse);
      expect(_selected(tester, '3'), isTrue);
    }
    handle.dispose();
  });

  testWidgets('an open picker whose app takes its label away in onChanged '
      'closes at a tap outside, and the next one opens', (tester) async {
    late StateSetter set;
    var shown = true;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return _app(
            shown: shown,
            onChanged: (_) => setState(() => shown = false),
          );
        },
      ),
    );
    await _open(tester);
    await tester.tap(find.text('15'));
    await tester.settleMotion();
    expect(find.byType(GlassCompactDatePicker), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.settleMotion();
    expect(find.text('15'), findsNothing);

    set(() => shown = true);
    await tester.settleMotion();
    await _open(tester);
    expect(find.text('15'), findsOneWidget);
  });
}
