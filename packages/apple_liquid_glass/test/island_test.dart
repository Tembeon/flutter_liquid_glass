import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);

Widget _app(Widget child, {bool reduceMotion = false}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MotionTraitsOverride(
    traits: MotionTraits(reduceMotion: reduceMotion),
    child: GlassScope(
      renderer: const FlatGlassRenderer(),
      child: Align(alignment: Alignment.topLeft, child: child),
    ),
  ),
);

class _Bar extends StatefulWidget {
  const _Bar({
    required this.ids,
    this.transition = GlassIslandTransition.matched,
    this.gap = 8,
    this.reduceMotion = false,
  });

  final List<String> ids;
  final GlassIslandTransition transition;
  final double gap;
  final bool reduceMotion;

  @override
  State<_Bar> createState() => _BarState();
}

class _BarState extends State<_Bar> {
  late List<String> ids = widget.ids;

  void change(List<String> next) => setState(() => ids = next);

  @override
  Widget build(BuildContext context) => _app(
    GlassContainer(
      spacing: 12,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final id in ids) ...[
            if (id != ids.first) SizedBox(width: widget.gap),
            GlassIsland(
              key: ValueKey(id),
              id: id,
              transition: widget.transition,
              child: SizedBox(width: id.length * 20.0, height: 44),
            ),
          ],
        ],
      ),
    ),
    reduceMotion: widget.reduceMotion,
  );
}

GlassFrame _frameOf(WidgetTester tester, String id) => tester
    .widget<GlassSurface>(
      find.descendant(
        of: find.byKey(ValueKey(id)),
        matching: find.byType(GlassSurface),
      ),
    )
    .frame!
    .value;

Rect _boxOf(WidgetTester tester, String id) =>
    tester.getRect(find.byKey(ValueKey(id)));

GlassFrame _ghost(WidgetTester tester) => tester
    .widget<GlassSurface>(
      find.descendant(
        of: find.byType(GlassContainer),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is GlassSurface &&
              widget.child is SizedBox &&
              (widget.child as SizedBox).width == double.infinity,
        ),
      ),
    )
    .frame!
    .value;

Future<void> _frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(_frame);
  }
}

