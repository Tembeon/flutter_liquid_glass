import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reads where it stands as it lays out alone, as a text field whose text or
/// edit menu changes does.
class const _Standing(final int turn) extends LeafRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderStanding();

  @override
  void updateRenderObject(BuildContext context, _RenderStanding renderObject) =>
      renderObject.markNeedsLayout();
}

class _RenderStanding() extends RenderBox {
  @override
  void performLayout() {
    size = constraints.biggest;
    localToGlobal(Offset.zero);
  }
}

void main() {
  const transition = ContentTransition.pose(
    insert: MotionPose(offsetFraction: Offset(1, 0), scale: 0.5),
  );
  for (final (name, moving) in <(String, Widget Function(bool, Widget))>[
    (
      'content that comes in',
      (moved, child) => MotionContentTransition(
        transition: transition,
        child: KeyedSubtree(key: ValueKey(moved), child: child),
      ),
    ),
    (
      'an item of a layout',
      (moved, child) => MotionLayout(
        layoutBuilder: (_, children) => Column(children: children),
        children: [
          if (moved) const SizedBox(key: ValueKey('new'), height: 100),
          KeyedSubtree(key: const ValueKey('item'), child: child),
        ],
      ),
    ),
    (
      'a row of a list',
      (moved, child) => CustomScrollView(
        slivers: [
          SliverMotionList(
            ids: [if (moved) 'new', 'row'],
            itemBuilder: (_, _) => Center(child: child),
          ),
        ],
      ),
    ),
  ]) {
    testWidgets('what lays out alone in $name may ask where it stands', (
      tester,
    ) async {
      final turn = ValueNotifier(0);
      addTearDown(turn.dispose);
      Widget app({required bool moved}) => Directionality(
        textDirection: TextDirection.ltr,
        child: moving(
          moved,
          SizedBox.square(
            dimension: 60,
            child: ValueListenableBuilder(
              valueListenable: turn,
              builder: (_, turn, _) => _Standing(turn),
            ),
          ),
        ),
      );
      await tester.pumpWidget(app(moved: false));
      await tester.pumpWidget(app(moved: true));
      for (var i = 0; i < 8; i++) {
        turn.value++;
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull);
      }
      await tester.pump(const Duration(seconds: 2));
    });
  }
}
