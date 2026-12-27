import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/frames.dart';

const _spring = Spring.response(0.4);

/// Rows of 20 pt between a header and a footer of 10 pt in a view 100 pt tall,
/// a box of 15 pt in what they leave of it, and [after] pt more.
class const _Page({
  required final ScrollController controller,
  required final ScrollPhysics physics,
  required final List<int> rows,
  required final double after,
  required final bool fillOverscroll,
  required final bool reverse,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState() extends State<_Page> {
  late List<int> rows = widget.rows;

  void change(List<int> next) => setState(() => rows = next);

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
          reverse: widget.reverse,
          slivers: [
            SliverToBoxAdapter(child: _box('header', 10)),
            SliverMotionList(
              ids: rows,
              itemBuilder: (context, id) => _box(id, 20),
            ),
            SliverToBoxAdapter(child: _box('footer', 10)),
            SliverFillRemaining(
              hasScrollBody: false,
              fillOverscroll: widget.fillOverscroll,
              child: Align(
                alignment: widget.reverse
                    ? Alignment.topCenter
                    : Alignment.bottomCenter,
                child: _box('filled', 15),
              ),
            ),
            SliverToBoxAdapter(child: _box('after', widget.after)),
          ],
        ),
      ),
    ),
  );
}

SizedBox _box(Object id, double height) =>
    SizedBox(key: ValueKey(id), height: height);

void main() {
  for (final physics in const <ScrollPhysics>[
    ClampingScrollPhysics(),
    BouncingScrollPhysics(),
  ]) {
    for (final (what, rows, after, from, next, to) in const [
      ('a row comes before the view', [0], 17.0, 17.0, [1, 0], 17.0),
      ('rows come before the view', [0], 17.0, 17.0, [1, 2, 0], 17.0),
      (
        'more come than the view has room for',
        [0],
        17.0,
        17.0,
        [
          1,
          2,
          3,
          4,
          0,
        ],
        17.0,
      ),
      (
        'one comes that the view has little room for',
        [0, 1, 2],
        17.0,
        17.0,
        [
          3,
          0,
          1,
          2,
        ],
        17.0,
      ),
      (
        'one comes that the view has no room for',
        [0, 1, 2, 3],
        17.0,
        30.0,
        [
          4,
          0,
          1,
          2,
          3,
        ],
        50.0,
      ),
      ('a row before the view leaves', [1, 0], 200.0, 40.0, [0], 40.0),
      (
        'one leaves and the view gets a little room',
        [1, 0, 2, 3],
        200.0,
        40.0,
        [
          0,
          2,
          3,
        ],
        25.0,
      ),
      (
        'one leaves and the view gets no room',
        [1, 0, 2, 3, 4],
        200.0,
        40.0,
        [
          0,
          2,
          3,
          4,
        ],
        20.0,
      ),
      ('one comes to a list before the view', [0], 200.0, 60.0, [0, 1], 60.0),
      ('one leaves a list before the view', [0, 1], 200.0, 80.0, [0], 80.0),
      ('all leave a list before the view', [0, 1], 200.0, 80.0, <int>[], 80.0),
    ]) {
      for (final (kind, over, reverse) in const [
        ('the rest of the view', false, false),
        ('the overscroll', true, false),
        ('the rest of the view, from the bottom up', false, true),
      ]) {
        testWidgets('nothing jumps as $what, with $kind filled, '
            '${physics.runtimeType}', (tester) async {
          final scroll = ScrollController();
          addTearDown(scroll.dispose);
          final host = GlobalKey<_PageState>();
          await tester.pumpWidget(
            _Page(
              key: host,
              controller: scroll,
              physics: physics,
              rows: rows,
              after: after,
              fillOverscroll: over,
              reverse: reverse,
            ),
          );
          scroll.jumpTo(from);
          await tester.pump();
          expect(scroll.offset, from);
          Map<Object, Rect> shown() => {
            for (final id in ['header', ...next, 'footer', 'filled', 'after'])
              if (tester.any(_at(id)))
                if (tester.getRect(_at(id)) case final rect
                    when rect.top < 100 && rect.bottom > 0)
                  id: rect,
          };

          var last = shown();
          final way = 20.0 * (next.length - rows.length).abs();
          final most = way * _spring.omega / 2.7 * frame.inMicroseconds / 1e6;
          withSpring(_spring, () => host.currentState!.change(next));
          for (var i = 0; i < 120; i++) {
            await tester.pump(frame);
            final now = shown();
            for (final MapEntry(:key, :value) in now.entries) {
              final was = last[key];
              if (was == null) continue;
              expect(
                (value.top - was.top).abs(),
                lessThanOrEqualTo(math.max(i == 0 ? 0 : most, 0.001)),
                reason: '$key in frame $i',
              );
            }
            last = now;
          }
          expect(scroll.offset, closeTo(to, 0.001));
          expect(tester.binding.hasScheduledFrame, isFalse);
        });
      }
    }
  }
}

Finder _at(Object id) => find.byKey(ValueKey(id), skipOffstage: false);
