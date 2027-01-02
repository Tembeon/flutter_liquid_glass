import 'dart:typed_data';

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_test/same_bytes.dart';

final _screen = GlobalKey();

Future<void> _pump(WidgetTester tester, MotionClock clock, Widget child) =>
    tester.pumpWidget(
      MotionClockScope(
        clock: clock,
        child: RepaintBoundary(
          key: _screen,
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(padding: const EdgeInsets.all(40), child: child),
          ),
        ),
      ),
    );

Future<Uint8List> _pixels(WidgetTester tester) async {
  final boundary =
      _screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    try {
      return await image.toByteData();
    } finally {
      image.dispose();
    }
  });
  return bytes!.buffer.asUint8List();
}

// Changed to [after] once it rests, and [whileMoving] while it moves, a widget
// draws what it draws given [after] from the start.
void _updatesLikeFresh(
  String what,
  Widget Function(int content) before,
  Widget Function(int content) after, {
  bool whileMoving = true,
}) => testWidgets('$what given to a widget that is there draws as given to a '
    'new one', (tester) async {
  for (final moving in [if (whileMoving) true, false]) {
    final drawn = <Uint8List>[];
    for (final changed in [true, false]) {
      await tester.pumpWidget(const SizedBox());
      final clock = ManualMotionClock();
      final first = changed ? before : after;
      await _pump(tester, clock, first(0));
      await _pump(tester, clock, first(1));
      clock.advanceTo(moving ? 0.1 : 5);
      await tester.pump();
      if (changed) {
        final old = await _pixels(tester);
        await _pump(tester, clock, after(1));
        final now = await _pixels(tester);
        if (moving) expect(now, isNot(sameBytesAs(old)));
      }
      drawn.add(await _pixels(tester));
    }
    expect(
      drawn.first,
      sameBytesAs(drawn.last),
      reason: moving ? 'moving' : 'at rest',
    );
  }
});

void main() {
  const plain = TextStyle(fontSize: 20, color: Color(0xFFFF0000));
  Widget number(
    int content, {
    TextStyle style = plain,
    NumericTextTransition transition = const NumericTextTransition.roll(),
    TextDirection direction = TextDirection.ltr,
    TextScaler scaler = TextScaler.noScaling,
  }) => MotionNumericText(
    ['118', '1204'][content],
    style: style,
    transition: transition,
    textDirection: direction,
    textScaler: scaler,
  );
  _updatesLikeFresh(
    "a number's colour",
    number,
    (i) => number(i, style: plain.copyWith(color: const Color(0xFF0000FF))),
  );
  _updatesLikeFresh(
    "a number's text scale",
    number,
    (i) => number(i, scaler: const TextScaler.linear(1.5)),
    // Glyphs on their way out keep the place they had.
    whileMoving: false,
  );
  _updatesLikeFresh(
    "a number's transition",
    number,
    (i) => number(i, transition: const NumericTextTransition.fade()),
  );

  Widget box(
    int content, {
    AlignmentGeometry alignment = Alignment.center,
    TextDirection direction = TextDirection.ltr,
    Clip clip = Clip.none,
    ContentTransition transition = const ContentTransition.fade(),
  }) => Directionality(
    textDirection: direction,
    child: MotionContentTransition(
      alignment: alignment,
      clipBehavior: clip,
      transition: transition,
      animation: const TimingCurve.linear(duration: 0.4),
      child: [
        const ColoredBox(
          key: ValueKey('small'),
          color: Color(0xFFFF0000),
          child: SizedBox(width: 20, height: 60),
        ),
        const ColoredBox(
          key: ValueKey('large'),
          color: Color(0xFF00FF00),
          child: SizedBox(width: 90, height: 20),
        ),
      ][content],
    ),
  );
  _updatesLikeFresh(
    "a content change's alignment",
    box,
    (i) => box(i, alignment: Alignment.topLeft),
  );
  _updatesLikeFresh(
    "a content change's direction",
    (i) => box(i, alignment: AlignmentDirectional.topStart),
    (i) => box(
      i,
      alignment: AlignmentDirectional.topStart,
      direction: TextDirection.rtl,
    ),
  );
  _updatesLikeFresh(
    "a content change's clip",
    box,
    (i) => box(i, clip: Clip.hardEdge),
  );
  _updatesLikeFresh(
    "a content change's transition",
    box,
    (i) => box(i, transition: const ContentTransition.scale()),
  );
}
