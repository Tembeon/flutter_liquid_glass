import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 8);

void main() {
  test('a zoomed page takes a finger from the first frame of its zoom in, '
      'where it is, and heads for the finger from there', () {
    ZoomPageMotion opening() => ZoomPageMotion()
      ..resize(0, const Size(400, 800))
      ..sourceMoved(
        0,
        const SourceGeometry(rect: Rect.fromLTWH(20, 100, 80, 80)),
      )
      ..open(0);
    final waiting = opening();
    expect(waiting.takesDrag, isFalse, reason: 'it has not begun');
    final motion = opening()
      ..start(0)
      ..advance(0.08);
    expect(motion.takesDrag, isTrue);
    final before = motion.rect;
    motion
      ..dragStart(0.08, const Offset(200, 300))
      ..dragUpdate(0.088, const Offset(200, 315));
    expect((motion.rect.center - before.center).distance, lessThan(20));
    expect((motion.rect.width - before.width).abs(), lessThan(40));
    for (var i = 0; i < 40; i++) {
      motion.dragUpdate(0.1 + i * 0.008, Offset(200, 320.0 + i * 5));
    }
    expect(motion.dragEnd(0.45), isTrue);
    motion
      ..leave(0.45)
      ..advance(4);
    expect(motion.isShown, isFalse);
    expect(motion.isSettled, isTrue);
  });

  for (final direction in TextDirection.values) {
    for (final (name, by, goes) in [
      ('far enough goes back into its source', 300.0, true),
      ('a little way comes to rest open', 40.0, false),
    ]) {
      testWidgets('a page dragged down as it still zooms in, $name, '
          '${direction.name}', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final source = MotionSource();
        late BuildContext page;
        await tester.pumpWidget(
          GlassTestApp(
            textDirection: direction,
            home: Builder(
              builder: (context) {
                page = context;
                return Align(
                  alignment: AlignmentDirectional.topStart,
                  child: GlassZoomSource(
                    source: source,
                    child: const SizedBox(width: 90, height: 90),
                  ),
                );
              },
            ),
          ),
        );
        var done = 0;
        unawaited(
          showGlassFullScreen<void>(
            context: page,
            source: source,
            builder: (context) => const SizedBox.expand(key: ValueKey('page')),
          ).then((_) => done++),
        );
        for (var i = 0; i < 14; i++) {
          await tester.pump(_frame);
        }
        final shown = find.byKey(const ValueKey('page'));
        final finger = await tester.startGesture(const Offset(200, 300));
        for (var i = 0; i < 30; i++) {
          await finger.moveBy(Offset(0, by / 30));
          await tester.pump(_frame);
        }
        await finger.up();
        await tester.settleMotion();
        expect(shown, goes ? findsNothing : findsOneWidget);
        expect(done, goes ? 1 : 0);
        expect(tester.takeException(), isNull);
        if (!goes) {
          expect(tester.getSize(shown), GlassTestWindows.iPhone.size);
          Navigator.of(page).pop();
          await tester.settleMotion();
          expect(shown, findsNothing);
        }
      });
    }
  }
}
