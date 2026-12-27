import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device_time.dart';

final _scrolledList = ScrollController();
final _scrolledPages = PageController();

Future<List<DateTime>> _show(
  WidgetTester tester, {
  TextDirection direction = TextDirection.ltr,
  DateTime? maximum,
  bool enabled = true,
}) async {
  final months = <DateTime>[];
  await tester.pumpWidget(
    GlassTestApp(
      home: Directionality(
        textDirection: direction,
        child: PageView(
          controller: _scrolledPages,
          children: [
            ListView(
              controller: _scrolledList,
              children: [
                Center(
                  child: GlassDatePicker(
                    value: DateTime(2026, 5, 15),
                    today: DateTime(2026, 5, 2),
                    maximumDate: maximum,
                    onChanged: enabled ? (_) {} : null,
                    onDisplayedMonthChanged: months.add,
                  ),
                ),
                const SizedBox(height: 3000),
              ],
            ),
            const SizedBox.expand(),
          ],
        ),
      ),
    ),
  );
  await tester.settleMotion();
  return months;
}

/// Two fingers on a trackpad as a browser reports them: [steps] steps of a
/// wheel that add up to [by], one a frame.
Future<void> _scroll(WidgetTester tester, Offset by, {int steps = 20}) async {
  final now = pinDeviceTime(tester);
  final at = tester.getCenter(find.text('15').first);
  for (var i = 0; i < steps; i++) {
    await tester.sendEventToBinding(
      PointerScrollEvent(
        timeStamp: now(),
        kind: PointerDeviceKind.trackpad,
        position: at,
        scrollDelta: by / steps.toDouble(),
      ),
    );
    await tester.pump(glassPumpStep);
  }
}

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('two fingers on a web trackpad turn the months of a calendar, '
        '${direction.name}', (tester) async {
      final forward = direction == TextDirection.ltr ? 1.0 : -1.0;
      final months = await _show(tester, direction: direction);
      await _scroll(tester, Offset(200 * forward, 30));
      await tester.settleMotion();
      expect(months, [DateTime(2026, 6)]);
      await _scroll(tester, Offset(-200 * forward, 0));
      await tester.settleMotion();
      expect(months, [DateTime(2026, 6), DateTime(2026, 5)]);
      expect(_scrolledList.offset, 0);
      expect(_scrolledPages.offset, 0);
    });
  }

  testWidgets('a scroll up or down over a calendar scrolls the page around it, '
      'and turns no month where it strays', (tester) async {
    final months = await _show(tester);
    await _scroll(tester, const Offset(4, 0), steps: 2);
    await _scroll(tester, const Offset(30, 200));
    await tester.settleMotion();
    expect(months, isEmpty);
    expect(_scrolledList.offset, greaterThan(150));
  });

  testWidgets('a scroll to the last month ends there, and the next one is the '
      "page's", (tester) async {
    final months = await _show(tester, maximum: DateTime(2026, 6, 20));
    await _scroll(tester, const Offset(900, 0));
    await tester.settleMotion();
    expect(months, [DateTime(2026, 6)]);
    expect(_scrolledPages.offset, 0);
    await _scroll(tester, const Offset(500, 0));
    await tester.settleMotion();
    expect(months, [DateTime(2026, 6)]);
    expect(_scrolledPages.offset, greaterThan(0));
  });

  testWidgets('a disabled calendar turns no month', (tester) async {
    final months = await _show(tester, enabled: false);
    await _scroll(tester, const Offset(200, 0));
    await tester.settleMotion();
    expect(months, isEmpty);
  });
}
