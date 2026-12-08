import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);

Widget _app(Widget child, {GlassThemeData theme = const GlassThemeData()}) =>
    MediaQuery(
      data: const MediaQueryData(
        size: Size(402, 874),
        devicePixelRatio: 3,
        padding: EdgeInsets.only(top: 62, bottom: 34),
        viewPadding: EdgeInsets.only(top: 62, bottom: 34),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: GlassScope(
          renderer: const FlatGlassRenderer(),
          theme: theme,
          child: child,
        ),
      ),
    );

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(402 * 3, 874 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 180; i++) {
    await tester.pump(_frame);
  }
}

List<Rect> _capsules(WidgetTester tester) => [
  for (final surface in tester.widgetList<GlassSurface>(
    find.byType(GlassSurface),
  ))
    if (surface.frame?.value case final frame?
        when frame.rect != null && frame.rect != Rect.zero && frame.opacity > 0)
      frame.rect!,
];

GlassBarItem _icon(String key) => GlassBarItem(
  icon: SizedBox.square(key: Key(key), dimension: 22),
  semanticLabel: key,
  onPressed: () {},
);

// Two icons share a capsule: its padding at each end, two buttons as wide
// as a lone icon's, and the gap between them.
Size _twoIcons(GlassBarMetrics metrics) => Size(
  2 * metrics.capsulePadding + 2 * metrics.minButtonWidth + metrics.buttonGap,
  metrics.capsuleHeight,
);

