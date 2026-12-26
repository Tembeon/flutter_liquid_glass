// Holds swiped rows to motion: whatever a finger and the app do to them, at any
// moment, nothing they draw jumps.
//
// More walks: --dart-define=SEEDS=400 --dart-define=FROM=1000, those of
// LIST=7,12 alone, and TRACE=240-250 prints what those frames drew.

import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device_time.dart';

const _seeds = int.fromEnvironment('SEEDS', defaultValue: 12);
const _from = int.fromEnvironment('FROM');
const _list = String.fromEnvironment('LIST');
final _trace = [
  for (final frame in const String.fromEnvironment('TRACE').split('-'))
    ?int.tryParse(frame),
];

/// A row 72 points tall whose Delete shows [icon], if any, and a finger on it.
Future<TestGesture> _touchRow(
  WidgetTester tester,
  TextDirection direction,
  Widget? icon,
) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(
    GlassTestApp(
      home: Directionality(
        textDirection: direction,
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: 72,
            child: GlassSwipeActions(
              trailing: [
                GlassSwipeAction(
                  title: 'Delete',
                  icon: icon,
                  destructive: true,
                  onPressed: () {},
                ),
                GlassSwipeAction(title: 'Pin', icon: icon, onPressed: () {}),
              ],
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    ),
  );
  return tester.startGesture(
    Offset(direction == TextDirection.ltr ? 395 : 7, 36),
  );
}

void main() {
  for (final direction in TextDirection.values) {
    for (final (what, icon) in [
      ('an icon over its title', const SizedBox.square(dimension: 20)),
      ('a title', null),
    ]) {
      testWidgets(
        'a full swipe takes $what of a delete to its edge on its way, '
        'and back (${direction.name})',
        (tester) async {
          final finger = await _touchRow(tester, direction, icon);
          await tester.settleMotion();
          final probe = GlassContinuityProbe(tester);
          await probe.pump(3);
          final toward = direction == TextDirection.ltr ? -1.0 : 1.0;
          Future<void> go(double by, int frames) async {
            for (var i = 0; i < frames; i++) {
              await finger.moveBy(Offset(by * toward, 0));
              await tester.pump(glassPumpStep);
              probe.sample(driven: by.abs());
            }
            await probe.pump(30);
          }

          await go(6, 62);
          await go(-6, 30);
          await go(6, 30);
          await finger.up();
          await probe.pump(60);
          expect(probe.takeJumps(), isEmpty);
        },
      );
    }
  }

  for (final seed
      in _list.isNotEmpty
          ? [for (final seed in _list.split(',')) int.parse(seed)]
          : [for (var i = 0; i < _seeds; i++) _from + i]) {
    testWidgets('nothing jumps as rows are swiped ($seed)', (tester) async {
      final found = await _Walk(tester, seed).run();
      if (found.isNotEmpty) {
        fail('${found.length} jumps:\n${found.join('\n')}');
      }
    });
  }
}

/// What a row of the walk holds.
class _Row(final int id, math.Random random) {
  final int trailing = 1 + random.nextInt(3);
  final int leading = random.nextInt(3);
  final bool icons = random.nextBool();
  final bool destroys = random.nextInt(3) > 0;
  final bool trailingFull = random.nextInt(4) > 0;
  final bool leadingFull = random.nextBool();
  final bool tall = random.nextBool();
}

class _Walk(final WidgetTester tester, final int seed) {
  final random = math.Random(seed);
  late final bool rtl = seed.isOdd;
  late final bool reduced = seed % 5 == 4;
  late final rows = ValueNotifier([
    for (var i = 0; i < 6; i++) _Row(i, random),
  ]);
  late final all = rows.value;
  late final probe = GlassContinuityProbe(tester)..cuts = _cuts;
  late final Duration Function() now = pinDeviceTime(tester);
  final List<(int, String)> log = [];
  int changed = -1;

  // Where each row stands, and how far one went at most in each frame.
  Map<Element, double> stands = {};
  final Map<int, double> went = {};

  // "A deleted row stays while the rows below slide over it", "an inserted row
  // comes down from one row up" (`ListRowPlanner`): with none over them they
  // stand there at once.
  //
  // Past its strip the actions stand by where the row does, which may be out of
  // sight: they set off, and stop, as fast as it goes. Their edges go a point
  // or two further, as they grow or shrink about their middles.
  bool _cuts(GlassJump jump) => switch (jump.value) {
    'appears' ||
    'vanishes' => jump.frame < changed && !jump.widget.contains('_ActionStrip'),
    'left' || 'right' =>
      jump.widget.contains('_ActionStrip') &&
          jump.size <= (went[jump.frame] ?? 0) + 2,
    _ => false,
  };

  void _watchRows() {
    final now = {
      for (final row in find.byType(GlassListRow).evaluate())
        row: (row.renderObject! as RenderBox).localToGlobal(Offset.zero).dx,
    };
    went[probe.frame] = now.entries.fold(
      0,
      (most, row) =>
          math.max(most, (row.value - (stands[row.key] ?? row.value)).abs()),
    );
    stands = now;
  }

  void _change(VoidCallback change) {
    changed = probe.frame + 40;
    withSpring(Spring.smooth, change);
  }

  void _delete(int id) => _change(
    () => rows.value = [
      for (final row in rows.value)
        if (row.id != id) row,
    ],
  );

  Widget _swiped(_Row row) {
    final icon = row.icons ? const SizedBox.square(dimension: 20) : null;
    GlassSwipeAction action(String title, {bool destroys = false}) =>
        GlassSwipeAction(
          title: title,
          icon: icon == null
              ? null
              : ColoredBox(color: const Color(0xFFFFFFFF), child: icon),
          destructive: destroys,
          onPressed: () {
            log.add((probe.frame, '$title ${row.id}'));
            if (destroys) _delete(row.id);
          },
        );
    return GlassSwipeActions(
      key: ValueKey(row.id),
      trailingFullSwipe: row.trailingFull,
      leadingFullSwipe: row.leadingFull,
      trailing: [
        for (var i = 0; i < row.trailing; i++)
          action(
            const ['Delete', 'Flag', 'More'][i],
            destroys: i == 0 && row.destroys,
          ),
      ],
      leading: [
        for (var i = 0; i < row.leading; i++) action(const ['Read', 'Pin'][i]),
      ],
      child: GlassListRow(
        title: Text('Row ${row.id}'),
        subtitle: row.tall ? Text('and what is in ${row.id}') : null,
        onPressed: () {},
      ),
    );
  }

  Future<void> _frame([double driven = 0]) async {
    await tester.pump(glassPumpStep);
    probe.sample(driven: driven);
    _watchRows();
    if (_trace case [final from, final to]
        when probe.frame >= from && probe.frame <= to) {
      debugPrint('---- ${probe.frame}\n${probe.drawn.join('\n')}');
    }
  }

  Future<void> _frames(int count) async {
    for (var i = 0; i < count; i++) {
      await _frame();
    }
  }

  // The app takes a row out or puts one back, whatever a finger does.
  void _meanwhile() {
    final here = rows.value;
    if (random.nextBool() && here.length > 2) {
      final id = here[random.nextInt(here.length)].id;
      log.add((probe.frame, 'the app deletes $id'));
      _delete(id);
    } else if (here.length < all.length) {
      log.add((probe.frame, 'the app puts all back'));
      _change(() => rows.value = all);
    }
  }

  Future<void> _swipe() async {
    final here = [
      for (final row in rows.value)
        if (find.byKey(ValueKey(row.id)).evaluate().isNotEmpty) row,
    ];
    final row = here[random.nextInt(here.length)];
    final rect = tester.getRect(find.byKey(ValueKey(row.id)));
    final left = random.nextBool();
    final from = Offset(
      left ? 230 + random.nextDouble() * 160 : 10 + random.nextDouble() * 160,
      rect.center.dy,
    );
    final finger = await tester.createGesture();
    await finger.down(from, timeStamp: now());
    var at = from.dx;
    var speed = 0.0;
    log.add((probe.frame, 'swipes ${row.id} from ${from.dx.round()}'));
    for (var leg = 0; leg < 1 + random.nextInt(3); leg++) {
      final to = 4 + random.nextDouble() * 394;
      final frames = 6 + random.nextInt(34);
      final by = (to - at) / frames;
      log.add((probe.frame, 'to ${to.round()} in $frames'));
      final meanwhile = random.nextInt(6) == 0 ? random.nextInt(frames) : -1;
      for (var i = 0; i < frames; i++) {
        if (i == meanwhile) _meanwhile();
        at += by;
        await finger.moveBy(Offset(by, 0), timeStamp: now());
        await _frame(speed = by.abs());
      }
      if (random.nextInt(3) == 0) await _frames(20);
    }
    await finger.up(timeStamp: now());
    log.add((probe.frame, 'lets go'));
    // "The pan's velocity keeps the speed of its last moves while the finger
    // holds still" (`SwipeActionsMotion`): the row goes on at that speed.
    await _frame(speed);
  }

  Future<void> _tap() async {
    final at = Offset(
      10 + random.nextDouble() * 382,
      120 + 60.0 * random.nextInt(6),
    );
    log.add((probe.frame, 'taps $at'));
    final finger = await tester.createGesture();
    await finger.down(at, timeStamp: now());
    await _frames(1 + random.nextInt(6));
    await finger.up(timeStamp: now());
  }

  Future<List<String>> run() async {
    now();
    GlassTestWindows.iPhone.apply(tester);
    addTearDown(rows.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(402, 874),
            disableAnimations: reduced,
          ),
          child: Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: ListView(
              padding: const EdgeInsets.only(top: 100),
              children: [
                ValueListenableBuilder(
                  valueListenable: rows,
                  builder: (_, rows, _) => GlassListSection(
                    ids: [for (final row in rows) row.id],
                    children: [for (final row in rows) _swiped(row)],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    probe.sample();
    for (var step = 0; step < 12; step++) {
      switch (random.nextInt(8)) {
        case 0:
          _meanwhile();
        case 1:
          await _tap();
        case _:
          await _swipe();
      }
      await _frames(random.nextInt(3) == 0 ? 50 : random.nextInt(14));
    }
    await _frames(60);
    expect(tester.takeException(), isNull);
    return [
      for (final jump in probe.takeJumps())
        [
          '${rtl ? 'rtl ' : ''}${reduced ? 'reduced ' : ''}$jump',
          for (final (at, what) in log)
            if (at <= jump.frame && at > jump.frame - 90)
              '    after $at: $what',
        ].join('\n'),
    ];
  }
}
