// Glass islands and layout: an island that layout moves slides on the
// change's springs, and one whose MotionLayout keeps it built as it leaves
// draws its own leave, its content live.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const double _width = 20;

/// Islands in a row, [_width] points per letter of their id and 44 tall, 8
/// apart, in a container with a spacing of 12; in a MotionLayout when
/// [slides]. Each island's content shows [count].
class const _Row({
  required final List<String> ids,
  required final ValueListenable<int> count,
  final bool slides = false,
  final GlassContainerVariant variant = GlassContainerVariant.standard,
}) extends StatefulWidget {
  @override
  State<_Row> createState() => _RowState();
}

class _RowState() extends State<_Row> {
  late List<String> ids = widget.ids;

  void change(List<String> next) => setState(() => ids = next);

  @override
  Widget build(BuildContext context) {
    final children = [
      for (final id in ids) ...[
        if (id != ids.first) SizedBox(key: ValueKey('gap-$id'), width: 8),
        GlassIsland(
          key: ValueKey(id),
          id: id,
          child: SizedBox(
            key: ValueKey('content-$id'),
            width: id.length * _width,
            height: 44,
            child: ValueListenableBuilder(
              valueListenable: widget.count,
              builder: (context, count, _) => Text('$id $count'),
            ),
          ),
        ),
      ],
    ];
    return _app(
      GlassContainer(
        spacing: 12,
        variant: widget.variant,
        child: widget.slides
            ? MotionLayout(
                layoutBuilder: (context, children) =>
                    Row(mainAxisSize: MainAxisSize.min, children: children),
                children: children,
              )
            : Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

Widget _app(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: MotionTraitsOverride(
    reduceMotion: false,
    prefersCrossFade: false,
    child: GlassTestScope(
      child: Align(alignment: Alignment.topLeft, child: child),
    ),
  ),
);

/// Islands in a row as [_Row] lays them out, in a container with a spacing
/// of 12.
Widget _islands(List<String> ids) => GlassContainer(
  spacing: 12,
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final id in ids) ...[
        if (id != ids.first) const SizedBox(width: 8),
        GlassIsland(
          key: ValueKey(id),
          id: id,
          child: SizedBox(width: id.length * _width, height: 44),
        ),
      ],
    ],
  ),
);

_RowState _row(WidgetTester tester) =>
    tester.state<_RowState>(find.byType(_Row));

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

/// Where island [id]'s body is drawn now, globally.
Rect _drawnOf(WidgetTester tester, String id) {
  final box = _boxOf(tester, id);
  return _frameOf(tester, id).rect?.shift(box.topLeft) ?? box;
}

Offset _contentCenter(WidgetTester tester) =>
    tester.getRect(find.byKey(const ValueKey('content-cdef'))).center;

// The bodies the container draws itself now: unions and islands leaving.
List<GlassFrame> _bodies(WidgetTester tester) => [
  for (final element
      in find
          .descendant(
            of: find.byType(GlassContainer),
            matching: find.byType(GlassSurface),
          )
          .evaluate())
    if (element.findAncestorWidgetOfExactType<GlassIsland>() == null)
      if ((element.widget as GlassSurface).frame?.value case final frame?
          when frame.opacity > 0)
        frame,
];

/// How far a step on [spring] has come after [t] seconds.
double _progress(Spring spring, double t) =>
    (MotionValue<double>(0)..retarget(0, 1, spring: spring)).valueAt(t);

Future<void> _frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(glassPumpStep);
  }
}