void main() {
  setUp(MotionClock.debugReset);

  testWidgets("a navigation bar's capsules and buttons follow the theme's "
      "metrics; without them the window picks iOS 27's", (tester) async {
    await _phone(tester);
    final custom = GlassBarMetrics.navigation.copyWith(
      capsuleHeight: 40,
      buttonHeight: 32,
      buttonGap: 10,
      iconPadding: 4,
    );
    Widget page(GlassThemeData theme) => _app(
      GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: const Text('Title'),
          trailing: [_icon('a'), _icon('b')],
        ),
        child: const SizedBox.expand(),
      ),
      theme: theme,
    );

    await tester.pumpWidget(page(const GlassThemeData()));
    await _settle(tester);
    expect(
      _capsules(tester).single.size,
      _twoIcons(GlassBarMetrics.navigation),
    );

    await tester.pumpWidget(
      page(
        GlassThemeData(styles: [GlassNavigationBarStyle(metrics: custom)]),
      ),
    );
    await _settle(tester);
    expect(_capsules(tester).single.size, _twoIcons(custom));
    expect(_twoIcons(custom), const Size(78, 40));
    final title = tester.getCenter(find.text('Title')).dy;
    final rowTop = tester.getTopLeft(find.byType(GlassNavigationBar)).dy;
    expect(title - rowTop, moreOrLessEquals(20, epsilon: 0.5));
  });

  testWidgets("a toolbar's buttons follow the theme's metrics, and the "
      'toolbar is as tall as their capsules', (tester) async {
    await _phone(tester);
    Widget page(GlassThemeData theme) => _app(
      GlassPageScaffold(
        toolbar: GlassToolbar(items: [_icon('a'), _icon('b')]),
        child: const SizedBox.expand(),
      ),
      theme: theme,
    );
    await tester.pumpWidget(page(const GlassThemeData()));
    await _settle(tester);
    expect(_capsules(tester).single.size, _twoIcons(GlassBarMetrics.toolbar));

    final custom = GlassBarMetrics.toolbar.copyWith(
      buttonHeight: 40,
      capsulePadding: 2,
      buttonGap: 20,
      iconPadding: 10,
    );
    await tester.pumpWidget(
      page(GlassThemeData(styles: [GlassToolbarStyle(metrics: custom)])),
    );
    await _settle(tester);
    expect(_capsules(tester).single.size, _twoIcons(custom));
    expect(
      GlassToolbar.metricsOf(tester.element(find.byType(GlassToolbar))),
      custom,
    );

    late BuildContext tall;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) {
            tall = context;
            return const SizedBox.expand();
          },
        ),
        theme: GlassThemeData(
          styles: [
            GlassToolbarStyle(
              metrics: GlassBarMetrics.toolbar.copyWith(capsuleHeight: 52),
            ),
          ],
        ),
      ),
    );
    await _settle(tester);
    expect(GlassToolbar.heightOf(tall), 52);
  });

  testWidgets("a floating tab bar lays itself and the page out by its own "
      "style's metrics, and its lens rests on their buttons and lifts over "
      "them as iOS's does", (tester) async {
    await _phone(tester);
    final custom = GlassTabBarMetrics.compact.copyWith(
      height: 70,
      bottomInset: 30,
    );
    expect(custom.buttonHeight, 62);
    GlassSelectorDetails? details;
    double? bottom;
    var selected = 0;
    Widget bar(GlassTabBarStyle? style) => _app(
      StatefulBuilder(
        builder: (context, setState) => GlassFloatingTabBar(
          tabBar: GlassTabBar(
            destinations: [
              for (var i = 0; i < 3; i++)
                GlassTabDestination(
                  icon: const SizedBox.square(dimension: 24),
                  label: Text('Tab $i'),
                ),
            ],
            selectedIndex: selected,
            onDestinationSelected: (index) => setState(() => selected = index),
            style: style,
          ),
          child: Builder(
            builder: (context) {
              bottom = MediaQuery.paddingOf(context).bottom;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
      theme: GlassThemeData(
        styles: [
          GlassTabBarStyle(
            builder: (context, given) {
              details = given;
              return given.items();
            },
          ),
        ],
      ),
    );

    Future<double> liftedLens() async {
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Tab 1')),
      );
      for (var i = 0; i < 30; i++) {
        await tester.pump(_frame);
      }
      final height = details!.lens.value.rect!.height;
      await gesture.cancel();
      await _settle(tester);
      return height;
    }

    await tester.pumpWidget(bar(null));
    await _settle(tester);
    expect(bottom, 21 + 62);
    expect(tester.getRect(find.byType(RawGlassSelector)).bottom, 874 - 21);
    final iosLift = await liftedLens();
    expect(iosLift, greaterThan(54));

    selected = 0;
    await tester.pumpWidget(bar(GlassTabBar.styleFrom(metrics: custom)));
    await _settle(tester);
    expect(bottom, 30 + 70);
    final rect = tester.getRect(find.byType(RawGlassSelector));
    expect(rect.height, 70);
    expect(rect.bottom, 874 - 30);
    expect(details!.lens.value.rect!.height, 62);
    expect(
      await liftedLens() - 62,
      moreOrLessEquals(iosLift - 54, epsilon: 1),
      reason: "the lens lifts by iOS's points over its button, at any size",
    );

    await tester.tap(find.text('Tab 2'));
    await _settle(tester);
    expect(selected, 2);
    expect(details!.lens.value.rect!.height, 62);
    expect(details!.lens.value.rect!.right, lessThanOrEqualTo(rect.width));
  });

  test('bar metrics copy, lerp and compare every field by name, and the '
      "item look's numbers default to what iOS 27.2 draws", () {
    const a = GlassBarMetrics.navigation;
    const b = GlassBarMetrics(
      capsuleHeight: 50,
      buttonHeight: 40,
      capsulePadding: 6,
      buttonGap: 20,
      labelPadding: 14,
      iconPadding: 9,
      iconSize: 24,
      groupGap: 14,
      backChevronInset: 14,
      backChevronWidth: 18,
      backChevronGap: 8,
      backTrailingPadding: 19,
      selectedIndicatorOutset: 9,
      selectedIndicatorHeight: 39,
      badgeOffset: Offset(5, 4.5),
      titleItemMinWidth: 95,
    );
    final fields =
        <
          String,
          (
            Object Function(GlassBarMetrics m),
            GlassBarMetrics Function(GlassBarMetrics from),
          )
        >{
          'capsuleHeight': (
            (m) => m.capsuleHeight,
            (f) => a.copyWith(capsuleHeight: f.capsuleHeight),
          ),
          'buttonHeight': (
            (m) => m.buttonHeight,
            (f) => a.copyWith(buttonHeight: f.buttonHeight),
          ),
          'capsulePadding': (
            (m) => m.capsulePadding,
            (f) => a.copyWith(capsulePadding: f.capsulePadding),
          ),
          'buttonGap': (
            (m) => m.buttonGap,
            (f) => a.copyWith(buttonGap: f.buttonGap),
          ),
          'labelPadding': (
            (m) => m.labelPadding,
            (f) => a.copyWith(labelPadding: f.labelPadding),
          ),
          'iconPadding': (
            (m) => m.iconPadding,
            (f) => a.copyWith(iconPadding: f.iconPadding),
          ),
          'iconSize': (
            (m) => m.iconSize,
            (f) => a.copyWith(iconSize: f.iconSize),
          ),
          'groupGap': (
            (m) => m.groupGap,
            (f) => a.copyWith(groupGap: f.groupGap),
          ),
          'backChevronInset': (
            (m) => m.backChevronInset,
            (f) => a.copyWith(backChevronInset: f.backChevronInset),
          ),
          'backChevronWidth': (
            (m) => m.backChevronWidth,
            (f) => a.copyWith(backChevronWidth: f.backChevronWidth),
          ),
          'backChevronGap': (
            (m) => m.backChevronGap,
            (f) => a.copyWith(backChevronGap: f.backChevronGap),
          ),
          'backTrailingPadding': (
            (m) => m.backTrailingPadding,
            (f) => a.copyWith(backTrailingPadding: f.backTrailingPadding),
          ),
          'loneIconHugsGlyph': (
            (m) => m.loneIconHugsGlyph,
            (f) => a.copyWith(loneIconHugsGlyph: f.loneIconHugsGlyph),
          ),
          'selectedIndicatorOutset': (
            (m) => m.selectedIndicatorOutset,
            (f) =>
                a.copyWith(selectedIndicatorOutset: f.selectedIndicatorOutset),
          ),
          'selectedIndicatorHeight': (
            (m) => m.selectedIndicatorHeight,
            (f) =>
                a.copyWith(selectedIndicatorHeight: f.selectedIndicatorHeight),
          ),
          'badgeOffset': (
            (m) => m.badgeOffset,
            (f) => a.copyWith(badgeOffset: f.badgeOffset),
          ),
          'titleItemMinWidth': (
            (m) => m.titleItemMinWidth,
            (f) => a.copyWith(titleItemMinWidth: f.titleItemMinWidth),
          ),
        };
    expect(fields, hasLength(17));
    final quarter = GlassBarMetrics.lerp(a, b, 0.25)!;
    final threeQuarters = GlassBarMetrics.lerp(a, b, 0.75)!;
    for (final MapEntry(key: name, value: (get, copy)) in fields.entries) {
      expect(get(b), isNot(get(a)), reason: name);
      final one = copy(b);
      for (final MapEntry(key: other, value: (otherGet, _)) in fields.entries) {
        expect(
          otherGet(one),
          other == name ? get(b) : otherGet(a),
          reason: '$name copied, $other read',
        );
      }
      expect(one, isNot(a), reason: name);
      expect(one.hashCode, isNot(a.hashCode), reason: name);
      expect(copy(a), a, reason: name);
      expect(copy(a).hashCode, a.hashCode, reason: name);
      switch ((get(a), get(b))) {
        case (final double start, final double end):
          expect(
            get(quarter),
            moreOrLessEquals(start + (end - start) / 4),
            reason: name,
          );
        case (final Offset start, final Offset end):
          expect(get(quarter), Offset.lerp(start, end, 0.25), reason: name);
        case (final bool start, final bool end):
          expect(get(quarter), start, reason: name);
          expect(get(threeQuarters), end, reason: name);
        default:
          fail('$name: no lerp rule for ${get(a).runtimeType}');
      }
    }
    expect(a.selectedIndicatorOutset, 7);
    expect(a.selectedIndicatorHeight, 35.33);
    expect(a.badgeOffset, const Offset(2.83, 2.5));
    expect(a.titleItemMinWidth, glassBarTitleMinWidth);
  });

  test('bar metrics lerp, compare and copy by value', () {
    final half = GlassBarMetrics.lerp(
      GlassBarMetrics.navigation,
      GlassBarMetrics.tallNavigation,
      0.5,
    )!;
    expect(half.capsuleHeight, 46);
    expect(half.iconPadding, 8);
    expect(
      GlassBarMetrics.navigation.copyWith(),
      GlassBarMetrics.navigation,
    );
    expect(GlassTabBarMetrics.compact.copyWith(), GlassTabBarMetrics.compact);
    final tabs = GlassTabBarMetrics.lerp(
      GlassTabBarMetrics.compact,
      GlassTabBarMetrics.wide,
      0.25,
    )!;
    expect(tabs.height, 57.5);
    expect(tabs.titlesBeside, isFalse);
    expect(tabs.hostedMaximum, isNull);
    expect(tabs.searchFieldHeight, 47);
    const style = GlassNavigationBarStyle(metrics: GlassBarMetrics.navigation);
    expect(
      style
          .lerp(
            const GlassNavigationBarStyle(
              metrics: GlassBarMetrics.tallNavigation,
            ),
            1,
          )
          .metrics,
      GlassBarMetrics.tallNavigation,
    );
  });
}
