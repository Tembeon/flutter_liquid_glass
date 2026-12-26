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
  for (final atEnd in const [false, true]) {
    testWidgets('a list still past its ${atEnd ? 'end' : 'start'} as something '
        'is held at the other goes on from there', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ListView(
            physics: const BouncingScrollPhysics(),
            itemExtent: 60,
            children: List.filled(100, const SizedBox()),
          ),
        ),
      );
      final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
      final position = scrollable.position
        ..jumpTo(atEnd ? scrollable.position.maxScrollExtent + 60 : -60);
      final edge = MotionEdgeScroll(scrollable: scrollable, onScrolled: () {})
        ..carry(Rect.fromLTWH(10, atEnd ? -20 : 580, 100, 40));
      addTearDown(edge.dispose);
      final way = atEnd ? -1 : 1;
      var last = position.pixels;
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        // At most a thousand points a second, and the spring back.
        expect(
          (position.pixels - last) * way,
          inInclusiveRange(0, 20),
          reason: 'frame $i',
        );
        last = position.pixels;
      }
      expect(
        position.pixels,
        inExclusiveRange(position.minScrollExtent, position.maxScrollExtent),
      );
      edge.stop();
      await tester.pumpAndSettle();
    });
  }

  // A page of 600 points with bars over its first and last 100.
  for (final (name, top, rests, scrolls) in const [
    (
      'clear of the bars, has its own ends',
      150.0,
      Rect.fromLTWH(0, 310, 100, 40),
      Rect.fromLTWH(0, 315, 100, 40),
    ),
    (
      'that goes on under a bar ends at the bar',
      400.0,
      Rect.fromLTWH(0, 460, 100, 40),
      Rect.fromLTWH(0, 465, 100, 40),
    ),
  ]) {
    testWidgets('a list lower on a page, $name', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(
              padding: EdgeInsets.symmetric(vertical: 100),
            ),
            child: Stack(
              children: [
                Positioned(
                  top: top,
                  left: 0,
                  right: 0,
                  height: 200,
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    itemExtent: 50,
                    itemBuilder: (_, index) => Text('$index'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      final scroll = MotionEdgeScroll(
        scrollable: tester.state<ScrollableState>(find.byType(Scrollable)),
        onScrolled: () {},
      )..carry(rests);
      addTearDown(scroll.dispose);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(scroll.scrolled, 0);
      scroll.carry(scrolls);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(scroll.scrolled, greaterThan(0));
      scroll.stop();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    });
  }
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