void main() {
  testWidgets('an island that layout moves as one comes in before it slides '
      "from where it stood on the change's spring, inside withSpring and "
      'withGlassContainerAnimation, with no swell; inside withoutAnimation it '
      'jumps; in a MotionLayout the island draws the slide its item takes', (
    tester,
  ) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    for (final (slides, change, spring)
        in <(bool, void Function(VoidCallback), Spring?)>[
          for (final slides in [false, true]) ...[
            (
              slides,
              (change) => withSpring(Spring.smooth, change),
              Spring.smooth,
            ),
            (
              slides,
              withGlassContainerAnimation,
              GlassContainerVariant.standard.spring,
            ),
            (slides, withoutAnimation, null),
          ],
        ]) {
      MotionClock.debugReset();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _Row(ids: const ['ab', 'cdef'], count: count, slides: slides),
      );
      await tester.pump();
      final before = _boxOf(tester, 'cdef');
      final content = tester.getRect(
        find.byKey(const ValueKey('content-cdef')),
      );
      change(() => _row(tester).change(['gh', 'ab', 'cdef']));
      await tester.pump();
      final after = _boxOf(tester, 'cdef');
      expect(after.left, moreOrLessEquals(before.left + 2 * _width + 8));
      if (spring == null) {
        expect(_drawnOf(tester, 'cdef'), after);
        await tester.pump(glassPumpStep);
        expect(_frameOf(tester, 'cdef').rect, isNull);
        continue;
      }
      expect(_drawnOf(tester, 'cdef'), before, reason: '$slides, $spring');
      for (var i = 1; i <= 12; i++) {
        await tester.pump(glassPumpStep);
        final p = _progress(spring, i * 0.016);
        final drawn = _drawnOf(tester, 'cdef');
        expect(
          drawn.left,
          moreOrLessEquals(
            before.left + (after.left - before.left) * p,
            epsilon: 0.5,
          ),
          reason: '$slides, $spring, frame $i',
        );
        expect(
          _contentCenter(tester) - drawn.center,
          within(distance: 1e-6, from: Offset.zero),
          reason: 'the content rides the body',
        );
        final frame = _frameOf(tester, 'cdef');
        expect(frame.scaleX, 1);
        expect(frame.scaleY, 1);
      }
      await tester.pumpAndSettle();
      expect(_frameOf(tester, 'cdef').rect, isNull);
      expect(
        tester.getRect(find.byKey(const ValueKey('content-cdef'))),
        content.shift(after.topLeft - before.topLeft),
      );
    }
  });

  testWidgets("a bare setState slides a moved island on its container's own "
      'spring, the variant its container runs', (tester) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    const toolbar = GlassContainerVariant.toolbar;
    await tester.pumpWidget(
      _Row(ids: const ['ab', 'cdef'], count: count, variant: toolbar),
    );
    await tester.pump();
    final before = _boxOf(tester, 'cdef');
    _row(tester).change(['gh', 'ab', 'cdef']);
    await tester.pump();
    final after = _boxOf(tester, 'cdef');
    await _frames(tester, 6);
    final p = _progress(toolbar.spring, 6 * 0.016);
    expect(
      _drawnOf(tester, 'cdef').left,
      moreOrLessEquals(
        before.left + (after.left - before.left) * p,
        epsilon: 0.5,
      ),
    );
  });

  testWidgets('a scroll inside the container carries its islands, and a '
      'layout that moves an island every frame with no transaction carries '
      'it along: neither slides', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final left = ValueNotifier<double>(0);
    addTearDown(left.dispose);
    await tester.pumpWidget(
      _app(
        GlassContainer(
          spacing: 12,
          child: SizedBox(
            width: 300,
            height: 200,
            child: Column(
              children: [
                SizedBox(
                  height: 44,
                  child: ListView(
                    controller: scroll,
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final id in ['a', 'b', 'c', 'd', 'e', 'f'])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GlassIsland(
                            key: ValueKey(id),
                            id: id,
                            child: const SizedBox(width: 80, height: 44),
                          ),
                        ),
                    ],
                  ),
                ),
                ValueListenableBuilder(
                  valueListenable: left,
                  builder: (context, left, _) => Padding(
                    padding: EdgeInsets.only(left: left),
                    child: const Align(
                      alignment: Alignment.topLeft,
                      child: GlassIsland(
                        key: ValueKey('moving'),
                        id: 'moving',
                        child: SizedBox(width: 60, height: 44),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    for (var i = 1; i <= 10; i++) {
      scroll.jumpTo(i * 12.0);
      left.value = i * 6.0;
      await tester.pump(glassPumpStep);
      expect(_frameOf(tester, 'b').rect, isNull, reason: 'frame $i');
      final moving = _drawnOf(tester, 'moving');
      expect(
        (moving.left - _boxOf(tester, 'moving').left).abs(),
        lessThanOrEqualTo(6),
        reason: 'frame $i',
      );
    }
  });

  testWidgets('a layout move its controller carries moves islands in flight, '
      'and their union, on their courses: none slides again', (tester) async {
    final controller = GlassContainerController();
    final left = ValueNotifier<double>(0);
    addTearDown(left.dispose);
    await tester.pumpWidget(
      _app(
        GlassContainer(
          spacing: 12,
          controller: controller,
          child: SizedBox(
            width: 400,
            height: 44,
            child: ValueListenableBuilder(
              valueListenable: left,
              builder: (context, left, _) => Padding(
                padding: EdgeInsets.only(left: left),
                child: const Row(
                  children: [
                    GlassIsland(
                      key: ValueKey('a'),
                      id: 'a',
                      union: 'u',
                      child: SizedBox(width: 60, height: 44),
                    ),
                    SizedBox(width: 8),
                    GlassIsland(
                      key: ValueKey('b'),
                      id: 'b',
                      union: 'u',
                      child: SizedBox(width: 60, height: 44),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    controller.animate();
    left.value = 100;
    await _frames(tester, 3);
    final union = _bodies(tester).single.rect!;
    expect(union.left, inExclusiveRange(0, 100));
    for (var i = 1; i <= 4; i++) {
      final before = _bodies(tester).single.rect!;
      controller.carry(const Offset(10, 0));
      left.value = 100 + i * 10.0;
      await tester.pump();
      final carried = _bodies(tester).single.rect!;
      expect(carried.left, moreOrLessEquals(before.left + 10));
      expect(carried.width, moreOrLessEquals(before.width));
      await tester.pump(glassPumpStep);
    }
    await _frames(tester, 120);
    expect(_bodies(tester).single.rect!.left, moreOrLessEquals(140));
  });

  testWidgets('an island removed from a MotionLayout inside withSpring leaves '
      'by the law on its own body, shrinking into its neighbour with its '
      'content live: no image is taken, the container draws no body of its '
      'own, and the island goes once its leave ends', (tester) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    await tester.pumpWidget(
      _Row(ids: const ['ab', 'cdef'], count: count, slides: true),
    );
    await tester.pump();
    final neighbour = _boxOf(tester, 'ab');
    final box = _boxOf(tester, 'cdef');
    final snapshots = GlassIsland.debugSnapshots;
    withSpring(Spring.smooth, () => _row(tester).change(['ab']));
    await tester.pump();
    await _frames(tester, 6);
    expect(_bodies(tester), isEmpty);
    final drawn = _drawnOf(tester, 'cdef');
    expect(drawn.width, lessThan(box.width - 4));
    expect(drawn.center.dx, lessThan(box.center.dx - 4));
    expect(_frameOf(tester, 'cdef').opacity, inExclusiveRange(0, 1));
    expect(
      _contentCenter(tester) - drawn.center,
      within(distance: 1e-6, from: Offset.zero),
    );
    count.value = 1;
    await tester.pump(glassPumpStep);
    expect(find.text('cdef 1'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cdef')), findsNothing);
    expect(GlassIsland.debugSnapshots, snapshots);
    expect(neighbour, _boxOf(tester, 'ab'));
  });

  testWidgets('an island with no presence owner keeps its leave in its '
      'container, from an image of its content', (tester) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    await tester.pumpWidget(_Row(ids: const ['ab', 'cdef'], count: count));
    await tester.pump();
    final snapshots = GlassIsland.debugSnapshots;
    withSpring(Spring.smooth, () => _row(tester).change(['ab']));
    await tester.pump();
    await _frames(tester, 2);
    expect(find.byKey(const ValueKey('cdef')), findsNothing);
    expect(_bodies(tester), hasLength(1));
    expect(GlassIsland.debugSnapshots, snapshots + 1);
  });

  testWidgets('inside withGlassContainerAnimation an island leaving its '
      'MotionLayout makes its neighbour swell, as any island shrinking into '
      'one does', (tester) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    await tester.pumpWidget(
      _Row(ids: const ['ab', 'cdef'], count: count, slides: true),
    );
    await tester.pump();
    withGlassContainerAnimation(() => _row(tester).change(['ab']));
    await tester.pump();
    var swell = 1.0;
    for (var i = 0; i < 40; i++) {
      await tester.pump(glassPumpStep);
      final scale = _frameOf(tester, 'ab').scaleX;
      if (scale > swell) swell = scale;
    }
    expect(swell, greaterThan(1.05));
  });

  testWidgets('an island leaves on its own spring to the end, where it stood, '
      "however fast its MotionLayout's own leave of it ends: the layout "
      'keeps it built until the island ends its leave', (tester) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    await tester.pumpWidget(
      _Row(ids: const ['ab', 'cdef'], count: count, slides: true),
    );
    await tester.pump();
    final box = _boxOf(tester, 'cdef');
    withSpring(
      const Spring.response(0.15),
      () => withGlassContainerAnimation(() => _row(tester).change(['ab'])),
    );
    await tester.pump();
    var last = 1.0;
    var frames = 0;
    while (find.byKey(const ValueKey('cdef')).evaluate().isNotEmpty) {
      expect(_boxOf(tester, 'cdef'), box, reason: 'frame $frames');
      last = _frameOf(tester, 'cdef').opacity;
      await tester.pump(glassPumpStep);
      frames++;
      expect(frames, lessThan(300));
    }
    expect(frames * 0.016, greaterThan(0.8));
    expect(last, lessThan(0.02));
  });

  testWidgets('inside withGlassContainerAnimation an island its MotionLayout '
      'takes back while it shrinks into its neighbour grows again, and the '
      "neighbour is pushed toward it once more, also once the layout's own "
      'leave of it has ended (islands passport, interruption: the partner '
      'pulses and pushes again)', (tester) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    for (final layout in <Spring?>[null, const Spring.response(0.15)]) {
      MotionClock.debugReset();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _Row(ids: const ['ab', 'cdef'], count: count, slides: true),
      );
      await tester.pump();
      final neighbour = _boxOf(tester, 'ab');
      void change(List<String> next) {
        void run() =>
            withGlassContainerAnimation(() => _row(tester).change(next));
        if (layout == null) {
          run();
        } else {
          withSpring(layout, run);
        }
      }

      change(['ab']);
      await tester.pump();
      await _frames(tester, layout == null ? 6 : 30);
      expect(find.byKey(const ValueKey('cdef')), findsOneWidget);
      expect(_frameOf(tester, 'cdef').opacity, lessThan(0.9));
      change(['ab', 'cdef']);
      await tester.pump();
      var pushed = 0.0;
      for (var i = 0; i < 20; i++) {
        await tester.pump(glassPumpStep);
        final frame = _frameOf(tester, 'ab');
        final drawn = _drawnOf(tester, 'ab');
        final left = drawn.center.dx - drawn.width * frame.scaleX / 2;
        if (left - neighbour.left > pushed) pushed = left - neighbour.left;
      }
      expect(pushed, greaterThan(2), reason: '$layout');
      await tester.pumpAndSettle();
      expect(_frameOf(tester, 'cdef').opacity, 1);
    }
  });

  testWidgets('a keyboard inset that lifts the container frame by frame '
      'carries its islands: none slides, and one that comes in as it rises, '
      'inside withSpring, grows out of its neighbour where the inset has it '
      'now', (tester) async {
    final inset = ValueNotifier<double>(0);
    addTearDown(inset.dispose);
    final ids = ValueNotifier(['cdef']);
    addTearDown(ids.dispose);
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 400,
          height: 600,
          child: ValueListenableBuilder(
            valueListenable: inset,
            builder: (context, inset, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(viewInsets: EdgeInsets.only(bottom: inset)),
              child: child!,
            ),
            child: Builder(
              builder: (context) => Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: ValueListenableBuilder(
                    valueListenable: ids,
                    builder: (context, ids, _) => _islands(ids),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    for (var i = 1; i <= 12; i++) {
      inset.value = i * 20.0;
      if (i == 4) {
        withSpring(Spring.smooth, () => ids.value = ['cdef', 'ab']);
      }
      await tester.pump(glassPumpStep);
      expect(_frameOf(tester, 'cdef').rect, isNull, reason: 'frame $i');
      if (i != 4) continue;
      final partner = _boxOf(tester, 'cdef');
      final box = _boxOf(tester, 'ab');
      final drawn = _frameOf(tester, 'ab').rect!.shift(box.topLeft);
      expect(drawn.center.dx, moreOrLessEquals(partner.right - box.width / 2));
      expect(drawn.center.dy, moreOrLessEquals(partner.center.dy));
    }
  });

  testWidgets('a parent that moves the container carries its islands, in '
      'a bare change and inside withSpring: they draw as they do where it '
      'stays, and one that comes in with the move grows out of its neighbour '
      'where it stands now', (tester) async {
    final top = ValueNotifier<double>(0);
    addTearDown(top.dispose);
    final ids = ValueNotifier(['cdef']);
    addTearDown(ids.dispose);
    // Each frame, both islands' bodies in their neighbour's box.
    Future<List<(Rect?, Rect)>> run(
      void Function(VoidCallback) change, {
      required double move,
    }) async {
      MotionClock.debugReset();
      top.value = 0;
      ids.value = ['cdef'];
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          ValueListenableBuilder(
            valueListenable: top,
            builder: (context, top, child) => Padding(
              padding: EdgeInsets.only(top: top, left: top / 2),
              child: child,
            ),
            child: ValueListenableBuilder(
              valueListenable: ids,
              builder: (context, ids, _) => _islands(ids),
            ),
          ),
        ),
      );
      await tester.pump();
      change(() {
        top.value = move;
        ids.value = ['cdef', 'ab'];
      });
      final frames = <(Rect?, Rect)>[];
      for (var i = 0; i < 16; i++) {
        await tester.pump(i == 0 ? Duration.zero : glassPumpStep);
        final partner = _boxOf(tester, 'cdef');
        final box = _boxOf(tester, 'ab');
        final drawn = _frameOf(tester, 'ab').rect ?? Offset.zero & box.size;
        frames.add((
          _frameOf(tester, 'cdef').rect,
          drawn.shift(box.topLeft - partner.topLeft),
        ));
      }
      await tester.pumpAndSettle();
      return frames;
    }

    for (final change in <void Function(VoidCallback)>[
      (change) => change(),
      (change) => withSpring(Spring.smooth, change),
    ]) {
      final stays = await run(change, move: 0);
      final moves = await run(change, move: 80);
      final (_, start) = moves.first;
      expect(start.center.dx, moreOrLessEquals(80 - 40 / 2));
      expect(start.center.dy, moreOrLessEquals(22));
      for (var i = 0; i < stays.length; i++) {
        final (partner, island) = moves[i];
        final (stayingPartner, stayingIsland) = stays[i];
        expect(
          partner,
          stayingPartner == null
              ? isNull
              : rectMoreOrLessEquals(stayingPartner, epsilon: 1e-6),
          reason: 'frame $i',
        );
        expect(
          island,
          rectMoreOrLessEquals(stayingIsland, epsilon: 1e-6),
          reason: 'frame $i',
        );
      }
    }
  });

  testWidgets('a container that grows around its islands, right-aligned as '
      "a bar's trailing side: a capsule an item joins at its start grows "
      'leftward from where its body stood, and an island the growth leaves '
      'in place does not slide', (tester) async {
    final ids = ValueNotifier(['b', 'c']);
    addTearDown(ids.dispose);
    await tester.pumpWidget(
      _app(
        SizedBox(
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
                        union: id == 'z' ? null : 'capsule',
                        child: const SizedBox(width: 44, height: 44),
                      ),
                    const SizedBox(width: 12),
                    const GlassIsland(
                      key: ValueKey('z'),
                      id: 'z',
                      child: SizedBox(width: 44, height: 44),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    // The capsule's body as it draws now, swell included, globally.
    Rect body() {
      final frame = _bodies(tester).single;
      final rect = frame.rect!.shift(
        tester.getRect(find.byType(GlassContainer)).topLeft,
      );
      return Rect.fromCenter(
        center: rect.center,
        width: rect.width * frame.scaleX,
        height: rect.height * frame.scaleY,
      );
    }

    final stood = body();
    final z = _boxOf(tester, 'z');
    ids.value = ['a', 'b', 'c'];
    await tester.pump();
    expect(body(), stood);
    expect(_boxOf(tester, 'z'), z);
    for (var i = 0; i < 20; i++) {
      await tester.pump(glassPumpStep);
      expect(_frameOf(tester, 'z').rect, isNull, reason: 'frame $i');
      final now = body();
      expect(
        now.right,
        moreOrLessEquals(stood.right, epsilon: 1e-6),
        reason: 'frame $i',
      );
      expect(now.left, lessThan(stood.left), reason: 'frame $i');
    }
    await tester.pumpAndSettle();
    expect(body(), _boxOf(tester, 'a').expandToInclude(_boxOf(tester, 'c')));
  });

  testWidgets('an island whose MotionLayout takes it back while it leaves '
      'turns back from where it is drawn, with no jump', (tester) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    await tester.pumpWidget(
      _Row(ids: const ['ab', 'cdef'], count: count, slides: true),
    );
    await tester.pump();
    final box = _boxOf(tester, 'cdef');
    withSpring(Spring.smooth, () => _row(tester).change(['ab']));
    await tester.pump();
    await _frames(tester, 6);
    final leaving = _drawnOf(tester, 'cdef');
    final shown = _frameOf(tester, 'cdef').opacity;
    withSpring(Spring.smooth, () => _row(tester).change(['ab', 'cdef']));
    await tester.pump();
    final back = _drawnOf(tester, 'cdef');
    expect(back.center.dx, moreOrLessEquals(leaving.center.dx, epsilon: 1));
    expect(back.width, moreOrLessEquals(leaving.width, epsilon: 1));
    expect(
      _frameOf(tester, 'cdef').opacity,
      moreOrLessEquals(shown, epsilon: 0.05),
    );
    await tester.pumpAndSettle();
    expect(_drawnOf(tester, 'cdef'), box);
    expect(_frameOf(tester, 'cdef').opacity, 1);
  });
}
