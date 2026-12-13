// A form sheet's card on an iPad Pro 11 inch in portrait, after a release
// that leaves it, and as its frame moves: it goes back to its rest from
// wherever a finger, a back gesture or a layout left it, on the card's own
// spring.
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(microseconds: 16667);
const _contentKey = Key('content');
const _black = Color(0xFF000000);
const _pageColor = Color(0xFFF2F2F7);

// The card at rest in the iPad's portrait window.
const _card = Rect.fromLTWH(127, 275, 580, 660);

const _window = Size(834, 1210);

void _tablet(WidgetTester tester) {
  tester.view.physicalSize = _window * 2;
  tester.view.devicePixelRatio = 2;
  tester.view.padding = const FakeViewPadding(top: 32 * 2, bottom: 20 * 2);
  tester.view.viewPadding = const FakeViewPadding(top: 32 * 2, bottom: 20 * 2);
  tester.view.display.size = _window * 2;
  tester.view.display.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  addTearDown(tester.view.display.reset);
}

Widget _content(BuildContext context) =>
    const SizedBox.expand(key: _contentKey, child: Text('sheet'));

Future<void> _present(
  WidgetTester tester, {
  GlassTestKeyboard? keyboard,
  GlassSheetController? controller,
  ValueChanged<String?>? onResult,
}) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    WidgetsApp(
      color: _black,
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, child) => GlassScope(
        renderer: const FlatGlassRenderer(),
        keyboardReader: keyboard,
        child: child!,
      ),
      home: Builder(
        builder: (context) => ColoredBox(
          color: _pageColor,
          child: Column(
            children: [
              const SizedBox(height: 80),
              GestureDetector(
                onTap: () => unawaited(
                  showGlassSheet<String>(
                    context,
                    builder: _content,
                    sizing: GlassSheetSizing.form,
                    controller: controller,
                  ).then((value) => onResult?.call(value)),
                ),
                child: const Text('present'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('present'));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 90; i++) {
    await tester.pump(_frame);
  }
}

Rect _sheet(WidgetTester tester) => tester.getRect(find.byKey(_contentKey));

double _dim(WidgetTester tester) => tester
    .widget<MotionTransition>(
      find.byWidgetPredicate(
        (w) =>
            w is MotionTransition &&
            w.child is ColoredBox &&
            (w.child! as ColoredBox).color == _black,
      ),
    )
    .opacity!
    .value;

void _atRest(WidgetTester tester, Rect rest, {String? reason}) {
  expect(_sheet(tester), rectMoreOrLessEquals(rest, epsilon: 0.01));
  expect(_dim(tester), moreOrLessEquals(0.2, epsilon: 1e-4), reason: reason);
}

// A finger down where the card is drawn that moves [distance] points down at
// [speed] points per second, a move a frame, and lifts on the last move
// (300 pt/s over 100 points dismisses nothing); [held] runs between the last
// move and the lift.
Future<void> _swipe(
  WidgetTester tester, {
  double distance = 100,
  double speed = 300,
  Future<void> Function()? held,
}) async {
  final step = speed * _frame.inMicroseconds / 1e6;
  final finger = await tester.createGesture();
  var time = Duration.zero;
  var moved = 0.0;
  final top = _sheet(tester).top;
  await finger.down(_sheet(tester).center, timeStamp: time);
  await tester.pump(_frame);
  expect(
    _sheet(tester).top,
    lessThanOrEqualTo(top + 1e-6),
    reason: 'a touch does not take the card back down',
  );
  while (distance - moved > 1e-9) {
    final move = (distance - moved).clamp(0.0, step);
    moved += move;
    time += _frame;
    await finger.moveBy(Offset(0, move), timeStamp: time);
    await tester.pump(_frame);
  }
  await held?.call();
  await finger.up(timeStamp: time);
}

const _announced = GlassKeyboard(
  phase: GlassKeyboardPhase.showing,
  restHeight: 600,
  duration: Duration(milliseconds: 250),
);

// The card above the announced 600 point keyboard: centred in the 610 points
// above it as far as the 32 point margin lets it.
const _raised = Rect.fromLTWH(127, 32, 580, 660);

// Each frame of an open, as the share of the way the card has left to its
// rest, and its dim.
Future<List<List<double>>> _open(WidgetTester tester, Rect rest) async {
  final rows = <List<double>>[];
  for (var i = 0; i < 40; i++) {
    await tester.pump(_frame);
    rows.add([
      (_sheet(tester).top - rest.top) / (_window.height - rest.top),
      _dim(tester),
    ]);
  }
  return rows;
}

// A floating sheet of the iPad's column, and the card, as the sheet's view
// lays each out.
const _column = SheetLayout(
  size: Size(580, 1210),
  padding: EdgeInsets.only(top: 32, bottom: 20),
  detents: [GlassSheetDetent.medium, GlassSheetDetent.large],
  selected: GlassSheetDetent.medium,
  placement: SheetPlacement.at(Rect.fromLTRB(127, 32, 707, 1190)),
);
const _cardLayout = SheetLayout(
  size: Size(580, 1210),
  padding: EdgeInsets.only(top: 275, bottom: 275),
  detents: [GlassSheetDetent.large],
  selected: GlassSheetDetent.large,
  placement: SheetPlacement.form(_card),
);

extension on SheetMotion {
  // As the clock steps a root on screen: advance, then settle at rest.
  SheetMotion atTime(double t) {
    advance(t);
    if (isSettled) settle();
    return this;
  }
}

void main() {
  testWidgets('a swipe on the card while it opens, short of a dismissal, '
      'leaves it to finish its open: it rests in its frame with the full '
      'dim', (tester) async {
    _tablet(tester);
    String? result = 'pending';
    await _present(tester, onResult: (value) => result = value);
    for (var i = 0; i < 6; i++) {
      await tester.pump(_frame);
    }
    expect(_sheet(tester).top, greaterThan(_card.top + 100));
    await _swipe(tester);
    await _settle(tester);
    _atRest(tester, _card);
    expect(result, 'pending');
  });

  testWidgets('a card a finger holds while its window shrinks takes its new '
      'frame once the finger lifts', (tester) async {
    _tablet(tester);
    String? result = 'pending';
    await _present(tester, onResult: (value) => result = value);
    await _settle(tester);
    // A 700 point window leaves the card the 636 points between its 32
    // point margins.
    await _swipe(
      tester,
      held: () async {
        tester.view.physicalSize = const Size(834, 700) * 2;
        await tester.pump(_frame);
        await tester.pump(_frame);
      },
    );
    await _settle(tester);
    _atRest(tester, const Rect.fromLTWH(127, 32, 580, 636));
    expect(result, 'pending');
  });

  testWidgets('a card presented while a keyboard UIKit announces moves opens '
      'on the path of any open, from below the window to its frame above '
      'the keyboard', (tester) async {
    _tablet(tester);
    await _present(tester);
    final plain = await _open(tester, _card);
    final keyboard = GlassTestKeyboard();
    keyboard.announce(_announced);
    await _present(tester, keyboard: keyboard);
    final raised = await _open(tester, _raised);
    await _settle(tester);
    _atRest(tester, _raised);
    for (var i = 0; i < plain.length; i++) {
      expect(
        raised[i][0],
        moreOrLessEquals(plain[i][0], epsilon: 1e-4),
        reason: 'frame $i',
      );
      expect(
        raised[i][1],
        moreOrLessEquals(plain[i][1], epsilon: 1e-4),
        reason: 'frame $i',
      );
    }
  });

  testWidgets('a layout that moves no keyboard leaves a card rising on an '
      'announced keyboard on its course', (tester) async {
    _tablet(tester);
    Future<List<double>> rise({required bool invalidates}) async {
      final keyboard = GlassTestKeyboard();
      final controller = GlassSheetController();
      addTearDown(controller.dispose);
      await _present(tester, keyboard: keyboard, controller: controller);
      await _settle(tester);
      keyboard.announce(_announced);
      await tester.pump();
      await tester.pump(_frame);
      if (invalidates) controller.invalidateDetents();
      final tops = <double>[];
      for (var i = 0; i < 30; i++) {
        await tester.pump(_frame);
        tops.add(_sheet(tester).top);
      }
      return tops;
    }

    final course = await rise(invalidates: false);
    expect(course.first, greaterThan(_raised.top + 1));
    final invalidated = await rise(invalidates: true);
    for (var i = 0; i < course.length; i++) {
      expect(
        invalidated[i],
        moreOrLessEquals(course[i], epsilon: 1e-6),
        reason: 'frame $i',
      );
    }
  });

  // A finger cannot reach a card a cancelled back gesture returns through its
  // route, which ignores pointers until the card rests; the motion takes a
  // drag then all the same.
  test('a drag that catches the card as a cancelled back gesture returns it '
      'leaves it to finish its return, with the full dim', () {
    final motion = SheetMotion.presented();
    motion.open(0);
    motion.layout(0, _cardLayout);
    motion.atTime(3);
    motion.backStarted(3);
    motion.backMoved(3 + 1 / 60, 0.5);
    motion.backEnded(3 + 2 / 60, commits: false, velocity: 0);
    var t = 3 + 4 / 60;
    expect(motion.atTime(t).offset, greaterThan(100));
    motion.dragStart(t, 0);
    for (var i = 1; i <= 6; i++) {
      motion.dragUpdate(t + i / 60, 5.0 * i);
    }
    t += 6 / 60;
    motion.dragEnd(t, 300);
    expect(motion.drainEvents(), isEmpty);
    final rest = motion.atTime(t + 3);
    expect(rest.offset, closeTo(0, 1e-6));
    expect(rest.dimming, closeTo(1, 1e-9));
    expect(motion.isSettled, isTrue);
  });

  test('a card a drag caught below its rest goes back keeping the '
      "release's velocity", () {
    double after(double velocity) {
      final motion = SheetMotion.presented();
      motion.open(0);
      motion.layout(0, _cardLayout);
      motion.atTime(3);
      motion.backStarted(3);
      motion.backMoved(3 + 1 / 60, 0.5);
      motion.backEnded(3 + 2 / 60, commits: false, velocity: 0);
      const t = 3 + 4 / 60;
      motion.dragStart(t, 0);
      motion.dragUpdate(t + 1 / 60, 20);
      motion.dragEnd(t + 1 / 60, velocity);
      return motion.atTime(t + 3 / 60).offset;
    }

    expect(after(600), greaterThan(after(0) + 5));
  });

  test('a card a drag caught short of its rest and flicked up goes on to '
      'its rest from rest speed, never past it', () {
    final motion = SheetMotion.presented();
    motion.open(0);
    motion.layout(0, _cardLayout);
    var t = 0.0;
    while (motion.atTime(t).offset > 40) {
      t += 1 / 60;
    }
    motion.dragStart(t, 0);
    motion.dragUpdate(t + 1 / 60, -20);
    motion.dragEnd(t + 1 / 60, -1500);
    for (var i = 2; i <= 90; i++) {
      expect(
        motion.atTime(t + i / 60).offset,
        greaterThanOrEqualTo(-1e-6),
        reason: 'frame $i',
      );
    }
    expect(motion.offset, closeTo(0, 1e-6));
  });

  test('a release that leaves a card at rest changes nothing of its look', () {
    final motion = SheetMotion.presented();
    motion.open(0);
    motion.layout(0, _cardLayout);
    motion.atTime(3);
    List<double> look() => [
      motion.height,
      motion.offset,
      motion.bottomRadius,
      motion.topRadiusFor(32),
      motion.scale,
      motion.stretch,
      motion.fill,
      motion.dimming,
    ];
    final before = look();
    motion.dragStart(3, 0);
    motion.dragUpdate(3 + 1 / 60, 200);
    motion.dragEnd(3 + 1 / 60, 600);
    motion.atTime(5);
    expect(look(), before);
  });

  test('a drag that began on a floating sheet that turns into a card lets '
      'its stretch go on the release, one that stays and one that '
      'dismisses', () {
    for (final velocity in [0.0, 1500.0]) {
      final motion = SheetMotion.presented();
      motion.open(0);
      motion.layout(0, _column);
      motion.advance(3);
      motion.dragStart(3, 0);
      for (var i = 1; i <= 12; i++) {
        motion.dragUpdate(3 + i / 60, -30.0 * i);
      }
      var t = 3 + 12 / 60;
      expect(motion.atTime(t).stretch, isNot(closeTo(1, 1e-3)));
      motion.layout(t, _cardLayout);
      t += 1 / 60;
      motion.dragUpdate(t, -380);
      motion.dragEnd(t, velocity);
      expect(
        motion.atTime(t + 3).stretch,
        closeTo(1, 1e-6),
        reason: '$velocity',
      );
      expect(motion.isSettled, isTrue, reason: '$velocity');
    }
  });

  test('a drag that began on the card holds it still when the card turns '
      'into a floating sheet under the finger', () {
    final motion = SheetMotion.presented();
    motion.open(0);
    motion.layout(0, _cardLayout);
    motion.advance(3);
    motion.dragStart(3, 0);
    for (var i = 1; i <= 6; i++) {
      motion.dragUpdate(3 + i / 60, 20.0 * i);
    }
    var t = 3 + 6 / 60;
    motion.layout(t, _column);
    t += 1 / 60;
    final before = motion.atTime(t);
    final (height, offset) = (before.height, before.offset);
    motion.dragUpdate(t, 130);
    final after = motion.atTime(t);
    expect(after.height, closeTo(height, 1e-6));
    expect(after.offset, closeTo(offset, 1e-6));
  });
}
