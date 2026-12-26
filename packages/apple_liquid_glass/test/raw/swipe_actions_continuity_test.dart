import 'dart:math' as math;

import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/painted_fills.dart';
import '../support/swipe_rows.dart';

// The row's content and the fill of each action, in the order they are given.
const _body = Color(0xFF101010);
const _fills = {
  'Delete': Color(0xFFFF0000),
  'Flag': Color(0xFFFFFF00),
  'Pin': Color(0xFF0000FF),
  'Read': Color(0xFF00FFFF),
};

const _step = Duration(milliseconds: 4);

/// What a frame shows of the swipe: how far the row is moved, and of each
/// action the part the row does not cover, with how opaque it is.
typedef _Film = ({double moved, Map<String, (Rect, double)> actions});

_Film _film(WidgetTester tester) {
  final row = tester.renderObject<RenderBox>(find.byType(RawGlassSwipeActions));
  final body = paintedFills(row, _body).lastOrNull?.whole;
  final moved = body?.left ?? 0;
  final open = moved < 0
      ? Rect.fromLTRB(
          row.size.width + moved,
          0,
          row.size.width,
          row.size.height,
        )
      : Rect.fromLTRB(0, 0, moved, row.size.height);
  return (
    moved: moved,
    actions: {
      if (moved != 0)
        for (final MapEntry(key: name, value: color) in _fills.entries)
          for (final fill in paintedFills(row, color))
            if (fill.shown.intersect(open) case final shown
                when shown.width > 0 && shown.height > 0)
              name: (shown, fill.opacity),
    },
  );
}

/// The most an edge of an action moves from [a] to [b], or how much of one
/// shows where the other shows none.
double _jump(_Film a, _Film b) {
  var most = 0.0;
  for (final name in _fills.keys) {
    final from = a.actions[name];
    final to = b.actions[name];
    if (from == null || to == null) {
      if (from ?? to case (final shown, final opacity)) {
        most = math.max(
          most,
          math.min(shown.width, shown.height) * opacity,
        );
      }
      continue;
    }
    most = [
      most,
      (from.$1.left - to.$1.left).abs(),
      (from.$1.top - to.$1.top).abs(),
      (from.$1.right - to.$1.right).abs(),
      (from.$1.bottom - to.$1.bottom).abs(),
      (from.$2 - to.$2).abs() * math.min(to.$1.width, to.$1.height),
    ].reduce(math.max);
  }
  return most;
}

void main() {
  for (final (what, full, destructive) in const [
    ('without a full swipe', false, false),
    ('with a full swipe', true, false),
    ('with a full swipe that destroys', true, true),
  ]) {
    testWidgets('however a finger takes, moves and lets go of a row $what, and '
        'code opens and closes it, no action jumps in a frame', (tester) async {
      final controller = GlassSwipeActionsController();
      addTearDown(controller.dispose);
      GlassSwipeAction action(String title) => GlassSwipeAction(
        title: title,
        destructive: destructive,
        onPressed: () {},
      );
      await tester.pumpWidget(
        swipeHost(
          Column(
            children: [
              RawGlassSwipeActions(
                controller: controller,
                trailingFullSwipe: full,
                leadingFullSwipe: full,
                trailing: [action('Delete'), action('Flag')],
                leading: [action('Pin'), action('Read')],
                actionBuilder: (context, details) => SizedBox(
                  width: swipeActionWidth,
                  child: ColoredBox(color: _fills[details.action.title]!),
                ),
                child: const SizedBox(
                  height: 60,
                  width: swipeHostWidth,
                  child: ColoredBox(color: _body),
                ),
              ),
            ],
          ),
        ),
      );

      for (var seed = 0; seed < 40; seed++) {
        final random = math.Random(seed);
        final done = <String>[];
        var film = _film(tester);

        // Nothing moves of itself by more than a spring takes it.
        Future<void> run(int frames) async {
          done.add('$frames frames');
          for (var i = 0; i < frames; i++) {
            await tester.pump(_step);
            final next = _film(tester);
            expect(
              _jump(film, next),
              lessThan(8 + 2 * (next.moved - film.moved).abs()),
              reason: 'seed $seed: $done, frame $i: $film, then $next',
            );
            film = next;
          }
        }

        // What takes no time shows no change but the finger's own.
        Future<void> command(String what, Future<void> Function() act) async {
          done.add(what);
          await act();
          await tester.pump(Duration.zero);
          final next = _film(tester);
          expect(
            _jump(film, next),
            lessThan(0.5 + 2 * (next.moved - film.moved).abs()),
            reason: 'seed $seed: $done: $film, then $next',
          );
          film = next;
        }

        TestGesture? finger;
        var x = 0.0;
        for (var i = 0; i < 12; i++) {
          await run(1 + random.nextInt(30));
          if (finger case final held?) {
            switch (random.nextInt(8)) {
              case 0 || 1:
                await command('up', held.up);
                finger = null;
              case 2:
                await command('cancel', held.cancel);
                finger = null;
              default:
                final to = 20 + 360 * random.nextDouble();
                for (var moves = 1 + random.nextInt(6); moves > 0; moves--) {
                  final dx = (to - x) / moves;
                  x += dx;
                  await command(
                    'by ${dx.toStringAsFixed(1)}',
                    () => held.moveBy(Offset(dx, 0)),
                  );
                  await run(1 + random.nextInt(4));
                }
            }
            continue;
          }
          switch (random.nextInt(6)) {
            case 0:
              await command('open', () async => controller.open());
            case 1:
              await command(
                'open leading',
                () async => controller.open(GlassSwipeSide.leading),
              );
            case 2:
              await command('close', () async => controller.close());
            default:
              x = 20 + 360 * random.nextDouble();
              await command('down at ${x.toStringAsFixed(1)}', () async {
                finger = await tester.startGesture(Offset(x, 30));
              });
          }
        }
        await finger?.cancel();
        controller.close();
        await tester.settleMotion();
      }
    });
  }
}
