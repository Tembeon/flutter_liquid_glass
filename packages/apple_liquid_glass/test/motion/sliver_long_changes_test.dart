import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/scroll_cache.dart';
import 'fixtures/frames.dart';

/// Changes longer than what a list lays out: a row that shows goes out over the
/// edge of the view and one that comes into it comes in over the edge, both
/// beside the rows they stand beside, however many rows came or went.
void main() {
  final all = [for (var i = 0; i < 80; i++) i];
  List<int> without(int from, int count) => [
    for (final i in all)
      if (i < from || i >= from + count) i,
  ];
  List<int> withMore(int at, int count) => [
    ...all.take(at),
    for (var i = 0; i < count; i++) 100 + i,
    ...all.skip(at),
  ];

  for (final (name, to) in [
    ('ten rows leave', without(3, 10)),
    ('twenty rows leave', without(3, 20)),
    ('fifty rows leave', without(3, 50)),
    ('ten rows come', withMore(3, 10)),
    ('forty rows come', withMore(3, 40)),
    ('rows go to the end', [...all.skip(8), ...all.take(8)]),
    ('rows come from the end', [...all.skip(70), ...all.take(70)]),
    ('the list turns round', all.reversed.toList()),
  ]) {
    for (final direction in AxisDirection.values) {
      testWidgets('$name, ${direction.name}', (tester) async {
        final walk = _Walk(tester, direction);
        await walk.start(all);
        walk.change(to);
        await walk.watch();
      });
    }
    testWidgets('$name, on a curve', (tester) async {
      final walk = _Walk(tester, AxisDirection.down);
      await walk.start(all);
      walk.change(to, animation: const TimingCurve.easeInOut(duration: 0.4));
      await walk.watch();
    });
    testWidgets('$name in the middle of the list', (tester) async {
      final walk = _Walk(tester, AxisDirection.down);
      await walk.start(all, scrolled: 90);
      walk.change(to);
      await walk.watch();
    });
    for (final speed in [-1500.0, -300.0, 300.0, 1500.0, 6000.0]) {
      for (final cache in _caches) {
        // Scrolled past them faster than they go down, rows are where they
        // belong before those that stand after them have left the view.
        if (speed == 6000 && name.endsWith('rows come') && cache != 250) {
          continue;
        }
        testWidgets(
          '$name as the list scrolls at $speed, laid out $cache past the view',
          (tester) async {
            final walk = _Walk(tester, AxisDirection.down, cache: cache);
            await walk.start(all, scrolled: speed < 0 ? 600 : 0);
            walk.change(to);
            await walk.watch(speed: speed);
          },
        );
      }
    }
  }

  // The rows left are too few to fill the view, and of those before the first
  // that shows the list has laid out none, or not all.
  for (final (name, scrolled, first, heights, stay) in [
    (
      'one row before the first in view',
      62.0,
      1,
      const [70, 50, 50, 50, 70, 90, 30, 30, 50, 70, 30, 50],
      const [1, 2, 4, 5, 10, 11],
    ),
    (
      'two rows before those that leave',
      104.0,
      6,
      const [30, 70, 70, 50, 70, 70, 90, 50, 70, 90, 70, 70, 50],
      const [1, 6, 9, 10, 12],
    ),
    (
      'two rows out of view',
      340.0,
      6,
      const [50, 50, 30, 30, 90, 90, 90, 70, 90, 50, 50, 90, 30, 90, 70],
      const [3, 4, 6],
    ),
  ]) {
    for (final direction in AxisDirection.values) {
      testWidgets('all but a few rows leave, $name, ${direction.name}', (
        tester,
      ) async {
        final walk = _Walk(
          tester,
          direction,
          cache: 0,
          heightOf: (id) => heights[id].toDouble(),
        );
        await walk.start([
          for (var i = 0; i < heights.length; i++) i,
        ], scrolled: scrolled);
        final at = walk._drawn()[first]!.start;
        walk.change(stay);
        await tester.pump(frame);
        expect(tester.takeException(), isNull);
        expect(walk._drawn()[first]?.start, closeTo(at, 8));
        await walk.watch();
        expect(walk.scroll.offset, 0);
      });
    }
  }

  for (final cache in _caches) {
    for (final fromEnd in [true, false]) {
      testWidgets(
        'a row beside one that turns back on its way out comes in over '
        'the ${fromEnd ? 'end' : 'start'}, laid out $cache past the view',
        (tester) async {
          final far = 14 + cache ~/ 40;
          final (shown, block, next) = fromEnd
              ? (10, [4, 5, 6, 7], 8 + far)
              : (34, [37, 38, 39, 40], 36 - far);
          final walk = _Walk(tester, AxisDirection.down, cache: cache);
          await walk.start(all, scrolled: fromEnd ? 200 : 1700);
          List<int> beside(int next, List<int> gone) {
            final ids = [
              for (final id in all)
                if (!block.contains(id) && !gone.contains(id)) id,
            ];
            return ids..insertAll(ids.indexOf(next) + (fromEnd ? 0 : 1), block);
          }

          walk.change(beside(next, []));
          await walk.watch(frames: 2);
          walk.change(
            beside(next, [
              for (final id in all)
                if (fromEnd ? id > shown && id < next : id < shown && id > next)
                  id,
            ]),
          );
          walk.keepsOrder = false;
          await walk.watch();
        },
      );
    }
  }

  for (final seed in [
    for (var i = 0; i < _seeds; i++) _from + i,
    if (_from == 0) ..._found,
  ]) {
    testWidgets('changes one after another ($seed)', (tester) async {
      final random = math.Random(seed);
      final walk = _Walk(
        tester,
        AxisDirection.values[random.nextInt(4)],
        cache: _caches[seed % _caches.length],
      );
      var next = 100;
      await walk.start(all, scrolled: random.nextInt(4) * 200);
      for (var i = 0; i < 4; i++) {
        final ids = walk.ids.toList();
        final at = random.nextInt(math.max(1, ids.length));
        final count = 1 + random.nextInt(random.nextBool() ? 6 : 40);
        switch (random.nextInt(3)) {
          case 0:
            ids.removeRange(at, math.min(ids.length, at + count));
          case 1:
            ids.insertAll(at, [for (var i = 0; i < count; i++) next++]);
          case _:
            final end = math.min(ids.length, at + count);
            final block = ids.sublist(at, end);
            ids
              ..removeRange(at, end)
              ..insertAll(random.nextInt(ids.length + 1), block);
        }
        walk.change(ids);
        // Rows that came or moved a moment ago are still on their way over
        // others.
        walk.keepsOrder = false;
        await walk.watch(
          speed: random.nextBool() ? 0 : random.nextInt(4000) - 2000,
          frames: random.nextBool() ? null : 1 + random.nextInt(20),
        );
      }
      await walk.watch();
    });
  }
}

