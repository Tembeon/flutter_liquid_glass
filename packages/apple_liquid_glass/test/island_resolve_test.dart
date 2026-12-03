import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);

final class _Island {
  const _Island(
    this.id,
    this.rect, {
    this.union,
    this.shape = LiquidRoundedSuperellipse.capsule,
    this.glass = const Glass.regular(),
  });

  final String id;
  final Rect rect;
  final Object? union;
  final LiquidShape shape;
  final Glass glass;
}

class _Scene extends StatefulWidget {
  const _Scene({
    required this.islands,
    this.spacing = 40,
    this.reduceMotion = false,
  });

  final List<_Island> islands;
  final double spacing;
  final bool reduceMotion;

  @override
  State<_Scene> createState() => _SceneState();
}

class _SceneState extends State<_Scene> {
  late List<_Island> islands = widget.islands;

  void change(List<_Island> next) => setState(() => islands = next);

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: MotionTraitsOverride(
      traits: MotionTraits(
        reduceMotion: widget.reduceMotion,
        prefersCrossFade: false,
      ),
      child: GlassScope(
        renderer: const FlatGlassRenderer(),
        child: Align(
          alignment: Alignment.topLeft,
          child: GlassContainer(
            spacing: widget.spacing,
            child: SizedBox(
              width: 600,
              height: 400,
              child: Stack(
                children: [
                  for (final island in islands)
                    Positioned.fromRect(
                      key: ValueKey(island.id),
                      rect: island.rect,
                      child: GlassIsland(
                        id: island.id,
                        union: island.union,
                        shape: island.shape,
                        glass: island.glass,
                        child: const SizedBox.expand(),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

_SceneState _scene(WidgetTester tester) =>
    tester.state<_SceneState>(find.byType(_Scene));

GlassFrame _frameOf(WidgetTester tester, String id) => tester
    .widget<GlassSurface>(
      find.descendant(
        of: find.byKey(ValueKey(id)),
        matching: find.byType(GlassSurface),
      ),
    )
    .frame!
    .value;

// Where an island's glass is seen, in the container's coordinates.
Rect _drawn(WidgetTester tester, String id) {
  final frame = _frameOf(tester, id);
  final box = tester.getRect(find.byKey(ValueKey(id)));
  final rect = frame.rect?.shift(box.topLeft) ?? box;
  return Rect.fromCenter(
    center: rect.center,
    width: rect.width * frame.scaleX,
    height: rect.height * frame.scaleY,
  );
}

// The bodies the container draws leaving now, in the order their islands
// joined it.
List<GlassFrame> _ghosts(WidgetTester tester) => [
  for (final slot in tester.widgetList<GlassSurface>(
    find.descendant(
      of: find.byType(GlassContainer),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is GlassSurface &&
            widget.child.runtimeType.toString() == '_LeavingContentImage',
      ),
    ),
  ))
    if (slot.frame!.value.opacity > 0) slot.frame!.value,
];

Future<void> _frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(_frame);
  }
}

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('islands that come in together all grow out of one partner, '
      'one reaching it through another that comes in with it, and shrink '
      'back into it as they leave together (islands passport, N to 1, iOS '
      '27.2 simulator: C 140 points from A and 30 beyond B)', (tester) async {
    const a = _Island('a', Rect.fromLTWH(0, 0, 80, 50));
    const b = _Island('b', Rect.fromLTWH(110, 0, 80, 50));
    const c = _Island('c', Rect.fromLTWH(220, 0, 80, 50));
    await tester.pumpWidget(const _Scene(islands: [a]));
    await tester.pump();
    _scene(tester).change(const [a, b, c]);
    await tester.pump();
    for (final id in ['b', 'c']) {
      final start = _drawn(tester, id);
      expect(start.center, a.rect.center, reason: id);
      expect(start.size, const Size(16, 10), reason: id);
    }
    await tester.pumpAndSettle();

    _scene(tester).change(const [a]);
    await tester.pump();
    expect(_ghosts(tester), hasLength(2));
    await _frames(tester, 40);
    for (final ghost in _ghosts(tester)) {
      expect(
        (ghost.rect!.center - a.rect.center).distance,
        lessThan(10),
      );
      expect(ghost.rect!.width, lessThan(40));
    }
    await tester.pumpAndSettle();
  });
}
