import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../conformance/harness.dart' show Held;
import 'harness.dart';

Future<void> _turn(WidgetTester tester, Offset from) async {
  final finger = await tester.startGesture(from);
  await tester.pumpMotionFrames(6);
  for (var i = 0; i < 6; i++) {
    await finger.moveBy(const Offset(0, -40 / 6));
    await tester.pumpMotionFrames(1);
  }
  await finger.up();
}

void main() {
  testFaults(
    Subject(
      'The month and year of a calendar',
      build: (app) => Held<DateTime>(
        probe: app,
        initial: DateTime(2026, 10, 3),
        builder: (context, value, set) => GlassDatePicker(
          value: value,
          today: DateTime(2026, 10, 3),
          onChanged: set,
          onDisplayedMonthChanged: (month) => app.add('month'),
        ),
      ),
      uses: {
        'a turn of its month wheel': (tester) async {
          // The title shows the wheels, and hides them once they turned.
          if (find.byType(RawGlassWheel).evaluate().isEmpty) {
            await tester.tapAt(
              tester.getCenter(find.textContaining('2026').first),
            );
            await tester.pumpMotionFrames(60);
          }
          await _turn(
            tester,
            tester.getCenter(find.byType(RawGlassWheel).first),
          );
        },
      },
    ),
  );

  testWidgets('a page timer whose app fails to say whether to go on stops, '
      'and runs on once resumed', (tester) async {
    var fails = true;
    final timer = GlassPageControlTimer(
      duration: const Duration(milliseconds: 200),
      shouldAdvanceToPage: (page) =>
          fails ? throw const InjectedError('page') : true,
    );
    addTearDown(timer.dispose);
    final pages = <int>[];
    var page = 0;
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: StatefulBuilder(
            builder: (context, setState) => GlassPageControl(
              count: 5,
              page: page,
              timer: timer,
              onChanged: (next) {
                pages.add(next);
                setState(() => page = next);
              },
            ),
          ),
        ),
      ),
    );
    timer.resume();
    await tester.pumpMotionFrames(40);
    expect(tester.takeException(), isA<InjectedError>());
    expect(timer.isRunning, isFalse);
    expect(pages, isEmpty);
    fails = false;
    timer.resume();
    await tester.pumpMotionFrames(20);
    expect(pages, isNotEmpty);
    timer.pause();
  });

  testWidgets('a search whose app fails as its text clears still ends', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final search = GlassSearchController();
    addTearDown(search.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Inbox'),
            searchField: GlassSearchField(
              controller: search,
              focusNode: focus,
              onChanged: (text) {
                if (text.isEmpty) throw const InjectedError('changed');
              },
            ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.tap(find.byType(EditableText));
    await tester.pumpMotionFrames(60);
    await tester.enterText(find.byType(EditableText), 'glass');
    await tester.pumpMotionFrames(10);
    expect(focus.hasFocus, isTrue);
    await tester.tap(find.byType(GlassCloseIcon).last);
    await tester.pumpMotionFrames(60);
    expect(tester.takeException(), isA<InjectedError>());
    expect(search.text, isEmpty);
    expect(focus.hasFocus, isFalse);
  });
}
