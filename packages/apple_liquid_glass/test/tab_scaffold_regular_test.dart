import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/sidebar_glyph.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/tab_bar.dart';

// The tab sidebar passport: an 11 inch iPad Pro on iOS 27.2, its window's
// safe area 32 at the top and 20 at the bottom.
const _iPadPro13Portrait = Size(1032, 1376);
const _iPadPro11Landscape = Size(1210, 834);
const _top = 32.0;
const _bottom = 20.0;

final _padding = <String, EdgeInsets>{};
final _beside = <String, bool>{};
final _layouts = <String, GlassTabLayout?>{};

// The tab sidebar over the content in portrait and beside it from 1024
// wide in landscape, hiding into its button: where the automatic layout
// keeps the bottom bar in portrait, the layout these tests read the
// sidebar over the content in.
final _overInPortrait = GlassTabLayoutPolicy.custom((environment, size) {
  if (environment.formFactor == GlassFormFactor.phone ||
      !environment.isRegularWidth) {
    return const GlassTabLayout.bottom();
  }
  return GlassTabLayout.sidebar(
    beside: size.width >= 1024 && size.width >= size.height,
    list: size.width >= 728
        ? GlassSplitViewMode.beside
        : GlassSplitViewMode.secondaryOnly,
  );
});

class const _Page(final String name, {final bool hidesTabBar = false})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    _padding[name] = MediaQuery.paddingOf(context);
    _beside[name] = GlassSplitView.besideOf(context);
    _layouts[name] = GlassTabScaffold.maybeLayoutOf(context);
    return GlassPageScaffold(
      hidesTabBar: hidesTabBar,
      navigationBar: GlassNavigationBar(title: Text('$name bar')),
      child: ListView(
        children: [
          Center(
            child: GestureDetector(
              onTap: () => GlassTabStack.of(
                context,
              ).push(GlassPage(child: _Page('$name.next', hidesTabBar: true))),
              child: Text('$name page'),
            ),
          ),
        ],
      ),
    );
  }
}

class const _OwnIcon({super.key}) extends StatefulWidget {
  @override
  State<_OwnIcon> createState() => _OwnIconState();
}

class _OwnIconState() extends State<_OwnIcon> {
  @override
  Widget build(BuildContext context) =>
      SizedBox.square(dimension: IconTheme.of(context).size);
}

