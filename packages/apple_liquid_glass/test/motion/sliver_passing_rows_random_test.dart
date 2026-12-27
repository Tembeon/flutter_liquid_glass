import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/frames.dart';

// Changes far longer than the view, one into the other, in lists that scroll,
// turn, are touched and get higher rows meanwhile, with and without Reduce
// Motion. At rest the rows follow each other as the app has them, none is left
// over from a change, and those the app keeps alive never went.
//
// More of them: --dart-define=SEEDS=400 --dart-define=FROM=1000

const _seeds = int.fromEnvironment('SEEDS', defaultValue: 30);
const _from = int.fromEnvironment('FROM');
const _spring = Spring.response(0.4);

/// The seeds that left something over before what they found was fixed.
const _found = [1287, 120071];

void main() {
  for (final seed in [
    for (var i = 0; i < _seeds; i++) _from + i,
    if (_from == 0) ..._found,
  ]) {
    testWidgets('changes and scrolls $seed', (tester) => _run(tester, seed));
  }
}

Future<void> _run(WidgetTester tester, int seed) async {
  final random = math.Random(seed);
  final semantics = tester.ensureSemantics();
  final direction = AxisDirection.values[random.nextInt(4)];
  final axis = axisDirectionToAxis(direction);
  final scroll = ScrollController();
  addTearDown(scroll.dispose);
  final rows = _Rows();
  // How long the view is, and how wide.
  var (view, across) = (400.0, 400.0);
  var scale = 1.0;
  var isReduced = random.nextInt(3) == 0;
  final after = random.nextBool() ? 10.0 : 500.0;
  // How far past the view rows are laid out, and how many of the smallest rows
  // that are.
  final cache = const [0.0, 250.0, 320.0][seed % 3];
  final past = (cache / 24).ceil() + 1;
  var ids = [for (var i = 0; i < 80; i++) i];
  var next = 100;
  late StateSetter set;

  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: StatefulBuilder(
          builder: (context, s) {
            set = s;
            return MediaQuery(
              data: MediaQueryData(disableAnimations: isReduced),
              child: SizedBox(
                width: axis == Axis.vertical ? across : view,
                height: axis == Axis.vertical ? view : across,
                child: CustomScrollView(
                  controller: scroll,
                  scrollDirection: axis,
                  reverse: axisDirectionIsReversed(direction),
                  scrollCacheExtent: ScrollCacheExtent.pixels(cache),
                  slivers: [
                    SliverMotionList<int>(
                      ids: ids,
                      itemBuilder: (_, id) =>
                          _Row(id, rows: rows, scale: scale, key: ValueKey(id)),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox.square(dimension: after),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
  scroll.jumpTo(random.nextInt(3) * 300);
  await tester.pump(frame);

  // The rows in the view in the order they are drawn, and from where to where
  // along the list.
  List<(int, double, double)> drawn() => [
    for (final element in find.byType(_Row, skipOffstage: false).evaluate())
      if (element.renderObject! case final RenderBox box when box.hasSize)
        if (box.getTransformTo(null) case final to when !to.isZero())
          if (MatrixUtils.transformRect(to, Offset.zero & box.size)
              case final rect)
            if (switch (direction) {
                  AxisDirection.down => (rect.top, rect.bottom),
                  AxisDirection.up => (view - rect.bottom, view - rect.top),
                  AxisDirection.right => (rect.left, rect.right),
                  AxisDirection.left => (view - rect.right, view - rect.left),
                }
                case (final start, final end)
                when end > 0.01 && start < view - 0.01)
              ((element.widget as _Row).id, start, end),
  ]..sort((a, b) => a.$2.compareTo(b.$2));

  void expectAtRest() {
    final shown = drawn();
    // Where the list ends as it reckons its length.
    final end = scroll.position.maxScrollExtent + view - after;
    expect(shown.isEmpty, ids.isEmpty || scroll.offset > end - 0.01);
    for (var i = 1; i < shown.length; i++) {
      final ((before, _, end), (id, start, _)) = (shown[i - 1], shown[i]);
      expect(start, closeTo(end, 0.6), reason: '$before and $id in $shown');
      expect(ids.indexOf(id), ids.indexOf(before) + 1, reason: '$shown');
    }
    if (shown.isEmpty) return;
    final first = ids.indexOf(shown.first.$1);
    final last = ids.indexOf(shown.last.$1);
    for (final id in rows.states.keys.toSet().difference(rows.kept)) {
      expect(ids.indexOf(id), inInclusiveRange(first - past, last + past));
    }
  }

  void change(List<int> to) {
    set(() => ids = to);
    for (final id in rows.kept.difference(to.toSet())) {
      rows.keep(id, isKept: false);
    }
  }

  for (var step = 0; step < 6; step++) {
    final from = ids;
    final to = ids.toList();
    final at = random.nextInt(math.max(1, to.length));
    final count = 1 + random.nextInt(random.nextBool() ? 6 : 40);
    final end = math.min(to.length, at + count);
    switch (random.nextInt(4)) {
      case 0 when to.length > 30:
        to.removeRange(at, end);
      case 1:
        to.insertAll(at, [for (var i = 0; i < count; i++) next++]);
      case 2:
        final gone = [
          for (var id = 0; id < 80; id++)
            if (!to.contains(id)) id,
        ];
        to.insertAll(at, gone.take(count));
      case _:
        final block = to.sublist(at, end);
        to
          ..removeRange(at, end)
          ..insertAll(random.nextInt(to.length + 1), block);
    }
    switch (random.nextInt(5)) {
      case 0:
        change(to);
      case 1:
        withoutAnimation(() => change(to));
      case 2:
        withAnimation(
          const TimingCurve.easeInOut(duration: 0.4),
          () => change(to),
        );
      case _:
        withAnimation(_spring, () => change(to));
    }
    await pumpFrames(tester, 1 + random.nextInt(12));
    if (random.nextInt(4) == 0) {
      withAnimation(_spring, () => change(from));
      await pumpFrames(tester, 1 + random.nextInt(6));
    }
    if (random.nextInt(3) == 0) {
      set(() {
        view = 250.0 + random.nextInt(300);
        across = 200.0 + random.nextInt(300);
      });
      await pumpFrames(tester, random.nextInt(4));
    }
    if (random.nextInt(4) == 0) {
      set(() => scale = const [0.6, 1.0, 2.0][random.nextInt(3)]);
      await pumpFrames(tester, random.nextInt(4));
    }
    if (random.nextInt(4) == 0) {
      set(() => isReduced = !isReduced);
      await pumpFrames(tester, random.nextInt(2));
    }
    final onTheirWay = drawn();
    if (onTheirWay.isNotEmpty) {
      final (id, _, _) = onTheirWay[random.nextInt(onTheirWay.length)];
      await tester.tap(
        find.byKey(ValueKey(id), skipOffstage: false),
        warnIfMissed: false,
      );
      await tester.pump(frame);
    }
    if (random.nextBool()) {
      for (var i = 0; i < 8; i++) {
        scroll.jumpTo(
          (scroll.offset + random.nextInt(160) - 60).clamp(
            0,
            scroll.position.maxScrollExtent,
          ),
        );
        await tester.pump(frame);
      }
    }
    if (random.nextBool()) {
      await untilRest(tester);
      expectAtRest();
      final shown = drawn();
      if (shown.isNotEmpty) {
        final (id, _, _) = shown[random.nextInt(shown.length)];
        rows.keep(id, isKept: !rows.kept.contains(id));
        await pumpFrames(tester, 2);
      }
    }
    expect(rows.lost, isEmpty);
  }
  await untilRest(tester);
  expectAtRest();
  rows.kept.clear();
  await tester.pumpWidget(const SizedBox());
  expect(rows.states, isEmpty);
  semantics.dispose();
}

// The rows that are there, those the app keeps alive, and those of them that
// were let go of all the same.
class _Rows() {
  final Map<int, _RowState> states = {};
  final Set<int> kept = {};
  final List<int> lost = [];

  void keep(int id, {required bool isKept}) {
    isKept ? kept.add(id) : kept.remove(id);
    states[id]?.updateKeepAlive();
  }
}

class const _Row(
  final int id, {
  required final _Rows rows,
  required final double scale,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Row> createState() => _RowState();
}

class _RowState() extends State<_Row> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => widget.rows.kept.contains(widget.id);

  @override
  void updateKeepAlive() => super.updateKeepAlive();

  @override
  void initState() {
    super.initState();
    widget.rows.states[widget.id] = this;
  }

  @override
  void dispose() {
    final rows = widget.rows;
    if (identical(rows.states[widget.id], this)) rows.states.remove(widget.id);
    if (rows.kept.contains(widget.id)) rows.lost.add(widget.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Semantics(
      label: 'row ${widget.id}',
      child: SizedBox.square(
        dimension: (40 + widget.id % 5 * 6) * widget.scale,
      ),
    );
  }
}
