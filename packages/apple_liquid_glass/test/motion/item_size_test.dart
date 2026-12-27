import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/frames.dart';

const _spring = Spring.response(0.4);
int _wrapLayouts = 0;
int _tileLayouts = 0;
int _builds = 0;

class const _Tiles({
  final bool stretches = true,
  final MotionHitPolicy hitPolicy = MotionHitPolicy.model,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Tiles> createState() => _TilesState();
}

class _TilesState() extends State<_Tiles> {
  bool wide = false;
  double room = 300;
  final List<Offset> taps = [];

  void turn({bool? wide, double? room}) => setState(() {
    this.wide = wide ?? this.wide;
    this.room = room ?? this.room;
  });

  Widget _tile(String id) {
    final tile = SizedBox(
      width: id == 'a' && wide ? room : room / 2 - 10,
      height: 50,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (tap) => id == 'a' ? taps.add(tap.localPosition) : null,
        child: _Counts(
          onLayout: () => _tileLayouts++,
          child: Builder(
            builder: (context) {
              _builds++;
              return SizedBox.expand(key: Key(id));
            },
          ),
        ),
      ),
    );
    final key = ValueKey('item $id');
    return widget.stretches
        ? MotionItemSize(key: key, child: tile)
        : KeyedSubtree(key: key, child: tile);
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: room,
        child: MotionLayout(
          hitPolicy: widget.hitPolicy,
          layoutBuilder: (context, children) => _Counts(
            onLayout: () => _wrapLayouts++,
            child: Wrap(spacing: 20, runSpacing: 20, children: children),
          ),
          children: [
            for (final id in const ['a', 'b']) _tile(id),
          ],
        ),
      ),
    ),
  );
}

