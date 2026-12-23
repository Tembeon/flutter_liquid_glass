import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A list whose rows, settings and gestures change at random, from a seed.
class const _Host({super.key}) extends StatefulWidget {
  @override
  State<_Host> createState() => _HostState();
}

class _HostState() extends State<_Host> {
  final scroll = ScrollController();
  List<int> ids = [for (var i = 0; i < 6; i++) i];
  bool editing = false;
  bool reorders = true;
  bool details = false;
  TextDirection direction = TextDirection.ltr;
  double scale = 1;
  GlassListLayout layout = GlassListLayout.insetGrouped;

  void change(VoidCallback change, {required bool animated}) => animated
      ? withSpring(Spring.smooth, () => setState(change))
      : setState(change);

  void _reorder(int from, int to) {
    RangeError.checkValidIndex(from, ids);
    RangeError.checkValidIndex(to, ids);
    setState(() {
      ids = [...ids]
        ..removeAt(from)
        ..insert(to, ids[from]);
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(scale)),
    child: Directionality(
      textDirection: direction,
      child: GlassListEditing(
        editing: editing,
        child: CustomScrollView(
          controller: scroll,
          slivers: [
            GlassSliverListSection(
              ids: ids,
              itemCount: ids.length,
              layout: layout,
              onReorderItem: reorders ? _reorder : null,
              itemBuilder: (context, i) => GlassListRow(
                key: ValueKey(ids[i]),
                title: Text('Row ${ids[i]}'),
                detail: details ? Text('detail of ${ids[i]}') : null,
                accessories: [
                  GlassListAccessory.delete(onPressed: () {}),
                  const GlassListAccessory.reorder(),
                ],
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 600)),
          ],
        ),
      ),
    ),
  );
}

int _pointer = 100;

void main() {
  for (var seed = 0; seed < 30; seed++) {
    testWidgets('a list at rest shows its rows in order, each once, and a '
        'screen reader reads them there, whatever changed on the way '
        '($seed)', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final semantics = tester.ensureSemantics();
      final random = math.Random(seed);
      final host = GlobalKey<_HostState>();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => GlassTestScope(child: _Host(key: host)),
        ),
      );
      final list = host.currentState!;
      var next = list.ids.length;
      final fingers = <TestGesture>[];

      double? readAt(int id) {
        final nodes = find.semantics
            .byPredicate((node) => node.label.startsWith('Row $id'))
            .evaluate();
        for (final read in nodes) {
          if (!RegExp('^Row $id(\\D|\$)').hasMatch(read.label)) continue;
          var rect = read.rect;
          for (SemanticsNode? at = read; at != null; at = at.parent) {
            if (at.transform case final transform?) {
              rect = MatrixUtils.transformRect(transform, rect);
            }
          }
          return rect.top / tester.view.devicePixelRatio;
        }
        return null;
      }

      Future<void> expectRest() async {
        for (final finger in fingers) {
          await finger.up();
        }
        fingers.clear();
        await tester.settleMotion();
        list.scroll.jumpTo(0);
        await tester.settleMotion();
        expect(tester.binding.hasScheduledFrame, isFalse);
        final shown = [
          for (final element in find.byType(GlassListRow).evaluate())
            (element.widget.key! as ValueKey<int>).value,
        ];
        expect(shown, list.ids.take(shown.length));
        double? bottom;
        for (final id in shown) {
          final rect = tester.getRect(find.byKey(ValueKey(id)));
          if (bottom != null) expect(rect.top, moreOrLessEquals(bottom));
          bottom = rect.bottom;
          if (rect.top > 0 && rect.bottom < 800) {
            expect(readAt(id), moreOrLessEquals(rect.top, epsilon: 0.5));
          }
        }
        if (shown.length < list.ids.length) {
          expect(bottom, greaterThan(800), reason: 'a row is missing');
        }
      }

      for (var step = 0; step < 40; step++) {
        final animated = random.nextInt(5) > 0;
        final ids = list.ids;
        switch (random.nextInt(18)) {
          case 0 || 1:
            final at = random.nextInt(ids.length + 1);
            list.change(
              () => list.ids = [...ids]..insert(at, next++),
              animated: animated,
            );
          case 2 || 3 when ids.isNotEmpty:
            final at = random.nextInt(ids.length);
            list.change(
              () => list.ids = [...ids]..removeAt(at),
              animated: animated,
            );
          case 4:
            list.change(
              () => list.ids = [...ids]..shuffle(random),
              animated: animated,
            );
          case 5 || 6:
            list.change(
              () => list.editing = !list.editing,
              animated: animated,
            );
          case 7:
            list.change(
              () => list.reorders = !list.reorders,
              animated: animated,
            );
          case 8:
            list.change(() {
              list
                ..details = random.nextBool()
                ..scale = const [1.0, 2.0, 3.1][random.nextInt(3)]
                ..direction = TextDirection.values[random.nextInt(2)]
                ..layout = GlassListLayout.values[random.nextInt(3)];
            }, animated: animated);
          case 9:
            list.scroll.jumpTo(random.nextDouble() * 200);
          case 10 || 11 || 12 when fingers.length < 3:
            final grips = [
              for (final grip in find.byType(RawGlassReorderHandle).evaluate())
                (grip.renderObject! as RenderBox).localToGlobal(
                  grip.size!.center(Offset.zero),
                ),
            ].where((at) => at.dy > 0 && at.dy < 800).toList();
            if (grips.isEmpty) break;
            fingers.add(
              await tester.startGesture(
                grips[random.nextInt(grips.length)],
                pointer: _pointer++,
              ),
            );
          case 13 || 14 || 15 when fingers.isNotEmpty:
            await fingers[random.nextInt(fingers.length)].moveBy(
              Offset(0, random.nextDouble() * 240 - 120),
            );
          case 16 when fingers.isNotEmpty:
            final finger = fingers.removeAt(random.nextInt(fingers.length));
            await (random.nextBool() ? finger.up() : finger.cancel());
          case 17:
            await expectRest();
        }
        for (var i = random.nextInt(4); i > 0; i--) {
          await tester.pump(
            Duration(
              milliseconds: const [0, 1, 8, 16, 33, 120][random.nextInt(6)],
            ),
          );
        }
      }
      await expectRest();
      semantics.dispose();
    });
  }
}
