import 'dart:developer';

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A row that notes itself, so a test can tell which are still held.
class _Row(final int id, {required final Map<int, WeakReference<_Row>> made})
    extends StatelessWidget {
  this {
    made[id] = WeakReference(this);
  }

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: 50, child: Text('$id'));
}

// Allocates until the garbage collector went over the whole heap three times.
Future<void> _collectGarbage() async {
  final until = reachabilityBarrier + 3;
  var garbage = <Object>[];
  while (reachabilityBarrier < until) {
    await Future<void>.delayed(Duration.zero);
    garbage = [
      for (var i = 0; i < 100; i++) List.filled(30000, garbage.length),
    ];
  }
}

final _ids = [for (var i = 0; i < 2000; i++) i];

final _lists = <String, Widget Function(Widget Function(int id) row)>{
  'SliverList': (row) => SliverList.builder(
    itemCount: _ids.length,
    itemBuilder: (context, i) => row(i),
  ),
  'SliverMotionList': (row) =>
      SliverMotionList<int>(ids: _ids, itemBuilder: (context, id) => row(id)),
  'SliverMotionDragList': (row) => SliverMotionDragList<int>(
    items: _ids,
    onDrop: (_) {},
    itemBuilder: (context, id) => row(id),
  ),
};

void main() {
  for (final MapEntry(key: name, value: list) in _lists.entries) {
    testWidgets('$name lets go of the rows it scrolled past', (tester) async {
      final made = <int, WeakReference<_Row>>{};
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: CustomScrollView(
            controller: controller,
            slivers: [list((id) => _Row(id, made: made))],
          ),
        ),
      );
      for (var i = 0; i < 100; i++) {
        controller.jumpTo(i * 400);
        await tester.pump();
      }
      expect(made.length, greaterThan(700));
      await tester.runAsync(_collectGarbage);
      final held = [
        for (final MapEntry(key: id, value: row) in made.entries)
          if (row.target != null) id,
      ];
      expect(held.length, lessThan(60));
    }, semanticsEnabled: false);
  }
}