class const _Counts({
  required final VoidCallback onLayout,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderCounts createRenderObject(BuildContext context) =>
      _RenderCounts(onLayout);
}

class _RenderCounts(final VoidCallback onLayout) extends RenderProxyBox {
  @override
  void performLayout() {
    onLayout();
    super.performLayout();
  }
}

void main() {
  Rect tile(WidgetTester tester, String id) =>
      tester.getRect(find.byKey(Key(id)));
  _TilesState state(WidgetTester tester) =>
      tester.state<_TilesState>(find.byType(_Tiles));

  testWidgets('a tile that grows is each size on the way, where its frame is', (
    tester,
  ) async {
    await tester.pumpWidget(const _Tiles());
    expect(tile(tester, 'a'), const Rect.fromLTWH(0, 0, 140, 50));

    withSpring(_spring, () => state(tester).turn(wide: true));
    var width = 140.0;
    for (var i = 0; i < 12; i++) {
      await tester.pump(frame);
      final now = tile(tester, 'a');
      expect(now.left, closeTo(0, 0.01), reason: 'frame $i');
      expect(now.height, closeTo(50, 0.01));
      expect(now.width, greaterThanOrEqualTo(width - 0.02));
      expect(now.width - width, lessThan(40), reason: 'frame $i');
      width = now.width;
    }
    expect(width, inExclusiveRange(200, 300));
    await tester.pumpAndSettle();
    expect(tile(tester, 'a'), const Rect.fromLTWH(0, 0, 300, 50));
    expect(tile(tester, 'b'), const Rect.fromLTWH(0, 70, 140, 50));
  });

  testWidgets('without it the tile is its new size at once and starts outside '
      'of the layout', (tester) async {
    await tester.pumpWidget(const _Tiles(stretches: false));
    withSpring(_spring, () => state(tester).turn(wide: true));
    await tester.pump(frame);
    expect(tile(tester, 'a').width, 300);
    expect(tile(tester, 'a').left, lessThan(-60));
  });

  testWidgets('a tile turned back on the way carries on from its size', (
    tester,
  ) async {
    await tester.pumpWidget(const _Tiles());
    withSpring(_spring, () => state(tester).turn(wide: true));
    for (var i = 0; i < 6; i++) {
      await tester.pump(frame);
    }
    final reached = tile(tester, 'a').width;
    withSpring(_spring, () => state(tester).turn(wide: false));
    await tester.pump(frame);
    // On its way still: the spring keeps the speed.
    expect(tile(tester, 'a').width, inInclusiveRange(reached, reached + 30));
    await tester.pumpAndSettle();
    expect(tile(tester, 'a'), const Rect.fromLTWH(0, 0, 140, 50));
  });

  testWidgets('a frame lays out the tile alone and builds nothing', (
    tester,
  ) async {
    await tester.pumpWidget(const _Tiles());
    withSpring(_spring, () => state(tester).turn(wide: true));
    await tester.pump(frame);
    _wrapLayouts = _tileLayouts = _builds = 0;
    for (var i = 0; i < 6; i++) {
      await tester.pump(frame);
    }
    expect((_wrapLayouts, _tileLayouts, _builds), (0, 6, 0));
    await tester.pumpAndSettle();
    _wrapLayouts = _tileLayouts = 0;
    await tester.pump(frame);
    expect((_wrapLayouts, _tileLayouts), (0, 0));
  });

  testWidgets('a change that does not animate, and a new room, are there at '
      'once', (tester) async {
    await tester.pumpWidget(const _Tiles());
    state(tester).turn(wide: true);
    await tester.pump();
    expect(tile(tester, 'a'), const Rect.fromLTWH(0, 0, 300, 50));
    state(tester).turn(room: 400);
    await tester.pump();
    expect(tile(tester, 'a'), const Rect.fromLTWH(0, 0, 400, 50));
  });

  testWidgets('touches go to the whole place the layout gives the tile, or to '
      'where it is drawn', (tester) async {
    for (final policy in MotionHitPolicy.values) {
      if (policy == MotionHitPolicy.none) continue;
      await tester.pumpWidget(_Tiles(key: UniqueKey(), hitPolicy: policy));
      withSpring(_spring, () => state(tester).turn(wide: true));
      await tester.pump(frame);
      await tester.pump(frame);
      final drawn = tile(tester, 'a');
      expect(drawn.right, lessThan(200));
      await tester.tapAt(const Offset(280, 25));
      expect(
        state(tester).taps,
        hasLength(policy == MotionHitPolicy.model ? 1 : 0),
        reason: '$policy',
      );
      await tester.tapAt(drawn.center);
      expect(state(tester).taps, isNotEmpty, reason: '$policy');
      if (policy == MotionHitPolicy.drawn) {
        expect(state(tester).taps.single.dx, closeTo(drawn.width / 2, 0.1));
      }
      await tester.pumpAndSettle();
    }
  });

  testWidgets('what the child asks for on the way it has at the end', (
    tester,
  ) async {
    var extra = 0.0;
    late StateSetter grow;
    final inside = StatefulBuilder(
      builder: (context, setState) {
        grow = setState;
        return SizedBox(
          key: const Key('inside'),
          width: 50,
          height: 40 + extra,
        );
      },
    );
    var padding = 0.0;
    late StateSetter pad;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: StatefulBuilder(
            builder: (context, setState) {
              pad = setState;
              return MotionLayout(
                layoutBuilder: (context, children) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: children,
                ),
                children: [
                  MotionItemSize(
                    key: const ValueKey('a'),
                    child: Padding(
                      padding: EdgeInsets.all(padding),
                      child: inside,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    withSpring(_spring, () => pad(() => padding = 30));
    await pumpFrames(tester, 4);
    grow(() => extra = 25);
    await untilRest(tester);
    expect(tester.getSize(find.byKey(const Key('inside'))), const Size(50, 65));
    expect(tester.getSize(find.byType(MotionLayout)), const Size(110, 125));
  });

  testWidgets('the layout hears at once of what the child asks for on the '
      'way', (tester) async {
    var height = 40.0;
    late StateSetter grow;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: MotionLayout(
            layoutBuilder: (context, children) => Column(
              mainAxisSize: MainAxisSize.min,
              children: children,
            ),
            children: [
              MotionItemSize(
                key: const ValueKey('a'),
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      grow = setState;
                      return SizedBox(width: 50, height: height);
                    },
                  ),
                ),
              ),
              const SizedBox(key: Key('b'), width: 50, height: 10),
            ],
          ),
        ),
      ),
    );
    double below() => tile(tester, 'b').top;
    withSpring(_spring, () => grow(() => height = 100));
    await pumpFrames(tester, 4);
    final turned = below();
    expect(turned, inExclusiveRange(51, 109));
    withSpring(_spring, () => grow(() => height = 40));
    await tester.pump();
    expect(tester.getSize(find.byType(MotionLayout)).height, 60);
    expect(below(), closeTo(turned, 0.01));
    await untilRest(tester);
    expect(below(), 50);
  });

  testWidgets('a row of a list grows with its frame too', (tester) async {
    var tall = false;
    late StateSetter turn;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: StatefulBuilder(
          builder: (context, setState) {
            turn = setState;
            return CustomScrollView(
              slivers: [
                SliverMotionList(
                  ids: const ['a', 'b'],
                  itemBuilder: (context, id) => MotionItemSize(
                    child: SizedBox(
                      height: id == 'a' && tall ? 120 : 40,
                      child: SizedBox.expand(key: Key(id)),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
    Rect row(String id) => tester.getRect(find.byKey(Key(id)));
    expect(row('a').height, 40);
    withSpring(_spring, () => turn(() => tall = true));
    for (var i = 0; i < 8; i++) {
      await tester.pump(frame);
      expect(row('a').top, closeTo(0, 0.05), reason: 'frame $i');
      expect(row('b').top, closeTo(row('a').bottom, 0.05), reason: 'frame $i');
    }
    expect(row('a').height, inExclusiveRange(41, 119));
    await untilRest(tester);
    expect(row('a').height, 120);
  });

  testWidgets('along one axis the child has the size the layout gave it across '
      'at once', (tester) async {
    for (final axis in Axis.values) {
      var big = false;
      late StateSetter turn;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: StatefulBuilder(
              builder: (context, setState) {
                turn = setState;
                return MotionLayout(
                  layoutBuilder: (context, children) =>
                      Wrap(children: children),
                  children: [
                    MotionItemSize(
                      key: ValueKey(axis),
                      axis: axis,
                      child: SizedBox.square(
                        dimension: big ? 100 : 40,
                        child: const SizedBox.expand(key: Key('inside')),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      withSpring(_spring, () => turn(() => big = true));
      await pumpFrames(tester, 4);
      final size = tester.getSize(find.byKey(const Key('inside')));
      final (along, across) = switch (axis) {
        Axis.horizontal => (size.width, size.height),
        Axis.vertical => (size.height, size.width),
      };
      expect(along, inExclusiveRange(41, 99));
      expect(across, 100);
      await untilRest(tester);
      expect(
        tester.getSize(find.byKey(const Key('inside'))),
        const Size.square(100),
      );
    }
  });

  testWidgets('outside of a layout it is its child', (tester) async {
    await tester.pumpWidget(
      const Center(
        child: MotionItemSize(child: SizedBox(width: 30, height: 20)),
      ),
    );
    expect(tester.getSize(find.byType(MotionItemSize)), const Size(30, 20));
  });
}
