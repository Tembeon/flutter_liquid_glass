// Where a container's islands stood: what a change finds there holds for
// islands in a list inside the container, under a scroll inside it, moved by
// a later resolve round and for a container its parent moves without laying
// it out or painting it.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);

Widget _app(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: MotionTraitsOverride(
    reduceMotion: false,
    prefersCrossFade: false,
    child: GlassScope(
      renderer: const FlatGlassRenderer(),
      child: Align(alignment: Alignment.topLeft, child: child),
    ),
  ),
);

Widget _island(String id, {double width = 80}) => GlassIsland(
  key: ValueKey(id),
  id: id,
  child: SizedBox(width: width, height: 44),
);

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

// Where island [id]'s body is drawn now, globally, its swell included.
Rect _drawnOf(WidgetTester tester, String id) {
  final box = _boxOf(tester, id);
  final frame = _frameOf(tester, id);
  final rect = frame.rect?.shift(box.topLeft) ?? box;
  return Rect.fromCenter(
    center: rect.center,
    width: rect.width * frame.scaleX,
    height: rect.height * frame.scaleY,
  );
}

// Islands in a horizontal list inside a container, [ids] in order, each 80
// wide or [narrow] 40 wide, 8 apart; a plain item for each id that starts
// with '-'.
Widget _listed(
  List<String> ids, {
  ScrollController? scroll,
  Set<String> narrow = const {},
  Widget? below,
}) => _app(
  GlassContainer(
    spacing: 12,
    child: SizedBox(
      width: 600,
      height: 200,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 44,
            child: ListView(
              controller: scroll,
              scrollDirection: Axis.horizontal,
              children: [
                for (final id in ids)
                  Padding(
                    key: ValueKey('item-$id'),
                    padding: const EdgeInsets.only(right: 8),
                    child: id.startsWith('-')
                        ? const SizedBox(width: 40, height: 44)
                        : _island(id, width: narrow.contains(id) ? 40 : 80),
                  ),
              ],
            ),
          ),
          ?below,
        ],
      ),
    ),
  ),
);

