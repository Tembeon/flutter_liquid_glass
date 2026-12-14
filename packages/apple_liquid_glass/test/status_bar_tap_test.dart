import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void _phone(WidgetTester tester, {Size size = const Size(402, 874)}) {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
}

Widget _app(Widget Function(BuildContext context) home) => WidgetsApp(
  color: const Color(0xFFFFFFFF),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => GlassTestScope(
    child: child!,
  ),
  home: Builder(builder: home),
);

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

Widget _list(ScrollController controller, String name) => ListView(
  controller: controller,
  children: [
    for (var i = 0; i < 60; i++) SizedBox(height: 50, child: Text('$name $i')),
  ],
);

Widget _scroll(ScrollController controller, String name) =>
    GlassContentScroll(child: _list(controller, name));

Widget _page(ScrollController controller, String name) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(title: Text(name)),
  child: _scroll(controller, name),
);

ScrollController _controller() {
  final controller = ScrollController();
  addTearDown(controller.dispose);
  return controller;
}

Future<void> _tap(WidgetTester tester) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.statusBar.name,
      SystemChannels.statusBar.codec.encodeMethodCall(
        const MethodCall('handleScrollToTop'),
      ),
      (_) {},
    );

// An app's own bar: it reads the scroll the content follows and the
// status bar's taps through the public doors.
class const _OwnBar() extends StatefulWidget {
  @override
  State<_OwnBar> createState() => _OwnBarState();
}

