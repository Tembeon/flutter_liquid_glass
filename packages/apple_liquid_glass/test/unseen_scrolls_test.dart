import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _list([ScrollController? controller]) => ListView.builder(
  controller: controller,
  itemExtent: 60,
  itemCount: 400,
  itemBuilder: (_, i) => Text('Row $i'),
);

void main() {
  late ScrollController scroll;
  late GlassTabController tabs;
  late ValueNotifier<Widget> first;
  bool? tickers;

  setUp(() {
    scroll = ScrollController();
    tabs = GlassTabController();
    first = ValueNotifier(_list(scroll));
    addTearDown(scroll.dispose);
    addTearDown(tabs.dispose);
    addTearDown(first.dispose);
  });

  Future<void> pumpTabs(WidgetTester tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          controller: tabs,
          tabs: [
            GlassTab(
              id: 'first',
              icon: const SizedBox.square(dimension: 20),
              label: const Text('First'),
              builder: (_) => GlassPageScaffold(
                child: Builder(
                  builder: (context) {
                    tickers = TickerMode.valuesOf(context).enabled;
                    return ValueListenableBuilder(
                      valueListenable: first,
                      builder: (_, child, _) => child,
                    );
                  },
                ),
              ),
            ),
            GlassTab(
              id: 'second',
              icon: const SizedBox.square(dimension: 20),
              label: const Text('Second'),
              builder: (_) => const GlassPageScaffold(child: Text('Other')),
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
  }

  // Where the list stands in each of [frames] frames.
  Future<List<double>> places(WidgetTester tester, int frames) async => [
    for (var i = 0; i < frames; i++)
      await tester.pumpMotionFrames(1).then((_) => scroll.offset),
  ];

  testWidgets('a list left in a glide comes back at rest', (tester) async {
    await pumpTabs(tester);
    await tester.fling(find.text('Row 6'), const Offset(0, -300), 3000);
    await tester.pumpMotionFrames(5);
    final left = scroll.offset;
    tabs.selectedTab = 'second';
    await tester.pumpMotionFrames(400);
    expect(scroll.offset, greaterThan(left + 300));
    expect(tickers, isFalse);
    final rest = scroll.offset;
    tabs.selectedTab = 'first';
    expect(await places(tester, 4), everyElement(rest));
    expect(tickers, isTrue);
  });

  testWidgets('a list seen again in its glide goes on with it', (tester) async {
    await pumpTabs(tester);
    await tester.fling(find.text('Row 6'), const Offset(0, -300), 3000);
    await tester.pumpMotionFrames(5);
    final seen = [scroll.offset];
    tabs.selectedTab = 'second';
    seen.addAll(await places(tester, 20));
    tabs.selectedTab = 'first';
    seen.addAll(await places(tester, 20));
    for (var i = 2; i < seen.length; i++) {
      final step = seen[i] - seen[i - 1];
      expect(step, inInclusiveRange(1, seen[i - 1] - seen[i - 2] + 1));
    }
  });

  testWidgets('a scroll an app drives gets there in a tab not shown', (
    tester,
  ) async {
    await pumpTabs(tester);
    scroll.jumpTo(3000);
    await tester.settleMotion();
    var arrived = false;
    scroll
        .animateTo(
          0,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
        )
        .then((_) => arrived = true)
        .ignore();
    await tester.pumpMotionFrames(6);
    tabs.selectedTab = 'second';
    await tester.pumpMotionFrames(80);
    expect(arrived, isTrue);
    expect(tickers, isFalse);
    tabs.selectedTab = 'first';
    expect(await places(tester, 3), everyElement(0));
  });

  testWidgets('a tab left in a glide whose list goes is muted in the end', (
    tester,
  ) async {
    await pumpTabs(tester);
    await tester.fling(find.text('Row 6'), const Offset(0, -300), 3000);
    await tester.pumpMotionFrames(5);
    tabs.selectedTab = 'second';
    await tester.pumpMotionFrames(2);
    expect(tickers, isTrue);
    first.value = const Text('No rows');
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(tickers, isFalse);
  });

  testWidgets('a tab left at rest is muted at once', (tester) async {
    await pumpTabs(tester);
    await tester.fling(find.text('Row 6'), const Offset(0, -300), 3000);
    await tester.settleMotion();
    tabs.selectedTab = 'second';
    await tester.pump();
    expect(tickers, isFalse);
  });

  testWidgets('a pager left on its way comes back on its page', (tester) async {
    first.value = PageView(
      controller: scroll = PageController(),
      children: [for (var i = 0; i < 4; i++) Text('Page $i')],
    );
    addTearDown(scroll.dispose);
    await pumpTabs(tester);
    await tester.fling(find.text('Page 0'), const Offset(-120, 0), 1000);
    await tester.pumpMotionFrames(3);
    tabs.selectedTab = 'second';
    await tester.pumpMotionFrames(200);
    tabs.selectedTab = 'first';
    expect(
      await places(tester, 3),
      everyElement(scroll.position.viewportDimension),
    );
  });

  testWidgets('a list covered in a glide stands at its end', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: GlassPageScaffold(child: _list(scroll)),
      ),
    );
    Future<void> fling() async {
      scroll.jumpTo(0);
      await tester.pumpMotionFrames(1);
      await tester.fling(find.text('Row 6'), const Offset(0, -300), 6000);
      await tester.pumpMotionFrames(5);
    }

    await fling();
    await tester.settleMotion();
    final end = scroll.offset;
    await fling();
    navigator.currentState!
        .push(
          GlassPageRoute<void>(
            builder: (_) => const GlassPageScaffold(child: Text('Above')),
          ),
        )
        .ignore();
    await tester.pumpMotionFrames(120);
    navigator.currentState!.pop();
    final back = await places(tester, 4);
    expect(back, everyElement(back.first));
    // Its speed is read off its last frames.
    expect(back.first, moreOrLessEquals(end, epsilon: 5));
  });
}