// Puts its child [shift] points from its start, read in the frame's resolve
// phase: a change moves the child in a later round of the frame than the
// container above resolves in.
class const _LateShift({
  required final ValueListenable<double> shift,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLateShift(shift);
}

class _RenderLateShift(final ValueListenable<double> _shift)
    extends RenderShiftedBox
    with MotionResolveHost {
  this : super(null);

  double _at = 0;

  @override
  bool get resolvesEveryFrame => true;

  @override
  void resolve() {
    if (_shift.value == _at) return;
    _at = _shift.value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child!
      ..layout(constraints.loosen(), parentUsesSize: true);
    (child.parentData! as BoxParentData).offset = Offset(_at, 0);
    size = constraints.constrain(
      Size(child.size.width + 200, child.size.height),
    );
  }
}

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('an island in a list inside the container that an item put in '
      'before it moves, with no scroll, slides from where it stood', (
    tester,
  ) async {
    await tester.pumpWidget(_listed(['a', 'b']));
    await tester.pump();
    final before = _boxOf(tester, 'a');
    await tester.pumpWidget(_listed(['-x', 'a', 'b']));
    final after = _boxOf(tester, 'a');
    expect(after.left, before.left + 48);
    expect(_drawnOf(tester, 'a'), before);
    await tester.pump(_frame);
    expect(_drawnOf(tester, 'a').left, greaterThan(before.left));
    expect(_drawnOf(tester, 'a').left, lessThan(after.left));
  });

  testWidgets('an island that comes in beside a list inside the container '
      'grows out of where its neighbour in the list stood, as it does where '
      'the same change leaves that neighbour in place', (tester) async {
    // The body of island y, below the list, in the frames after it comes
    // in with [change] to the list.
    Future<List<Rect>> run(List<String> change) async {
      MotionClock.debugReset();
      final state = ValueNotifier((ids: ['a', 'b'], below: false));
      addTearDown(state.dispose);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        ValueListenableBuilder(
          valueListenable: state,
          builder: (context, state, _) => _listed(
            state.ids,
            below: state.below ? _island('y', width: 40) : null,
          ),
        ),
      );
      await tester.pump();
      withGlassContainerAnimation(
        () => state.value = (ids: change, below: true),
      );
      await tester.pump();
      final drawn = <Rect>[];
      for (var i = 0; i < 6; i++) {
        drawn.add(_drawnOf(tester, 'y'));
        await tester.pump(_frame);
      }
      return drawn;
    }

    final stays = await run(['a', 'b']);
    final moves = await run(['-x', 'a', 'b']);
    expect(_boxOf(tester, 'a').left, 48);
    for (var i = 0; i < stays.length; i++) {
      expect(
        moves[i],
        rectMoreOrLessEquals(stays[i], epsilon: 1e-6),
        reason: 'frame $i',
      );
    }
  });

  testWidgets('an island that comes in after a scroll inside the container '
      'grows out of its neighbour where the scroll left it, as it does in '
      'a list that starts there', (tester) async {
    // The body of island y, below the list, in the frames after it comes
    // in, the list scrolled to 100 by a jump, or from its start.
    Future<List<Rect>> run({required bool jumps}) async {
      MotionClock.debugReset();
      final scroll = ScrollController(initialScrollOffset: jumps ? 0 : 100);
      addTearDown(scroll.dispose);
      final below = ValueNotifier(false);
      addTearDown(below.dispose);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        ValueListenableBuilder(
          valueListenable: below,
          builder: (context, below, _) => _listed(
            ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'],
            scroll: scroll,
            below: below ? _island('y', width: 40) : null,
          ),
        ),
      );
      await tester.pump();
      if (jumps) {
        scroll.jumpTo(100);
        await tester.pump(_frame);
        await tester.pump(_frame);
      }
      withGlassContainerAnimation(() => below.value = true);
      await tester.pump();
      final drawn = <Rect>[];
      for (var i = 0; i < 6; i++) {
        drawn.add(_drawnOf(tester, 'y'));
        await tester.pump(_frame);
      }
      return drawn;
    }

    final starts = await run(jumps: false);
    final jumps = await run(jumps: true);
    for (var i = 0; i < starts.length; i++) {
      expect(
        jumps[i],
        rectMoreOrLessEquals(starts[i], epsilon: 1e-6),
        reason: 'frame $i',
      );
    }
  });

  testWidgets('an island that a resolve below the container moves, after the '
      "container's own, never slides, in the frame it moves or after", (
    tester,
  ) async {
    final shift = ValueNotifier<double>(0);
    addTearDown(shift.dispose);
    await tester.pumpWidget(
      _app(
        GlassContainer(
          spacing: 12,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _island('a', width: 44),
              const SizedBox(width: 8),
              _LateShift(shift: shift, child: _island('b', width: 44)),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    for (var i = 1; i <= 6; i++) {
      if (i.isOdd) shift.value = i * 10.0;
      tester.binding.scheduleFrame();
      await tester.pump(_frame);
      expect(_boxOf(tester, 'b').left, 52 + (i.isOdd ? i : i - 1) * 10.0);
      expect(_frameOf(tester, 'b').rect, isNull, reason: 'frame $i');
    }
  });

  testWidgets('a container its parent moved without laying it out or '
      'painting it, that then grows around its islands, grows from where its '
      'capsule stood', (tester) async {
    final ids = ValueNotifier(['b', 'c']);
    addTearDown(ids.dispose);
    final moved = ValueNotifier<double>(0);
    addTearDown(moved.dispose);
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder(
          valueListenable: moved,
          builder: (context, moved, child) =>
              Transform.translate(offset: Offset(moved, 0), child: child),
          child: RepaintBoundary(
            child: SizedBox(
              width: 400,
              height: 100,
              child: Align(
                alignment: Alignment.topRight,
                child: ValueListenableBuilder(
                  valueListenable: ids,
                  builder: (context, ids, _) => GlassContainer(
                    spacing: 12,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final id in ids)
                          GlassIsland(
                            key: ValueKey(id),
                            id: id,
                            union: 'capsule',
                            child: const SizedBox(width: 44, height: 44),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    for (var i = 1; i <= 3; i++) {
      moved.value = i * 20.0;
      await tester.pump(_frame);
    }
    // The capsule's body as it draws now, swell included, globally.
    Rect body() {
      final bodies = find
          .descendant(
            of: find.byType(GlassContainer),
            matching: find.byType(GlassSurface),
          )
          .evaluate()
          .where(
            (element) =>
                element.findAncestorWidgetOfExactType<GlassIsland>() == null,
          )
          .map((element) => (element.widget as GlassSurface).frame!.value)
          .where((frame) => frame.opacity > 0)
          .single;
      final rect = bodies.rect!.shift(
        tester.getRect(find.byType(GlassContainer)).topLeft,
      );
      return Rect.fromCenter(
        center: rect.center,
        width: rect.width * bodies.scaleX,
        height: rect.height * bodies.scaleY,
      );
    }

    final stood = body();
    ids.value = ['a', 'b', 'c'];
    await tester.pump();
    expect(body(), rectMoreOrLessEquals(stood, epsilon: 1e-6));
    for (var i = 0; i < 10; i++) {
      await tester.pump(_frame);
      final now = body();
      expect(
        now.right,
        moreOrLessEquals(stood.right, epsilon: 1e-6),
        reason: 'frame $i',
      );
      expect(now.left, lessThan(stood.left), reason: 'frame $i');
    }
  });
}
