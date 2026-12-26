import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _box = Size(200, 200);
const _middle = Offset(100, 100);

/// A finger on a dial, whose places are angles about the middle.
final class _Finger(final InteractionSession session) {
  double time = 0;
  Offset at = Offset.zero;

  static Offset place(double angle, [double radius = 80]) =>
      _middle + Offset.fromDirection(angle, radius);

  SessionOutput down(double angle, {double radius = 80}) => session.handle(
    PointerDownInput(
      time: time,
      pointer: 1,
      position: at = place(angle, radius),
      regionSize: _box,
    ),
  );

  void to(double angle, {double radius = 80}) => moveTo(place(angle, radius));

  void moveTo(Offset position) => session.handle(
    PointerMoveInput(
      time: time += 0.01,
      pointer: 1,
      position: at = position,
      regionBox: Offset.zero & _box,
    ),
  );

  void up({Offset velocity = Offset.zero, bool heldStill = false}) =>
      session.handle(
        PointerUpInput(
          time: time += 0.01,
          pointer: 1,
          position: at,
          regionBox: Offset.zero & _box,
          velocity: velocity,
          heldStill: heldStill,
        ),
      );
}

void main() {
  late List<TurnInteractionDetails> said;
  late List<String> log;
  late _Finger finger;

  setUp(() {
    said = [];
    log = [];
    finger = _Finger(
      InteractionSession([
        TurnInteraction(
          onStart: (turn) => log.add('start ${turn.rotation}'),
          onUpdate: said.add,
          onEnd: (turn) {
            log.add('end');
            said.add(turn);
          },
          onCancel: (t) => log.add('cancel'),
        ),
      ]),
    );
  });

  test('the finger is taken at contact, with no turn yet', () {
    final output = finger.down(1);
    expect(log, ['start 0.0']);
    expect(output.disposition, isNotNull);
  });

  test('a turn counts through whole turns, both ways, wherever an angle '
      'starts over', () {
    finger.down(0);
    for (var i = 1; i <= 90; i++) {
      finger.to(i * 0.2);
    }
    expect(said.last.rotation, closeTo(18, 1e-6));
    for (var i = 89; i >= -30; i--) {
      finger.to(i * 0.2);
    }
    expect(said.last.rotation, closeTo(-6, 1e-6));
  });

  test('a finger that crosses the middle turns nothing there', () {
    finger.down(math.pi);
    for (var x = -70.0; x <= 70; x += 7) {
      finger.moveTo(_middle + Offset(x, 1));
    }
    expect(said.last.rotation.abs(), lessThan(0.15));
    finger.to(math.pi / 2);
    expect(said.last.rotation, closeTo(math.pi / 2, 0.15));
  });

  test('the release has the speed around the middle, whatever the way', () {
    for (final angle in [0.0, 1.0, 2.5, -2.0]) {
      finger
        ..down(angle)
        ..up(velocity: Offset.fromDirection(angle + math.pi / 2, 400));
      expect(said.last.velocity, closeTo(5, 1e-6), reason: 'at $angle');
      finger
        ..down(angle)
        ..up(velocity: Offset.fromDirection(angle, 400));
      expect(said.last.velocity, closeTo(0, 1e-6), reason: 'outward');
    }
  });

  test('a finger that rested, and one in the middle, let go at no speed', () {
    finger
      ..down(0)
      ..up(velocity: const Offset(0, 400), heldStill: true);
    expect((said.last.velocity, said.last.heldStill), (0, true));
    finger
      ..down(0, radius: 5)
      ..up(velocity: const Offset(0, 400));
    expect(said.last.velocity, 0);
  });

  test('a turn that is taken away is cancelled once', () {
    finger.down(0);
    finger.session.handle(
      const PointerCancelInput(
        time: 1,
        pointer: 1,
        reason: PointerCancelReason.platform,
      ),
    );
    expect(log, ['start 0.0', 'cancel']);
    expect(finger.session.isIdle, isTrue);
  });

  testWidgets('it turns about the point it is given, and in a list the list '
      'scrolls first', (tester) async {
    var turned = 0.0;
    var started = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: ListView(
          children: [
            InputRegion(
              interactions: [
                TurnInteraction(
                  center: Alignment.bottomCenter,
                  onStart: (_) => started++,
                  onUpdate: (turn) => turned = turn.rotation,
                ),
              ],
              child: const SizedBox(key: Key('dial'), height: 200),
            ),
            const SizedBox(height: 3000),
          ],
        ),
      ),
    );
    var hand = await tester.startGesture(const Offset(300, 150));
    await hand.moveBy(const Offset(0, -30));
    await hand.moveBy(const Offset(0, -30));
    await tester.pump();
    expect(started, 0);
    await hand.up();
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();

    // From straight left of the foot to straight above it: a quarter turn.
    hand = await tester.startGesture(const Offset(300, 199.9));
    await tester.pump(const Duration(milliseconds: 160));
    expect(started, 1);
    await hand.moveTo(const Offset(330, 130));
    await hand.moveTo(const Offset(400, 100));
    expect(turned, closeTo(math.pi / 2, 0.01));
    await hand.up();
  });
}