const _seeds = int.fromEnvironment('SEEDS', defaultValue: 12);
const _from = int.fromEnvironment('FROM');

/// The seeds that found a row in the midst of the view before that was fixed.
const _found = [588, 1091];

// How far past the view a list lays its rows out: not at all, by the pixels
// that are the default of Flutter before 3.52, and by the part of the view that
// is the default since then.
const _caches = [0.0, 250.0, 0.8 * _view];

const _view = 400.0;

double _heightOf(int id) => 40 + id % 5 * 6;

typedef _Drawn = ({double start, double end});

class _Walk(
  final WidgetTester tester,
  final AxisDirection direction, {
  final double cache = 250,
  final double Function(int id) heightOf = _heightOf,
}) {
  final ScrollController scroll = ScrollController();
  List<int> ids = [];
  Set<int> _stays = {};
  bool keepsOrder = true;
  late StateSetter _set;

  bool get _vertical => axisDirectionToAxis(direction) == Axis.vertical;

  Future<void> start(List<int> first, {double scrolled = 0}) async {
    addTearDown(scroll.dispose);
    ids = first;
    _stays = first.toSet();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox.square(
            dimension: _view,
            child: StatefulBuilder(
              builder: (context, set) {
                _set = set;
                return CustomScrollView(
                  controller: scroll,
                  scrollDirection: axisDirectionToAxis(direction),
                  reverse: axisDirectionIsReversed(direction),
                  scrollCacheExtent: scrollCache(cache),
                  slivers: [
                    SliverMotionList<int>(
                      ids: ids,
                      itemBuilder: (context, id) => SizedBox(
                        key: ValueKey(id),
                        width: _vertical ? null : heightOf(id),
                        height: _vertical ? heightOf(id) : null,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    if (scrolled > 0) {
      scroll.jumpTo(scrolled);
      await tester.pump(frame);
    }
  }

  void change(
    List<int> to, {
    MotionAnimation animation = const Spring.response(0.4),
  }) {
    final had = ids.toSet();
    _stays = to.toSet().intersection(had);
    keepsOrder = listEquals(
      ids.where(_stays.contains).toList(),
      to.where(_stays.contains).toList(),
    );
    withAnimation(animation, () => _set(() => ids = to));
  }

  /// Pumps [frames], or until the list rests, scrolling at [speed], and holds
  /// every frame to the one before it.
  Future<void> watch({double speed = 0, int? frames}) async {
    var before = _drawn();
    for (var i = 0; i < (frames ?? 400); i++) {
      final offset = scroll.offset;
      if (speed != 0) {
        final end = scroll.position.maxScrollExtent;
        final next = offset + speed / 60;
        if (next > 0 && next < end) scroll.jumpTo(next);
      }
      // Not by what the list then moves the offset, to hold what shows.
      final by = scroll.offset - offset;
      await tester.pump(frame);
      final now = _drawn();
      _hold(before, now, scrolled: by, frame: i);
      before = now;
      if (frames == null && speed == 0 && !tester.binding.hasScheduledFrame) {
        break;
      }
    }
  }

  void _hold(
    Map<int, _Drawn> before,
    Map<int, _Drawn> now, {
    required double scrolled,
    required int frame,
  }) {
    // What a row may move in a frame on the way of a view and more.
    final step =
        0.3 * _view * math.max(1, (_view + cache) / 650) + scrolled.abs();
    final say =
        'frame $frame, $direction\nbefore ${_say(before)}'
        '\nnow    ${_say(now)}';
    bool isInside(double start, double end) =>
        end > step && start < _view - step;
    for (final MapEntry(key: id, value: row) in before.entries) {
      if (!_stays.contains(id) || now.containsKey(id)) continue;
      expect(
        isInside(row.start - scrolled, row.end - scrolled),
        isFalse,
        reason: 'row $id is gone, $say',
      );
    }
    if (keepsOrder) {
      final rows = [
        for (final id in ids)
          if (_stays.contains(id)) ?now[id],
      ];
      for (var i = 1; i < rows.length; i++) {
        expect(
          rows[i].start,
          greaterThan(rows[i - 1].end - 1),
          reason: 'row over row, $say',
        );
      }
    }
    for (final MapEntry(key: id, value: row) in now.entries) {
      if (!_stays.contains(id)) continue;
      if (before[id] case final was?) {
        expect(
          row.start,
          closeTo(was.start - scrolled, step),
          reason: 'row $id jumps, $say',
        );
      } else if (scrolled == 0 || keepsOrder) {
        // Where rows pass each other as the list scrolls, one may come to a
        // place that was bare: the list lays out rows by where they go.
        expect(
          isInside(row.start, row.end),
          isFalse,
          reason: 'row $id is there at once, $say',
        );
      }
    }
  }

  Map<int, _Drawn> _drawn() {
    final rows = <int, _Drawn>{};
    for (final element
        in find
            .byWidgetPredicate(
              (widget) => widget is SizedBox && widget.key is ValueKey<int>,
              skipOffstage: false,
            )
            .evaluate()) {
      final id = (element.widget.key! as ValueKey<int>).value;
      if (!ids.contains(id)) continue;
      final box = element.renderObject! as RenderBox;
      if (!box.attached || !box.hasSize) continue;
      final to = box.getTransformTo(null);
      if (to.isZero()) continue;
      final rect = MatrixUtils.transformRect(to, Offset.zero & box.size);
      final (start, end) = switch (direction) {
        AxisDirection.down => (rect.top, rect.bottom),
        AxisDirection.up => (_view - rect.bottom, _view - rect.top),
        AxisDirection.right => (rect.left, rect.right),
        AxisDirection.left => (_view - rect.right, _view - rect.left),
      };
      if (end <= 0 || start >= _view) continue;
      rows[id] = (start: start, end: end);
    }
    return rows;
  }

  static String _say(Map<int, _Drawn> rows) =>
      (rows.entries.toList()
            ..sort((a, b) => a.value.start.compareTo(b.value.start)))
          .map((row) => '${row.key}@${row.value.start.toStringAsFixed(0)}')
          .join(' ');
}
