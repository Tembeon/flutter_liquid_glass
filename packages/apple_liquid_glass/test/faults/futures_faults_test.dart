import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

/// How a future of the app ends.
enum _End() {
  late,
  never,
  error,

  /// It fails before it gives a future.
  atOnce,

  /// It completes once the widget that waits for it has gone.
  afterRemoval,
}

/// A future of the app's that ends as [end] says.
Future<T> _future<T>(_End end, T value, List<Completer<void>> gone) {
  switch (end) {
    case _End.late:
      return Future.delayed(const Duration(milliseconds: 500), () => value);
    case _End.never:
      return Completer<T>().future;
    case _End.error:
      return Future.delayed(
        const Duration(milliseconds: 100),
        () => throw const InjectedError('future'),
      );
    case _End.atOnce:
      throw const InjectedError('future');
    case _End.afterRemoval:
      final removed = Completer<void>();
      gone.add(removed);
      return removed.future.then((_) => value);
  }
}

void main() {
  for (final end in _End.values) {
    final fails = end == _End.error || end == _End.atOnce;

    testWidgets('a menu group whose load ends ${end.name} leaves the menu '
        'open to a choice', (tester) async {
      final gone = <Completer<void>>[];
      final outcome = await runTwice(
        tester,
        (app) => GlassMenuAnchor(
          onClose: () => app.add('closed'),
          menuChildren: [
            GlassMenuItem(title: 'First', onPressed: () => app.add('pressed')),
            GlassMenuDeferred(
              () => _future(end, [
                const GlassMenuItem(title: 'Late'),
              ], gone),
              cache: false,
              id: 'late',
            ),
          ],
          builder: (context, controller, _) => GlassButton(
            onPressed: controller.open,
            child: const Text('Open'),
          ),
        ),
        (tester) async {
          await tester.tapAt(tester.getCenter(find.text('Open')));
          await tester.pumpMotionFrames(70);
          await tester.tapAt(tester.getCenter(find.text('First')));
        },
      );
      for (final removed in gone) {
        removed.complete();
      }
      await tester.pump();
      expect(outcome.second, ['pressed', 'closed']);
      expect(outcome.errors, hasLength(fails ? 2 : 0));
      expect(outcome.leftAgain, isNot(contains('a clock that runs')));
    });

    testWidgets('a swipe action whose confirm ends ${end.name} runs only on '
        'a yes, and gives the row back', (tester) async {
      final gone = <Completer<void>>[];
      final outcome = await runTwice(
        tester,
        (app) => GlassSwipeActions(
          trailing: [
            GlassSwipeAction(
              title: 'Flag',
              confirm: () => _future(end, true, gone),
              onPressed: () => app.add('pressed'),
            ),
          ],
          child: GlassListRow(
            title: const Text('Message'),
            onPressed: () => app.add('row'),
          ),
        ),
        (tester) async {
          final finger = await tester.startGesture(const Offset(380, 437));
          for (var i = 0; i < 18; i++) {
            await finger.moveBy(const Offset(-20, 0));
            await tester.pumpMotionFrames(1);
          }
          await finger.up();
          await tester.pumpMotionFrames(60);
          if (end == _End.error) {
            await tester.tapAt(tester.getCenter(find.text('Message')));
          }
        },
      );
      final asked = gone.isNotEmpty;
      for (final removed in gone) {
        removed.complete();
      }
      await tester.pump();
      expect(outcome.errors, hasLength(fails ? 2 : 0));
      expect(outcome.second, switch (end) {
        _End.late => ['pressed'],
        _End.error => ['row'],
        _ => isEmpty,
      });
      expect(asked, end == _End.afterRemoval);
    });

    testWidgets('a refresh that ends ${end.name} spins until it ends', (
      tester,
    ) async {
      final gone = <Completer<void>>[];
      final outcome = await runTwice(
        tester,
        (app) => CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            GlassSliverRefreshControl(
              onRefresh: () {
                app.add('refresh');
                return _future(end, null, gone);
              },
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 300)),
          ],
        ),
        (tester) async {
          final finger = await tester.startGesture(const Offset(201, 150));
          for (var i = 0; i < 32; i++) {
            await finger.moveBy(const Offset(0, 20));
            await tester.pumpMotionFrames(1);
          }
          await finger.up();
        },
      );
      for (final removed in gone) {
        removed.complete();
      }
      await tester.pump();
      expect(outcome.errors, hasLength(fails ? 2 : 0));
      final ends = fails || end == _End.late;
      expect(outcome.second, ends ? ['refresh'] : isEmpty);
      if (ends) {
        expect(outcome.leftAgain, isNot(contains('a clock that runs')));
      }
    });
  }

  testWidgets('a deferred menu group that loads as its menu closes waits for '
      'the next opening', (tester) async {
    final load = Completer<List<GlassMenuEntry>>();
    final outcome = await runTwice(
      tester,
      (app) => GlassMenuAnchor(
        onClose: () => app.add('closed'),
        menuChildren: [
          const GlassMenuItem(title: 'First'),
          GlassMenuDeferred(() => load.future, id: 'late'),
        ],
        builder: (context, controller, _) =>
            GlassButton(onPressed: controller.open, child: const Text('Open')),
      ),
      (tester) async {
        await tester.tapAt(tester.getCenter(find.text('Open')));
        await tester.pumpMotionFrames(70);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        if (load.isCompleted) return;
        load.complete([const GlassMenuItem(title: 'Late')]);
      },
    );
    expect(outcome.errors, isEmpty);
    expect(outcome.second, ['closed']);
  });
}
