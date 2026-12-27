import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/motion/widgets/layout_item.dart'
    show LayoutProbeBox, LayoutProbeHost;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/described.dart';
import 'fixtures/frames.dart';

const _spring = Spring.response(0.4);

class const _List({
  required final List<String> ids,
  final ScrollController? controller,
  final LayoutPlanner planner = const LayoutPlanner.flip(),
  final String? raised,
  final Set<Object> lowered = const {},
  final Axis axis = Axis.vertical,
  super.key,
}) extends StatefulWidget {
  @override
  State<_List> createState() => _ListState();
}

class _ListState() extends State<_List> {
  late List<String> ids = widget.ids;
  final List<String> taps = [];

  void change(List<String> next) => setState(() => ids = next);

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: 100,
        height: 100,
        child: CustomScrollView(
          controller: widget.controller,
          scrollDirection: widget.axis,
          slivers: [
            SliverMotionList(
              ids: ids,
              planner: widget.planner,
              raised: widget.raised,
              lowered: widget.lowered,
              itemBuilder: (context, id) => GestureDetector(
                key: ValueKey(id),
                behavior: HitTestBehavior.opaque,
                onTap: () => taps.add(id),
                child: Semantics(
                  label: id,
                  child: const SizedBox.square(dimension: 20),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

double _top(WidgetTester tester, String id) =>
    tester.getTopLeft(find.byKey(ValueKey(id))).dy;

int? _alpha(WidgetTester tester, String id) {
  RenderObject? box = tester.renderObject(find.byKey(ValueKey(id)));
  while (box != null) {
    if (box.debugLayer case final MotionTransitionLayer layer) {
      return layer.alpha;
    }
    box = box.parent;
  }
  fail('No MotionTransitionLayer above $id.');
}

MotionTransitionLayer _layer(WidgetTester tester, String id) {
  RenderObject? box = tester.renderObject(find.byKey(ValueKey(id)));
  while (box != null) {
    if (box.debugLayer case final MotionTransitionLayer layer) return layer;
    box = box.parent;
  }
  fail('No MotionTransitionLayer above $id.');
}

int _paintIndex(Layer layer) {
  var index = 0;
  var sibling = layer.parent!.firstChild;
  while (sibling != null) {
    if (identical(sibling, layer)) return index;
    index++;
    sibling = sibling.nextSibling;
  }
  fail('Layer not under its parent.');
}

void main() {
  testWidgets('the ids give the rows their type, and a row that leaves keeps '
      'the look it had', (tester) async {
    Widget list(List<int> ids) => Directionality(
      textDirection: TextDirection.ltr,
      child: CustomScrollView(
        slivers: [
          SliverMotionList(
            ids: ids,
            planner: const LayoutPlanner.flip(animation: Spring.smooth),
            itemBuilder: (context, id) =>
                SizedBox(height: 20, child: Text('row ${id.isEven} $id')),
          ),
        ],
      ),
    );
    await tester.pumpWidget(list([1, 2, 3]));
    expect(find.byType(SliverMotionList<int>), findsOneWidget);
    await tester.pumpWidget(list([1, 3]));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('row true 2'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('row true 2'), findsNothing);
  });

  testWidgets('a planner that has rows appear brings the rows in view in, '
      'and no row a scroll shows', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _List(
        ids: [for (var i = 0; i < 60; i++) '$i'],
        controller: controller,
        planner: const LayoutPlanner.flip(appears: true, stagger: 0.05),
      ),
    );
    expect(_alpha(tester, '0'), 0);
    await tester.pump(const Duration(milliseconds: 100));
    final first = _alpha(tester, '0')!;
    expect(first, greaterThan(_alpha(tester, '3') ?? 255));
    await tester.pumpAndSettle();
    controller.jumpTo(600);
    await tester.pump();
    expect(_alpha(tester, '32'), isNull);
  });

  testWidgets('a row that has left is not drawn again as another one starts '
      'to leave', (tester) async {
    final left = find.byKey(const ValueKey('c'));
    int shown() => left.evaluate().isEmpty ? 0 : _alpha(tester, 'c') ?? 255;
    // Whichever frame of the first leave the second starts in, the last one
    // among them.
    for (var frames = 1; ; frames++) {
      await tester.pumpWidget(
        _List(key: UniqueKey(), ids: const ['a', 'b', 'c']),
      );
      final list = tester.state<_ListState>(find.byType(_List));
      withSpring(_spring, () => list.change(['a', 'b']));
      for (var i = 0; i < frames; i++) {
        await tester.pump(frame);
      }
      if (left.evaluate().isEmpty) break;
      withSpring(_spring, () => list.change(['a']));
      for (var i = 0, last = shown(); i < 12; i++) {
        await tester.pump(frame);
        final now = shown();
        expect(now, lessThanOrEqualTo(last), reason: '$frames frames, then $i');
        last = now;
      }
    }
  });

  testWidgets('a delete in view leaves a ghost of no extent where the row '
      'was drawn while the rows after it slide up', (tester) async {
    await tester.pumpWidget(const _List(ids: ['a', 'b', 'c']));
    final list = tester.state<_ListState>(find.byType(_List));
    expect(_top(tester, 'c'), 40);

    withSpring(_spring, () => list.change(['a', 'c']));
    await tester.pump(frame);
    expect(find.byKey(const ValueKey('b')), findsOneWidget);
    expect(_top(tester, 'b'), 20);
    expect(_top(tester, 'c'), 40);

    final tops = <double>[];
    for (var i = 0; i < 6; i++) {
      await tester.pump(frame);
      tops.add(_top(tester, 'c'));
    }
    expect(tops.first, lessThan(40));
    expect(tops.last, lessThan(tops.first));
    expect(tops.last, greaterThan(20));

    await untilRest(tester);
    expect(_top(tester, 'c'), 20);
    expect(find.byKey(const ValueKey('b')), findsNothing);
  });

  testWidgets('an insert in view slides the rows after it down', (
    tester,
  ) async {
    await tester.pumpWidget(const _List(ids: ['a', 'b']));
    final list = tester.state<_ListState>(find.byType(_List));

    withSpring(_spring, () => list.change(['a', 'x', 'b']));
    await tester.pump(frame);
    expect(_top(tester, 'x'), 20);
    expect(_top(tester, 'b'), 20);
    await tester.pump(frame);
    await tester.pump(frame);
    expect(_top(tester, 'b'), greaterThan(20));
    expect(_top(tester, 'b'), lessThan(40));
    await untilRest(tester);
    expect(_top(tester, 'b'), 40);
  });

  testWidgets('a list changed in place moves as a new one does', (
    tester,
  ) async {
    final ids = ['a', 'b', 'c'];
    await tester.pumpWidget(_List(ids: ids));
    final list = tester.state<_ListState>(find.byType(_List));

    withSpring(
      _spring,
      () => list.change(
        ids
          ..insert(1, 'x')
          ..remove('c'),
      ),
    );
    await tester.pump(frame);
    expect(_top(tester, 'b'), 20);
    expect(find.byKey(const ValueKey('c')), findsOneWidget);
    await untilRest(tester);
    expect(_top(tester, 'b'), 40);
    expect(find.byKey(const ValueKey('c')), findsNothing);
  });

  testWidgets('a ghost is not hit: the row laid out under it is', (
    tester,
  ) async {
    await tester.pumpWidget(const _List(ids: ['a', 'b', 'c']));
    final list = tester.state<_ListState>(find.byType(_List));
    withSpring(_spring, () => list.change(['a', 'c']));
    await tester.pump(frame);
    await tester.tapAt(const Offset(50, 30));
    expect(list.taps, ['c']);
  });

  testWidgets('a ghost is not read; the rows are read once they rest', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(const _List(ids: ['a', 'b', 'c']));
    final list = tester.state<_ListState>(find.byType(_List));
    withSpring(_spring, () => list.change(['a', 'c']));
    await tester.pump(frame);
    expect(find.byKey(const ValueKey('b')), findsOneWidget);
    expect(find.bySemanticsLabel('b'), findsNothing);
    await untilRest(tester);
    expect(find.bySemanticsLabel('a'), findsOneWidget);
    expect(find.bySemanticsLabel('c'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a row leaves as its content, which shows nothing, is read as '
      'something else', (tester) async {
    final semantics = tester.ensureSemantics();
    final ids = ValueNotifier(['a', 'b']);
    final label = ValueNotifier('here');
    addTearDown(ids.dispose);
    addTearDown(label.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ValueListenableBuilder(
          valueListenable: ids,
          builder: (context, ids, _) => CustomScrollView(
            slivers: [
              SliverMotionList(
                ids: ids,
                itemBuilder: (context, id) => id == 'b'
                    ? Semantics(label: id, child: const SizedBox(height: 20))
                    : ValueListenableBuilder(
                        valueListenable: label,
                        builder: (context, label, child) => Semantics(
                          container: true,
                          label: label,
                          child: child,
                        ),
                        child: const SizedBox(width: 20, height: 0),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
    withSpring(_spring, () => ids.value = ['b']);
    label.value = 'gone';
    await tester.pump(frame);
    expect(tester.takeException(), isNull);
    expect(
      tester.semantics.simulatedAccessibilityTraversal().map((n) => n.label),
      ['b'],
    );
    await untilRest(tester);
    expect(find.bySemanticsLabel('b'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a region in a ghost takes no focus and gives up the one it '
      'holds: an arrow goes to a row that stays', (tester) async {
    final nodes = {for (final id in 'abc'.split('')) id: FocusNode()};
    addTearDown(() {
      for (final node in nodes.values) {
        node.dispose();
      }
    });
    late StateSetter set;
    var ids = ['a', 'b', 'c'];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FocusTraversalGroup(
          child: StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return CustomScrollView(
                slivers: [
                  SliverMotionList(
                    ids: ids,
                    itemBuilder: (context, id) => InputRegion(
                      interactions: [TapInteraction()],
                      focusNode: nodes[id],
                      child: const SizedBox.square(dimension: 20),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    nodes['a']!.requestFocus();
    await tester.pump();

    withSpring(_spring, () => set(() => ids = ['a', 'c']));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(nodes['b']!.context, isNotNull, reason: 'b is still leaving');
    nodes['a']!.focusInDirection(TraversalDirection.down);
    await tester.pump();
    expect(nodes['c']!.hasPrimaryFocus, isTrue);

    withSpring(_spring, () => set(() => ids = ['a']));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(nodes['c']!.context, isNotNull, reason: 'c is still leaving');
    expect(nodes['c']!.hasFocus, isFalse);
  });

  testWidgets('a scroll during a change bends nothing, and rows scrolled out '
      'and back are placed without motion', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _List(
        ids: [for (var i = 0; i < 40; i++) '$i'],
        controller: controller,
      ),
    );
    final list = tester.state<_ListState>(find.byType(_List));
    withSpring(_spring, () => list.change([for (var i = 1; i < 40; i++) '$i']));
    await tester.pump(frame);
    await tester.pump(frame);
    final gap = _top(tester, '2') - _top(tester, '1');
    controller.jumpTo(10);
    await tester.pump(frame);
    expect(_top(tester, '2') - _top(tester, '1'), closeTo(gap, 2));
    await untilRest(tester);

    controller.jumpTo(400);
    await tester.pump(frame);
    controller.jumpTo(0);
    await tester.pump(frame);
    expect(_top(tester, '1'), 0);
    expect(_top(tester, '2'), 20);
  });

  testWidgets('a row scrolled into view shows at once, even under a planner '
      'with a spring of its own', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _List(
        ids: [for (var i = 0; i < 40; i++) '$i'],
        controller: controller,
        planner: const LayoutPlanner.flip(animation: _spring),
      ),
    );
    controller.jumpTo(400);
    await tester.pump(frame);
    expect(_top(tester, '22'), 40);
    expect(_alpha(tester, '22'), isNull);
  });

  testWidgets('a delete out of view moves nothing in view', (tester) async {
    await tester.pumpWidget(_List(ids: [for (var i = 0; i < 40; i++) '$i']));
    final list = tester.state<_ListState>(find.byType(_List));
    withSpring(
      _spring,
      () => list.change([
        for (var i = 0; i < 40; i++)
          if (i != 30) '$i',
      ]),
    );
    await tester.pump(frame);
    await tester.pump(frame);
    expect(_top(tester, '2'), 40);
    expect(_top(tester, '3'), 60);
  });

  testWidgets('a raised row is drawn above the rows after it, where it '
      'stays laid out and hit', (tester) async {
    await tester.pumpWidget(const _List(ids: ['a', 'b', 'c']));
    expect(
      _paintIndex(_layer(tester, 'a')),
      lessThan(_paintIndex(_layer(tester, 'b'))),
    );
    await tester.pumpWidget(const _List(ids: ['a', 'b', 'c'], raised: 'a'));
    expect(
      _paintIndex(_layer(tester, 'a')),
      greaterThan(_paintIndex(_layer(tester, 'c'))),
    );
    expect(_top(tester, 'a'), 0);
    expect(_top(tester, 'b'), 20);
    await tester.tapAt(const Offset(50, 10));
    expect(tester.state<_ListState>(find.byType(_List)).taps, ['a']);
    await tester.pumpWidget(const _List(ids: ['a', 'b', 'c']));
    expect(
      _paintIndex(_layer(tester, 'a')),
      lessThan(_paintIndex(_layer(tester, 'b'))),
    );
  });

  testWidgets('in a horizontal list the rows drawn over a lowered one go '
      'in the order of the list, a row inserted first included', (
    tester,
  ) async {
    await tester.pumpWidget(
      const _List(ids: ['a', 'b', 'c'], lowered: {'b'}, axis: Axis.horizontal),
    );
    tester.state<_ListState>(find.byType(_List)).change(['z', 'a', 'b', 'c']);
    await tester.pump();
    final order = [
      for (final id in ['b', 'z', 'a', 'c']) _paintIndex(_layer(tester, id)),
    ];
    expect(order, [...order]..sort(), reason: 'b, then z, a, c: $order');
  });

  testWidgets('a lowered row is drawn below the rows before it', (
    tester,
  ) async {
    await tester.pumpWidget(const _List(ids: ['a', 'b', 'c'], lowered: {'b'}));
    expect(
      _paintIndex(_layer(tester, 'b')),
      lessThan(_paintIndex(_layer(tester, 'a'))),
    );
    expect(
      _paintIndex(_layer(tester, 'a')),
      lessThan(_paintIndex(_layer(tester, 'c'))),
    );
  });

  test('a list takes a planner or a motion, not both', () {
    Widget list(LayoutMotion? motion, LayoutPlanner? planner) =>
        SliverMotionList(
          ids: const <Object>[],
          motion: motion,
          planner: planner,
          itemBuilder: (context, id) => const SizedBox(),
        );
    expect(
      () => list(LayoutMotion(), const LayoutPlanner.flip()),
      throwsAssertionError,
    );
    expect(list(LayoutMotion(), null), isA<SliverMotionList>());
    expect(list(null, const LayoutPlanner.flip()), isA<SliverMotionList>());
  });

  testWidgets('a row held over others takes the touches where it is drawn '
      'when it is raised', (tester) async {
    final motion = LayoutMotion();
    final heard = <Object>[];
    Widget list(Object? raised, {Set<Object> lowered = const {}}) =>
        Directionality(
          textDirection: TextDirection.ltr,
          child: CustomScrollView(
            slivers: [
              SliverMotionList(
                ids: const ['a', 'b', 'c'],
                motion: motion,
                raised: raised,
                lowered: lowered,
                itemBuilder: (context, id) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => heard.add(id),
                  child: const SizedBox(height: 20),
                ),
              ),
            ],
          ),
        );
    await tester.pumpWidget(list('a'));
    motion.holdItem(motion.now, 'a', const Rect.fromLTWH(0, 30, 800, 20));
    await tester.pump(frame);
    await tester.tapAt(const Offset(10, 35));
    await tester.tapAt(const Offset(10, 45));
    await tester.tapAt(const Offset(10, 55));
    expect(heard, ['a', 'a', 'c']);
    heard.clear();
    await tester.pumpWidget(list('a', lowered: const {'c'}));
    await tester.tapAt(const Offset(10, 45));
    expect(heard, ['a']);
    heard.clear();
    await tester.pumpWidget(list(null, lowered: const {'a'}));
    await tester.tapAt(const Offset(10, 45));
    expect(heard, ['c']);
  });

  testWidgets('a row that slides is hit where it is drawn when the policy '
      'says so', (tester) async {
    var ids = ['a', 'b', 'c'];
    late StateSetter setState;
    final heard = <Object>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: StatefulBuilder(
          builder: (context, set) {
            setState = set;
            return CustomScrollView(
              slivers: [
                SliverMotionList(
                  ids: ids,
                  hitPolicy: MotionHitPolicy.drawn,
                  itemBuilder: (context, id) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => heard.add(id),
                    child: const SizedBox(height: 20),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
    withSpring(_spring, () => setState(() => ids = ['c', 'a', 'b']));
    await tester.pump(frame);
    await tester.tapAt(const Offset(10, 50));
    expect(heard, ['c'], reason: 'c is still drawn last');
  });

  testWidgets('a SliverMotionList, its host and each row describe what they '
      'lay out', (tester) async {
    expect(
      described(
        SliverMotionList(
          ids: const ['a', 'b'],
          raised: 'a',
          lowered: const {'b'},
          itemBuilder: (context, id) => const SizedBox(),
        ),
      ),
      ['raised: a', 'lowered: b'],
    );
    await tester.pumpWidget(
      const _List(ids: ['a', 'b', 'c'], raised: 'a', lowered: {'c'}),
    );
    final list = tester.state<_ListState>(find.byType(_List));
    withSpring(_spring, () => list.change(['a', 'c']));
    await tester.pump(frame);
    RenderObject? probe = tester.renderObject(find.byKey(const ValueKey('b')));
    while (probe is! LayoutProbeBox) {
      probe = probe!.parent;
    }
    expect(described(probe), containsAll(['id: b', 'leaving']));
    RenderObject? host = probe;
    while (host is! LayoutProbeHost) {
      host = host!.parent;
    }
    expect(
      described(host),
      containsAll(['leaving: b', 'raised: a', 'lowered: c']),
    );
  });

  for (final physics in const <ScrollPhysics>[
    ClampingScrollPhysics(),
    BouncingScrollPhysics(),
  ]) {
    for (final (where, change) in <(String, List<int> Function(List<int>))>[
      ('the last row leaves', (ids) => [...ids]..removeLast()),
      ('a row near the end leaves', (ids) => [...ids]..remove(27)),
      ('a row far above leaves', (ids) => [...ids]..remove(3)),
      (
        'two rows leave apart',
        (ids) => [...ids]..removeWhere({2, 28}.contains),
      ),
      ('rows arrive at the end', (ids) => [...ids, 40, 41]),
    ]) {
      testWidgets('at its end a list scrolls no faster than its rows move as '
          '$where, ${physics.runtimeType}', (tester) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        final host = GlobalKey<_EndedState>();
        await tester.pumpWidget(
          _Ended(key: host, controller: scroll, physics: physics),
        );
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pump();
        final length = scroll.position.maxScrollExtent;
        final list = host.currentState!;
        final before = list.ids;

        withSpring(_spring, () => list.change(change(before)));
        final gone = 20.0 * (before.length - list.ids.length);
        // What each row and the footer moves in a frame, its place in the
        // first frame against the one it had.
        Map<Object, double> tops() => {
          for (final id in [...before, 'footer'])
            if (find.byKey(ValueKey(id)).evaluate().isNotEmpty)
              id: tester.getTopLeft(find.byKey(ValueKey(id))).dy,
        };
        var last = tops();
        // The spring's own greatest speed: the way over e and the frame.
        final most = 40 * _spring.omega / 2.7 * frame.inMicroseconds / 1e6;
        for (var i = 0; i < 80; i++) {
          await tester.pump(frame);
          final now = tops();
          for (final MapEntry(:key, :value) in now.entries) {
            if (last[key] case final was?) {
              expect(
                (value - was).abs(),
                lessThanOrEqualTo(i == 0 ? 0.01 : most + 0.5),
                reason: '$key in frame $i',
              );
            }
          }
          last = now;
        }
        expect(tester.binding.hasScheduledFrame, isFalse);
        expect(
          scroll.position.maxScrollExtent,
          moreOrLessEquals(length - gone, epsilon: 0.01),
        );
        if (gone > 0) {
          expect(scroll.offset, scroll.position.maxScrollExtent);
        }
      });
    }
  }

  for (final physics in const <ScrollPhysics>[
    ClampingScrollPhysics(),
    BouncingScrollPhysics(),
  ]) {
    for (final (where, left) in const [
      ('its middle', [0, 1, 5]),
      ('its end', [0, 1]),
      ('all of it but its last', [5]),
    ]) {
      for (final (at, offset) in const [('to', 40.0), ('close to', 30.0)]) {
        testWidgets(
          'a list scrolled $at its end that rows in $where leave, and '
          'that is shorter than the view without them, goes back to its start '
          'on their spring, ${physics.runtimeType}',
          (tester) async {
            final scroll = ScrollController();
            addTearDown(scroll.dispose);
            final host = GlobalKey<_EndedState>();
            await tester.pumpWidget(
              _Ended(
                key: host,
                controller: scroll,
                physics: physics,
                count: 6,
                header: 10,
              ),
            );
            expect(scroll.position.maxScrollExtent, 40);
            scroll.jumpTo(offset);
            await tester.pump();
            Map<Object, double> tops() => {
              for (final id in ['header', ...left, 'footer'])
                id: tester
                    .getTopLeft(
                      find.byKey(ValueKey<Object>(id), skipOffstage: false),
                    )
                    .dy,
            };
            final before = tops();

            withSpring(_spring, () => host.currentState!.change(left));
            await tester.pump(frame);
            // A row that leaves before the view takes the scroll up with it.
            final way = offset - (left.contains(0) ? 0 : 20);
            expect(scroll.offset, way);
            final from = tops();
            for (final MapEntry(:key, :value) in from.entries) {
              if (value >= 0) expect(value, before[key], reason: '$key');
            }
            final to = {
              'header': 0.0,
              for (final (i, id) in left.indexed) id: 10 + 20.0 * i,
              'footer': 10 + 20.0 * left.length,
            };

            // The scroll, each row and what follows them have as much of
            // their way left in every frame, and none goes faster than the
            // spring does.
            final most =
                _spring.omega / 2.7 * frame.inMicroseconds / 1e6 + 0.005;
            var last = 1.0;
            for (var i = 0; i < 80; i++) {
              await tester.pump(frame);
              final rest = scroll.offset / way;
              expect(
                last - rest,
                inInclusiveRange(0, most),
                reason: 'frame $i',
              );
              last = rest;
              for (final MapEntry(:key, :value) in tops().entries) {
                expect(
                  value,
                  closeTo(to[key]! + (from[key]! - to[key]!) * rest, 0.2),
                  reason: '$key in frame $i',
                );
              }
            }
            expect(scroll.offset, 0);
            expect(scroll.position.maxScrollExtent, 0);
            expect(tops(), to);
            expect(tester.binding.hasScheduledFrame, isFalse);
          },
        );
      }
    }

    testWidgets('rows that leave both lists of a scroll view at once take its '
        'scroll back on one spring, ${physics.runtimeType}', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final host = GlobalKey<_TwoState>();
      await tester.pumpWidget(
        _Two(key: host, controller: scroll, physics: physics),
      );
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
      expect(scroll.offset, 100);
      withSpring(
        _spring,
        () => host.currentState!.change([0, 1, 2, 3], [10, 13]),
      );
      await tester.pump(frame);
      expect(scroll.offset, 100);
      double middle() => tester
          .getTopLeft(
            find.byKey(const ValueKey<Object>('middle'), skipOffstage: false),
          )
          .dy;
      final from = middle();
      final most = _spring.omega / 2.7 * frame.inMicroseconds / 1e6 + 0.005;
      var last = 1.0;
      for (var i = 0; i < 80; i++) {
        await tester.pump(frame);
        final rest = (scroll.offset - 20) / 80;
        expect(last - rest, inInclusiveRange(0, most), reason: 'frame $i');
        last = rest;
        expect(middle(), closeTo(70 + (from - 70) * rest, 0.2));
      }
      expect(scroll.offset, 20);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    for (final (way, first, second) in const [
      ('down', [0, 1, 2, 3], [10, 11, 4, 12, 13, 14]),
      ('up', [0, 1, 2, 3, 4, 12], [10, 11, 13, 14]),
    ]) {
      testWidgets('a row that goes $way to another list of a scroll view at '
          'its end leaves the scroll where it is, ${physics.runtimeType}', (
        tester,
      ) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        final host = GlobalKey<_TwoState>();
        await tester.pumpWidget(
          _Two(key: host, controller: scroll, physics: physics),
        );
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pump();
        withSpring(_spring, () => host.currentState!.change(first, second));
        for (var i = 0; i < 60; i++) {
          await tester.pump(frame);
          expect(scroll.offset, closeTo(100, 1e-6), reason: 'frame $i');
        }
        expect(tester.binding.hasScheduledFrame, isFalse);
      });
    }

    testWidgets('rows that leave a list above the view, and more of them on '
        'their way out, stay above it, ${physics.runtimeType}', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final host = GlobalKey<_TwoState>();
      await tester.pumpWidget(
        _Two(key: host, controller: scroll, physics: physics),
      );
      final second = [for (var id = 10; id < 18; id++) id];
      host.currentState!.change([0, 1, 2, 3, 4], second);
      await tester.pump();
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
      expect(scroll.offset, 160);

      double topOf(Object id) => tester
          .getTopLeft(find.byKey(ValueKey<Object>(id), skipOffstage: false))
          .dy;
      final stood = {for (final id in second) id: topOf(id)};
      var gone = 0;
      for (final (first, frames) in const [
        ([0, 1], 6),
        ([0], 6),
        (<int>[], 60),
      ]) {
        withSpring(_spring, () => host.currentState!.change(first, second));
        for (var i = 0; i < frames; i++) {
          await tester.pump(frame);
          for (final id in second) {
            expect(topOf(id), closeTo(stood[id]!, 1e-6), reason: '$first $i');
          }
          for (var id = first.length; id < 5; id++) {
            final row = find.byKey(ValueKey<Object>(id), skipOffstage: false);
            if (row.evaluate().isEmpty) continue;
            gone++;
            expect(
              tester.getBottomLeft(row).dy,
              lessThanOrEqualTo(1e-6),
              reason: 'row $id, $first $i',
            );
          }
        }
      }
      expect(gone, greaterThan(0));
      expect(scroll.offset, 60);
    });

    for (final (what, filling, from, back, end) in [
      ('a box at the end of', _filling(Alignment.bottomCenter), 95.0, 0, 85),
      ('a box in the middle of', _filling(Alignment.center), 95.0, 0, 72.5),
      (
        'a box at the end of the overscroll and of',
        _filling(Alignment.bottomCenter, fillOverscroll: true),
        95.0,
        0,
        85,
      ),
      (
        'a box in the middle of the overscroll and of',
        _filling(Alignment.center, fillOverscroll: true),
        95.0,
        0,
        72.5,
      ),
      (
        'a page in',
        const SliverFillRemaining(
          child: Align(alignment: Alignment.topCenter, child: _filled),
        ),
        120.0,
        60,
        0,
      ),
      (
        'a padded box at the end of',
        SliverPadding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          sliver: _filling(Alignment.bottomCenter),
        ),
        105.0,
        5,
        80,
      ),
    ]) {
      testWidgets('rows that leave a list take the scroll back on their spring '
          'with $what the view left to it, ${physics.runtimeType}', (
        tester,
      ) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        final host = GlobalKey<_EndedState>();
        await tester.pumpWidget(
          _Ended(
            key: host,
            controller: scroll,
            physics: physics,
            count: 8,
            header: 10,
            filling: filling,
          ),
        );
        scroll.jumpTo(from);
        await tester.pump();
        Map<Object, double> tops() => {
          for (final id in ['header', 0, 1, 'footer', 'filled'])
            id: tester
                .getTopLeft(
                  find.byKey(ValueKey<Object>(id), skipOffstage: false),
                )
                .dy,
        };

        withSpring(_spring, () => host.currentState!.change([0, 1]));
        final stays = tops()['filled'] == end;
        await tester.pump(frame);
        expect(scroll.offset, from);
        var last = tops();
        final most = _spring.omega / 2.7 * frame.inMicroseconds / 1e6;
        for (var i = 0; i < 120; i++) {
          final was = scroll.offset;
          await tester.pump(frame);
          expect(
            was - scroll.offset,
            inInclusiveRange(0, (from - back) * most + 0.5),
            reason: 'frame $i',
          );
          final now = tops();
          for (final MapEntry(:key, :value) in now.entries) {
            expect(
              (value - last[key]!).abs(),
              lessThanOrEqualTo(120 * most),
              reason: '$key in frame $i',
            );
          }
          if (stays) {
            expect(now['filled'], closeTo(end, 0.01), reason: 'frame $i');
          }
          last = now;
        }
        expect(scroll.offset, back);
        expect(last, {
          'header': -back,
          0: 10 - back,
          1: 30 - back,
          'footer': 50 - back,
          'filled': end,
        });
        expect(tester.binding.hasScheduledFrame, isFalse);
      });
    }

    for (final (what, lists, changes) in const [
      (
        'as rows arrive again',
        1,
        [
          (20, [0, 1, 2], <int>[]),
          (20, [0, 1, 2, 3, 4], <int>[]),
          (120, [0], <int>[]),
        ],
      ),
      (
        'as rows leave both',
        2,
        [
          (24, [0, 2], [12]),
          (120, <int>[], [12]),
        ],
      ),
    ]) {
      testWidgets('nothing jumps below ${lists == 1 ? 'a list' : 'two lists'} '
          'with the rest of the view filled $what while the scroll goes back, '
          '${physics.runtimeType}', (tester) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        final host = GlobalKey<_TwoState>();
        await tester.pumpWidget(
          _Two(
            key: host,
            controller: scroll,
            physics: physics,
            filling: _filling(Alignment.bottomCenter),
          ),
        );
        if (lists == 1) {
          host.currentState!.change([0, 1, 2, 3, 4, 5, 6, 7], []);
          await tester.pumpAndSettle();
        }
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pump();
        Map<Object, double> tops() => {
          for (final id in ['header', 'middle', 'footer', 'filled'])
            id: tester
                .getTopLeft(
                  find.byKey(ValueKey<Object>(id), skipOffstage: false),
                )
                .dy,
        };
        var last = tops();
        final most = 120 * _spring.omega / 2.7 * frame.inMicroseconds / 1e6;
        for (final (frames, first, second) in changes) {
          withSpring(_spring, () => host.currentState!.change(first, second));
          for (var i = 0; i < frames; i++) {
            await tester.pump(frame);
            final now = tops();
            for (final MapEntry(:key, :value) in now.entries) {
              if (math.max(value, last[key]!) <= -10) continue;
              expect(
                (value - last[key]!).abs(),
                lessThanOrEqualTo(most),
                reason: '$key in frame $i of $first, $second',
              );
            }
            last = now;
          }
        }
        expect(scroll.offset, 0);
        expect(last['filled'], 115);
        expect(tester.binding.hasScheduledFrame, isFalse);
      });
    }

    testWidgets('a scroll on its way back with the rest of the view filled '
        'waits for a finger, and what fills it stays, '
        '${physics.runtimeType}', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final host = GlobalKey<_EndedState>();
      await tester.pumpWidget(
        _Ended(
          key: host,
          controller: scroll,
          physics: physics,
          count: 8,
          header: 10,
          filling: _filling(Alignment.bottomCenter),
        ),
      );
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
      double filled() => tester.getTopLeft(find.byKey(_filled.key!)).dy;
      withSpring(_spring, () => host.currentState!.change([0, 1]));
      await pumpFrames(tester, 4);
      final touch = await tester.startGesture(const Offset(50, 50));
      await touch.moveBy(const Offset(0, kTouchSlop));
      await tester.pump(frame);
      await touch.moveBy(const Offset(0, 1));
      await tester.pump(frame);
      final held = scroll.offset;
      expect(held, inExclusiveRange(20, 95));
      for (var i = 0; i < 40; i++) {
        await tester.pump(frame);
        expect(scroll.offset, held);
        expect(filled(), closeTo(85, 0.01));
      }
      await touch.up();
      var last = held;
      for (var i = 0; i < 120; i++) {
        await tester.pump(frame);
        expect(last - scroll.offset, inInclusiveRange(0, 12));
        last = scroll.offset;
        expect(filled(), closeTo(85, 0.01), reason: 'frame $i');
      }
      expect(scroll.offset, 0);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('a list that all rows leave takes the scroll back on their '
        'spring to what comes in their stead, ${physics.runtimeType}', (
      tester,
    ) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final host = GlobalKey<_EndedState>();
      await tester.pumpWidget(
        _Ended(
          key: host,
          controller: scroll,
          physics: physics,
          count: 8,
          header: 10,
        ),
      );
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
      expect(scroll.offset, 80);
      withSpring(
        _spring,
        () => host.currentState!.empty(filling: _filling(Alignment.center)),
      );
      await tester.pump(frame);
      expect(scroll.offset, 80);
      double filled() =>
          tester.getTopLeft(find.byKey(_filled.key!, skipOffstage: false)).dy;
      var (last, at) = (scroll.offset, filled());
      final most = 80 * _spring.omega / 2.7 * frame.inMicroseconds / 1e6;
      for (var i = 0; i < 120; i++) {
        await tester.pump(frame);
        expect(last - scroll.offset, inInclusiveRange(0, most + 0.5));
        expect((filled() - at).abs(), lessThanOrEqualTo(most + 0.5));
        (last, at) = (scroll.offset, filled());
      }
      expect(last, 0);
      expect(at, 52.5);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('a finger takes over a scroll on its way back, and it goes on '
        'from where the finger leaves it, ${physics.runtimeType}', (
      tester,
    ) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final host = GlobalKey<_TwoState>();
      await tester.pumpWidget(
        _Two(key: host, controller: scroll, physics: physics),
      );
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
      withSpring(
        _spring,
        () => host.currentState!.change([0, 1, 2, 3, 4], [10]),
      );
      await pumpFrames(tester, 4);
      final touch = await tester.startGesture(const Offset(50, 50));
      await touch.moveBy(const Offset(0, kTouchSlop));
      await tester.pump(frame);
      await touch.moveBy(const Offset(0, 1));
      await tester.pump(frame);
      final held = scroll.offset;
      expect(held, inExclusiveRange(30, 100));
      await pumpFrames(tester, 30);
      expect(scroll.offset, held);
      await touch.moveBy(const Offset(0, 10));
      await tester.pump(frame);
      expect(scroll.offset, closeTo(held - 10, 1e-6));
      await pumpFrames(tester, 30);
      await touch.up();
      var last = scroll.offset;
      for (var i = 0; i < 80; i++) {
        await tester.pump(frame);
        expect(last - scroll.offset, inInclusiveRange(0, 12));
        last = scroll.offset;
      }
      expect(scroll.offset, 20);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  }

  testWidgets('what follows a list keeps to its last row as rows come and go', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final host = GlobalKey<_EndedState>();
    await tester.pumpWidget(
      _Ended(
        key: host,
        controller: scroll,
        physics: const ClampingScrollPhysics(),
        count: 4,
      ),
    );
    final list = host.currentState!;
    double top(Object id) => tester.getTopLeft(find.byKey(ValueKey(id))).dy;
    for (final ids in [
      [0, 1, 3],
      [0, 7, 1, 3],
      [3],
      [3, 4, 5],
    ]) {
      withSpring(_spring, () => list.change(ids));
      for (var i = 0; i < 12; i++) {
        await tester.pump(frame);
        // The row 3 is there throughout, last until rows arrive after it.
        if (ids.last == 3) expect(top('footer'), closeTo(top(3) + 20, 0.01));
      }
    }
    await untilRest(tester);
    expect(top('footer'), 60);
  });

  testWidgets(
    'what follows a list keeps to its last row in the motion the list '
    'was given last',
    (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final host = GlobalKey<_EndedState>();
      for (var i = 0; i < 2; i++) {
        final motion = LayoutMotion();
        await tester.pumpWidget(
          _Ended(
            key: host,
            controller: scroll,
            physics: const ClampingScrollPhysics(),
            count: 4,
            motion: motion,
          ),
        );
      }
      double top(Object id) => tester.getTopLeft(find.byKey(ValueKey(id))).dy;
      withSpring(_spring, () => host.currentState!.change([0, 3]));
      for (var i = 0; i < 12; i++) {
        await tester.pump(frame);
        expect(top('footer'), closeTo(top(3) + 20, 0.01));
      }
      expect(top('footer'), inExclusiveRange(40, 80));
      await untilRest(tester);
      expect(top('footer'), 40);
    },
  );

  for (final (what, from, to) in const [
    ('the first row leaves', 0.0, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]),
    ('a row above leaves', 100.0, [0, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]),
    ('the last row leaves', 140.0, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]),
    ('a row arrives', 40.0, [0, 1, 2, 3, 99, 4, 5, 6, 7, 8, 9, 10, 11]),
    ('a row arrives above', 100.0, [0, 99, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]),
  ]) {
    testWidgets('no gap opens in a view of a list as $what', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final host = GlobalKey<_EndedState>();
      await tester.pumpWidget(
        _Ended(
          key: host,
          controller: scroll,
          physics: const ClampingScrollPhysics(),
          count: 12,
          footer: from == 140 ? 0 : 10,
        ),
      );
      scroll.jumpTo(from);
      await tester.pump();
      withSpring(_spring, () => host.currentState!.change(to));
      for (var i = 0; i < 40; i++) {
        await tester.pump(frame);
        final painted = [
          for (final id in [for (var i = 0; i < 100; i++) i, 'footer'])
            for (final row
                in find
                    .byKey(ValueKey<Object>(id), skipOffstage: false)
                    .evaluate())
              if (_paints(row.renderObject!))
                tester.getRect(
                  find.byElementPredicate((e) => e == row, skipOffstage: false),
                ),
        ]..sort((a, b) => a.top.compareTo(b.top));
        var filled = 0.0;
        for (final row in painted) {
          if (row.top <= filled + 0.5) filled = math.max(filled, row.bottom);
        }
        expect(filled, greaterThanOrEqualTo(99.5), reason: 'frame $i');
      }
    });
  }

  group('once the start of a list has scrolled out of view, what shows stays '
      'as', () {
    for (final (what, change) in <(String, List<int> Function(List<int>))>[
      ('a row arrives first', (ids) => [100, ...ids]),
      ('a row arrives before the view', (ids) => [...ids]..insert(3, 100)),
      (
        'more rows arrive than the list keeps ready',
        (ids) => [for (var i = 100; i < 160; i++) i, ...ids],
      ),
      ('the first row leaves', (ids) => [...ids]..removeAt(0)),
      ('rows before the view leave', (ids) => [...ids]..removeRange(1, 5)),
      (
        'rows arrive, leave and change places before the view',
        (ids) => [100, 4, 101, 0, ...ids.skip(5)],
      ),
      (
        'rows before the view go after it',
        (ids) => [
          ...ids.take(3),
          ...ids.skip(8).take(20),
          ...ids.skip(3).take(5),
          ...ids.skip(28),
        ],
      ),
    ]) {
      for (final (animated, cache) in [
        (true, 250.0),
        (false, 250.0),
        (true, 80.0),
        (false, 80.0),
      ]) {
        testWidgets(
          '$what${animated ? ', animated' : ''}, laid out $cache past '
          'the view',
          (tester) async {
            final scroll = ScrollController();
            addTearDown(scroll.dispose);
            final host = GlobalKey<_EndedState>();
            await tester.pumpWidget(
              _Ended(
                key: host,
                controller: scroll,
                physics: const ClampingScrollPhysics(),
                count: 60,
                cache: cache,
              ),
            );
            scroll.jumpTo(205);
            await tester.pump();
            final list = host.currentState!;
            double top(int id) =>
                tester.getTopLeft(find.byKey(ValueKey<Object>(id))).dy;
            expect(top(11), 15);
            final next = change(list.ids);
            animated
                ? withSpring(_spring, () => list.change(next))
                : list.change(next);
            for (var i = 0; i < 60; i++) {
              await tester.pump(frame);
              for (var id = 10; id < 16; id++) {
                expect(
                  top(id),
                  moreOrLessEquals(20.0 * id - 205, epsilon: 0.01),
                  reason: 'row $id, frame $i',
                );
              }
            }
            expect(tester.binding.hasScheduledFrame, isFalse);
            // The way back leads to the first row, with nothing between.
            for (var i = 0; i < 400 && scroll.offset > 0; i++) {
              scroll.jumpTo(math.max(0, scroll.offset - 13));
              await tester.pump(frame);
            }
            await tester.pump(frame);
            expect(scroll.offset, 0);
            for (var i = 0; i < 5; i++) {
              expect(top(next[i]), moreOrLessEquals(20.0 * i, epsilon: 0.01));
            }
          },
        );
      }
    }

    // The scroll stands at 205: the row 10 shows its lower part.
    for (final (what, change, rows, offset)
        in <(String, List<int> Function(List<int>), Map<int, double>, double)>[
          (
            'the first of it leaves',
            (ids) => [...ids]..remove(10),
            {9: -25, 11: -5, 12: 15},
            205,
          ),
          (
            'the first of it leaves with rows before it',
            (ids) => [...ids]..removeRange(8, 11),
            {7: -25, 11: -5, 12: 15},
            165,
          ),
          (
            'another takes the place of the first of it',
            (ids) => [
              for (final id in ids)
                if (id == 10) 100 else id,
            ],
            {9: -25, 100: -5, 11: 15},
            205,
          ),
          (
            'others take the places of a run that starts before it',
            (ids) => [
              for (final id in ids)
                if (id >= 6 && id < 13) 100 + id else id,
            ],
            {110: -5, 112: 35, 13: 55},
            205,
          ),
          (
            'the first of it goes down',
            (ids) => [...ids]
              ..remove(10)
              ..insert(13, 10),
            {9: -25, 11: -5, 13: 35, 10: 55, 14: 75},
            205,
          ),
          (
            'one of it goes to the start of the list',
            (ids) => [12, ...ids.where((id) => id != 12)],
            {10: -5, 11: 15, 13: 35},
            225,
          ),
          (
            'a row before it comes into it',
            (ids) => [...ids]
              ..remove(4)
              ..insert(11, 4),
            {10: -5, 11: 15, 4: 35, 12: 55},
            185,
          ),
          (
            'all of it leaves',
            (ids) => [...ids]..removeRange(10, 16),
            {9: -20, 16: 0, 17: 20},
            200,
          ),
          (
            'it is put into another order',
            (ids) => ids.reversed.toList(),
            {49: -5, 48: 15},
            205,
          ),
        ]) {
      for (final cache in [250.0, 80.0]) {
        testWidgets('the rest of it, as $what, laid out $cache past the view', (
          tester,
        ) async {
          final scroll = ScrollController();
          addTearDown(scroll.dispose);
          final host = GlobalKey<_EndedState>();
          await tester.pumpWidget(
            _Ended(
              key: host,
              controller: scroll,
              physics: const ClampingScrollPhysics(),
              count: 60,
              cache: cache,
            ),
          );
          scroll.jumpTo(205);
          await tester.pump();
          final list = host.currentState!;
          withSpring(_spring, () => list.change(change(list.ids)));
          await untilRest(tester);
          expect(scroll.offset, offset);
          expect({
            for (final id in rows.keys)
              id: tester
                  .getTopLeft(
                    find.byKey(ValueKey<Object>(id), skipOffstage: false),
                  )
                  .dy,
          }, rows);
        });
      }
    }

    testWidgets('rows leave and grow in a list that has gone by whole', (
      tester,
    ) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      var first = [for (var i = 0; i < 12; i++) i];
      var tall = 20.0;
      late StateSetter set;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox.square(
              dimension: 100,
              child: StatefulBuilder(
                builder: (context, setState) {
                  set = setState;
                  return CustomScrollView(
                    controller: scroll,
                    slivers: [
                      SliverMotionList(
                        ids: first,
                        itemBuilder: (context, id) =>
                            SizedBox(height: id == 11 ? tall : 20),
                      ),
                      SliverMotionList(
                        ids: [for (var i = 100; i < 140; i++) i],
                        itemBuilder: (context, id) =>
                            SizedBox(key: ValueKey<Object>(id), height: 20),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );
      for (final from in [250.0, 600.0]) {
        first = [for (var i = 0; i < 12; i++) i];
        tall = 20;
        set(() {});
        await untilRest(tester);
        scroll.jumpTo(from);
        await tester.pump();
        final shown = ValueKey<Object>(from == 250 ? 102 : 119);
        final top = tester.getTopLeft(find.byKey(shown)).dy;
        var length = 240.0;
        for (final (ids, last) in [
          ([0, 1, 5, 6, 7, 8, 9, 10, 11], 20.0),
          ([0, 1, 5, 6, 7, 8], 20.0),
          ([20, 21, 0, 1, 5, 6, 7, 8, 11], 20.0),
          ([20, 21, 0, 1, 5, 6, 7, 8, 11], 70.0),
          (<int>[], 70.0),
        ]) {
          withSpring(
            _spring,
            () => set(() {
              first = ids;
              tall = last;
            }),
          );
          for (var i = 0; i < 30; i++) {
            await tester.pump(frame);
            expect(
              tester.getTopLeft(find.byKey(shown)).dy,
              top,
              reason: '$from, $ids, frame $i',
            );
          }
          // A list the scroll view no longer keeps a row of hears of rows that
          // come and go, and of one that grew only as it is laid out again.
          final grew = ids.contains(11) && from == 250 ? last - 20 : 0;
          length = 20.0 * ids.length + grew;
          expect(scroll.offset, from - 240 + length, reason: '$from, $ids');
        }
        scroll.jumpTo(0);
        await untilRest(tester);
      }
    });
  });

  testWidgets('a row that finishes leaving after the list has scrolled away '
      'from it moves no row in view', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final host = GlobalKey<_EndedState>();
    await tester.pumpWidget(
      _Ended(
        key: host,
        controller: scroll,
        physics: const ClampingScrollPhysics(),
        count: 60,
      ),
    );
    final list = host.currentState!;
    withSpring(_spring, () => list.change([...list.ids]..remove(1)));
    await tester.pump(frame);
    await tester.pump(frame);
    scroll.jumpTo(600);
    await tester.pump(frame);
    double top(Object id) => tester.getTopLeft(find.byKey(ValueKey(id))).dy;
    expect(top(33), 40);
    while (tester.binding.hasScheduledFrame) {
      await tester.pump(frame);
      expect(top(33), 40);
    }
    scroll.jumpTo(0);
    await tester.pump(frame);
    expect(top(0), 0);
    expect(top(2), 20);
  });

  testWidgets('a list scrolled to an end it had only guessed, as its rows '
      'change, has that end where they put it', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final host = GlobalKey<_EndedState>();
    await tester.pumpWidget(
      _Ended(
        key: host,
        controller: scroll,
        physics: const ClampingScrollPhysics(),
        count: 60,
        // The rows at the end are half as tall as those the list guesses by.
        heightOf: (id) => id < 30 ? 20 : 10,
      ),
    );
    final list = host.currentState!;
    double bottom(Object id) =>
        tester.getBottomLeft(find.byKey(ValueKey(id))).dy;
    double footer() =>
        tester.getTopLeft(find.byKey(const ValueKey<Object>('footer'))).dy;
    withSpring(_spring, () => list.change([...list.ids]..remove(3)));
    scroll.jumpTo(790);
    for (var i = 0; i < 20; i++) {
      await tester.pump(frame);
      expect(footer(), bottom(59), reason: 'frame $i');
    }
  });

  testWidgets('rows that leave near the end of a list scrolled there leave '
      'what lies below them in place', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final host = GlobalKey<_EndedState>();
    await tester.pumpWidget(
      _Ended(
        key: host,
        controller: scroll,
        physics: const ClampingScrollPhysics(),
        count: 14,
        heightOf: (_) => 30,
      ),
    );
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump(frame);
    double top(Object id) => tester.getTopLeft(find.byKey(ValueKey(id))).dy;
    final (row, footer) = (top(12), top('footer'));
    withSpring(
      _spring,
      () => host.currentState!.change([
        for (var id = 0; id < 14; id++)
          if (id != 10 && id != 11) id,
      ]),
    );
    await tester.pump(frame);
    expect(top(12), row);
    expect(top('footer'), footer);
    await untilRest(tester);
    expect(top(12), row);
    expect(top('footer'), footer);
  });

  testWidgets('a list whose rows change without an animation has its new '
      'length at once', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final host = GlobalKey<_EndedState>();
    await tester.pumpWidget(
      _Ended(
        key: host,
        controller: scroll,
        physics: const ClampingScrollPhysics(),
      ),
    );
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    final length = scroll.position.maxScrollExtent;
    host.currentState!.change([for (var i = 0; i < 28; i++) i]);
    await tester.pump();
    expect(scroll.position.maxScrollExtent, length - 40);
    expect(scroll.offset, length - 40);
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a row whose id another equal one takes the place of is built '
      'for that one', (tester) async {
    Future<void> show(List<_Named> ids) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: CustomScrollView(
          slivers: [
            SliverMotionList(
              ids: ids,
              itemBuilder: (context, id) =>
                  SizedBox(height: 50, child: Text(id.name)),
            ),
          ],
        ),
      ),
    );
    await show(const [_Named(1, 'old'), _Named(2, 'other')]);
    await show(const [_Named(1, 'new'), _Named(2, 'other')]);
    expect(find.text('new'), findsOneWidget);
    expect(find.text('old'), findsNothing);
  });

  // The width a window gives its lists, turned while a row leaves.
  testWidgets('a row on its way out of a list that takes another width stands '
      'across it as the others do, and comes back in its column', (
    tester,
  ) async {
    late StateSetter set;
    var ids = ['a', 'b', 'c'];
    var width = 300.0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      sliver: SliverMotionList(
                        ids: ids,
                        itemBuilder: (context, id) =>
                            SizedBox(key: ValueKey(id), height: 20),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    Rect row(String id) => tester.getRect(find.byKey(ValueKey(id)));

    withSpring(_spring, () => set(() => ids = ['a', 'c']));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    for (final next in [120.0, 400.0]) {
      set(() => width = next);
      await tester.pump();
      expect(row('a'), Rect.fromLTWH(10, 0, next - 20, 20));
      expect(row('b').left, 10);
      expect(row('b').width, next - 20);
      expect(row('b').top, 20);
    }
    withSpring(_spring, () => set(() => ids = ['a', 'b', 'c']));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(row('b').left, 10, reason: 'frame $i');
      expect(row('b').width, 380, reason: 'frame $i');
    }
    await tester.pumpAndSettle();
    expect(row('b'), const Rect.fromLTWH(10, 20, 380, 20));

    // In the frame of the change itself.
    withSpring(_spring, () => set(() => ids = ['a', 'c']));
    set(() => width = 200);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      for (final id in ['a', 'b', 'c']) {
        expect(row(id).left, 10, reason: 'frame $i, $id');
        expect(row(id).width, 180, reason: 'frame $i, $id');
      }
    }
    await tester.pumpAndSettle();
  });
}

/// Whether [row] of a list is in the scene: its layer, or that of the row
/// around it, is attached.
bool _paints(RenderObject row) {
  RenderObject? node = row;
  while (node != null && !node.isRepaintBoundary) {
    node = node.parent;
  }
  return node?.debugLayer?.attached ?? false;
}

/// Fills what a list leaves of the view, with a box 15 pt tall in it at [at].
Widget _filling(Alignment at, {bool fillOverscroll = false}) =>
    SliverFillRemaining(
      hasScrollBody: false,
      fillOverscroll: fillOverscroll,
      child: Align(alignment: at, child: _filled),
    );

const Widget _filled = SizedBox(key: ValueKey<Object>('filled'), height: 15);

/// A list of rows 20 tall in a view 100 tall, with a footer after it, and what
/// is [filling] the rest of the view.
class const _Ended({
  required final ScrollController controller,
  required final ScrollPhysics physics,
  final int count = 30,
  final double footer = 10,
  final double header = 0,
  final double Function(int id)? heightOf,
  final LayoutMotion? motion,
  final Widget? filling,

  /// How far past the view its rows are laid out.
  final double cache = 250,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Ended> createState() => _EndedState();
}

class _EndedState() extends State<_Ended> {
  late List<int> ids = [for (var i = 0; i < widget.count; i++) i];
  late Widget? filling = widget.filling;

  void change(List<int> next) => setState(() => ids = next);

  void empty({required Widget filling}) => setState(() {
    ids = const [];
    this.filling = filling;
  });

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: 100,
        height: 100,
        child: CustomScrollView(
          controller: widget.controller,
          physics: widget.physics,
          scrollCacheExtent: ScrollCacheExtent.pixels(widget.cache),
          slivers: [
            if (widget.header > 0)
              SliverToBoxAdapter(
                child: SizedBox(
                  key: const ValueKey<Object>('header'),
                  height: widget.header,
                ),
              ),
            SliverMotionList(
              motion: widget.motion,
              ids: ids,
              itemBuilder: (context, id) => SizedBox(
                key: ValueKey<Object>(id),
                height: widget.heightOf?.call(id) ?? 20,
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                key: const ValueKey<Object>('footer'),
                height: widget.footer,
              ),
            ),
            ?filling,
          ],
        ),
      ),
    ),
  );
}

/// Two lists of 20 pt rows in one scroll view, 5 rows in each, with 10 pt
/// before, between and after them, in a view 130 pt tall.
class const _Two({
  required final ScrollController controller,
  required final ScrollPhysics physics,
  final Widget? filling,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Two> createState() => _TwoState();
}

class _TwoState() extends State<_Two> {
  List<int> first = const [0, 1, 2, 3, 4];
  List<int> second = const [10, 11, 12, 13, 14];

  void change(List<int> first, List<int> second) => setState(() {
    this.first = first;
    this.second = second;
  });

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: 100,
        height: 130,
        child: CustomScrollView(
          controller: widget.controller,
          physics: widget.physics,
          slivers: [
            _gap('header'),
            _list(first),
            _gap('middle'),
            _list(second),
            _gap('footer'),
            ?widget.filling,
          ],
        ),
      ),
    ),
  );

  Widget _gap(String name) => SliverToBoxAdapter(
    child: SizedBox(key: ValueKey<Object>(name), height: 10),
  );

  Widget _list(List<int> ids) => SliverMotionList(
    ids: ids,
    itemBuilder: (context, id) =>
        SizedBox(key: ValueKey<Object>(id), height: 20),
  );
}

/// A thing that is told by its [id], whatever its [name] is.
@immutable
class const _Named(final int id, final String name) {
  @override
  bool operator ==(Object other) => other is _Named && other.id == id;

  @override
  int get hashCode => id;
}
