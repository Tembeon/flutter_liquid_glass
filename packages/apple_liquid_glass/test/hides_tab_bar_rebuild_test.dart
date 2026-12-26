import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

GlassTabBar _tabBar() => GlassTabBar(
  destinations: const [
    GlassTabDestination(
      icon: SizedBox.square(dimension: 24),
      label: Text('One'),
    ),
    GlassTabDestination(
      icon: SizedBox.square(dimension: 24),
      label: Text('Two'),
    ),
  ],
  selectedIndex: 0,
  onDestinationSelected: (_) {},
);

// Reads the padding under its page and counts its builds.
class const _Reader(final String name, final Map<String, List<double>> seen)
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    (seen[name] ??= []).add(MediaQuery.paddingOf(context).bottom);
    return Center(child: Text(name));
  }
}

void main() {
  testWidgets('a page that hides the tab bar is laid out without it from '
      'its first frame, and the page under it keeps the bar inset: no '
      'padding reader rebuilds while the bar fades', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final seen = <String, List<double>>{};
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassFloatingTabBar(
          tabBar: _tabBar(),
          child: Navigator(
            key: navigator,
            onGenerateRoute: (settings) => GlassPageRoute<void>(
              builder: (context) => GlassPageScaffold(
                navigationBar: const GlassNavigationBar(title: Text('A')),
                child: _Reader('A', seen),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    seen.clear();
    navigator.currentState!
        .push(
          GlassPageRoute<void>(
            builder: (context) => GlassPageScaffold(
              hidesTabBar: true,
              navigationBar: const GlassNavigationBar(title: Text('B')),
              child: _Reader('B', seen),
            ),
          ),
        )
        .ignore();
    await tester.pumpMotionFrames(60);
    expect(seen['A'] ?? const <double>[], isEmpty);
    expect(seen['B']!.toSet(), {34});
    seen.clear();
    navigator.currentState!.pop();
    await tester.pumpMotionFrames(60);
    expect(seen['A'] ?? const <double>[], isEmpty);
    expect((seen['B'] ?? const <double>[]).toSet(), anyOf(isEmpty, {34}));
  });

  testWidgets('a page that hides the tab bar inside another that hides it '
      'gives back nothing more: its content keeps the home indicator inset, '
      'and a page in a page that keeps the bar gives it back once', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final seen = <String, List<double>>{};
    Widget page({required bool hides, required Widget child}) =>
        GlassPageScaffold(hidesTabBar: hides, child: child);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFFFFFFFF),
        builder: (context, child) => GlassTestScope(
          child: GlassFloatingTabBar(
            tabBar: _tabBar(),
            child: Row(
              children: [
                Expanded(
                  child: page(
                    hides: true,
                    child: page(hides: true, child: _Reader('both', seen)),
                  ),
                ),
                Expanded(
                  child: page(
                    hides: false,
                    child: page(hides: true, child: _Reader('inner', seen)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    expect(seen['both']!.last, 34);
    expect(seen['inner']!.last, 34);
  });

  testWidgets('a page that hides the tab bar brings it back while a '
      'TickerMode says that its tab is out of sight', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final shown = ValueNotifier(0);
    addTearDown(shown.dispose);
    final app = GlassTestApp(
      navigatorKey: navigator,
      home: ValueListenableBuilder(
        valueListenable: shown,
        builder: (context, tab, _) => GlassFloatingTabBar(
          tabBar: _tabBar(),
          child: IndexedStack(
            index: tab,
            children: [
              for (var i = 0; i < 2; i++)
                TickerMode(
                  enabled: i == tab,
                  child: Navigator(
                    onGenerateRoute: (_) => GlassPageRoute<void>(
                      builder: (_) => GlassPageScaffold(
                        hidesTabBar: i == 1,
                        child: Text('page $i'),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    final bar = find.byType(GlassTabBar).hitTestable();
    await tester.pumpWidget(app);
    await tester.settleMotion();
    expect(bar, findsOneWidget);
    shown.value = 1;
    await tester.pump();
    await tester.settleMotion();
    expect(bar, findsNothing);
    // A page over the bar mutes the page and the bar alike.
    navigator.currentState!
        .push(GlassPageRoute<void>(builder: (_) => const SizedBox.expand()))
        .ignore();
    await tester.settleMotion();
    navigator.currentState!.pop();
    await tester.pump();
    for (var i = 0; i < 40; i++) {
      await tester.pumpMotionFrames(1);
      expect(bar, findsNothing);
    }
    shown.value = 0;
    await tester.pump();
    await tester.settleMotion();
    expect(bar, findsOneWidget);
  });

  testWidgets('the bars of a page stand as they are while the keyboard '
      'rises: no frame of it builds their views', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTestApp(
        home: Navigator(
          key: navigator,
          onGenerateRoute: (settings) => GlassPageRoute<void>(
            builder: (context) => GlassPageScaffold(
              navigationBar: const GlassNavigationBar(title: Text('A')),
              toolbar: GlassToolbar(
                items: [
                  GlassBarItem(
                    icon: const SizedBox.square(dimension: 24),
                    semanticLabel: 'Compose',
                    onPressed: () {},
                  ),
                ],
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    // Past the home indicator, whose padding the bars do read.
    tester.setGlassKeyboardInset(60);
    await tester.pump();
    var views = 0;
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      if (element.widget is GlassBarView) views++;
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    for (var height = 80.0; height <= 300; height += 20) {
      tester.setGlassKeyboardInset(height);
      await tester.pumpMotionFrames(1);
    }
    debugOnRebuildDirtyWidget = null;
    expect(views, 0);
  });
}