Future<void> _pump(
  WidgetTester tester,
  GlassTabController controller,
  Size size, {
  TextDirection direction = TextDirection.ltr,
  GlassSearchController? search,
  Widget? searchField,
  Widget? accessory,
  GlassTabBarAction? action,
  bool list = false,
  NotificationListenerCallback<ScrollNotification>? onScroll,
  int more = 0,
  GlassTestWindow? pose,
  GlassTabLayoutPolicy layout = const GlassTabLayoutPolicy.automatic(),
  Widget? sidebarTopBackground,
  Widget? sidebarToggleIcon,
  WidgetBuilder? one,
  GlassThemeData theme = const GlassThemeData(),
  GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),
  Widget Function(Widget child)? wrap,
}) async {
  if (pose != null) {
    pose.apply(tester);
  } else {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    tester.view.padding = const FakeViewPadding(
      top: _top * 2,
      bottom: _bottom * 2,
    );
    addTearDown(tester.view.reset);
  }
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: NotificationListener<ScrollNotification>(
        onNotification: onScroll,
        child: Directionality(
          textDirection: direction,
          child: GlassTestScope(
            theme: theme,
            traits: traits,
            child: (wrap ?? (child) => child)(
              GlassTabScaffold(
                controller: controller,
                layout: layout,
                search: search == null
                    ? null
                    : GlassTabBarSearch(controller: search, field: searchField),
                searchBuilder: search == null
                    ? null
                    : (context) => const _Page('Search'),
                bottomAccessory: accessory,
                action: action,
                sidebarTopBackground: sidebarTopBackground,
                sidebarToggleIcon: sidebarToggleIcon,
                tabs: [
                  GlassTab(
                    id: 'one',
                    icon: const SizedBox.square(dimension: 24),
                    label: const Text('One'),
                    builder: one ?? (context) => const _Page('One'),
                    detailPlaceholderBuilder: list
                        ? (context) => const Text('Nothing open')
                        : null,
                  ),
                  GlassTab(
                    id: 'two',
                    icon: const SizedBox.square(dimension: 24),
                    label: const Text('Two'),
                    builder: (context) => const _Page('Two'),
                  ),
                  for (var i = 0; i < more; i++)
                    GlassTab(
                      id: 'More $i',
                      icon: const SizedBox.square(dimension: 24),
                      label: Text('More $i'),
                      builder: (context) => _Page('More $i'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.settleMotion();
}

Finder _private(String type) =>
    find.byWidgetPredicate((widget) => '${widget.runtimeType}' == type);

Finder get _sidebar => find.byType(GlassTabSidebar);
Finder get _rows => find.byType(GlassTabSidebarRow);

// The buttons read as [label], outermost first: a GlassButton holds a
// RawGlassButton of the same label.
Finder _buttons(String label) => find.byWidgetPredicate(
  (widget) =>
      (widget is RawGlassButton && widget.semanticLabel == label) ||
      (widget is GlassButton && widget.semanticLabel == label),
);

// The glass the sidebar lies on.
Finder get _glass => find.byWidgetPredicate(
  (widget) =>
      widget is GlassSurface &&
      widget.role == GlassRole.bar &&
      widget.frame != null,
);

GlassFrame _glassFrame(WidgetTester tester) =>
    tester.widget<GlassSurface>(_glass).frame!.value;

Rect _glassAt(WidgetTester tester) => _glassFrame(tester).rect!;

// A clock that notes each read made while the sidebar chrome builds.
base class _BuildSpyClock() extends ManualMotionClock {
  final reads = <String>[];

  @override
  double get now {
    final frames = StackTrace.current.toString().split('\n');
    final build = frames.indexWhere(
      (frame) => frame.contains('_RegularChromeState.build'),
    );
    if (build >= 0) reads.add(frames[build - 1]);
    return super.now;
  }
}

void main() {
  testWidgets('a page reads the layout its scaffold chose for the size', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(
      tester,
      controller,
      _iPadPro11Landscape,
      layout: _overInPortrait,
    );
    expect(_layouts['One']?.placement, GlassTabPlacement.sidebar);
    expect(_layouts['One']?.sidebarBeside, isTrue);
    await _pump(
      tester,
      controller,
      _iPadPro13Portrait,
      layout: _overInPortrait,
    );
    expect(_layouts['One']?.placement, GlassTabPlacement.sidebar);
    expect(_layouts['One']?.sidebarBeside, isFalse);
    await _pump(tester, controller, const Size(402, 874));
    expect(_layouts['One']?.placement, GlassTabPlacement.bottom);
  });

  testWidgets('on an iPad in portrait the automatic layout keeps the tab bar '
      'at the bottom, laid out wide, where UIKit puts a bar at the top', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro13Portrait);
    expect(find.byType(GlassFloatingTabBar), findsOneWidget);
    expect(_sidebar, findsNothing);
    expect(scaffoldSidebarButton, findsNothing);
    final bar = tester.getRect(find.byType(RawGlassSelector));
    expect(bar.height, 44);
    expect(bar.bottom, _iPadPro13Portrait.height - 20);
    expect(bar.center.dx, moreOrLessEquals(_iPadPro13Portrait.width / 2));
    expect(_padding['One']!.top, _top);
  });

  testWidgets("the sidebar button takes the theme's tab bar style", (
    tester,
  ) async {
    const red = Color(0xFFFF0000);
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(
      tester,
      controller,
      _iPadPro13Portrait,
      layout: _overInPortrait,
      theme: const GlassThemeData(
        styles: [
          GlassTabBarStyle(foregroundColor: WidgetStatePropertyAll(red)),
        ],
      ),
    );
    expect(
      IconTheme.of(tester.element(find.byType(GlassSidebarGlyph).first)).color,
      red,
    );
  });

  testWidgets("an app's icon stands in the sidebar button, hidden side and "
      'shown, and takes its color on both', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    const red = Color(0xFFFF0000);
    const green = Color(0xFF00FF00);
    final icon = find.byKey(const ValueKey('own'));
    await _pump(
      tester,
      controller,
      _iPadPro13Portrait,
      layout: _overInPortrait,
      sidebarToggleIcon: const _OwnIcon(key: ValueKey('own')),
      theme: const GlassThemeData(
        primaryColor: green,
        styles: [
          GlassTabBarStyle(foregroundColor: WidgetStatePropertyAll(red)),
        ],
      ),
    );
    expect(find.byType(GlassSidebarGlyph), findsNothing);
    final state = tester.state(icon);
    IconThemeData look() => IconTheme.of(tester.element(icon));
    expect(
      tester.getCenter(icon),
      tester.getCenter(scaffoldSidebarButton),
    );
    expect((look().color, look().size), (red, 21));
    await tester.tap(scaffoldSidebarButton);
    await tester.settleMotion();
    expect(controller.showsSidebar, isTrue);
    expect(
      tester.getCenter(icon),
      tester.getCenter(scaffoldSidebarButton),
    );
    expect((look().color, look().size), (green, 21));
    expect(tester.state(icon), same(state));
  });

  testWidgets('the sidebar button shows the sidebar over the content, which '
      'it dims, and a tap on the dimming hides it', (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    var heard = 0;
    controller.addListener(() => heard++);
    await _pump(
      tester,
      controller,
      _iPadPro13Portrait,
      layout: _overInPortrait,
    );
    tester.semantics.tap(find.semantics.byLabel('Show Sidebar').first);
    await tester.settleMotion();
    expect(controller.showsSidebar, isTrue);
    expect(heard, 1);
    expect(
      tester.getRect(scaffoldSidebarButton),
      const Rect.fromLTWH(220, _top, 44, 44),
      reason: 'on the sidebar',
    );
    expect(
      tester.getRect(_sidebar),
      const Rect.fromLTWH(0, 0, 280, 1376),
    );
    expect(
      tester.getRect(_rows.first),
      const Rect.fromLTWH(20, _top + 63, 244, 44),
    );
    expect(tester.getRect(_rows.at(1)).top, _top + 63 + 44);
    expect(
      _padding['One']!.top,
      _top,
      reason: 'a sidebar over the content leaves its safe area alone',
    );
    await tester.tapAt(const Offset(700, 700));
    await tester.settleMotion();
    expect(controller.showsSidebar, isFalse);
    expect(_sidebar, findsNothing);
    expect(_glass, findsNothing);
    expect(scaffoldSidebarButton, findsOneWidget);
    semantics.dispose();
  });

  testWidgets("the sidebar's slide keeps its spring to itself: a MotionLayout "
      "changed with the sidebar moves on the app's", (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    final ids = ValueNotifier(['a', 'b']);
    addTearDown(ids.dispose);
    await _pump(
      tester,
      controller,
      _iPadPro13Portrait,
      layout: _overInPortrait,
      one: (context) => ValueListenableBuilder(
        valueListenable: ids,
        builder: (context, ids, _) => Align(
          alignment: Alignment.topLeft,
          child: MotionLayout(
            layoutBuilder: (context, children) => Column(
              mainAxisSize: MainAxisSize.min,
              children: children,
            ),
            children: [
              for (final id in ids)
                SizedBox(key: ValueKey(id), width: 100, height: 40),
            ],
          ),
        ),
      ),
    );
    double top() => tester.getTopLeft(find.byKey(const ValueKey('b'))).dy;
    for (final shown in [true, false]) {
      final from = top();
      withSpring(Spring.smooth, () {
        controller.showsSidebar = shown;
        ids.value = ids.value.reversed.toList();
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 48));
      expect(
        (top() - from).abs(),
        greaterThan(4),
        reason: 'shown: $shown',
      );
      await tester.settleMotion();
    }
  });

  testWidgets("the sidebar's slide takes Reduce Motion from the traits of "
      "its place: an app override, a MotionTraitsOverride or the platform's "
      'report', (tester) async {
    Future<double> leftAfter150ms({
      GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),
      Widget Function(Widget child)? wrap,
    }) async {
      final controller = GlassTabController();
      addTearDown(controller.dispose);
      await _pump(
        tester,
        controller,
        _iPadPro13Portrait,
        layout: _overInPortrait,
        traits: traits,
        wrap: wrap,
      );
      controller.showsSidebar = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final left = _glassAt(tester).left;
      await tester.settleMotion();
      expect(_glassAt(tester).left, 0);
      await tester.pumpWidget(const SizedBox());
      return left;
    }

    expect(await leftAfter150ms(), lessThan(-50));
    expect(
      await leftAfter150ms(
        traits: const GlassTraitsOverrideData(reduceMotion: true),
      ),
      greaterThan(-10),
    );
    expect(
      await leftAfter150ms(
        wrap: (child) => MotionTraitsOverride(reduceMotion: true, child: child),
      ),
      greaterThan(-10),
    );
    // Where GlassPlatformScope writes the platform's report, macOS's Reduce
    // Motion among it (platform_scope_test).
    expect(
      await leftAfter150ms(
        wrap: (child) => MotionPlatformTraits(reduceMotion: true, child: child),
      ),
      greaterThan(-10),
    );
  });

  testWidgets('a row of the sidebar selects its tab, and over the content '
      'leaves the sidebar up', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(
      tester,
      controller,
      _iPadPro13Portrait,
      layout: _overInPortrait,
    );
    controller.showsSidebar = true;
    await tester.settleMotion();
    await tester.tap(find.descendant(of: _sidebar, matching: find.text('Two')));
    await tester.settleMotion();
    expect(controller.selectedTab, 'two');
    expect(find.text('Two page'), findsOneWidget);
    expect(_sidebar, findsOneWidget);
  });

  testWidgets('a sidebar on its way out takes no tap and is not read', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(
      tester,
      controller,
      _iPadPro13Portrait,
      layout: _overInPortrait,
    );
    controller.showsSidebar = true;
    await tester.settleMotion();
    final row = find.descendant(
      of: find.byType(GlassTabSidebar),
      matching: find.text('Two'),
    );
    final at = tester.getCenter(row);
    expect(find.semantics.byLabel('Two'), findsOne);
    controller.showsSidebar = false;
    await tester.pumpMotionFrames(2);
    expect(row, findsOneWidget);
    expect(find.semantics.byLabel('Two'), findsNothing);
    await tester.tapAt(at);
    await tester.settleMotion();
    expect(controller.selectedTab, isNot('two'));
    expect(find.text('Two page'), findsNothing);
    semantics.dispose();
  });

  testWidgets("the band above the sidebar's rows takes every hit its "
      'button leaves, and the app fills it, as a bar does', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    const grip = Key('grip');
    final background = GestureDetector(
      key: grip,
      behavior: HitTestBehavior.opaque,
      onPanStart: (_) {},
      child: const SizedBox.expand(),
    );
    void probe(String name) {
      final band = tester.getRect(find.byKey(grip));
      expect(band.height, greaterThan(_top), reason: name);
      final button = tester.getRect(
        _buttons(
          (controller.showsSidebar ?? true) ? 'Hide Sidebar' : 'Show Sidebar',
        ).first,
      );
      final listener = tester.renderObject(
        find.descendant(of: find.byKey(grip), matching: find.byType(Listener)),
      );
      for (final y in [band.top + 2, band.center.dy, band.bottom - 2]) {
        for (var x = band.left + 8; x < band.right; x += 16) {
          final at = Offset(x, y);
          if (button.contains(at)) continue;
          final hit = tester.hitTestOnBinding(at);
          expect(
            hit.path.map((entry) => entry.target),
            contains(listener),
            reason: '$name at $at',
          );
        }
      }
    }

    await _pump(
      tester,
      controller,
      _iPadPro11Landscape,
      more: 20,
      sidebarTopBackground: background,
    );
    probe('beside');
    await tester.drag(find.text('More 5'), const Offset(0, -300));
    await tester.settleMotion();
    final band = tester.getRect(find.byKey(grip));
    final under = tester.getRect(_rows.at(3));
    expect(under.top, lessThan(band.bottom - 10), reason: 'a row under it');
    await tester.tapAt(Offset(under.center.dx, band.bottom - 5));
    await tester.settleMotion();
    expect(
      controller.selectedTab,
      isNull,
      reason: 'the row under the band is not hit',
    );

    await _pump(
      tester,
      controller,
      _iPadPro11Landscape,
      direction: TextDirection.rtl,
      sidebarTopBackground: background,
    );
    probe('beside, right to left');

    await _pump(
      tester,
      controller,
      _iPadPro13Portrait,
      layout: _overInPortrait,
      sidebarTopBackground: background,
    );
    await tester.tap(scaffoldSidebarButton);
    await tester.settleMotion();
    probe('over the content');
  });

  testWidgets('a sidebar that loses tabs asks no frame of a row gone', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11Landscape, more: 6);
    await _pump(tester, controller, _iPadPro11Landscape);
    expect(tester.takeException(), isNull);
    expect(_rows, findsNWidgets(2));
  });

  testWidgets('from 1100 wide the sidebar stands beside the content, whose '
      'safe area and bars start past it', (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11Landscape);
    expect(
      tester.getRect(scaffoldSidebarButton),
      const Rect.fromLTWH(226, _top, 44, 44),
      reason: 'on the sidebar',
    );
    expect(find.semantics.byLabel('Hide Sidebar'), findsOneWidget);
    expect(tester.getRect(_sidebar), const Rect.fromLTWH(0, 0, 280, 834));
    expect(_padding['One']!.left, 280);
    expect(_padding['One']!.top, _top);
    expect(
      tester.getCenter(find.text('One bar')).dx,
      moreOrLessEquals(280 + (1210 - 280) / 2, epsilon: 1),
      reason: 'the title centers on the content beside the sidebar',
    );

    tester.semantics.tap(find.semantics.byLabel('Hide Sidebar'));
    await tester.settleMotion();
    expect(controller.showsSidebar, isFalse);
    expect(_sidebar, findsNothing);
    expect(scaffoldSidebarButton, findsOneWidget);
    expect(_padding['One']!.left, 0);
    expect(_padding['One']!.top, _top);
    semantics.dispose();
  });

  testWidgets('the search page beside the sidebar starts past it', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    final search = GlassSearchController();
    addTearDown(search.dispose);
    await _pump(tester, controller, _iPadPro11Landscape, search: search);
    search.openView();
    await tester.settleMotion();
    expect(_padding['Search']!.left, 280);
  });

  testWidgets('a change between over and beside forgets what the hand '
      'chose, as UIKit shows the sidebar on a rotation to landscape', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(
      tester,
      controller,
      _iPadPro11Landscape,
      layout: _overInPortrait,
    );
    controller.showsSidebar = false;
    await tester.settleMotion();
    expect(_sidebar, findsNothing);
    await _pump(
      tester,
      controller,
      _iPadPro13Portrait,
      layout: _overInPortrait,
    );
    expect(controller.showsSidebar, isNull);
    expect(_sidebar, findsNothing);
    await _pump(
      tester,
      controller,
      _iPadPro11Landscape,
      layout: _overInPortrait,
    );
    expect(_sidebar, findsOneWidget);
  });

  testWidgets('a phone in landscape, an iPhone Duo open flat and iPad '
      'windows too narrow for a sidebar beside the content keep the bar at '
      'the bottom', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    for (final pose in [
      GlassTestWindows.iPhoneLandscape,
      GlassTestWindows.duoInnerClassic,
      GlassTestWindows.iPadWindowShortRegular,
      GlassTestWindows.iPadWindowCompactWidest,
    ]) {
      await _pump(tester, controller, pose.size, pose: pose);
      expect(find.byType(GlassFloatingTabBar), findsOneWidget, reason: '$pose');
      expect(_sidebar, findsNothing, reason: '$pose');
    }
  });

  testWidgets("a row of the sidebar selects its tab, the search's row opens "
      "the search, and a tab's row closes it", (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    final search = GlassSearchController();
    addTearDown(search.dispose);
    await _pump(tester, controller, _iPadPro11Landscape, search: search);
    await tester.tap(find.descendant(of: _sidebar, matching: find.text('Two')));
    await tester.settleMotion();
    expect(controller.selectedTab, 'two');
    expect(find.text('Two page'), findsOneWidget);
    await tester.tap(
      find.descendant(of: _sidebar, matching: find.text('Search')),
    );
    await tester.settleMotion();
    expect(search.isOpen, isTrue);
    expect(find.text('Search page'), findsOneWidget);
    expect(find.text('Two page'), findsNothing);
    expect(
      find.byType(GlassSearchField),
      findsOneWidget,
      reason: "the search page's bar holds the field",
    );
    await tester.enterText(find.byType(EditableText), 'two');
    await tester.settleMotion();
    expect(search.text, 'two');
    await tester.tap(find.descendant(of: _sidebar, matching: find.text('One')));
    await tester.settleMotion();
    expect(search.isOpen, isFalse);
    expect(controller.selectedTab, 'one');
    expect(find.text('One page'), findsOneWidget);
  });

  testWidgets("the search page's bar holds the app's search field", (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    final search = GlassSearchController();
    addTearDown(search.dispose);
    final node = FocusNode(debugLabel: 'app field');
    addTearDown(node.dispose);
    await _pump(
      tester,
      controller,
      _iPadPro11Landscape,
      search: search,
      searchField: GlassSearchField(
        controller: search,
        focusNode: node,
        placeholder: 'Find plants',
      ),
    );
    await tester.tap(
      find.descendant(of: _sidebar, matching: find.text('Search')),
    );
    await tester.settleMotion();
    expect(find.text('Find plants'), findsOneWidget);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode,
      same(node),
    );
    await tester.enterText(find.byType(EditableText), 'fern');
    expect(search.text, 'fern');
  });

  group("the search page's stacked field", () {
    Finder close() => find.bySemanticsLabel('Close');
    final field = find.byType(GlassSearchField);
    Rect fieldRect(WidgetTester tester) => tester.getRect(field);
    bool focused(WidgetTester tester) => tester
        .widget<EditableText>(find.byType(EditableText))
        .focusNode
        .hasFocus;

    Future<Rect> openPage(
      WidgetTester tester,
      GlassTabController controller,
      GlassSearchController search,
    ) async {
      await _pump(tester, controller, _iPadPro11Landscape, search: search);
      await tester.tap(
        find.descendant(of: _sidebar, matching: find.text('Search')),
      );
      await tester.settleMotion();
      expect(search.isOpen, isTrue);
      expect(find.text('Search page'), findsOneWidget);
      return fieldRect(tester);
    }

    testWidgets('rests as the page opens and presents on a tap', (
      tester,
    ) async {
      final controller = GlassTabController();
      addTearDown(controller.dispose);
      final search = GlassSearchController();
      addTearDown(search.dispose);
      final rest = await openPage(tester, controller, search);
      expect(close().hitTestable(), findsNothing);
      expect(focused(tester), isFalse);
      await tester.tap(field);
      await tester.settleMotion();
      expect(focused(tester), isTrue);
      expect(close().hitTestable(), findsOneWidget);
      expect(fieldRect(tester).top, lessThan(rest.top));
    });

    testWidgets('its close button and Escape end the search and keep the '
        'page', (tester) async {
      final controller = GlassTabController();
      addTearDown(controller.dispose);
      final search = GlassSearchController();
      addTearDown(search.dispose);
      final rest = await openPage(tester, controller, search);
      for (final viaEscape in [false, true]) {
        await tester.tap(field);
        await tester.settleMotion();
        expect(close().hitTestable(), findsOneWidget, reason: '$viaEscape');
        await tester.enterText(find.byType(EditableText), 'two');
        await tester.settleMotion();
        if (viaEscape) {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        } else {
          await tester.tap(close().hitTestable());
        }
        await tester.settleMotion();
        expect(search.isOpen, isTrue, reason: '$viaEscape');
        expect(find.text('Search page'), findsOneWidget, reason: '$viaEscape');
        expect(search.text, isEmpty, reason: '$viaEscape');
        expect(fieldRect(tester), rest, reason: '$viaEscape');
        expect(close().hitTestable(), findsNothing, reason: '$viaEscape');
      }
    });

    testWidgets('left presented for another row, rests when the page opens '
        'again', (tester) async {
      final controller = GlassTabController();
      addTearDown(controller.dispose);
      final search = GlassSearchController();
      addTearDown(search.dispose);
      final rest = await openPage(tester, controller, search);
      await tester.tap(field);
      await tester.settleMotion();
      expect(close().hitTestable(), findsOneWidget);
      await tester.tap(
        find.descendant(of: _sidebar, matching: find.text('One')),
      );
      await tester.settleMotion();
      expect(search.isOpen, isFalse);
      await tester.tap(
        find.descendant(of: _sidebar, matching: find.text('Search')),
      );
      await tester.pump();
      for (var i = 0; i < 60; i++) {
        expect(fieldRect(tester), rest, reason: '$i');
        await tester.pump(glassPumpStep);
      }
      expect(search.isOpen, isTrue);
      expect(close().hitTestable(), findsNothing);
      expect(focused(tester), isFalse);
    });
  });

  testWidgets('the tab chosen is flagged selected in the bar and in the '
      'sidebar', (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = GlassTabController(initialTab: 'two');
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro13Portrait);
    bool selected(String label) =>
        find.semantics
            .byLabel(label)
            .evaluate()
            .single
            .flagsCollection
            .isSelected ==
        Tristate.isTrue;
    expect(find.byType(GlassFloatingTabBar), findsOneWidget);
    expect(selected('Two'), isTrue);
    expect(selected('One'), isFalse);
    await _pump(tester, controller, _iPadPro11Landscape);
    expect(_sidebar, findsOneWidget);
    expect(selected('Two'), isTrue);
    expect(selected('One'), isFalse);
    semantics.dispose();
  });

  testWidgets('the selected row is a gray pill while the list tab shows its '
      'list column, and a tint pill otherwise', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11Landscape, list: true);
    Color? pill(String label) {
      final box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.ancestor(of: find.text(label), matching: _rows),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      return (box.decoration as ShapeDecoration).color;
    }

    expect(pill('One')?.toARGB32(), 0x14747480);
    expect(pill('Two'), isNull);
    await tester.tap(find.descendant(of: _sidebar, matching: find.text('Two')));
    await tester.settleMotion();
    expect(pill('Two')?.toARGB32(), GlassColors.systemBlue.color.toARGB32());
    expect(pill('One'), isNull);
  });

  testWidgets("a page open beside a list tab's list knows it stands "
      'beside it, and not while the list is hidden', (tester) async {
    for (final list in [
      GlassSplitViewMode.beside,
      GlassSplitViewMode.secondaryOnly,
    ]) {
      final controller = GlassTabController();
      addTearDown(controller.dispose);
      await _pump(
        tester,
        controller,
        _iPadPro11Landscape,
        list: true,
        layout: GlassTabLayoutPolicy.custom(
          (environment, size) =>
              GlassTabLayout.sidebar(beside: true, list: list),
        ),
      );
      GlassTabStack.of(
        tester.element(find.text('One page', skipOffstage: false)),
      ).push(const GlassPage(child: _Page('One.next')));
      await tester.settleMotion();
      expect(
        _beside['One.next'],
        list == GlassSplitViewMode.beside,
        reason: '$list',
      );
    }
  });

  testWidgets('right to left, the sidebar stands at the right', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(
      tester,
      controller,
      _iPadPro11Landscape,
      direction: TextDirection.rtl,
    );
    expect(
      tester.getRect(_sidebar),
      const Rect.fromLTWH(1210 - 280, 0, 280, 834),
    );
    expect(
      tester.getRect(_rows.first),
      const Rect.fromLTWH(1210 - 20 - 244, _top + 63, 244, 44),
    );
    expect(_padding['One']!.right, 280);
    expect(_padding['One']!.left, 0);
  });

  testWidgets('the accessory stands 20 above the bottom in the middle of the '
      'content', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(
      tester,
      controller,
      _iPadPro11Landscape,
      accessory: const SizedBox(width: 147, height: 20, child: Text('Now')),
    );
    final accessory = tester.getRect(
      find.ancestor(
        of: find.text('Now'),
        matching: _private('GlassTabSidebarAccessory'),
      ),
    );
    expect(accessory.height, 64);
    expect(accessory.width, 187);
    expect(accessory.bottom, 834 - 20);
    expect(accessory.center.dx, 280 + (1210 - 280) / 2);
    expect(_padding['One']!.bottom, 84);
  });

  testWidgets('an accessory that fills its room stands 20 from the sidebar '
      'and the window', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(
      tester,
      controller,
      _iPadPro11Landscape,
      accessory: const Row(children: [Expanded(child: Text('Now'))]),
    );
    final accessory = tester.getRect(
      find.ancestor(
        of: find.text('Now'),
        matching: _private('GlassTabSidebarAccessory'),
      ),
    );
    expect(accessory.left, 280 + 20);
    expect(accessory.right, 1210 - 20);
  });

  testWidgets('a sidebar over the content leaves the accessory undimmed, in '
      'the middle of what the sidebar leaves of the content', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    var taps = 0;
    // The tab bar minimize passport's 11 inch iPad Pro in portrait.
    await _pump(
      tester,
      controller,
      const Size(834, 1210),
      layout: _overInPortrait,
      accessory: GestureDetector(
        onTap: () => taps++,
        child: const SizedBox(width: 147, height: 20, child: Text('Now')),
      ),
    );
    controller.showsSidebar = true;
    await tester.settleMotion();
    expect(tester.getRect(_sidebar), const Rect.fromLTWH(0, 0, 280, 1210));
    final accessory = tester.getRect(
      find.ancestor(
        of: find.text('Now'),
        matching: _private('GlassTabSidebarAccessory'),
      ),
    );
    expect(accessory.size, const Size(187, 64));
    expect(accessory.top, 1210 - _bottom - 64);
    expect(accessory.center.dx, 280 + (834 - 280) / 2);

    await tester.tap(find.text('Now'));
    await tester.settleMotion();
    expect(taps, 1);
    expect(controller.showsSidebar, isTrue);
  });

  testWidgets('a sidebar on its way out gives up the focus', (tester) async {
    tester.view.physicalSize = _iPadPro11Landscape;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    final header = FocusNode();
    addTearDown(header.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          controller: controller,
          sidebarHeader: GlassButton(
            focusNode: header,
            onPressed: () {},
            child: const Text('Account'),
          ),
          tabs: [
            for (final name in ['One', 'Two'])
              GlassTab(
                id: name,
                icon: const SizedBox.square(dimension: 24),
                label: Text(name),
                builder: (_) => _Page(name),
              ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    header.requestFocus();
    await tester.pump();
    expect(header.hasFocus, isTrue);
    controller.showsSidebar = false;
    await tester.pump();
    await tester.pump(glassPumpStep);
    expect(find.text('Account'), findsOneWidget, reason: 'it still fades');
    expect(header.hasFocus, isFalse);
  });

  testWidgets("the sidebar's button stands 10 from the sidebar's trailing "
      'side beside the content and 16 over it', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    Rect button() => tester.getRect(_buttons('Hide Sidebar').first);
    await _pump(tester, controller, _iPadPro11Landscape);
    expect(button(), const Rect.fromLTWH(226, _top, 44, 44));

    await _pump(
      tester,
      controller,
      _iPadPro13Portrait,
      layout: _overInPortrait,
    );
    controller.showsSidebar = true;
    await tester.settleMotion();
    expect(button(), const Rect.fromLTWH(220, _top, 44, 44));
  });

  testWidgets('the accessory stands clear of a band where the system takes '
      'touches first', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    tester.view.systemGestureInsets = const FakeViewPadding(bottom: 48 * 2);
    tester.view.viewPadding = const FakeViewPadding(bottom: 48 * 2);
    await _pump(
      tester,
      controller,
      _iPadPro11Landscape,
      accessory: const SizedBox(width: 147, height: 20, child: Text('Now')),
    );
    final accessory = tester.getRect(
      find.ancestor(
        of: find.text('Now'),
        matching: _private('GlassTabSidebarAccessory'),
      ),
    );
    expect(accessory.bottom, 834 - 48);
    expect(_padding['One']!.bottom, 48 + 64);
  });

  testWidgets('the action is a row at the end of the sidebar', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    var pressed = 0;
    await _pump(
      tester,
      controller,
      _iPadPro11Landscape,
      action: GlassTabBarAction(
        icon: const SizedBox.square(dimension: 20),
        semanticLabel: 'Compose',
        onPressed: () => pressed++,
      ),
    );
    expect(_buttons('Compose'), findsOneWidget);
    expect(
      find.descendant(of: _sidebar, matching: _buttons('Compose')),
      findsOneWidget,
      reason: 'the action is a row of the sidebar, not a circle',
    );
    final row = find.ancestor(of: find.text('Compose'), matching: _rows);
    expect(tester.getRect(row).top, _top + 63 + 2 * 44);
    await tester.tap(row);
    expect(pressed, 1);
  });

  testWidgets('a scroll of a sidebar of many tabs is not a scroll of the '
      'content', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    final scrolled = <ScrollNotification>[];
    await _pump(
      tester,
      controller,
      _iPadPro11Landscape,
      onScroll: (notification) {
        scrolled.add(notification);
        return false;
      },
      more: 20,
    );
    scrolled.clear();
    await tester.drag(_sidebar, const Offset(0, -200));
    await tester.settleMotion();
    expect(scrolled, isEmpty);
    await tester.drag(find.text('One page'), const Offset(0, 200));
    await tester.settleMotion();
    expect(scrolled, isNotEmpty, reason: 'the content scroll goes up');
  });

  testWidgets('the sidebar chrome retargets no motion while it builds', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    final clock = _BuildSpyClock();
    tester.view.physicalSize = _iPadPro13Portrait * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MotionClockScope(
        clock: clock,
        child: WidgetsApp(
          color: const Color(0xFFFFFFFF),
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
          ),
          home: Directionality(
            textDirection: TextDirection.ltr,
            child: GlassTestScope(
              child: GlassTabScaffold(
                controller: controller,
                layout: _overInPortrait,
                tabs: [
                  for (final name in ['One', 'Two'])
                    GlassTab(
                      id: name,
                      icon: const SizedBox.square(dimension: 24),
                      label: Text(name),
                      builder: (context) => _Page(name),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runMotionClock(clock, const Duration(seconds: 1));
    clock.reads.clear();
    controller.showsSidebar = true;
    await tester.runMotionClock(clock, const Duration(seconds: 1));
    controller.showsSidebar = false;
    await tester.runMotionClock(clock, const Duration(seconds: 1));
    expect(_sidebar, findsNothing);
    expect(clock.reads, isEmpty);
  });

  for (final (beside, direction) in [
    for (final beside in [true, false])
      for (final direction in TextDirection.values) (beside, direction),
  ]) {
    testWidgets('the sidebar slides in whole from the side of the window and '
        'back past it, the content and the button with it, '
        '${beside ? 'beside' : 'over'} the content, ${direction.name}', (
      tester,
    ) async {
      final rtl = direction == TextDirection.rtl;
      final size = beside ? _iPadPro11Landscape : _iPadPro13Portrait;
      final controller = GlassTabController()..showsSidebar = false;
      addTearDown(controller.dispose);
      await _pump(
        tester,
        controller,
        size,
        layout: _overInPortrait,
        direction: direction,
      );
      // Read from the edge the sidebar stands at, whichever it is.
      double from(Rect rect) => rtl ? size.width - rect.right : rect.left;
      Rect button() => tester.getRect(scaffoldSidebarButton);
      double content() => rtl ? _padding['One']!.right : _padding['One']!.left;
      final alone = from(button());

      for (final shown in [true, false]) {
        final way = shown ? 'in' : 'out';
        controller.showsSidebar = shown;
        await tester.pump();
        var last = shown ? -280.0 : 0.0;
        var moved = 0;
        for (var i = 0; i < 60; i++) {
          await tester.pump(glassPumpStep);
          if (_glass.evaluate().isEmpty) break;
          final glass = _glassAt(tester);
          final at = from(glass);
          final reason = '$way, frame $i';
          expect(glass.size, Size(280, size.height), reason: reason);
          expect(glass.top, 0, reason: reason);
          expect(
            at,
            shown ? greaterThanOrEqualTo(last) : lessThanOrEqualTo(last),
            reason: reason,
          );
          if (at != last) moved++;
          last = at;
          expect(
            from(tester.getRect(_rows.first)) - at,
            moreOrLessEquals(20),
            reason: '$reason, the rows on the glass',
          );
          expect(
            content(),
            moreOrLessEquals(beside ? at + 280 : 0),
            reason: "$reason, the content at the sidebar's edge",
          );
          expect(
            from(button()),
            moreOrLessEquals(math.max(alone, at + (beside ? 226 : 220))),
            reason: '$reason, the button',
          );
        }
        expect(moved, greaterThan(15), reason: way);
        await tester.settleMotion();
        expect(_glass, shown ? findsOneWidget : findsNothing);
        expect(_sidebar, shown ? findsOneWidget : findsNothing);
        expect(content(), shown && beside ? 280 : 0);
      }
      expect(from(button()), alone);
    });
  }

  testWidgets('a sidebar turned back on its way keeps its place and its speed, '
      'and so does its button', (tester) async {
    final controller = GlassTabController()..showsSidebar = false;
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11Landscape);
    for (final (shown, frames) in [(true, 8), (false, 5), (true, 3)]) {
      controller.showsSidebar = shown;
      await tester.pumpMotionFrames(frames);
    }
    controller.showsSidebar = false;
    final sides = [_glassAt(tester).left];
    final buttons = [tester.getRect(scaffoldSidebarButton).left];
    expect(sides.single, inExclusiveRange(-280, 0));
    for (var i = 0; i < 4; i++) {
      await tester.pump(glassPumpStep);
      sides.add(_glassAt(tester).left);
      buttons.add(tester.getRect(scaffoldSidebarButton).left);
    }
    for (final places in [sides, buttons]) {
      for (var i = 2; i < places.length; i++) {
        final turn =
            (places[i] - places[i - 1]) - (places[i - 1] - places[i - 2]);
        expect(turn.abs(), lessThan(16), reason: '$places');
      }
    }
    await tester.settleMotion();
    expect(_sidebar, findsNothing);
  });

  testWidgets('the glass of a sidebar that leaves is gone by the time it is '
      "past the window's edge, and whole until its last strip", (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11Landscape);
    expect(_glassFrame(tester).opacity, 1);
    controller.showsSidebar = false;
    await tester.pump();
    var faded = false;
    while (_glass.evaluate().isNotEmpty) {
      final frame = _glassFrame(tester);
      final strip = frame.rect!.right;
      if (strip >= 32) {
        expect(frame.opacity, 1, reason: '$strip');
      } else {
        faded = true;
        expect(frame.opacity, moreOrLessEquals(strip / 32), reason: '$strip');
      }
      await tester.pump(glassPumpStep);
    }
    expect(faded, isTrue);
  });

  testWidgets('a button pressed by the keyboard keeps the focus as the sidebar '
      'goes and comes back', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11Landscape);
    bool onButton() =>
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<GlassButton>() ==
        tester.widget(scaffoldSidebarButton);
    for (var i = 0; i < 9 && !onButton(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(onButton(), isTrue);
    for (final shown in [false, true]) {
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpMotionFrames(4);
      expect(controller.showsSidebar, shown);
      expect(onButton(), isTrue);
      await tester.settleMotion();
      expect(onButton(), isTrue);
    }
  });

  testWidgets("the search page keeps the bottom bar's field alone, and a "
      "change of chrome keeps the page's state", (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    final search = GlassSearchController();
    addTearDown(search.dispose);
    await _pump(tester, controller, const Size(874, 402), search: search);
    search.openView();
    await tester.settleMotion();
    expect(find.text('Search page'), findsOneWidget);
    expect(find.byType(GlassSearchField), findsOneWidget);

    final page = find.ancestor(
      of: find.text('Search page'),
      matching: find.byType(Scrollable),
    );
    final state = tester.state(page.first);
    await _pump(tester, controller, _iPadPro13Portrait, search: search);
    expect(find.byType(GlassSearchField), findsOneWidget);
    expect(tester.state(page.first), same(state));
    await _pump(tester, controller, const Size(402, 874), search: search);
    expect(tester.state(page.first), same(state));
  });
}
