import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/frames.dart';

/// The ways a card can stand on the screen, and how far a view that flies over
/// it may stray from where it would fly on a flat one: an identity is handed
/// over by its bounds on the screen, which are more than a view there where its
/// sides run aslant, and flies straight there, not on a card in perspective.
final Map<String, (Matrix4, double)> _turns = {
  'turned about its upright': (Matrix4.rotationY(0.9), 0.5),
  'turned about its upright in perspective': (
    Matrix4.identity()
      ..setEntry(3, 2, 0.001)
      ..rotateY(0.9),
    20,
  ),
  'leaning back in perspective': (
    Matrix4.identity()
      ..setEntry(3, 2, 0.002)
      ..rotateX(-0.6),
    20,
  ),
  'turned in the screen': (Matrix4.rotationZ(0.3), 12),
};

const _card = Key('card');

Widget _on(Matrix4 turn, Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(
    child: Transform(
      alignment: Alignment.center,
      transform: turn,
      child: SizedBox(key: _card, width: 400, height: 300, child: child),
    ),
  ),
);

RenderBox _box(WidgetTester tester, Key key) =>
    tester.renderObject<RenderBox>(find.byKey(key));

/// Where [key]'s corners are drawn, on the card's plane.
List<Offset> _cornersOnCard(WidgetTester tester, Key key) {
  final box = _box(tester, key);
  final fromScreen = Matrix4.tryInvert(
    PointerEvent.removePerspectiveTransform(
      _box(tester, _card).getTransformTo(null),
    ),
  )!;
  final Size(:width, :height) = box.size;
  return [
    for (final corner in [
      Offset.zero,
      Offset(width, 0),
      Offset(width, height),
      Offset(0, height),
    ])
      MatrixUtils.transformPoint(fromScreen, box.localToGlobal(corner)),
  ];
}

final class _Log() extends Interaction {
  this : super(role: InteractionRole.gesture);

  final List<(Offset, Rect)> heard = [];

  @override
  Set<InputKind> get takes => const {InputKind.pointer};

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput(:final position, :final regionSize):
        heard.add((position, Offset.zero & regionSize));
      case PointerMoveInput(:final position, :final regionBox) ||
          PointerUpInput(:final position, :final regionBox):
        heard.add((position, regionBox));
      default:
    }
    return InteractionUpdate.none;
  }
}

void main() {
  for (final MapEntry(key: name, value: (turn, stray)) in _turns.entries) {
    testWidgets('a view that takes an identity over on a card $name flies '
        'over the card as on a flat one', (tester) async {
      Future<List<List<Offset>>> flight(Matrix4 turn) async {
        MotionClock.debugReset();
        await tester.pumpWidget(const SizedBox());
        Widget at(Key key, Rect rect) => _on(
          turn,
          Stack(
            children: [
              Positioned.fromRect(
                key: ValueKey(rect),
                rect: rect,
                child: Matched(
                  id: #card,
                  child: SizedBox.expand(key: key),
                ),
              ),
            ],
          ),
        );
        const a = Key('a');
        const b = Key('b');
        await tester.pumpWidget(at(a, const Rect.fromLTWH(20, 30, 60, 40)));
        await tester.pump();
        await tester.pumpWidget(at(b, const Rect.fromLTWH(250, 180, 90, 80)));
        final corners = [_cornersOnCard(tester, b)];
        for (var i = 0; i < 30; i++) {
          await tester.pump(frame * 3);
          corners.add(_cornersOnCard(tester, b));
        }
        return corners;
      }

      final flat = await flight(Matrix4.identity());
      final turned = await flight(turn);
      expect(flat.first.first, isNot(flat.last.first));
      for (final (i, corners) in flat.indexed) {
        for (final (j, corner) in corners.indexed) {
          expect(
            turned[i][j],
            within(distance: i == flat.length - 1 ? 0.1 : stray, from: corner),
            reason: 'frame $i, corner $j',
          );
        }
      }
    });

    testWidgets('a region of a card $name hears a touch, its own or handed on, '
        'where it lies in it, and its box as it stands', (tester) async {
      final own = _Log();
      final handed = _Log();
      final port = InputPort();
      await tester.pumpWidget(
        _on(
          turn,
          Stack(
            children: [
              Positioned(
                left: 40,
                top: 60,
                width: 120,
                height: 90,
                child: InputRegion(
                  key: const Key('from'),
                  interactions: [own, port.forward],
                  child: const SizedBox.expand(),
                ),
              ),
              Positioned(
                left: 200,
                top: 20,
                width: 150,
                height: 200,
                child: InputRegion(
                  key: const Key('to'),
                  interactions: [handed],
                  port: port,
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      final from = _box(tester, const Key('from'));
      final finger = await tester.startGesture(
        from.localToGlobal(const Offset(30, 20)),
      );
      await finger.moveTo(from.localToGlobal(const Offset(70, 65)));
      await finger.up();
      expect(own.heard.length, 3);
      const at = [Offset(30, 20), Offset(70, 65), Offset(70, 65)];
      for (final (i, (position, box)) in own.heard.indexed) {
        expect(position, within(distance: 1e-3, from: at[i]));
        expect(
          box,
          within(distance: 1e-3, from: Offset.zero & const Size(120, 90)),
        );
      }
      expect(handed.heard.length, 3);
      for (final (i, (position, box)) in handed.heard.indexed) {
        expect(
          position,
          within(distance: 1e-3, from: at[i] + const Offset(-160, 40)),
        );
        expect(
          box,
          within(distance: 1e-3, from: Offset.zero & const Size(150, 200)),
        );
      }
    });
  }
}
