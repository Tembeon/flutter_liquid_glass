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
  for (final rate in const [60, 120]) {
    testWidgets('scrolls as far in each frame at $rate Hz as in the last, and '
        'stops with the hand', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.builder(
            itemExtent: 50,
            itemBuilder: (_, index) => Text('$index'),
          ),
        ),
      );
      final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
      // Ten points past the end.
      const held = Rect.fromLTWH(0, 560, 100, 50);
      late final MotionEdgeScroll scroll;
      scroll = MotionEdgeScroll(
        scrollable: scrollable,
        onScrolled: () => scroll.carry(held),
      )..carry(held);
      addTearDown(scroll.dispose);
      await tester.pump();
      final set = <double>[0];
      while (scroll.scrolled < 25) {
        final before = scroll.scrolled;
        await tester.pump(Duration(microseconds: 1000000 ~/ rate));
        set.add(scroll.scrolled - before);
        expect(set.last - set[set.length - 2], inInclusiveRange(0, 1.4));
      }
      for (var frame = 1; frame <= 30; frame++) {
        final before = scroll.scrolled;
        await tester.pump(Duration(microseconds: 1000000 ~/ rate));
        expect(scroll.scrolled - before, closeTo(500 / rate, 0.01));
      }
      scroll.stop();
      final stopped = scroll.scrolled;
      await tester.pump(const Duration(milliseconds: 100));
      expect(scroll.scrolled, stopped);
      await tester.pump(const Duration(milliseconds: 100));
      expect(MotionClock.instance.isIdle, isTrue);
    });
  }

  testWidgets(
    'let go of in the middle of a scroll it asks for no more frames',
    (
      tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.builder(
            itemExtent: 50,
            itemBuilder: (_, index) => Text('$index'),
          ),
        ),
      );
      final scroll = MotionEdgeScroll(
        scrollable: tester.state<ScrollableState>(find.byType(Scrollable)),
        onScrolled: () {},
      )..carry(const Rect.fromLTWH(0, 560, 100, 50));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(scroll.scrolled, greaterThan(0));
      scroll.dispose();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(MotionClock.instance.isIdle, isTrue);
    },
  );
}