class _OwnBarState() extends State<_OwnBar> {
  ValueListenable<MotionScroll?>? followed;
  Listenable? taps;
  final heard = <double?>[];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    followed = GlassContentScroll.followedOf(context);
    final taps = GlassContentScroll.statusBarTapsOf(context);
    if (identical(taps, this.taps)) return;
    this.taps?.removeListener(_tapped);
    this.taps = taps?..addListener(_tapped);
  }

  void _tapped() => heard.add(followed?.value?.position?.pixels);

  @override
  void dispose() {
    taps?.removeListener(_tapped);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      const SizedBox(height: 50, child: Text('Own bar'));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 150; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  testWidgets('a content scroll alone under a floating tab bar takes the '
      'tap', (tester) async {
    _phone(tester);
    final list = _controller();
    await tester.pumpWidget(
      _app(
        (context) =>
            GlassFloatingTabBar(tabBar: _tabBar(), child: _scroll(list, 'A')),
      ),
    );
    await _settle(tester);
    list.jumpTo(600);
    await tester.pump();
    await _tap(tester);
    await _settle(tester);
    expect(list.offset, 0);
  });

  testWidgets('a page that follows no scroll view takes the tap, and the '
      'page it covers keeps its place', (tester) async {
    _phone(tester);
    final list = _controller();
    late BuildContext page;
    await tester.pumpWidget(
      _app(
        (context) => GlassFloatingTabBar(
          tabBar: _tabBar(),
          child: Navigator(
            onGenerateRoute: (settings) => GlassPageRoute<void>(
              builder: (context) {
                page = context;
                return _page(list, 'A');
              },
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    list.jumpTo(600);
    await tester.pump();
    Navigator.of(page).push(
      GlassPageRoute<void>(
        builder: (context) => const GlassPageScaffold(
          navigationBar: GlassNavigationBar(title: Text('B')),
          child: Center(child: Text('B')),
        ),
      ),
    );
    await _settle(tester);
    await _tap(tester);
    await _settle(tester);
    expect(list.offset, 600);
  });

  testWidgets('of the tabs of an indexed stack the one shown takes the tap', (
    tester,
  ) async {
    _phone(tester);
    final one = _controller();
    final two = _controller();
    var index = 0;
    late StateSetter select;
    await tester.pumpWidget(
      _app(
        (context) => GlassFloatingTabBar(
          tabBar: _tabBar(),
          child: StatefulBuilder(
            builder: (context, setState) {
              select = setState;
              return IndexedStack(
                index: index,
                children: [_scroll(one, 'One'), _scroll(two, 'Two')],
              );
            },
          ),
        ),
      ),
    );
    await _settle(tester);
    one.jumpTo(600);
    select(() => index = 1);
    await _settle(tester);
    two.jumpTo(400);
    await tester.pump();
    await _tap(tester);
    await _settle(tester);
    expect(two.offset, 0);
    expect(one.offset, 600);
  });

  testWidgets('two roots side by side each scroll their own on one tap', (
    tester,
  ) async {
    _phone(tester, size: const Size(1180, 820));
    final left = _controller();
    final right = _controller();
    await tester.pumpWidget(
      _app(
        (context) => Row(
          children: [
            Expanded(
              child: GlassFloatingTabBar(
                tabBar: _tabBar(),
                child: _scroll(left, 'Left'),
              ),
            ),
            Expanded(
              child: GlassFloatingTabBar(
                tabBar: _tabBar(),
                child: _scroll(right, 'Right'),
              ),
            ),
          ],
        ),
      ),
    );
    await _settle(tester);
    left.jumpTo(600);
    right.jumpTo(300);
    await tester.pump();
    await _tap(tester);
    await _settle(tester);
    expect(left.offset, 0);
    expect(right.offset, 0);
  });

  testWidgets('a sheet over a page leaves the page under it in place', (
    tester,
  ) async {
    _phone(tester);
    final under = _controller();
    final sheet = _controller();
    late BuildContext page;
    await tester.pumpWidget(
      _app(
        (context) => GlassFloatingTabBar(
          tabBar: _tabBar(),
          child: Builder(
            builder: (context) {
              page = context;
              return _page(under, 'Under');
            },
          ),
        ),
      ),
    );
    await _settle(tester);
    under.jumpTo(600);
    showGlassSheet<void>(
      page,
      builder: (context) => _page(sheet, 'Sheet'),
    ).ignore();
    await _settle(tester);
    await _tap(tester);
    await _settle(tester);
    expect(under.offset, 600);
  });

  testWidgets("a regular tab's list and detail columns both scroll on one "
      'tap', (tester) async {
    _phone(tester, size: const Size(1180, 820));
    final list = _controller();
    final detail = _controller();
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        (context) => GlassTabScaffold(
          controller: controller,
          layout: GlassTabLayoutPolicy.custom(
            (environment, size) => const GlassTabLayout.sidebar(beside: true),
          ),
          tabs: [
            GlassTab(
              id: 'one',
              icon: const SizedBox.square(dimension: 24),
              label: const Text('One'),
              builder: (context) => _page(list, 'List'),
              detailPlaceholder: (context) => _page(detail, 'Detail'),
            ),
            GlassTab(
              id: 'two',
              icon: const SizedBox.square(dimension: 24),
              label: const Text('Two'),
              builder: (context) => const SizedBox.expand(),
            ),
          ],
        ),
      ),
    );
    await _settle(tester);
    list.jumpTo(600);
    detail.jumpTo(300);
    await tester.pump();
    await _tap(tester);
    await _settle(tester);
    expect(list.offset, moreOrLessEquals(0, epsilon: 0.01));
    expect(detail.offset, moreOrLessEquals(0, epsilon: 0.01));
  });

  testWidgets('a tap sends a scroll view low in its page to its top once', (
    tester,
  ) async {
    _phone(tester);
    var starts = 0;
    await tester.pumpWidget(
      _app(
        (context) => GlassFloatingTabBar(
          tabBar: _tabBar(),
          child: GlassPageScaffold(
            navigationBar: const GlassNavigationBar(title: Text('A')),
            child: Column(
              children: [
                const SizedBox(height: 300),
                Expanded(
                  child: GlassContentScroll(
                    onScrollToTop: () => starts++,
                    child: _list(_controller(), 'A'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    await _tap(tester);
    await tester.pump();
    expect(starts, 1);
  });

  testWidgets("an app's own bar floats where a tab bar stands, follows the "
      'content scroll and fades for a page that hides the tab bar', (
    tester,
  ) async {
    _phone(tester);
    final list = _controller();
    double? bottom;
    late BuildContext page;
    await tester.pumpWidget(
      _app(
        (context) => GlassFloatingTabBar.custom(
          bar: const _OwnBar(),
          height: 50,
          child: Navigator(
            onGenerateRoute: (settings) => GlassPageRoute<void>(
              builder: (context) {
                page = context;
                bottom = MediaQuery.paddingOf(context).bottom;
                return _page(list, 'A');
              },
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    expect(bottom, 21 + 50);
    expect(tester.getRect(find.byType(_OwnBar)).bottom, 874 - 21);
    list.jumpTo(600);
    await tester.pump();
    final bar = tester.state<_OwnBarState>(find.byType(_OwnBar));
    expect(bar.followed?.value?.metrics?.pixels, 600);
    expect(find.byType(_OwnBar).hitTestable(), findsOneWidget);
    Navigator.of(page).push(
      GlassPageRoute<void>(
        builder: (context) => const GlassPageScaffold(
          hidesTabBar: true,
          navigationBar: GlassNavigationBar(title: Text('B')),
          child: Center(child: Text('B')),
        ),
      ),
    );
    await _settle(tester);
    expect(find.byType(_OwnBar).hitTestable(), findsNothing);
  });

  testWidgets('the status bar taps notify once per tap, before the scroll '
      'moves, and not at all with nothing to scroll', (tester) async {
    _phone(tester);
    final list = _controller();
    var shown = true;
    late StateSetter show;
    await tester.pumpWidget(
      _app(
        (context) => GlassFloatingTabBar.custom(
          bar: const _OwnBar(),
          height: 50,
          child: StatefulBuilder(
            builder: (context, setState) {
              show = setState;
              return shown
                  ? GlassPageScaffold(
                      navigationBar: const GlassNavigationBar(
                        title: Text('A'),
                      ),
                      child: GlassContentScroll(
                        onScrollToTop: () => list.jumpTo(0),
                        child: _list(list, 'A'),
                      ),
                    )
                  : const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    await _settle(tester);
    list.jumpTo(600);
    await tester.pump();
    final bar = tester.state<_OwnBarState>(find.byType(_OwnBar));
    await _tap(tester);
    expect(bar.heard, [600]);
    await _settle(tester);
    expect(list.offset, 0);
    expect(bar.heard, [600]);
    show(() => shown = false);
    await _settle(tester);
    await _tap(tester);
    await tester.pump();
    expect(bar.heard, [600]);
  });
}