void main() {
  setUp(MotionClock.debugReset);

  testWidgets("a container's first frame shows its islands in place", (
    tester,
  ) async {
    await tester.pumpWidget(const _Bar(ids: ['ab', 'cdef']));
    for (final id in ['ab', 'cdef']) {
      final frame = _frameOf(tester, id);
      expect(frame.rect, isNull);
      expect(frame.opacity, 1);
    }
    expect(_ghost(tester).opacity, 0);
  });

  testWidgets('an island added beside another grows out of it, from a '
      "fifth of its size at the neighbour's center", (tester) async {
    await tester.pumpWidget(const _Bar(ids: ['ab']));
    await tester.pump();
    tester.state<_BarState>(find.byType(_Bar)).change(['ab', 'cdef']);
    await tester.pump();
    final neighbour = _boxOf(tester, 'ab');
    final box = _boxOf(tester, 'cdef');
    final drawn = _frameOf(tester, 'cdef').rect!.shift(box.topLeft);
    expect(drawn.center.dx, moreOrLessEquals(neighbour.center.dx));
    expect(drawn.center.dy, moreOrLessEquals(neighbour.center.dy));
    expect(drawn.width, moreOrLessEquals(box.width / 5));
    expect(_frameOf(tester, 'cdef').opacity, 1);
    await _frames(tester, 6);
    final growing = _frameOf(tester, 'cdef').rect!.shift(box.topLeft);
    expect(growing.width, inExclusiveRange(box.width / 5, box.width + 8));
    await tester.pumpAndSettle();
    expect(_frameOf(tester, 'cdef').rect, isNull);
  });

  testWidgets('an island added far from any other materializes: it fades '
      'in settling from a little larger', (tester) async {
    await tester.pumpWidget(const _Bar(ids: ['ab'], gap: 100));
    await tester.pump();
    tester.state<_BarState>(find.byType(_Bar)).change(['ab', 'cdef']);
    await tester.pump();
    final appearing = _frameOf(tester, 'cdef');
    expect(appearing.opacity, lessThan(0.05));
    expect(appearing.scaleX, moreOrLessEquals(1 + 16 / 80, epsilon: 0.01));
    expect(appearing.scaleY, moreOrLessEquals(1 + 0.2, epsilon: 0.01));
    await tester.pumpAndSettle();
    expect(_frameOf(tester, 'cdef').opacity, 1);
    expect(_frameOf(tester, 'cdef').scaleX, 1);
  });

  testWidgets('an identity transition, or Reduce Motion, shows and removes '
      'an island at once', (tester) async {
    await tester.pumpWidget(
      const _Bar(ids: ['ab'], transition: GlassIslandTransition.identity),
    );
    await tester.pump();
    final bar = tester.state<_BarState>(find.byType(_Bar));
    bar.change(['ab', 'cdef']);
    await tester.pump();
    expect(_frameOf(tester, 'cdef').rect, isNull);
    expect(_frameOf(tester, 'cdef').opacity, 1);
    bar.change(['ab']);
    await tester.pump();
    expect(_ghost(tester).opacity, 0);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const _Bar(ids: ['ab'], reduceMotion: true));
    await tester.pump();
    tester.state<_BarState>(find.byType(_Bar)).change(['ab', 'cdef']);
    await tester.pump();
    expect(_frameOf(tester, 'cdef').rect, isNull);
    expect(_frameOf(tester, 'cdef').opacity, 1);
  });

  testWidgets('an island that leaves shrinks into its neighbour, drawn by '
      'its container', (tester) async {
    await tester.pumpWidget(const _Bar(ids: ['ab', 'cdef']));
    await tester.pump();
    final leaving = _boxOf(tester, 'cdef');
    final neighbour = _boxOf(tester, 'ab');
    final container = tester.getRect(find.byType(GlassContainer));
    tester.state<_BarState>(find.byType(_Bar)).change(['ab']);
    await tester.pump();
    final ghost = _ghost(tester);
    expect(ghost.opacity, 1);
    expect(ghost.rect!.shift(container.topLeft), leaving);
    await _frames(tester, 30);
    final shrunk = _ghost(tester).rect!.shift(container.topLeft);
    expect(shrunk.width, lessThan(leaving.width / 2));
    expect(
      (shrunk.center - _boxOf(tester, 'ab').center).distance,
      lessThan((leaving.center - neighbour.center).distance / 2),
    );
    await tester.pumpAndSettle();
    expect(_ghost(tester).opacity, 0);
  });

  testWidgets('an island whose id another island takes in the same build '
      'flies there, and no ghost is drawn', (tester) async {
    await tester.pumpWidget(_app(const _Swap()));
    await tester.pump();
    final from = tester.getRect(find.byKey(const ValueKey('left')));
    tester.state<_SwapState>(find.byType(_Swap)).swap();
    await tester.pump();
    final box = tester.getRect(find.byKey(const ValueKey('right')));
    final frame = tester
        .widget<GlassSurface>(
          find.descendant(
            of: find.byKey(const ValueKey('right')),
            matching: find.byType(GlassSurface),
          ),
        )
        .frame!
        .value;
    expect(frame.rect!.shift(box.topLeft), rectMoreOrLessEquals(from));
    expect(_ghost(tester).opacity, 0);
    await tester.pumpAndSettle();
  });

  testWidgets('under Reduce Motion an island whose id another island takes '
      'in the same build refuses the match: it shows in its own place at '
      'once and the old one leaves no ghost', (tester) async {
    await tester.pumpWidget(_app(const _Swap(), reduceMotion: true));
    await tester.pump();
    tester.state<_SwapState>(find.byType(_Swap)).swap();
    await tester.pump();
    final frame = tester
        .widget<GlassSurface>(
          find.descendant(
            of: find.byKey(const ValueKey('right')),
            matching: find.byType(GlassSurface),
          ),
        )
        .frame!
        .value;
    expect(frame.rect, isNull);
    expect(frame.opacity, 1);
    expect(_ghost(tester).opacity, 0);
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}

class _Swap extends StatefulWidget {
  const _Swap();

  @override
  State<_Swap> createState() => _SwapState();
}

class _SwapState extends State<_Swap> {
  bool right = false;

  void swap() => setState(() => right = !right);

  @override
  Widget build(BuildContext context) => GlassContainer(
    spacing: 12,
    child: SizedBox(
      width: 400,
      height: 100,
      child: Stack(
        children: [
          if (!right)
            const Positioned(
              left: 0,
              top: 0,
              child: GlassIsland(
                key: ValueKey('left'),
                id: #moving,
                child: SizedBox(width: 60, height: 44),
              ),
            )
          else
            const Positioned(
              left: 300,
              top: 40,
              child: GlassIsland(
                key: ValueKey('right'),
                id: #moving,
                child: SizedBox(width: 90, height: 44),
              ),
            ),
        ],
      ),
    ),
  );
}
