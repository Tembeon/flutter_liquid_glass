import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a scroll view given other physics while something is held at '
      'its end tells of its scrolls on', (tester) async {
    final physics = ValueNotifier<ScrollPhysics>(const ClampingScrollPhysics());
    addTearDown(physics.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ValueListenableBuilder(
          valueListenable: physics,
          builder: (context, physics, _) => ListView(
            physics: physics,
            itemExtent: 60,
            children: List.filled(100, const SizedBox()),
          ),
        ),
      ),
    );
    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    const held = Rect.fromLTWH(10, 580, 100, 40);
    // Where the owner has what is held, by what it heard.
    var follows = 0.0;
    late final MotionEdgeScroll edge;
    edge = MotionEdgeScroll(
      scrollable: scrollable,
      onScrolled: () {
        follows = edge.scrolled;
        edge.carry(held);
      },
    );
    Future<void> rest() async {
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    // The finger rests at the end from here on.
    edge.carry(held);
    await rest();
    expect(follows, greaterThan(0));
    physics.value = const BouncingScrollPhysics();
    await rest();
    final before = follows;
    await rest();
    expect(follows, greaterThan(before));
    expect(follows, scrollable.position.pixels);
    edge.dispose();
    await tester.pumpAndSettle();
  });
}
