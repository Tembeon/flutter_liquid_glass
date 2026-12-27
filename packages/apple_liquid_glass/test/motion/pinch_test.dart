import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = Size(300, 300);

/// Hands a session the inputs of several fingers.
final class _Hand(List<Interaction> interactions) {
  this : session = InteractionSession(interactions);

  final InteractionSession session;
  final Map<int, Offset> at = {};

  SessionOutput down(
    double t,
    int finger,
    Offset position, {
    TextDirection direction = TextDirection.ltr,
  }) {
    at[finger] = position;
    return session.handle(
      PointerDownInput(
        time: t,
        pointer: finger,
        position: position,
        regionSize: _size,
        textDirection: direction,
      ),
    );
  }

  SessionOutput move(double t, int finger, Offset position) {
    at[finger] = position;
    return session.handle(
      PointerMoveInput(
        time: t,
        pointer: finger,
        position: position,
        regionBox: Offset.zero & _size,
      ),
    );
  }

  SessionOutput up(double t, int finger) => session.handle(
    PointerUpInput(
      time: t,
      pointer: finger,
      position: at.remove(finger)!,
      regionBox: Offset.zero & _size,
    ),
  );

  SessionOutput cancel(double t, int finger) {
    at.remove(finger);
    return session.handle(
      PointerCancelInput(
        time: t,
        pointer: finger,
        reason: PointerCancelReason.platform,
      ),
    );
  }
}

PinchInteraction _pinch(
  List<PinchInteractionDetails> heard,
  List<String> log, {
  bool oneFinger = false,
  bool global = false,
  bool trackpadPinches = true,
  InteractionRole role = InteractionRole.gesture,
}) {
  ValueChanged<PinchInteractionDetails> hears(String name) => (d) {
    heard.add(d);
    log.add(name);
  };
  return PinchInteraction(
    role: role,
    global: global,
    trackpadPinches: trackpadPinches,
    movesWithOneFinger: oneFinger ? () => true : null,
    onStart: hears('start'),
    onUpdate: hears('update'),
    onEnd: hears('end'),
    onCancel: (_) => log.add('cancel'),
  );
}

/// Watches every finger, and says something of each move.
final class _Watcher() extends Interaction {
  this : super(role: InteractionRole.observer);

  @override
  Set<InputKind> get takes => const {InputKind.pointer};

  @override
  InteractionUpdate handle(InteractionInput input) => switch (input) {
    PointerMoveInput() => InteractionUpdate.activated(
      ActivateInput(time: input.time, position: input.position),
    ),
    _ => InteractionUpdate.none,
  };
}

DragInteraction _drag(List<String> log, {Axis? axis}) => DragInteraction(
  axis: axis,
  onStart: (_) => log.add('drag'),
  onEnd: (_) => log.add('dropped'),
  onCancel: (_) => log.add('drag cancelled'),
);

Widget _app(Widget child, {TextDirection direction = TextDirection.ltr}) =>
    Directionality(
      textDirection: direction,
      child: Align(alignment: Alignment.topLeft, child: child),
    );

Widget _region(List<Interaction> interactions, {bool enabled = true}) =>
    InputRegion(
      interactions: interactions,
      enabled: enabled,
      child: const SizedBox(width: 300, height: 300),
    );

/// Hears one finger or several, and recognizes on the [on]th thing it hears.
final class _Decides(
  final List<String> log,
  final String name, {
  final int on = 0,
  final bool several = false,
  super.role,
}) extends Interaction {
  int _heard = 0;

  @override
  Set<InputKind> get takes => {
    InputKind.pointer,
    if (several) InputKind.pinch,
  };

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput(:final pointer):
        log.add('$name down $pointer');
      case PointerUpInput(:final pointer):
        log.add('$name up $pointer');
      case PointerCancelInput(:final pointer):
        log.add('$name cancel $pointer');
      default:
    }
    return ++_heard == on
        ? const InteractionUpdate(verdict: InteractionVerdict.recognized)
        : InteractionUpdate.none;
  }
}

