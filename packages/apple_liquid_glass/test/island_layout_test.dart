// Glass islands and layout: an island that layout moves slides on the
// change's springs, and one whose MotionLayout keeps it built as it leaves
// draws its own leave, its content live.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/motions/island_motion.dart'
    show GlassContainerVariantInternal;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);
const double _width = 20;

/// Islands in a row, [_width] points per letter of their id and 44 tall, 8
/// apart, in a container with a spacing of 12; in a MotionLayout when
/// [slides]. Each island's content shows [count].
class _Row extends StatefulWidget {
  const _Row({
    required this.ids,
    required this.count,
    this.slides = false,
    this.variant = GlassContainerVariant.standard,
  });

  final List<String> ids;
  final ValueListenable<int> count;
  final bool slides;
  final GlassContainerVariant variant;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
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
    traits: const MotionTraits(prefersCrossFade: false),
    child: GlassScope(
      renderer: const FlatGlassRenderer(),
      child: Align(alignment: Alignment.topLeft, child: child),
    ),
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
    await tester.pump(_frame);
  }
}

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('an island that layout moves as one comes in before it slides '
      "from where it stood on the change's spring, inside withSpring and "
      'withGlassContainerAnimation, with no swell; inside withoutAnimation it '
      'jumps', (tester) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    for (final (change, spring) in <(void Function(VoidCallback), Spring?)>[
      ((change) => withSpring(Spring.smooth, change), Spring.smooth),
      (withGlassContainerAnimation, GlassContainerVariant.standard.spring),
      (withoutAnimation, null),
    ]) {
      MotionClock.debugReset();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_Row(ids: const ['ab', 'cdef'], count: count));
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
        await tester.pump(_frame);
        expect(_frameOf(tester, 'cdef').rect, isNull);
        continue;
      }
      expect(_drawnOf(tester, 'cdef'), before, reason: '$spring');
      for (var i = 1; i <= 12; i++) {
        await tester.pump(_frame);
        final p = _progress(spring, i * 0.016);
        final drawn = _drawnOf(tester, 'cdef');
        expect(
          drawn.left,
          moreOrLessEquals(
            before.left + (after.left - before.left) * p,
            epsilon: 0.5,
          ),
          reason: '$spring, frame $i',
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
      await tester.pump(_frame);
      expect(_frameOf(tester, 'b').rect, isNull, reason: 'frame $i');
      final moving = _drawnOf(tester, 'moving');
      expect(
        (moving.left - _boxOf(tester, 'moving').left).abs(),
        lessThanOrEqualTo(6),
        reason: 'frame $i',
      );
    }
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
    await tester.pump(_frame);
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
      await tester.pump(_frame);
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
      await tester.pump(_frame);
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
        await tester.pump(_frame);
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
