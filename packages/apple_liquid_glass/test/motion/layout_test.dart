import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion/widgets/layout_item.dart'
    show LayoutProbeBox, LayoutProbeHost;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/described.dart';
import 'fixtures/frames.dart';

const _spring = Spring.response(0.4);
Widget _row(String id, {VoidCallback? onTap}) => GestureDetector(
  key: ValueKey(id),
  behavior: HitTestBehavior.opaque,
  onTap: onTap,
  child: const SizedBox(width: 100, height: 20),
);

class const _Rows({
  required final List<String> ids,
  final LayoutPlanner planner = const LayoutPlanner.flip(),
}) extends StatefulWidget {
  @override
  State<_Rows> createState() => _RowsState();
}

class _RowsState() extends State<_Rows> {
  late List<String> ids = widget.ids;
  final List<String> taps = [];

  void change(List<String> next) => setState(() => ids = next);

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: MotionLayout(
        planner: widget.planner,
        layoutBuilder: (context, children) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
        children: [for (final id in ids) _row(id, onTap: () => taps.add(id))],
      ),
    ),
  );
}

class const _Alignment({required super.notifier, required super.child})
    extends InheritedNotifier<ValueNotifier<Alignment>> {
  static Alignment of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Alignment>()!.notifier!.value;
}

// What the next resolve phase runs once.
VoidCallback? _inResolve;

class const _Resolver({required super.child})
    extends SingleChildRenderObjectWidget {
  @override
  _RenderResolver createRenderObject(BuildContext context) => _RenderResolver();
}

class _RenderResolver() extends RenderProxyBox with MotionResolveHost {
  @override
  bool get resolvesEveryFrame => true;

  @override
  void resolve() {
    final run = _inResolve;
    _inResolve = null;
    run?.call();
  }
}

double _top(WidgetTester tester, String id) =>
    tester.getTopLeft(find.byKey(ValueKey(id))).dy;