void main() {
  late List<PinchInteractionDetails> heard;
  late List<String> log;

  setUp(() {
    heard = [];
    log = [];
  });

  group('two fingers', () {
    test('start past the slop at a scale of 1 and count from there, their '
        'middle and their turn with them', () {
      final hand = _Hand([_pinch(heard, log)])
        ..down(0, 1, const Offset(100, 100))
        ..down(0, 2, const Offset(200, 100))
        ..move(0.01, 2, const Offset(210, 100));
      expect(log, isEmpty, reason: 'ten points are not past the slop');
      hand.move(0.02, 2, const Offset(220, 100));
      expect(log, ['start']);
      expect(heard.last.scale, 1);
      expect(heard.last.focalPoint, const Offset(160, 100));

      hand.move(0.03, 2, const Offset(340, 100));
      expect(heard.last.scale, closeTo(2, 1e-9));
      expect(heard.last.focalPoint, const Offset(220, 100));
      expect(heard.last.focalDelta, const Offset(60, 0));
      expect(heard.last.rotation, 0);

      hand.move(0.04, 2, const Offset(100, 340));
      expect(heard.last.scale, closeTo(2, 1e-9));
      expect(heard.last.rotation, closeTo(math.pi / 2, 1e-9));
    });

    test('that turn past half a turn go on counting', () {
      final hand = _Hand([_pinch(heard, log)])
        ..down(0, 1, const Offset(150, 150))
        ..down(0, 2, const Offset(250, 150));
      const steps = 60;
      for (var i = 0; i <= steps; i++) {
        hand.move(
          0.01 * (i + 1),
          2,
          const Offset(150, 150) +
              Offset.fromDirection(3 * math.pi * i / steps, 100),
        );
      }
      // The slop is part of the first step past it.
      expect(heard.last.rotation, closeTo(3 * math.pi, 0.2));
      expect(heard.last.scale, closeTo(1, 1e-9));
    });

    test('on one spot make no number that is not one', () {
      final hand = _Hand([_pinch(heard, log)])
        ..down(0, 1, const Offset(150, 150))
        ..down(0, 2, const Offset(150, 150));
      for (final x in [165.0, 150.0, 150.0, 190.0, 150.0]) {
        hand.move(0.01, 2, Offset(x, 150));
      }
      hand
        ..up(0.02, 1)
        ..up(0.02, 2);
      for (final d in heard) {
        expect(d.scale.isFinite, isTrue);
        expect(d.rotation.isFinite, isTrue);
        expect(d.scaleVelocity.isFinite, isTrue);
      }
    });

    test('hear the same right to left', () {
      List<(double, double, Offset)> play(TextDirection direction) {
        final heard = <PinchInteractionDetails>[];
        _Hand([_pinch(heard, [])])
          ..down(0, 1, const Offset(100, 100), direction: direction)
          ..down(0, 2, const Offset(200, 120), direction: direction)
          ..move(0.01, 2, const Offset(240, 160))
          ..move(0.02, 1, const Offset(60, 160));
        return [for (final d in heard) (d.scale, d.rotation, d.focalPoint)];
      }

      expect(play(.rtl), play(.ltr));
    });
  });

  group('a finger that joins or leaves', () {
    test('changes neither scale nor rotation and carries nothing away', () {
      final hand = _Hand([_pinch(heard, log)])
        ..down(0, 1, const Offset(100, 100))
        ..down(0, 2, const Offset(200, 100))
        ..move(0.01, 2, const Offset(220, 100))
        ..move(0.02, 2, const Offset(340, 220));
      final (scale, rotation) = (heard.last.scale, heard.last.rotation);

      hand
        ..down(0.03, 3, const Offset(20, 280))
        ..move(0.04, 3, const Offset(20, 280));
      expect(heard.last.scale, closeTo(scale, 1e-9));
      expect(heard.last.rotation, closeTo(rotation, 1e-9));
      expect(heard.last.focalDelta, Offset.zero);

      hand
        ..up(0.05, 1)
        ..move(0.06, 2, const Offset(340, 220));
      expect(heard.last.scale, closeTo(scale, 1e-9));
      expect(heard.last.rotation, closeTo(rotation, 1e-9));
      expect(heard.last.focalDelta, Offset.zero);

      hand
        ..up(0.07, 3)
        ..move(0.08, 2, const Offset(350, 230));
      expect(heard.last.scale, closeTo(scale, 1e-9));
      expect(
        heard.last.focalDelta,
        const Offset(10, 10),
        reason: 'one finger alone still carries what two held',
      );
      expect(log, isNot(contains('end')));
      hand.up(0.09, 2);
      expect(log.last, 'end');
      expect(log.where((l) => l == 'end'), hasLength(1));
      expect(hand.session.isIdle, isTrue);
    });

    test('leaves what carry draws where it is, though the thing resists', () {
      // A photo that shows half of what the fingers ask for past twice its
      // size.
      double shown(double scale) => scale <= 2 ? scale : 2 + (scale - 2) / 2;
      var at = const Offset(150, 150);
      var drawn = 1.0;
      final path = <Offset>[];
      final pinch = PinchInteraction(
        onUpdate: (d) {
          final to = shown(d.scale);
          at = d.carry(at, scaledBy: to / drawn);
          drawn = to;
          path.add(at);
        },
      );
      final hand = _Hand([pinch])
        ..down(0, 1, const Offset(100, 100))
        ..down(0, 2, const Offset(120, 100))
        ..move(0.01, 2, const Offset(140, 100))
        ..move(0.02, 2, const Offset(290, 100));
      expect(drawn, greaterThan(3));
      final before = path.last;
      hand
        ..up(0.03, 1)
        ..move(0.04, 2, const Offset(291, 100));
      expect((path.last - before).distance, closeTo(1, 1e-9));
      final alone = path.last;
      hand
        ..down(0.05, 3, const Offset(10, 290))
        ..move(0.06, 3, const Offset(10, 290));
      expect((path.last - alone).distance, closeTo(0, 1e-9));
    });

    test('takes over a drag that one finger began', () {
      final hand = _Hand([_pinch(heard, log, oneFinger: true)])
        ..down(0, 1, const Offset(100, 100))
        ..move(0.01, 1, const Offset(100, 120))
        ..move(0.02, 1, const Offset(100, 150));
      expect(log, ['start', 'update']);
      expect(heard.last.focalDelta, const Offset(0, 30));
      expect(
        hand.down(0.03, 2, const Offset(200, 150)).disposition,
        GestureDisposition.accepted,
      );
      hand.move(0.04, 2, const Offset(300, 150));
      expect(heard.last.scale, closeTo(2, 1e-9));
      expect(heard.last.focalDelta, const Offset(50, 0));
    });
  });

  test('carry keeps what lies between the fingers between them, turned and '
      'grown', () {
    const pinch = PinchInteractionDetails(
      time: 0,
      focalPoint: Offset(110, 100),
      focalDelta: Offset(10, 0),
    );
    expect(
      pinch.carry(const Offset(100, 100), scaledBy: 3, turnedBy: 1),
      const Offset(110, 100),
    );
    final turned = pinch.carry(
      const Offset(110, 100),
      scaledBy: 2,
      turnedBy: math.pi / 2,
    );
    expect(turned.dx, closeTo(110, 1e-9));
    expect(turned.dy, closeTo(120, 1e-9));
  });

  group('a release', () {
    _Hand spread() {
      final hand = _Hand([_pinch(heard, log)])
        ..down(0, 1, const Offset(100, 100))
        ..down(0, 2, const Offset(200, 100))
        ..move(0.01, 2, const Offset(220, 100));
      for (var i = 1; i <= 5; i++) {
        // A tenth of the start's span in each hundredth of a second.
        hand.move(0.01 + i * 0.01, 2, Offset(220 + 12.0 * i, 100));
      }
      return hand;
    }

    test('says how fast the scale and the middle went, though the fingers '
        'lift one after the other', () {
      spread()
        ..up(0.062, 1)
        ..up(0.08, 2);
      expect(heard.last.scaleVelocity, closeTo(10, 0.01));
      expect(heard.last.velocity.dx, closeTo(600, 0.01));
      expect(heard.last.heldStill, isFalse);
    });

    test('has no speed of the scale once one finger went on alone', () {
      spread()
        ..up(0.062, 1)
        ..move(0.3, 2, const Offset(290, 100))
        ..up(0.31, 2);
      expect(heard.last.scaleVelocity, 0);
      expect(heard.last.rotationVelocity, 0);
    });

    test('says that the fingers rested', () {
      spread()
        ..up(0.4, 1)
        ..up(0.41, 2);
      expect(heard.last.heldStill, isTrue);
    });
  });

  group('beside the other gestures of a region', () {
    test('two fingers that part pinch, though a drag sees one travel', () {
      final hand = _Hand([_pinch(heard, log), _drag(log)])
        ..down(0, 1, const Offset(100, 100))
        ..down(0, 2, const Offset(200, 100))
        ..move(0.01, 1, const Offset(80, 100));
      expect(log, ['start']);
      hand
        ..move(0.02, 1, const Offset(60, 100))
        ..up(0.03, 1)
        ..up(0.03, 2);
      expect(log, ['start', 'update', 'end']);
    });

    test('a pinch that starts takes every finger, and one a drag took '
        'leaves the others', () {
      final hand = _Hand([_pinch(heard, log), _drag(log)])
        ..down(0, 1, const Offset(100, 100))
        ..down(0, 2, const Offset(200, 100));
      final output = hand.move(0.01, 2, const Offset(220, 100));
      expect(output.disposition, GestureDisposition.accepted);
      expect(output.others[1], GestureDisposition.accepted);

      final other = _Hand([_pinch(heard, log), _drag(log)])
        ..down(0, 1, const Offset(100, 100))
        ..down(0, 2, const Offset(200, 100))
        ..move(0.01, 1, const Offset(100, 106))
        ..move(0.01, 2, const Offset(200, 106));
      log.clear();
      final dragged = other.move(0.02, 1, const Offset(100, 111));
      expect(log, ['drag']);
      expect(dragged.others, {2: GestureDisposition.rejected});
      other
        ..move(0.03, 2, const Offset(290, 100))
        ..up(0.04, 1);
      expect(log, ['drag', 'dropped']);
      expect(other.session.isIdle, isTrue);
    });

    test(
      'a pinch takes every finger beside an observer that says something',
      () {
        final hand = _Hand([_Watcher(), _pinch(heard, log)])
          ..down(0, 1, const Offset(100, 100))
          ..down(0, 2, const Offset(200, 100));
        final output = hand.move(0.01, 2, const Offset(220, 100));
        expect(output.events, isNotEmpty);
        expect(output.others[1], GestureDisposition.accepted);
      },
    );

    test('a tap goes on under a second finger that rests, and a pinch ends '
        'it', () {
      final taps = <double>[];
      final hand =
          _Hand([
              _pinch(heard, log),
              TapInteraction(onTap: (t, _) => taps.add(t)),
            ])
            ..down(0, 1, const Offset(100, 100))
            ..up(0.05, 1);
      expect(taps, [0.05]);
      hand
        ..down(1, 1, const Offset(100, 100))
        ..down(1, 2, const Offset(200, 100))
        ..move(1.01, 2, const Offset(230, 100))
        ..up(1.02, 1)
        ..up(1.02, 2);
      expect(taps, [0.05]);
      expect(log, ['start', 'end']);
    });

    test('no other gesture begins under a finger that lands while others '
        'pinch', () {
      final hand = _Hand([_pinch(heard, log), _drag(log)])
        ..down(0, 1, const Offset(100, 100))
        ..down(0, 2, const Offset(200, 100))
        ..move(0.01, 2, const Offset(230, 100))
        ..up(0.02, 1)
        ..down(0.03, 3, const Offset(50, 50))
        ..move(0.04, 3, const Offset(50, 90));
      expect(log, isNot(contains('drag')));
      hand
        ..up(0.05, 2)
        ..up(0.05, 3)
        ..down(1, 4, const Offset(50, 50))
        ..move(1.01, 4, const Offset(50, 90));
      expect(log.last, 'drag');
    });

    test('a press that held the first finger lets go of it', () {
      final lit = <bool>[];
      final hand =
          _Hand([
              _pinch(heard, log),
              PressInteraction(
                onHighlightChanged: (t, {required highlighted}) =>
                    lit.add(highlighted),
              ),
            ])
            ..down(0, 1, const Offset(100, 100))
            ..down(0, 2, const Offset(200, 100));
      final output = hand.move(0.01, 2, const Offset(230, 100));
      expect(output.disposition, GestureDisposition.accepted);
      expect(lit, [true, false]);
    });
  });

  group('an interaction hears one end of each finger it heard land', () {
    test('beside one that recognizes as the finger lands', () {
      _Hand([
          _Decides(log, 'a'),
          _Decides(log, 'b', on: 1),
          _Decides(log, 'c'),
        ])
        ..down(0, 1, const Offset(100, 100))
        ..up(0.1, 1);
      expect(log, ['a down 1', 'b down 1', 'a cancel 1', 'b up 1']);
    });

    test('beside one that recognizes as the finger lifts', () {
      _Hand([
          _Decides(log, 'a'),
          _Decides(log, 'b', on: 2),
          _Decides(log, 'c'),
        ])
        ..down(0, 1, const Offset(100, 100))
        ..up(0.1, 1);
      expect(log.skip(3), ['a up 1', 'b up 1', 'c cancel 1']);
    });

    test('beside one that recognizes as the finger is taken away', () {
      InteractionSession([
          _Decides(log, 'a'),
          _Decides(log, 'b', on: 2),
          _Decides(log, 'c'),
        ])
        ..handle(
          const PointerDownInput(
            time: 0,
            pointer: 1,
            position: Offset(100, 100),
            regionSize: _size,
          ),
        )
        ..handle(
          const PointerCancelInput(
            time: 0.1,
            pointer: 1,
            reason: PointerCancelReason.platform,
          ),
        );
      expect(log.skip(3), ['a cancel 1', 'b cancel 1', 'c cancel 1']);
    });

    test(
      'as a quick tap in a scroll view brings the landing with the lift',
      () {
        final session =
            InteractionSession([
                _Decides(log, 'a', on: 1, role: InteractionRole.control),
                _Decides(log, 'b', role: InteractionRole.control),
              ])
              ..handle(
                const PointerDownInput(
                  time: 0,
                  pointer: 1,
                  position: Offset(100, 100),
                  regionSize: _size,
                  scrollAxes: {Axis.vertical},
                ),
              )
              ..handle(
                PointerUpInput(
                  time: 0.05,
                  pointer: 1,
                  position: const Offset(100, 100),
                  regionBox: Offset.zero & _size,
                ),
              );
        expect(log, ['a down 1', 'a up 1']);
        expect(session.isIdle, isTrue);
      },
    );

    test('of a second finger too', () {
      final hand =
          _Hand([
              _Decides(log, 'a', several: true),
              _Decides(log, 'b', on: 2, several: true),
              _Decides(log, 'c', several: true),
            ])
            ..down(0, 1, const Offset(100, 100))
            ..down(0, 2, const Offset(200, 100));
      expect(log.skip(3), [
        'a down 2',
        'b down 2',
        'a cancel 1',
        'c cancel 1',
        'a cancel 2',
      ]);
      log.clear();
      hand
        ..up(0.1, 2)
        ..up(0.1, 1);
      expect(log, ['b up 2', 'b up 1']);

      log.clear();
      _Hand([
          _Decides(log, 'a', several: true),
          _Decides(log, 'b', on: 3, several: true),
        ])
        ..down(0, 1, const Offset(100, 100))
        ..down(0, 2, const Offset(200, 100))
        ..up(0.1, 2)
        ..up(0.1, 1);
      expect(log.skip(4), ['a up 2', 'b up 2', 'a cancel 1', 'b up 1']);
    });
  });

  test('a finger the system takes cancels the pinch once, and the rest of '
      'the fingers hold nothing', () {
    final hand = _Hand([_pinch(heard, log)])
      ..down(0, 1, const Offset(100, 100))
      ..down(0, 2, const Offset(200, 100))
      ..move(0.01, 2, const Offset(230, 100))
      ..cancel(0.02, 1)
      ..move(0.03, 2, const Offset(290, 100))
      ..up(0.04, 2);
    expect(log, ['start', 'cancel']);
    expect(hand.session.isIdle, isTrue);
    hand
      ..down(1, 1, const Offset(100, 100))
      ..down(1, 2, const Offset(200, 100))
      ..move(1.01, 2, const Offset(230, 100));
    expect(log.last, 'start');
  });

  group('on the screen', () {
    testWidgets('a pinch in a scroll view zooms and does not scroll; one '
        'finger scrolls', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final interactions = [_pinch(heard, log)];
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 300,
            height: 300,
            child: ListView(
              controller: scroll,
              children: [_region(interactions), const SizedBox(height: 900)],
            ),
          ),
        ),
      );
      final a = await tester.startGesture(const Offset(150, 140));
      final b = await tester.startGesture(const Offset(150, 160));
      for (var i = 0; i < 10; i++) {
        await a.moveBy(const Offset(0, -8));
        await b.moveBy(const Offset(0, 8));
        await tester.pump(const Duration(milliseconds: 8));
      }
      expect(log.first, 'start');
      expect(heard.last.scale, greaterThan(3));
      expect(scroll.offset, 0);
      await a.up();
      await b.up();
      expect(log.last, 'end');

      log.clear();
      final one = await tester.startGesture(const Offset(150, 250));
      for (var i = 0; i < 10; i++) {
        await one.moveBy(const Offset(0, -10));
        await tester.pump(const Duration(milliseconds: 8));
      }
      await one.up();
      expect(log, isEmpty);
      expect(scroll.offset, greaterThan(50));
      await tester.pumpAndSettle();
    });

    testWidgets('a finger the scroll view took is not half of a pinch', (
      tester,
    ) async {
      final interactions = [_pinch(heard, log)];
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 300,
            height: 300,
            child: ListView(
              children: [_region(interactions), const SizedBox(height: 900)],
            ),
          ),
        ),
      );
      final a = await tester.startGesture(const Offset(150, 250));
      await a.moveBy(const Offset(0, -30));
      final b = await tester.startGesture(const Offset(50, 100));
      await a.moveBy(const Offset(0, -60));
      expect(log, isEmpty);
      await a.up();
      await b.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a region that moves with the fingers measures globally', (
      tester,
    ) async {
      final interactions = [_pinch(heard, log, global: true)];
      Widget at(double left) => _app(
        Padding(
          padding: EdgeInsets.only(left: left),
          child: _region(interactions),
        ),
      );
      await tester.pumpWidget(at(0));
      final a = await tester.startGesture(const Offset(100, 100));
      await tester.pumpWidget(at(50));
      final b = await tester.startGesture(const Offset(200, 100));
      await b.moveTo(const Offset(220, 100));
      await b.moveTo(const Offset(340, 100));
      expect(heard.last.scale, closeTo(2, 1e-9));
      expect(heard.last.focalPoint, const Offset(220, 100));
      await a.up();
      await b.up();
    });

    testWidgets('a pinch and a turn on a trackpad pinch, a pan does not', (
      tester,
    ) async {
      final interactions = [_pinch(heard, log), _drag(log)];
      await tester.pumpWidget(_app(_region(interactions)));
      final pad = await tester.createGesture(kind: PointerDeviceKind.trackpad);
      await pad.panZoomStart(const Offset(150, 100));
      await pad.panZoomUpdate(const Offset(150, 100), scale: 1.04);
      expect(log, isEmpty);
      await pad.panZoomUpdate(const Offset(150, 100), scale: 1.1);
      expect(log, ['start']);
      await pad.panZoomUpdate(
        const Offset(150, 100),
        scale: 2.2,
        rotation: 0.5,
        pan: const Offset(30, 0),
      );
      expect(heard.last.scale, closeTo(2, 1e-9));
      expect(heard.last.rotation, closeTo(0.5, 1e-9));
      expect(heard.last.focalDelta, const Offset(30, 0));
      expect(heard.last.kind, PointerDeviceKind.trackpad);
      await pad.panZoomEnd();
      expect(log, ['start', 'update', 'end']);

      log.clear();
      final pan = await tester.createGesture(kind: PointerDeviceKind.trackpad);
      await pan.panZoomStart(const Offset(150, 100));
      for (var i = 1; i < 6; i++) {
        await pan.panZoomUpdate(
          const Offset(150, 100),
          pan: Offset(8.0 * i, 0),
        );
      }
      await pan.panZoomEnd();
      expect(log, ['drag', 'dropped']);
    });

    testWidgets('a wheel with Control held zooms at the pointer and ends as '
        'it rests; without it the page scrolls', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final interactions = [_pinch(heard, log)];
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 300,
            height: 300,
            child: ListView(
              controller: scroll,
              children: [_region(interactions), const SizedBox(height: 900)],
            ),
          ),
        ),
      );
      final wheel = TestPointer(1, PointerDeviceKind.mouse)
        ..hover(const Offset(100, 80));
      await tester.sendEventToBinding(wheel.scroll(const Offset(0, 40)));
      await tester.pump();
      expect(log, isEmpty);
      expect(scroll.offset, 40);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendEventToBinding(wheel.scroll(const Offset(0, -100)));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.sendEventToBinding(wheel.scroll(const Offset(0, -100)));
      expect(log, ['start', 'update', 'update']);
      expect(heard.last.scale, closeTo(math.e, 1e-9));
      expect(heard.last.focalPoint, const Offset(100, 120));
      expect(scroll.offset, 40);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump(const Duration(milliseconds: 300));
      expect(log.last, 'end');
      expect(heard.last.velocity, Offset.zero);
    });

    testWidgets('a wheel with no key zooms where the pinch says so, and the '
        'page around it stays', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final interactions = [
        PinchInteraction(
          wheelZooms: true,
          onStart: (_) => log.add('start'),
          onUpdate: (pinch) {
            log.add('update');
            heard.add(pinch);
          },
          onEnd: (_) => log.add('end'),
        ),
      ];
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 300,
            height: 300,
            child: ListView(
              controller: scroll,
              children: [_region(interactions), const SizedBox(height: 900)],
            ),
          ),
        ),
      );
      final wheel = TestPointer(1, PointerDeviceKind.mouse)
        ..hover(const Offset(100, 80));
      await tester.sendEventToBinding(wheel.scroll(const Offset(0, -100)));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.sendEventToBinding(wheel.scroll(const Offset(0, -100)));
      expect(log, ['start', 'update', 'update']);
      expect(heard.last.scale, closeTo(math.e, 1e-9));
      expect(heard.last.focalPoint, const Offset(100, 80));
      expect(
        heard.last.carry(const Offset(120, 80), scaledBy: 2),
        const Offset(140, 80),
      );
      await tester.sendEventToBinding(wheel.scroll(const Offset(30, 0)));
      expect(heard, hasLength(2));
      expect(scroll.offset, 0);
      await tester.pump(const Duration(milliseconds: 300));
      expect(log.last, 'end');
    });

    testWidgets('Command zooms on Apple platforms alone', (tester) async {
      final interactions = [_pinch(heard, log)];
      await tester.pumpWidget(_app(_region(interactions)));
      final wheel = TestPointer(1, PointerDeviceKind.mouse)
        ..hover(const Offset(100, 80));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendEventToBinding(wheel.scroll(const Offset(0, -100)));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      final apple = switch (defaultTargetPlatform) {
        TargetPlatform.iOS || TargetPlatform.macOS => true,
        _ => false,
      };
      expect(log, apple ? ['start', 'update'] : isEmpty);
      await tester.pump(const Duration(seconds: 1));
    }, variant: TargetPlatformVariant.desktop());

    testWidgets('a pinch the platform reports as a wheel zooms too', (
      tester,
    ) async {
      final interactions = [_pinch(heard, log)];
      await tester.pumpWidget(_app(_region(interactions)));
      await tester.sendEventToBinding(
        const PointerScaleEvent(position: Offset(100, 100), scale: 1.5),
      );
      expect(heard.last.scale, 1.5);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(log, ['start', 'update', 'end']);
    });

    testWidgets('trackpadPinches false leaves trackpad and wheel alone', (
      tester,
    ) async {
      final interactions = [_pinch(heard, log, trackpadPinches: false)];
      await tester.pumpWidget(_app(_region(interactions)));
      await tester.sendEventToBinding(
        const PointerScaleEvent(position: Offset(100, 100), scale: 1.5),
      );
      final pad = await tester.createGesture(kind: PointerDeviceKind.trackpad);
      await pad.panZoomStart(const Offset(150, 100));
      await pad.panZoomUpdate(const Offset(150, 100), scale: 2);
      await pad.panZoomEnd();
      expect(log, isEmpty);
    });

    testWidgets('a region disabled or gone under two fingers, or as a wheel '
        'zooms, cancels once', (tester) async {
      for (final gone in [true, false]) {
        for (final byWheel in [true, false]) {
          log.clear();
          final interactions = [_pinch(heard, log)];
          await tester.pumpWidget(_app(_region(interactions)));
          final fingers = <TestGesture>[];
          if (byWheel) {
            await tester.sendEventToBinding(
              const PointerScaleEvent(position: Offset(100, 100), scale: 1.5),
            );
          } else {
            for (final x in [100.0, 200.0]) {
              fingers.add(await tester.startGesture(Offset(x, 100)));
            }
            await fingers.last.moveBy(const Offset(40, 0));
          }
          expect(log.first, 'start');
          await tester.pumpWidget(
            gone
                ? const SizedBox()
                : _app(_region(interactions, enabled: false)),
          );
          for (final finger in fingers) {
            await finger.moveBy(const Offset(5, 0));
            await finger.up();
          }
          await tester.pump(const Duration(seconds: 1));
          expect(
            log.where((l) => l == 'cancel' || l == 'end'),
            ['cancel'],
            reason: 'gone $gone, by wheel $byWheel',
          );
        }
      }
    });

    testWidgets('keys and a screen reader zoom through a command beside it', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final commands = <ValueCommand>[];
      final interactions = [
        _pinch(heard, log),
        CommandInteraction(onAdjust: (input) => commands.add(input.command)),
      ];
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        _app(
          InputRegion(
            interactions: interactions,
            focusNode: focus,
            semantics: const SemanticsProperties(
              label: 'Photo',
              value: '100%',
              increasedValue: '150%',
              decreasedValue: '100%',
            ),
            child: const SizedBox(width: 300, height: 300),
          ),
        ),
      );
      focus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      tester.semantics.decrease(find.semantics.byLabel('Photo'));
      expect(commands, [ValueCommand.increase, ValueCommand.decrease]);
      semantics.dispose();
    });

    testWidgets('an observing pinch hears two fingers a drag shares', (
      tester,
    ) async {
      final interactions = [
        _pinch(heard, log, role: InteractionRole.observer),
        _drag(log),
      ];
      await tester.pumpWidget(_app(_region(interactions)));
      final a = await tester.startGesture(const Offset(100, 100));
      await a.moveBy(const Offset(0, 20));
      final b = await tester.startGesture(const Offset(200, 100));
      await b.moveBy(const Offset(40, 0));
      await a.up();
      await b.up();
      expect(log, ['drag', 'start', 'dropped', 'end']);
    });

    testWidgets('random fingers in a scroll view leave every pinch and drag '
        'ended once and the region idle', (tester) async {
      for (var seed = 0; seed < 80; seed++) {
        final random = math.Random(seed);
        log.clear();
        final pinch = _pinch(heard, log, oneFinger: seed.isEven);
        final interactions = [
          pinch,
          _drag(log, axis: seed % 3 == 0 ? null : Axis.horizontal),
        ];
        var enabled = true;
        Widget app() => _app(
          SizedBox(
            width: 300,
            height: 300,
            child: ListView(
              children: [
                _region(interactions, enabled: enabled),
                const SizedBox(height: 600),
              ],
            ),
          ),
        );
        await tester.pumpWidget(app());
        final fingers = <TestGesture>[];
        Offset any(double most) => Offset(
          random.nextDouble() * most - most / 2,
          random.nextDouble() * most - most / 2,
        );
        for (var i = 0; i < 40; i++) {
          switch (random.nextInt(12)) {
            case 0 || 1 when fingers.length < 4:
              fingers.add(
                await tester.startGesture(const Offset(150, 150) + any(200)),
              );
            case 2 when fingers.isNotEmpty:
              await fingers.removeAt(random.nextInt(fingers.length)).up();
            case 3 when fingers.isNotEmpty && random.nextInt(3) == 0:
              await fingers.removeAt(random.nextInt(fingers.length)).cancel();
            case 4 when random.nextInt(4) == 0:
              enabled = !enabled;
              await tester.pumpWidget(app());
            case _ when fingers.isNotEmpty:
              await fingers[random.nextInt(fingers.length)].moveBy(any(50));
          }
          await tester.pump(const Duration(milliseconds: 8));
        }
        for (final finger in fingers) {
          await finger.up();
        }
        final starts = log.where((l) => l == 'start').length;
        final ends = log.where((l) => l == 'end' || l == 'cancel').length;
        expect(ends, starts, reason: 'seed $seed: $log');
        final drags = log.where((l) => l == 'drag').length;
        final drops = log
            .where((l) => l == 'dropped' || l == 'drag cancelled')
            .length;
        expect(drops, drags, reason: 'seed $seed: $log');
        expect(pinch.dragged, isFalse, reason: 'seed $seed');

        // The arena is left clean: a pinch works at once.
        enabled = true;
        await tester.pumpWidget(app());
        await tester.pumpAndSettle();
        log.clear();
        final a = await tester.startGesture(const Offset(100, 20));
        final b = await tester.startGesture(const Offset(200, 20));
        await b.moveBy(const Offset(40, 0));
        expect(log, ['start'], reason: 'seed $seed');
        await a.up();
        await b.up();
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}
