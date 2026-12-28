// A finger on the page beside a popover, as measured on iOS: a drag closes a
// modal one and scrolls the page from the same move, and under one that leaves
// the page live it scrolls the page alone.

import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/presentation.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _beside = Offset(201, 700);

class _Page(final WidgetTester tester) {
  this {
    addTearDown(scroll.dispose);
  }

  final scroll = ScrollController();
  final List<int> tapped = [];
  late BuildContext apart;

  Future<void> show() async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      GlassTestApp(
        home: Builder(
          builder: (context) {
            apart = context;
            return ListView.builder(
              controller: scroll,
              padding: EdgeInsets.zero,
              itemExtent: 50,
              itemCount: 100,
              itemBuilder: (context, i) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => tapped.add(i),
                child: Text('Row $i'),
              ),
            );
          },
        ),
      ),
    );
    await tester.settleMotion();
  }

  Future<void> open({
    required bool modal,
    bool fromRow = false,
    bool dismissible = true,
    VoidCallback? onDismissAttempt,
  }) async {
    final row = tester.element(find.text('Row 3'));
    unawaited(
      showGlassPopover<void>(
        context: fromRow ? row : apart,
        anchor: fromRow
            ? GlassAnchor.context(row)
            : const GlassAnchor.rect(Rect.fromLTWH(180, 200, 40, 40)),
        adaptation: GlassPopoverAdaptation.none,
        modal: modal,
        isDismissible: dismissible,
        onDismissAttempt: onDismissAttempt,
        builder: (context) =>
            const SizedBox(width: 200, height: 100, child: Text('Hi')),
      ),
    );
    await tester.settleMotion();
    expect(find.text('Hi'), findsOneWidget);
  }

  bool get isOpen => find.text('Hi').evaluate().isNotEmpty;

  /// Drags the page 140 points up, lifts, and says where it was in each frame.
  Future<List<double>> fling({
    void Function(int frame)? each,
  }) async {
    final offsets = <double>[];
    final finger = await tester.createGesture();
    await finger.down(_beside);
    for (var frame = 0; frame < 70; frame++) {
      final time = glassPumpStep * (frame + 1);
      if (frame < 10) {
        await finger.moveBy(const Offset(0, -14), timeStamp: time);
      } else if (frame == 10) {
        await finger.up(timeStamp: time);
      }
      await tester.pump(glassPumpStep);
      offsets.add(scroll.offset);
      each?.call(frame);
    }
    return offsets;
  }
}

void main() {
  const platforms = TargetPlatformVariant({
    TargetPlatform.iOS,
    TargetPlatform.android,
  });

  for (final fromRow in [false, true]) {
    final where = fromRow ? 'a row of the page' : 'a place of its own';
    testWidgets(
      'a finger that drags the page beside a popover on $where closes '
      'it as the page begins to scroll, and scrolls on',
      (tester) async {
        final page = _Page(tester);
        await page.show();
        final alone = await page.fling();
        expect(alone.last, greaterThan(140));

        await page.show();
        await page.open(modal: true, fromRow: fromRow);
        int? closes;
        final along = await page.fling(
          each: (frame) {
            if (closes == null &&
                (!page.isOpen ||
                    PresentationHandle.of(
                      tester.element(find.text('Hi')),
                    ).isDismissing)) {
              closes = frame;
            }
          },
        );
        expect(along, alone);
        // The first frame of its motion shows it as it was: it is smaller in
        // the one that first moves the page.
        expect(closes, alone.indexWhere((offset) => offset > 0) - 1);
        expect(page.isOpen, isFalse);
        expect(page.tapped, isEmpty);
      },
      variant: platforms,
    );

    testWidgets('a page scrolls under a popover on $where that leaves it live, '
        'which stays', (tester) async {
      final page = _Page(tester);
      await page.show();
      final alone = await page.fling();

      await page.show();
      await page.open(modal: false, fromRow: fromRow);
      final row = find.text('Row 3', skipOffstage: false);
      final popover = find.text('Hi', skipOffstage: false);
      final place = tester.getTopLeft(popover);
      final below = place - tester.getTopLeft(row);
      final along = await page.fling(
        each: (_) {
          final now = tester.getTopLeft(popover);
          if (!fromRow) {
            expect(now, place);
          } else if (row.evaluate().isNotEmpty) {
            final at = tester.getTopLeft(row) + below;
            expect(now, offsetMoreOrLessEquals(at, epsilon: 1e-6));
          }
        },
      );
      expect(along, alone);
      expect(page.isOpen, isTrue);
      if (fromRow) expect(tester.getTopLeft(popover).dy, lessThan(62));

      await tester.settleMotion();
      await tester.tapAt(_beside);
      await tester.settleMotion();
      expect(page.tapped, [(page.scroll.offset + _beside.dy) ~/ 50]);
      expect(page.isOpen, isTrue);
    }, variant: platforms);
  }

  testWidgets(
    'a tap on the page beside a popover closes it and reaches no row; '
    'the next one does',
    (tester) async {
      final page = _Page(tester);
      await page.show();
      await page.open(modal: true);
      await tester.tapAt(_beside);
      await tester.settleMotion();
      expect(page.isOpen, isFalse);
      expect(page.tapped, isEmpty);
      await tester.tapAt(_beside);
      expect(page.tapped, [_beside.dy ~/ 50]);
    },
    variant: platforms,
  );

  testWidgets(
    'a popover that may not be dismissed keeps the page from a finger '
    'beside it',
    (tester) async {
      final page = _Page(tester);
      await page.show();
      var attempts = 0;
      await page.open(
        modal: true,
        dismissible: false,
        onDismissAttempt: () => attempts++,
      );
      expect((await page.fling()).last, 0);
      expect(page.isOpen, isTrue);
      expect(attempts, 0);
    },
  );
}