void main() {
  testWidgets('a child wears the whole absent pose, a move by a fraction of '
      'its size included', (tester) async {
    await tester.pumpWidget(
      const _Rows(
        ids: ['a'],
        planner: LayoutPlanner.flip(
          insert: MotionPose(offsetFraction: Offset(1, 0), opacity: 0),
        ),
      ),
    );
    final rows = tester.state<_RowsState>(find.byType(_Rows));
    withSpring(_spring, () => rows.change(['a', 'b']));
    await tester.pump(frame);
    double left() => tester.getTopLeft(find.byKey(const ValueKey('b'))).dx;
    expect(left(), greaterThan(50));
    await tester.pumpAndSettle();
    expect(left(), 0);
  });

  testWidgets('the raised child is drawn above the others, where it was, '
      'until another one is', (tester) async {
    Widget layout(String? raised) => Directionality(
      textDirection: TextDirection.ltr,
      child: MotionLayout(
        raised: raised == null ? null : ValueKey(raised),
        layoutBuilder: (context, children) => Padding(
          padding: const EdgeInsets.all(8),
          child: Column(children: children),
        ),
        children: [
          for (final id in const ['a', 'b', 'c']) _row(id),
        ],
      ),
    );
    List<String> drawn() {
      final layers = <Layer>[];
      void visit(Layer layer) {
        layers.add(layer);
        if (layer is! ContainerLayer) return;
        for (
          var child = layer.firstChild;
          child != null;
          child = child.nextSibling
        ) {
          visit(child);
        }
      }

      visit(tester.binding.renderViews.single.debugLayer!);
      Layer of(String id) {
        RenderObject? box = tester.renderObject(find.byKey(ValueKey(id)));
        while (box is! LayoutProbeBox) {
          box = box!.parent;
        }
        return box.debugLayer!;
      }

      return ['a', 'b', 'c']
        ..sort((a, b) => layers.indexOf(of(a)) - layers.indexOf(of(b)));
    }

    await tester.pumpWidget(layout(null));
    expect(drawn(), ['a', 'b', 'c']);
    final at = tester.getTopLeft(find.byKey(const ValueKey('a')));
    await tester.pumpWidget(layout('a'));
    expect(drawn(), ['b', 'c', 'a']);
    expect(tester.getTopLeft(find.byKey(const ValueKey('a'))), at);
    await tester.pumpWidget(layout('b'));
    expect(drawn(), ['a', 'c', 'b']);
    await tester.pumpWidget(layout(null));
    expect(drawn(), ['a', 'b', 'c']);
  });

  testWidgets('the raised child takes the touches where it covers the others, '
      'and what the layout wraps them in hears them', (tester) async {
    final heard = <String>[];
    Widget card(String id, double top) => Positioned(
      key: ValueKey(id),
      top: top,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => heard.add(id),
        child: const SizedBox.square(dimension: 50),
      ),
    );
    Widget layout(String? raised) => Directionality(
      textDirection: TextDirection.ltr,
      child: MotionLayout(
        raised: raised == null ? null : ValueKey(raised),
        layoutBuilder: (context, children) => Listener(
          onPointerDown: (_) => heard.add('down'),
          child: Stack(children: children),
        ),
        children: [card('a', 0), card('b', 20)],
      ),
    );
    await tester.pumpWidget(layout(null));
    await tester.tapAt(const Offset(10, 35));
    expect(heard, ['down', 'b']);
    heard.clear();
    await tester.pumpWidget(layout('a'));
    await tester.tapAt(const Offset(10, 35));
    expect(heard, ['down', 'a']);
    heard.clear();
    await tester.tapAt(const Offset(10, 60));
    expect(heard, ['down', 'b']);
  });

  testWidgets('it says that a raised key of another type raises nothing', (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MotionLayout(
          raised: const ValueKey<String?>('a'),
          layoutBuilder: (context, children) => Column(children: children),
          children: [_row('a')],
        ),
      ),
    );
    expect(tester.takeException(), isFlutterError);
  });

  testWidgets('a removal under withSpring starts where the rows were drawn '
      'and slides without building', (tester) async {
    await tester.pumpWidget(
      const _Rows(ids: ['a', 'b', 'c']),
    );
    final rows = tester.state<_RowsState>(find.byType(_Rows));
    expect(_top(tester, 'c'), 40);

    withSpring(_spring, () => rows.change(['a', 'c']));
    await tester.pump(frame);
    expect(_top(tester, 'c'), 40);
    expect(find.byKey(const ValueKey('b')), findsOneWidget);

    final rebuilt = <Widget>[];
    debugOnRebuildDirtyWidget = (element, _) => rebuilt.add(element.widget);
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    final tops = <double>[];
    for (var i = 0; i < 8; i++) {
      await tester.pump(frame);
      tops.add(_top(tester, 'c'));
    }
    debugOnRebuildDirtyWidget = null;
    expect(rebuilt, isEmpty);
    expect(tops.first, lessThan(40));
    expect(tops.last, lessThan(tops.first));
    expect(tops.last, greaterThan(20));

    await tester.pumpAndSettle();
    expect(_top(tester, 'c'), 20);
    expect(find.byKey(const ValueKey('b')), findsNothing);
  });

  testWidgets('children moved by what the layout wraps them in slide, though '
      'none of them is laid out again', (tester) async {
    final alignment = ValueNotifier<Alignment>(Alignment.topLeft);
    addTearDown(alignment.dispose);
    Widget layout(EdgeInsets padding) => Directionality(
      textDirection: TextDirection.ltr,
      child: _Alignment(
        notifier: alignment,
        child: MotionLayout(
          layoutBuilder: (context, children) => Padding(
            padding: padding,
            child: Align(
              alignment: _Alignment.of(context),
              child: Column(mainAxisSize: MainAxisSize.min, children: children),
            ),
          ),
          children: [_row('a'), _row('b')],
        ),
      ),
    );
    await tester.pumpWidget(layout(EdgeInsets.zero));
    final last = _top(tester, 'b');

    // The layout is built again, and what it gives is another wrapping.
    withSpring(_spring, () {});
    await tester.pumpWidget(layout(const EdgeInsets.only(top: 100)));
    expect(_top(tester, 'b'), moreOrLessEquals(last, epsilon: 1));
    await tester.pump(frame * 3);
    expect(_top(tester, 'b'), inExclusiveRange(last + 5, last + 95));
    await tester.pumpAndSettle();
    expect(_top(tester, 'b'), last + 100);

    // What the wrapping reads changes, and only the wrapping is built again.
    withSpring(_spring, () => alignment.value = Alignment.bottomLeft);
    await tester.pump();
    expect(_top(tester, 'b'), moreOrLessEquals(last + 100, epsilon: 1));
    await tester.pump(frame * 3);
    expect(_top(tester, 'b'), inExclusiveRange(last + 105, 575));
    await tester.pumpAndSettle();
    expect(_top(tester, 'b'), 580);
  });

  for (final (what, after) in [
    ('they trade places', ['b', 'a']),
    ('one leaves', ['b']),
    ('one comes before them', ['c', 'a', 'b']),
  ]) {
    for (final frames in [6, 20]) {
      testWidgets('children go on from where their layout has moved them by '
          'itself as $what, $frames frames after it set out', (tester) async {
        var ids = ['a', 'b'];
        var alignment = Alignment.topLeft;
        late StateSetter set;
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: StatefulBuilder(
              builder: (context, setState) {
                set = setState;
                return SizedBox.expand(
                  child: MotionLayout(
                    layoutBuilder: (context, children) => AnimatedAlign(
                      alignment: alignment,
                      duration: frame * 12,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: children,
                      ),
                    ),
                    children: [for (final id in ids) _row(id)],
                  ),
                );
              },
            ),
          ),
        );
        List<Offset> tops() => [
          for (final id in const ['a', 'b'])
            tester.getTopLeft(find.byKey(ValueKey(id))),
        ];
        set(() => alignment = Alignment.bottomRight);
        for (var i = 0; i < frames; i++) {
          await tester.pump(frame);
        }
        final last = tops();
        expect(last.first.dx, greaterThan(100));

        withSpring(_spring, () => set(() => ids = after));
        await tester.pump();
        expect(tops(), [
          for (final at in last) offsetMoreOrLessEquals(at, epsilon: 0.01),
        ]);
        await tester.pumpAndSettle();
        expect(
          tester.getBottomRight(find.byKey(ValueKey(ids.last))),
          const Offset(800, 600),
        );
      });
    }
  }

  testWidgets('a child their layout has moved by itself keeps to its side as '
      'it leaves in a layout that changes its size', (tester) async {
    Widget layout(double width, Alignment alignment, List<String> ids) =>
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              height: 600,
              child: MotionLayout(
                layoutBuilder: (context, children) => AnimatedAlign(
                  alignment: alignment,
                  duration: frame * 12,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: children,
                  ),
                ),
                children: [for (final id in ids) _row(id)],
              ),
            ),
          ),
        );
    Offset right(String id) => tester.getBottomRight(find.byKey(ValueKey(id)));

    await tester.pumpWidget(layout(800, Alignment.topLeft, ['a', 'b']));
    await tester.pumpWidget(layout(800, Alignment.bottomRight, ['a', 'b']));
    await tester.pumpAndSettle();
    expect(right('a'), const Offset(800, 580));

    withSpring(_spring, () {});
    for (final width in [700.0, 600.0, 500.0]) {
      await tester.pumpWidget(layout(width, Alignment.bottomRight, ['b']));
      expect(right('a'), Offset(width, 580));
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('a')), findsNothing);
  });

  testWidgets('withoutAnimation stops a slide in flight', (tester) async {
    await tester.pumpWidget(const _Rows(ids: ['a', 'b', 'c']));
    final rows = tester.state<_RowsState>(find.byType(_Rows));
    withSpring(_spring, () => rows.change(['c', 'b', 'a']));
    await tester.pump(frame);
    await tester.pump(frame);
    expect(_top(tester, 'c'), greaterThan(0));
    withoutAnimation(() => rows.change(['b', 'c', 'a']));
    await tester.pump(frame);
    expect(_top(tester, 'c'), 20);
    expect(_top(tester, 'b'), 0);
  });

  testWidgets('a reorder inside withAnimation on a curve moves the rows on '
      'that curve, arriving when it ends', (tester) async {
    const curve = TimingCurve.easeInOut(duration: 0.5);
    await tester.pumpWidget(const _Rows(ids: ['a', 'b', 'c']));
    final rows = tester.state<_RowsState>(find.byType(_Rows));
    withAnimation(curve, () => rows.change(['c', 'b', 'a']));
    await tester.pump(frame);
    final start = MotionClock.instance.now;
    expect(_top(tester, 'c'), 40);
    for (var i = 0; i < 40; i++) {
      await tester.pump(frame);
      final p = ((MotionClock.instance.now - start) / 0.5).clamp(0.0, 1.0);
      expect(
        _top(tester, 'c'),
        moreOrLessEquals(
          40 - 40 * Curves.easeInOut.transform(p),
          epsilon: 1e-6,
        ),
      );
      expect(
        _top(tester, 'a'),
        moreOrLessEquals(40 * Curves.easeInOut.transform(p), epsilon: 1e-6),
      );
    }
    expect(_top(tester, 'c'), 0);
  });

  testWidgets('a reorder interrupted mid-curve stacks the new curve on the '
      'running one, as UIKit stacks geometry: no jump, and it arrives when '
      'the new curve ends', (tester) async {
    const curve = TimingCurve.easeInOut(duration: 0.5);
    double e(double t) => Curves.easeInOut.transform((t / 0.5).clamp(0.0, 1.0));
    await tester.pumpWidget(const _Rows(ids: ['a', 'b', 'c']));
    final rows = tester.state<_RowsState>(find.byType(_Rows));
    withAnimation(curve, () => rows.change(['c', 'b', 'a']));
    await tester.pump(frame);
    final start = MotionClock.instance.now;
    for (var i = 0; i < 15; i++) {
      await tester.pump(frame);
    }
    final before = _top(tester, 'c');
    expect(before, inExclusiveRange(1, 39));
    withAnimation(curve, () => rows.change(['a', 'b', 'c']));
    await tester.pump(frame);
    final turn = MotionClock.instance.now;
    double expected(double t) => 40 - 40 * e(t - start) + 40 * e(t - turn);
    expect(_top(tester, 'c'), moreOrLessEquals(expected(turn), epsilon: 1e-6));
    expect((_top(tester, 'c') - before).abs(), lessThan(4));
    for (var i = 0; i < 40; i++) {
      await tester.pump(frame);
      final t = MotionClock.instance.now;
      expect(_top(tester, 'c'), moreOrLessEquals(expected(t), epsilon: 1e-6));
    }
    expect(_top(tester, 'c'), 40);
  });

  testWidgets('a child brought back while it leaves comes back', (
    tester,
  ) async {
    await tester.pumpWidget(const _Rows(ids: ['a', 'b', 'c']));
    final rows = tester.state<_RowsState>(find.byType(_Rows));
    withSpring(_spring, () => rows.change(['a', 'c']));
    await tester.pump(frame);
    await tester.pump(const Duration(milliseconds: 80));
    withSpring(_spring, () => rows.change(['a', 'b', 'c']));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('b')), findsOneWidget);
    expect(_top(tester, 'b'), 20);
    final item = MotionLayout.maybeItemOf(
      tester.element(find.byKey(const ValueKey('b'))),
    )!;
    expect(item.value.pose.opacity, 1);
  });

  testWidgets('a child that leaves in a second build of its frame, as a '
      'rebuild in the resolve phase makes, leaves', (tester) async {
    var ids = ['a', 'b'];
    late Element builder;
    await tester.pumpWidget(
      _Resolver(
        child: LayoutBuilder(
          builder: (context, constraints) {
            builder = context as Element;
            return Directionality(
              textDirection: TextDirection.ltr,
              child: MotionLayout(
                planner: const LayoutPlanner.flip(),
                layoutBuilder: (context, children) =>
                    Column(mainAxisSize: MainAxisSize.min, children: children),
                children: [for (final id in ids) _row(id)],
              ),
            );
          },
        ),
      ),
    );
    // The frame builds the rows with b, then again without it.
    _inResolve = () {
      ids = ['a', 'c'];
      builder.markNeedsBuild();
    };
    withSpring(_spring, () {
      ids = ['a', 'b', 'c'];
      builder.markNeedsBuild();
    });
    await tester.pump(frame);
    expect(find.byKey(const ValueKey('b')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('b')), findsNothing);
  });

  testWidgets('a leaving child that comes back in a second build of its '
      'frame, after the first built it leaving, comes back', (tester) async {
    var ids = ['a', 'b', 'c'];
    late Element builder;
    await tester.pumpWidget(
      _Resolver(
        child: LayoutBuilder(
          builder: (context, constraints) {
            builder = context as Element;
            return Directionality(
              textDirection: TextDirection.ltr,
              child: MotionLayout(
                planner: const LayoutPlanner.flip(),
                layoutBuilder: (context, children) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: children,
                ),
                children: [for (final id in ids) _row(id)],
              ),
            );
          },
        ),
      ),
    );
    withSpring(_spring, () {
      ids = ['a', 'c'];
      builder.markNeedsBuild();
    });
    await tester.pump(frame);
    await tester.pump(const Duration(milliseconds: 80));
    // The frame builds the rows with b leaving, then again with b back.
    _inResolve = () {
      ids = ['a', 'b', 'c'];
      builder.markNeedsBuild();
    };
    builder.markNeedsBuild();
    await tester.pump(frame);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('b')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(_top(tester, 'b'), 20);
    final item = MotionLayout.maybeItemOf(
      tester.element(find.byKey(const ValueKey('b'))),
    )!;
    expect(item.value.pose.opacity, 1);
  });

  testWidgets('a builder on maybeItemOf rebuilds in the frame after a change', (
    tester,
  ) async {
    final heard = <double>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: MotionLayout(
            layoutBuilder: (context, children) => Column(children: children),
            children: [
              Builder(
                key: const ValueKey('a'),
                builder: (context) => ValueListenableBuilder<LayoutItem>(
                  valueListenable: MotionLayout.maybeItemOf(context)!,
                  builder: (context, item, _) {
                    heard.add(item.rect.top);
                    return const SizedBox(width: 10, height: 20);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(frame);
    expect(tester.takeException(), isNull);
    expect(heard.last, 0);
  });

  testWidgets('accessibility reads a slid child where it rests', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: _LabeledRows(ids: ['a', 'b']),
        ),
      ),
    );
    final rows = tester.state<_LabeledRowsState>(find.byType(_LabeledRows));
    withSpring(_spring, () => rows.change(['b', 'a']));
    await tester.pumpAndSettle();
    expect(_readAt(tester, 'a').top, 20);
    semantics.dispose();
  });

  testWidgets('accessibility reads a child that came in where it rests, '
      'though its presence settles after its place', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: _LabeledRows(
            ids: ['a'],
            planner: LayoutPlanner.flip(
              insert: MotionPose(offset: Offset(0, -10), opacity: 0),
            ),
          ),
        ),
      ),
    );
    final rows = tester.state<_LabeledRowsState>(find.byType(_LabeledRows));
    withSpring(
      const Spring.response(0.4, dampingRatio: 0.85),
      () => rows.change(['a', 'b']),
    );
    await tester.pumpAndSettle();
    expect(_readAt(tester, 'b').top, 20);
    semantics.dispose();
  });

  testWidgets('a child whose leave ends in a long frame leaves the tree, '
      'while another arrived', (tester) async {
    await tester.pumpWidget(const _Rows(ids: ['c', 'b', 'a']));
    final rows = tester.state<_RowsState>(find.byType(_Rows));
    withSpring(_spring, () => rows.change(['d', 'c', 'b']));
    await tester.pump(frame);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(frame);
    expect(find.byKey(const ValueKey('a')), findsNothing);
    expect(find.byKey(const ValueKey('d')), findsOneWidget);
  });

  testWidgets('a child that leaves without a spring goes in the next '
      'frame', (tester) async {
    await tester.pumpWidget(const _Rows(ids: ['a', 'b']));
    final rows = tester.state<_RowsState>(find.byType(_Rows));
    final layout = tester.widget<MotionLayout>(find.byType(MotionLayout));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MotionLayout(
          planner: const _Snapping(),
          layoutBuilder: layout.layoutBuilder,
          children: [_row('a'), _row('b')],
        ),
      ),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MotionLayout(
          planner: const _Snapping(),
          layoutBuilder: layout.layoutBuilder,
          children: [_row('a')],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.pump(frame);
    expect(find.byKey(const ValueKey('b')), findsNothing);
    expect(rows.mounted, isFalse);
  });

  testWidgets('a delayed withSpring slides the rows once its delay has '
      'passed', (tester) async {
    await tester.pumpWidget(const _Rows(ids: ['a', 'b', 'c']));
    final rows = tester.state<_RowsState>(find.byType(_Rows));
    withSpring(_spring, () => rows.change(['c', 'b', 'a']), delay: 0.1);
    await tester.pump();
    expect(_top(tester, 'c'), 40);
    await tester.pump(const Duration(milliseconds: 80));
    expect(_top(tester, 'c'), 40);
    await tester.pump(const Duration(milliseconds: 64));
    expect(_top(tester, 'c'), inExclusiveRange(0, 40));
    await tester.pumpAndSettle();
    expect(_top(tester, 'c'), 0);
  });

  testWidgets('outside a transaction a change jumps', (tester) async {
    await tester.pumpWidget(const _Rows(ids: ['a', 'b', 'c']));
    final rows = tester.state<_RowsState>(find.byType(_Rows));
    rows.change(['a', 'c']);
    await tester.pump(frame);
    expect(_top(tester, 'c'), 20);
    expect(find.byKey(const ValueKey('b')), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a reordered row is hit where layout put it', (tester) async {
    await tester.pumpWidget(const _Rows(ids: ['a', 'b', 'c']));
    final rows = tester.state<_RowsState>(find.byType(_Rows));
    withSpring(_spring, () => rows.change(['c', 'b', 'a']));
    await tester.pump(frame);
    await tester.pump(frame);
    expect(_top(tester, 'c'), greaterThan(0));
    await tester.tapAt(const Offset(50, 10));
    expect(rows.taps, ['c']);
    await tester.pumpAndSettle();
    expect(_top(tester, 'c'), 0);
    expect(_top(tester, 'a'), 40);
  });

  testWidgets('parent data works through the wrapping', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            height: 100,
            child: MotionLayout(
              layoutBuilder: (context, children) => Column(children: children),
              children: const [
                Expanded(child: SizedBox(key: ValueKey('grow'), width: 10)),
                SizedBox(key: ValueKey('fixed'), width: 10, height: 20),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byKey(const ValueKey('grow'))).height, 80);
    expect(tester.getTopLeft(find.byKey(const ValueKey('fixed'))).dy, 80);
  });

  testWidgets('Positioned and LayoutId work through the wrapping', (
    tester,
  ) async {
    Widget build(double top) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 100,
          height: 100,
          child: Row(
            children: [
              Expanded(
                child: MotionLayout(
                  layoutBuilder: (context, children) =>
                      Stack(children: children),
                  children: [
                    Positioned(
                      top: top,
                      left: 5,
                      child: const SizedBox(
                        key: ValueKey('placed'),
                        width: 10,
                        height: 10,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: MotionLayout(
                  layoutBuilder: (context, children) => CustomMultiChildLayout(
                    delegate: _ById(),
                    children: children,
                  ),
                  children: [
                    LayoutId(
                      id: 'second',
                      child: const SizedBox(key: ValueKey('second'), width: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpWidget(build(30));
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('placed'))),
      const Offset(5, 30),
    );
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('second'))),
      const Offset(50 + 7, 9),
    );
    await tester.pumpWidget(build(40));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('placed'))),
      const Offset(5, 40),
    );
  });

  testWidgets('maybeItemOf follows where the child is drawn', (tester) async {
    final items = <String, ValueListenable<LayoutItem>?>{};
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: MotionLayout(
            layoutBuilder: (context, children) => Column(children: children),
            children: [
              for (final id in ['a', 'b'])
                Builder(
                  key: ValueKey(id),
                  builder: (context) {
                    items[id] = MotionLayout.maybeItemOf(context);
                    return const SizedBox(width: 10, height: 20);
                  },
                ),
            ],
          ),
        ),
      ),
    );
    expect(items['b']!.value.rect, const Rect.fromLTWH(0, 20, 10, 20));
  });

  testWidgets('a child that adopts its item is drawn where layout put it', (
    tester,
  ) async {
    ValueListenable<LayoutItem>? adopted;
    final ids = ValueNotifier(['a', 'b', 'c', 'd']);
    addTearDown(ids.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: ValueListenableBuilder(
            valueListenable: ids,
            builder: (context, ids, _) => MotionLayout(
              layoutBuilder: (context, children) => Column(
                mainAxisSize: MainAxisSize.min,
                children: children,
              ),
              children: [
                for (final id in ids)
                  if (id == 'c')
                    Builder(
                      key: const ValueKey('c'),
                      builder: (context) {
                        MotionLayout.adoptItemOf(context);
                        adopted = MotionLayout.maybeItemOf(context);
                        return const SizedBox(width: 100, height: 20);
                      },
                    )
                  else
                    _row(id),
              ],
            ),
          ),
        ),
      ),
    );
    withSpring(_spring, () => ids.value = ['a', 'c', 'd']);
    await tester.pump(frame);
    await tester.pump(frame);
    await tester.pump(frame);
    expect(_top(tester, 'c'), 20);
    expect(adopted!.value.rect.top, inExclusiveRange(20, 40));
    expect(_top(tester, 'd'), inExclusiveRange(40, 60));
  });

  testWidgets('a leaving child takes no focus', (tester) async {
    final nodes = [FocusNode(), FocusNode(), FocusNode()];
    final ids = ValueNotifier([0, 1, 2]);
    addTearDown(() {
      ids.dispose();
      for (final node in nodes) {
        node.dispose();
      }
    });
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FocusTraversalGroup(
          child: ValueListenableBuilder(
            valueListenable: ids,
            builder: (context, shown, _) => MotionLayout(
              layoutBuilder: (context, children) => Column(children: children),
              children: [
                for (final id in shown)
                  Focus(
                    key: ValueKey(id),
                    focusNode: nodes[id],
                    child: const SizedBox.square(dimension: 20),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    nodes[0].requestFocus();
    await tester.pump();
    withSpring(_spring, () => ids.value = [0, 2]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(nodes[1].context, isNotNull, reason: 'it is still leaving');
    nodes[0].nextFocus();
    await tester.pump();
    expect(nodes[2].hasPrimaryFocus, isTrue);
  });

  testWidgets('a child reads leavingOf from the build that lets it go until '
      'it goes, and no longer once it comes back; a change without animation '
      'takes it out at once', (tester) async {
    final heard = <bool>[];
    final ids = ValueNotifier(['a', 'b']);
    addTearDown(ids.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: ValueListenableBuilder(
            valueListenable: ids,
            builder: (context, ids, _) => MotionLayout(
              layoutBuilder: (context, children) => Column(
                mainAxisSize: MainAxisSize.min,
                children: children,
              ),
              children: [
                for (final id in ids)
                  if (id == 'b')
                    Builder(
                      key: const ValueKey('b'),
                      builder: (context) {
                        heard.add(MotionLayout.leavingOf(context));
                        return const SizedBox(width: 100, height: 20);
                      },
                    )
                  else
                    _row(id),
              ],
            ),
          ),
        ),
      ),
    );
    expect(heard, [false]);
    withSpring(_spring, () => ids.value = ['a']);
    await tester.pump(frame);
    expect(heard.last, isTrue);
    expect(find.byKey(const ValueKey('b')), findsOneWidget);
    withSpring(_spring, () => ids.value = ['a', 'b']);
    await tester.pump(frame);
    expect(heard.last, isFalse);
    ids.value = ['a'];
    await tester.pump(frame);
    expect(find.byKey(const ValueKey('b')), findsNothing);
    expect(heard.last, isFalse);
  });

  testWidgets('a child that holds its leave stays built where it left past '
      "the layout's own leave until it lets go, and goes then; a change "
      'without animation still takes it out at once', (tester) async {
    VoidCallback? release;
    final ids = ValueNotifier(['a', 'b', 'c']);
    final extra = ValueNotifier<double>(0);
    addTearDown(ids.dispose);
    addTearDown(extra.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: ValueListenableBuilder(
            valueListenable: ids,
            builder: (context, ids, _) => MotionLayout(
              layoutBuilder: (context, children) => Column(
                mainAxisSize: MainAxisSize.min,
                children: children,
              ),
              children: [
                for (final id in ids)
                  if (id == 'b')
                    Builder(
                      key: const ValueKey('b'),
                      builder: (context) {
                        if (MotionLayout.leavingOf(context)) {
                          release = MotionLayout.holdLeaveOf(context);
                        }
                        return const SizedBox(width: 100, height: 20);
                      },
                    )
                  else if (id == 'a')
                    ValueListenableBuilder(
                      key: const ValueKey('a'),
                      valueListenable: extra,
                      builder: (context, extra, _) =>
                          SizedBox(width: 100, height: 20 + extra),
                    )
                  else
                    _row(id),
              ],
            ),
          ),
        ),
      ),
    );
    withSpring(_spring, () => ids.value = ['a', 'c']);
    await tester.pump(frame);
    expect(release, isNotNull);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(frame);
    expect(find.byKey(const ValueKey('b')), findsOneWidget);
    expect(_top(tester, 'b'), 20);
    extra.value = 10;
    await tester.pump(frame);
    await tester.pump(frame);
    expect(_top(tester, 'b'), 20, reason: 'it stays where it left');
    release!();
    await tester.pump(frame);
    await tester.pump(frame);
    expect(find.byKey(const ValueKey('b')), findsNothing);

    release = null;
    withSpring(_spring, () => ids.value = ['a', 'b', 'c']);
    await tester.pumpAndSettle();
    withSpring(_spring, () => ids.value = ['a', 'c']);
    await tester.pump(frame);
    expect(release, isNotNull);
    ids.value = ['a'];
    await tester.pump(frame);
    expect(find.byKey(const ValueKey('b')), findsOneWidget);
    withoutAnimation(() => ids.value = []);
    await tester.pump(frame);
    await tester.pump(frame);
    expect(find.byKey(const ValueKey('b')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a leave hold lets go once, and only the handle of the latest '
      'hold lets go', (tester) async {
    final handles = <VoidCallback>[];
    final ids = ValueNotifier(['a', 'b']);
    final tick = ValueNotifier(0);
    addTearDown(ids.dispose);
    addTearDown(tick.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: ValueListenableBuilder(
            valueListenable: ids,
            builder: (context, ids, _) => MotionLayout(
              layoutBuilder: (context, children) => Column(
                mainAxisSize: MainAxisSize.min,
                children: children,
              ),
              children: [
                for (final id in ids)
                  if (id == 'b')
                    ValueListenableBuilder(
                      key: const ValueKey('b'),
                      valueListenable: tick,
                      builder: (context, _, _) {
                        if (MotionLayout.leavingOf(context)) {
                          handles.add(MotionLayout.holdLeaveOf(context));
                        }
                        return const SizedBox(width: 100, height: 20);
                      },
                    )
                  else
                    _row(id),
              ],
            ),
          ),
        ),
      ),
    );
    withSpring(_spring, () => ids.value = ['a']);
    await tester.pump(frame);
    tick.value++;
    await tester.pump(frame);
    expect(handles, hasLength(greaterThanOrEqualTo(2)));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(frame);
    handles.first();
    await tester.pump(frame);
    await tester.pump(frame);
    expect(
      find.byKey(const ValueKey('b')),
      findsOneWidget,
      reason: 'an earlier hold lets go of nothing',
    );
    handles.last();
    handles.last();
    await tester.pump(frame);
    await tester.pump(frame);
    expect(find.byKey(const ValueKey('b')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test("flip plans the change's animation and the absent poses per phase", () {
    const planner = LayoutPlanner.flip(remove: MotionPose(scale: 0.5));
    final plans = planner.plan(
      const LayoutChange(
        time: 1,
        animation: _spring,
        entries: {
          'in': LayoutEntering(to: Rect.zero),
          'stay': LayoutStaying(
            from: Rect.zero,
            to: Rect.fromLTWH(0, 10, 1, 1),
            shown: Rect.zero,
          ),
          'out': LayoutLeaving(from: Rect.zero, shown: Rect.zero),
        },
      ),
    );
    expect(plans['in']!.absent, const MotionPose(opacity: 0));
    expect(plans['stay']!.absent, MotionPose.identity);
    expect(plans['out']!.absent, const MotionPose(scale: 0.5));
    expect(plans['stay']!.animation, _spring);
  });

  test('a layout takes a planner or a motion, not both', () {
    Widget layout(LayoutMotion? motion, LayoutPlanner? planner) => MotionLayout(
      motion: motion,
      planner: planner,
      layoutBuilder: (context, children) => Column(children: children),
      children: const [],
    );
    expect(
      () => layout(LayoutMotion(), const LayoutPlanner.flip()),
      throwsAssertionError,
    );
    expect(layout(LayoutMotion(), null), isA<MotionLayout>());
    expect(layout(null, const LayoutPlanner.flip()), isA<MotionLayout>());
  });

  testWidgets(
    'wayLeftOf says how far a child has to slide, and nothing once it '
    'rests or outside a layout',
    (tester) async {
      await tester.pumpWidget(const _Rows(ids: ['a', 'b']));
      Offset left() => MotionLayout.wayLeftOf(
        tester.element(find.byKey(const ValueKey('b'))),
      );
      expect(left(), Offset.zero);
      final rows = tester.state<_RowsState>(find.byType(_Rows));
      withSpring(_spring, () => rows.change(['b']));
      for (var i = 0; i < 10; i++) {
        await tester.pump(frame);
        expect(left().dy, lessThan(0));
        expect(
          _top(tester, 'b') + left().dy,
          moreOrLessEquals(0, epsilon: 1e-6),
        );
      }
      await tester.pumpAndSettle();
      expect(left(), Offset.zero);
      expect(
        MotionLayout.wayLeftOf(tester.element(find.byType(_Rows))),
        Offset.zero,
      );
    },
  );

  testWidgets('a MotionLayout, its host and each child describe what they '
      'lay out', (tester) async {
    expect(
      described(
        MotionLayout(
          planner: const _Snapping(),
          hitPolicy: MotionHitPolicy.drawn,
          onLayout: (_) {},
          layoutBuilder: (context, children) => Column(children: children),
          children: const [],
        ),
      ),
      [
        'planner: _Snapping()',
        'has onLayout',
        'hitPolicy: drawn',
      ],
    );
    await tester.pumpWidget(const _Rows(ids: ['a', 'b']));
    final rows = tester.state<_RowsState>(find.byType(_Rows));
    withSpring(_spring, () => rows.change(['a']));
    await tester.pump(frame);
    RenderObject? probe = tester.renderObject(find.byKey(const ValueKey('b')));
    while (probe is! LayoutProbeBox) {
      probe = probe!.parent;
    }
    expect(described(probe), containsAll(["id: [<'b'>]", 'leaving']));
    RenderObject? host = probe;
    while (host is! LayoutProbeHost) {
      host = host!.parent;
    }
    expect(described(host), contains("leaving: [<'b'>]"));
  });

  testWidgets("debugDrawnClocks answers the clock of the item a probe "
      'draws, and nothing for an item a child adopted', (tester) async {
    final clock = ManualMotionClock();
    await tester.pumpWidget(
      MotionClockScope(
        clock: clock,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: MotionLayout(
              layoutBuilder: (context, children) =>
                  Column(mainAxisSize: MainAxisSize.min, children: children),
              children: [
                _row('a'),
                Builder(
                  key: const ValueKey('b'),
                  builder: (context) {
                    MotionLayout.adoptItemOf(context);
                    return const SizedBox(width: 100, height: 20);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    LayoutProbeBox probeOf(String id) {
      RenderObject? probe = tester.renderObject(find.byKey(ValueKey(id)));
      while (probe is! LayoutProbeBox) {
        probe = probe!.parent;
      }
      return probe;
    }

    expect(debugDrawnClocks(probeOf('a')), [same(clock)]);
    expect(debugDrawnClocks(probeOf('b')), isEmpty);
  });

  testWidgets('a child on its way out of a layout given another width keeps to '
      'the side it stood at, and comes back there', (tester) async {
    late StateSetter set;
    var ids = ['fills', 'start', 'end', 'stays'];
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
                child: MotionLayout(
                  layoutBuilder: (context, children) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: children,
                  ),
                  children: [
                    for (final id in ids)
                      SizedBox(
                        key: ValueKey(id),
                        height: 20,
                        width: double.infinity,
                        child: Align(
                          alignment: id == 'end'
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: SizedBox(
                            key: ValueKey('$id body'),
                            width: id == 'fills' ? double.infinity : 40,
                          ),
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
    Rect body(String id) => tester.getRect(find.byKey(ValueKey('$id body')));

    withSpring(_spring, () => set(() => ids = ['stays']));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    set(() => width = 120);
    await tester.pump();
    void inPlace(String reason) {
      expect(
        (body('fills').left, body('fills').right),
        (0, 120),
        reason: reason,
      );
      expect(body('start').left, 0, reason: reason);
      expect(body('end').right, 120, reason: reason);
    }

    inPlace('leaving');
    withSpring(
      _spring,
      () => set(() => ids = ['fills', 'start', 'end', 'stays']),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      inPlace('back, frame $i');
    }
    await tester.pumpAndSettle();
    inPlace('at rest');

    set(() => width = 300);
    await tester.pump();
    withSpring(_spring, () => set(() => ids = ['stays']));
    set(() => width = 120);
    await tester.pump();
    inPlace('gone in the frame of the change');
  });

  testWidgets('a child settles as it comes to rest, whatever still moves '
      'around it', (tester) async {
    final items = <String, MotionSelection<LayoutItem>>{};
    Widget rows(List<String> ids) => Directionality(
      textDirection: TextDirection.ltr,
      child: MotionLayout(
        planner: const _Each({
          'quick': Spring.response(0.1),
          'slow': Spring.response(2),
        }),
        layoutBuilder: (context, children) => Column(children: children),
        children: [
          for (final id in ids)
            Builder(
              key: ValueKey(id),
              builder: (context) {
                items[id] =
                    MotionLayout.maybeItemOf(context)!
                        as MotionSelection<LayoutItem>;
                return const SizedBox(width: 100, height: 20);
              },
            ),
        ],
      ),
    );
    await tester.pumpWidget(rows(['quick', 'slow']));
    expect(items['quick']!.isSettled, isTrue);

    await tester.pumpWidget(rows(['new', 'quick', 'slow']));
    expect(items['quick']!.isSettled, isFalse);
    expect(items['slow']!.isSettled, isFalse);
    await pumpFrames(tester, 40);
    expect(items['quick']!.isSettled, isTrue);
    expect(items['slow']!.isSettled, isFalse);
    await untilRest(tester);
    expect(items['slow']!.isSettled, isTrue);
  });
}

final class const _Each(final Map<Object, Spring> springs)
    extends LayoutPlanner {
  @override
  MotionAnimation? get animation => const Spring.response(0.1);

  @override
  Map<Object, LayoutPlan> plan(LayoutChange change) => {
    for (final key in change.entries.keys)
      key: LayoutPlan(
        animation: springs[(key as ValueKey<String>).value] ?? animation,
      ),
  };

  @override
  String toString() => '_Each($springs)';
}

class const _LabeledRows({
  required final List<String> ids,
  final LayoutPlanner? planner,
}) extends StatefulWidget {
  @override
  State<_LabeledRows> createState() => _LabeledRowsState();
}

/// Where accessibility reads the node labelled [label], in logical pixels.
Rect _readAt(WidgetTester tester, String label) {
  // The root semantics node is in physical pixels.
  SemanticsNode? node = tester.getSemantics(find.bySemanticsLabel(label));
  var rect = node.rect;
  while (node != null) {
    final transform = node.transform;
    if (transform != null) rect = MatrixUtils.transformRect(transform, rect);
    node = node.parent;
  }
  final ratio = tester.view.devicePixelRatio;
  return Rect.fromPoints(rect.topLeft / ratio, rect.bottomRight / ratio);
}

class _LabeledRowsState() extends State<_LabeledRows> {
  late List<String> ids = widget.ids;

  void change(List<String> next) => setState(() => ids = next);

  @override
  Widget build(BuildContext context) => MotionLayout(
    planner: widget.planner,
    layoutBuilder: (context, children) => Column(
      mainAxisSize: MainAxisSize.min,
      children: children,
    ),
    children: [
      for (final id in ids)
        Semantics(
          key: ValueKey(id),
          label: id,
          container: true,
          child: const SizedBox(width: 100, height: 20),
        ),
    ],
  );
}

final class const _Snapping() extends LayoutPlanner {
  @override
  MotionAnimation? get animation => const Spring.response(0.3);

  @override
  Map<Object, LayoutPlan> plan(LayoutChange change) => {
    for (final key in change.entries.keys) key: const LayoutPlan(),
  };

  @override
  String toString() => '_Snapping()';
}

class _ById() extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    if (!hasChild('second')) return;
    layoutChild('second', BoxConstraints.tight(const Size(10, 10)));
    positionChild('second', const Offset(7, 9));
  }

  @override
  bool shouldRelayout(_ById oldDelegate) => false;
}
