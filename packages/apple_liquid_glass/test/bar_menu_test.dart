import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_tuning.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'menu/menu_stage.dart';
import 'support/bar_items.dart';
import 'support/reduced_menu.dart';

final _barMenuOpens = Duration(
  microseconds:
      ((MenuTuning.standard.tapOpenDelay + MenuTuning.barItemTapLag) * 1e6)
          .round(),
);

Widget _app(
  Widget page, {
  TextScaler textScaler = TextScaler.noScaling,
}) => MediaQuery(
  data: MediaQueryData(
    size: GlassTestWindows.iPhone.size,
    devicePixelRatio: GlassTestWindows.iPhone.devicePixelRatio,
    padding: GlassTestWindows.iPhone.padding,
    textScaler: textScaler,
  ),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassTestScope(
      child: WidgetsApp(
        color: const Color(0xFFFFFFFF),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: page,
      ),
    ),
  ),
);

var _paintsInBar = 0;

class const _Probe() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => _paintsInBar++;

  @override
  bool shouldRepaint(_Probe oldDelegate) => false;
}

class const _Page() extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState() extends State<_Page> {
  var _on = false;
  var _menu = true;

  void dropMenu() => setState(() => _menu = false);

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: const Text('Page'),
      trailing: [
        if (_menu)
          GlassBarItem(
            icon: const SizedBox.square(key: Key('menu'), dimension: 22),
            semanticLabel: 'Look',
            menuChildren: [
              GlassMenuItem(
                title: _on ? 'On' : 'Off',
                keepsMenuOpen: true,
                onPressed: () => setState(() => _on = !_on),
              ),
              const GlassMenuItem(title: 'Other'),
            ],
          ),
        GlassBarItem(
          icon: Builder(
            builder: (context) => SizedBox.square(
              key: const Key('plain'),
              dimension: 22,
              child: _inMenu(context as Element)
                  ? null
                  : const CustomPaint(painter: _Probe()),
            ),
          ),
          onPressed: () {},
        ),
      ],
    ),
    child: const SizedBox.expand(),
  );
}

// The menu's overlay stays below its source in the element tree.
bool _inMenu(Element element) =>
    element.findAncestorWidgetOfExactType<GlassMenuAnchor>() != null;

// The opacity of each capsule body the bars draw, leaving ones included.
List<double> _capsules(WidgetTester tester) => [
  for (final probe in tester.probeGlassContainers(
    find.descendant(
      of: find.byType(GlassBarView),
      matching: find.byType(GlassContainer),
    ),
  ))
    for (final body in [...probe.unions, ...probe.leaving])
      if (body.frame.rect != Rect.zero) body.opacity,
];

void main() {
  Future<void> phone(WidgetTester tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(_app(const _Page()));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('a selected bar item draws a capsule of the tint 7 past its '
      'glyph and 35.33 tall, its glyph white; a badge centers 2.83 past the '
      "glyph's end and 2.5 above its top", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Bar'),
            trailing: [
              GlassBarItem(
                icon: const SizedBox.square(key: Key('heart'), dimension: 27),
                semanticLabel: 'Like',
                isSelected: true,
                onPressed: () {},
              ),
              const GlassBarSpacer(),
              GlassBarItem(
                icon: const SizedBox.square(key: Key('bell'), dimension: 25),
                semanticLabel: 'Alerts',
                badge: const SizedBox.square(key: Key('badge'), dimension: 18),
                onPressed: () {},
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final heart = tester.getRect(find.byKey(const Key('heart')));
    final capsule = tester.getRect(
      find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is ShapeDecoration &&
            (widget.decoration as ShapeDecoration).shape is StadiumBorder,
      ),
    );
    expect(capsule.width, moreOrLessEquals(heart.width + 14, epsilon: 0.01));
    expect(capsule.height, moreOrLessEquals(35.33, epsilon: 0.01));
    expect(capsule.center.dx, moreOrLessEquals(heart.center.dx, epsilon: 0.01));
    final bell = tester.getRect(find.byKey(const Key('bell')));
    final badge = tester.getRect(find.byKey(const Key('badge')));
    expect(badge.center.dx, moreOrLessEquals(bell.right + 2.83, epsilon: 0.01));
    expect(badge.center.dy, moreOrLessEquals(bell.top - 2.5, epsilon: 0.01));
  });

  testWidgets('a tinted bar item draws its glyph in its tint, and a '
      'selected one its capsule', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    const red = Color(0xFFFF3B30);
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Bar'),
            trailing: [
              GlassBarItem(
                icon: const SizedBox.square(key: Key('trash'), dimension: 22),
                semanticLabel: 'Delete',
                tint: red,
                onPressed: () {},
              ),
              const GlassBarSpacer(),
              GlassBarItem(
                icon: const SizedBox.square(key: Key('heart'), dimension: 22),
                semanticLabel: 'Like',
                tint: red,
                isSelected: true,
                onPressed: () {},
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final trash = IconTheme.of(tester.element(find.byKey(const Key('trash'))));
    expect(trash.color?.toARGB32(), red.toARGB32());
    final capsule = tester.widget<DecoratedBox>(
      find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is ShapeDecoration &&
            (widget.decoration as ShapeDecoration).shape is StadiumBorder,
      ),
    );
    expect(
      (capsule.decoration as ShapeDecoration).color?.toARGB32(),
      red.toARGB32(),
    );
  });

  for (final (name, page) in <(String, Widget Function(List<GlassMenuEntry>))>[
    (
      'a navigation bar item',
      (entries) => GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          trailing: [
            GlassBarButton(
              icon: const SizedBox.square(dimension: 22),
              semanticLabel: 'More',
              menuChildren: entries,
            ),
          ],
        ),
        child: const SizedBox.expand(),
      ),
    ),
    (
      'a toolbar item',
      (entries) => GlassPageScaffold(
        toolbar: GlassToolbar(
          items: [
            GlassBarItem(
              icon: const SizedBox.square(dimension: 22),
              semanticLabel: 'More',
              menuChildren: entries,
            ),
          ],
        ),
        child: const SizedBox.expand(),
      ),
    ),
  ]) {
    testWidgets('$name reads its name once, its menu open and closed', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(page([GlassMenuItem(title: 'Copy', onPressed: () {})])),
      );
      await tester.pump();
      List<(String, Tristate)> read() => [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          if (node.getSemanticsData() case final data)
            (data.label, data.flagsCollection.isExpanded),
      ];
      expect(read(), [('More', Tristate.isFalse)]);
      await tester.tapAt(tester.getCenter(find.bySemanticsLabel('More')));
      await tester.settleMotion();
      expect(read(), [
        ('Copy', Tristate.none),
        ('Dismiss menu', Tristate.none),
      ]);
      await tester.tapAt(const Offset(200, 400));
      await tester.settleMotion();
      expect(read(), [('More', Tristate.isFalse)]);
      semantics.dispose();
    });
  }

  testWidgets("a toolbar item's menu opens upward with its first entry "
      'next to the item, or in its order with menuOrder fixed', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Future<double> firstOverSecond(GlassMenuOrder order) async {
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(
            key: ValueKey(order),
            toolbar: GlassToolbar(
              items: [
                GlassBarItem(
                  icon: const SizedBox.square(key: Key('more'), dimension: 22),
                  semanticLabel: 'More',
                  menuOrder: order,
                  menuChildren: const [
                    GlassMenuItem(title: 'First'),
                    GlassMenuItem(title: 'Second'),
                  ],
                ),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.settleMotion();
      await tester.tap(find.byKey(const Key('more')));
      await tester.settleMotion();
      return tester.getCenter(find.text('Second')).dy -
          tester.getCenter(find.text('First')).dy;
    }

    expect(await firstOverSecond(GlassMenuOrder.automatic), lessThan(0));
    expect(await firstOverSecond(GlassMenuOrder.fixed), greaterThan(0));
  });

  testWidgets('a bar item with a menu shares a capsule with its neighbours', (
    tester,
  ) async {
    await phone(tester);
    expect(_capsules(tester), [1]);
    final menu = tester.getCenter(find.byKey(const Key('menu')));
    final plain = tester.getCenter(find.byKey(const Key('plain')));
    expect(plain.dx - menu.dx, lessThan(60));
  });

  testWidgets('the menu takes the whole capsule, glyphs included, until it has '
      'closed', (tester) async {
    await phone(tester);
    final bar = find.byType(GlassBarView);
    final plain = tester.getCenter(find.byKey(const Key('plain')));
    final probe = tester.renderObject<RenderCustomPaint>(
      find.descendant(of: bar, matching: find.byType(CustomPaint)).first,
    );

    await tester.tapAt(tester.getCenter(find.byKey(const Key('menu'))));
    await tester.pump();
    await tester.pump(_barMenuOpens);
    await tester.pump(glassPumpStep);
    final copy = find.byKey(const Key('plain')).evaluate().where(_inMenu);
    expect(copy, hasLength(1));
    final near = (copy.single.renderObject! as RenderBox).localToGlobal(
      const Offset(11, 11),
    );
    expect((near - plain).distance, lessThan(12));

    await tester.settleMotion();
    expect(find.text('Off'), findsOneWidget);
    expect(_capsules(tester), isEmpty);
    _paintsInBar = 0;
    probe.markNeedsPaint();
    await tester.pump();
    expect(_paintsInBar, 0);

    await tester.tapAt(const Offset(40, 700));
    await tester.settleMotion();
    expect(find.text('Off'), findsNothing);
    expect(_capsules(tester), [1]);
    expect(find.byKey(const Key('plain')), findsOneWidget);
    probe.markNeedsPaint();
    await tester.pump();
    expect(_paintsInBar, greaterThan(0));
  });

  testWidgets("under Reduce Motion a bar item's menu fades in on its "
      "capsule's edges while the capsule, glyphs included, fades out where it "
      'stands', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      MotionTraitsOverride(
        reduceMotion: true,
        child: _app(const _Page()),
      ),
    );
    await tester.pump();
    await tester.pump();
    final plain = tester.getCenter(find.byKey(const Key('plain')));
    await tester.tapAt(tester.getCenter(find.byKey(const Key('menu'))));
    await tester.pump();
    await tester.pump(_barMenuOpens);
    Rect? capsule;
    Rect? menu;
    var opacity = 0.0;
    for (var i = 0; i < 40; i++) {
      await tester.pump(glassPumpStep);
      final panels = [
        for (final element in find.byType(GlassSurface).evaluate())
          if (_inMenu(element) &&
              (element.widget as GlassSurface).role == GlassRole.panel)
            (element.widget as GlassSurface).frame!.value,
      ];
      expect(panels, hasLength(2));
      final (source, open) = (panels.first, panels.last);
      capsule ??= source.rect;
      menu ??= open.rect;
      expect(source.rect, capsule);
      expect(open.rect, menu);
      expect(
        source.opacity,
        closeTo(sourceUnderReducedMenu(open.opacity), 2e-3),
      );
      expect(open.opacity, greaterThanOrEqualTo(opacity));
      opacity = open.opacity;
      final copy = find.byKey(const Key('plain')).evaluate().where(_inMenu);
      final at = (copy.single.renderObject! as RenderBox).localToGlobal(
        const Offset(11, 11),
      );
      expect((at - plain).distance, lessThan(0.01));
    }
    expect(menu!.right, closeTo(capsule!.right, 1e-6));
    expect(menu.top, closeTo(capsule.top, 1e-6));
    expect(opacity, closeTo(1, 0.01));
    expect(_capsules(tester), isEmpty);
  });

  testWidgets("the capsule's glyphs ride the growing blob unstretched", (
    tester,
  ) async {
    await phone(tester);
    await tester.tapAt(tester.getCenter(find.byKey(const Key('menu'))));
    await tester.pump();
    await tester.pump(_barMenuOpens);
    await tester.pumpMotionFrames(4);
    final copy = find.byKey(const Key('plain')).evaluate().where(_inMenu);
    final box = copy.single.renderObject! as RenderBox;
    final origin = box.localToGlobal(Offset.zero);
    final across = box.localToGlobal(const Offset(10, 0)) - origin;
    final down = box.localToGlobal(const Offset(0, 10)) - origin;
    expect(across.distance, moreOrLessEquals(down.distance, epsilon: 1e-6));
  });

  testWidgets('the plain neighbour still takes its own tap', (tester) async {
    var taps = 0;
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Page'),
            trailing: [
              const GlassBarItem(
                icon: SizedBox.square(key: Key('menu'), dimension: 22),
                semanticLabel: 'Look',
                menuChildren: [GlassMenuItem(title: 'Other')],
              ),
              GlassBarItem(
                icon: const SizedBox.square(key: Key('plain'), dimension: 22),
                onPressed: () => taps++,
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byKey(const Key('plain'))));
    await tester.settleMotion();
    expect(taps, 1);
    expect(find.text('Other'), findsNothing);
  });

  group('when the item goes while its menu shows', () {
    Future<void> open(WidgetTester tester) async {
      await tester.tapAt(tester.getCenter(find.byKey(const Key('menu'))));
      await tester.pump();
      await tester.pump(_barMenuOpens);
      await tester.settleMotion();
      expect(find.text('Off'), findsOneWidget);
      expect(_capsules(tester), isEmpty);
    }

    testWidgets('as the page drops it, the capsule of its neighbour shows', (
      tester,
    ) async {
      await phone(tester);
      await open(tester);
      tester.state<_PageState>(find.byType(_Page)).dropMenu();
      await tester.settleMotion();
      expect(find.byKey(const Key('menu')), findsNothing);
      expect(find.text('Off'), findsNothing);
      expect(_capsules(tester), [1]);
    });

    testWidgets('as its page is popped, the menu goes with it', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_app(const SizedBox.expand()));
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(
        navigator.push(
          PageRouteBuilder<void>(pageBuilder: (context, _, _) => const _Page()),
        ),
      );
      await tester.settleMotion();
      await open(tester);
      navigator.pop();
      await tester.settleMotion();
      expect(find.byType(_Page), findsNothing);
      expect(find.text('Off'), findsNothing);
    });

    testWidgets('as a row opens a page and drops it, the glass of that page '
        'comes in on its way', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      final menu = ValueNotifier(true);
      addTearDown(menu.dispose);
      void openNext() {
        menu.value = false;
        navigator.currentState!
            .push(
              GlassPageRoute<void>(
                builder: (_) => const GlassPageScaffold(
                  navigationBar: GlassNavigationBar(title: Text('Next')),
                  child: SizedBox.expand(),
                ),
              ),
            )
            .ignore();
      }

      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          home: ValueListenableBuilder(
            valueListenable: menu,
            builder: (context, shows, _) => GlassPageScaffold(
              navigationBar: GlassNavigationBar(
                title: const Text('Page'),
                trailing: [
                  if (shows)
                    GlassBarItem(
                      icon: const SizedBox.square(
                        key: Key('menu'),
                        dimension: 22,
                      ),
                      semanticLabel: 'Look',
                      menuChildren: [
                        GlassMenuItem(title: 'Off', onPressed: openNext),
                      ],
                    ),
                ],
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      await open(tester);
      await tester.tap(find.text('Off'));
      final shown = <double>[];
      for (var frame = 0; frame < 60; frame++) {
        await tester.pump(glassPumpStep);
        shown.add(_capsules(tester).fold(0, math.max));
      }
      expect(shown.last, 1);
      expect(
        shown.where((opacity) => opacity > 0.02 && opacity < 0.98).length,
        greaterThan(4),
        reason: '$shown',
      );
    });
  });

  group('a menu goes with the page of its item, whose place in the bar goes '
      'to', () {
    Widget page(
      String name,
      GlassBarItem? Function(String page) item, {
      required bool toolbar,
    }) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: Text('Page $name'),
        trailing: [if (!toolbar) ?item(name)],
      ),
      toolbar: toolbar ? GlassToolbar(items: [?item(name)]) : null,
      child: const SizedBox.expand(),
    );

    late VoidCallback rename;
    setUp(() => rename = () {});

    List<GlassMenuEntry> rows(String page) => [
      GlassMenuItem(title: 'Rename $page', onPressed: () => rename()),
      if (page == 'two') const GlassMenuItem(title: 'Archive two'),
    ];

    final items = <String, GlassBarItem? Function(String page)>{
      'another item': (page) => GlassBarItem(
        label: Text('Menu $page'),
        menuChildren: rows(page),
      ),
      'the same item': (page) => GlassBarItem(
        label: const Text('Menu'),
        menuChildren: rows(page),
      ),
      'the same item, which has no menu there': (page) => GlassBarItem(
        label: const Text('Menu'),
        onPressed: page == 'two' ? null : () {},
        menuChildren: page == 'two' ? rows(page) : null,
      ),
      'the same item, which says another word there': (page) => GlassBarItem(
        key: const ValueKey('menu'),
        label: Text('Menu $page'),
        menuChildren: rows(page),
      ),
      'an item with no menu': (page) => GlassBarItem(
        label: Text('Menu $page'),
        onPressed: page == 'two' ? null : () {},
        menuChildren: page == 'two' ? rows(page) : null,
      ),
      'no item': (page) => page == 'two'
          ? GlassBarItem(label: Text('Menu $page'), menuChildren: rows(page))
          : null,
    };
    final leaves = <String, void Function(NavigatorState, Widget next)>{
      'popped': (navigator, _) => navigator.pop(),
      'covered': (navigator, next) =>
          navigator.push(GlassPageRoute<void>(builder: (_) => next)).ignore(),
    };

    for (final MapEntry(key: other, value: item) in items.entries) {
      for (final MapEntry(key: how, value: leave) in leaves.entries) {
        for (final (variant, rtl, reduced, toolbar) in [
          ('', false, false, false),
          (', right to left', true, false, false),
          (', under Reduce Motion', false, true, false),
          (', in a toolbar', false, false, true),
        ]) {
          Future<void Function()> stage(WidgetTester tester) async {
            GlassTestWindows.iPhone.apply(tester);
            final navigator = GlobalKey<NavigatorState>();
            await tester.pumpWidget(
              GlassTestApp(
                key: UniqueKey(),
                home: Directionality(
                  textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                  child: MotionTraitsOverride(
                    reduceMotion: reduced,
                    prefersCrossFade: reduced,
                    child: Navigator(
                      key: navigator,
                      onGenerateInitialRoutes: (_, _) => [
                        for (final name in ['one', 'two'])
                          GlassPageRoute<void>(
                            builder: (_) => page(name, item, toolbar: toolbar),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
            await tester.settleMotion();
            final button = find.textContaining('Menu').last;
            await tester.tapAt(tester.getCenter(button));
            return () => leave(
              navigator.currentState!,
              page('three', item, toolbar: toolbar),
            );
          }

          // The menu is off the screen in the first frame of the transition,
          // and its button in the bar.
          Future<void> goesAtOnce(WidgetTester tester, VoidCallback go) async {
            go();
            await tester.pump(glassPumpStep);
            expect(find.textContaining('Rename'), findsNothing);
            expect(
              _capsules(tester).where((opacity) => opacity > 0),
              [1, 1],
              reason: 'its button is in the bar again',
            );
            final probe = GlassContinuityProbe(tester)..sample();
            await probe.pump(80);
            expect(probe.takeJumps(), isEmpty);
            await tester.settleMotion();
            expect(find.textContaining('Rename'), findsNothing);
            expect(_capsules(tester), [
              if (how == 'covered') 1,
              if (other != 'no item') 1,
            ]);
          }

          testWidgets('$other, as the page is $how$variant', (tester) async {
            final go = await stage(tester);
            await tester.settleMotion();
            expect(find.text('Rename two'), findsOneWidget);
            expect(_capsules(tester), [1], reason: 'the back button alone');
            await goesAtOnce(tester, go);
          });

          // The rows of the page that goes, and none of the other's.
          Future<void> goesEvenly(
            WidgetTester tester,
            GlassContinuityProbe probe,
          ) async {
            while (find.text('Rename two').evaluate().isNotEmpty) {
              await probe.pump(1);
              expect(find.text('Rename one'), findsNothing);
              expect(find.text('Rename three'), findsNothing);
              expect(probe.frame, lessThan(150));
            }
            await probe.pump(40);
            expect(probe.takeJumps(), isEmpty);
            await tester.settleMotion();
            expect(find.textContaining('Rename'), findsNothing);
            expect(_capsules(tester), [
              if (how == 'covered') 1,
              if (other != 'no item') 1,
            ]);
          }

          testWidgets('$other, as the page is $how while the menu opens'
              '$variant', (tester) async {
            for (final frames in [6, 10, 14, 20, 30]) {
              final go = await stage(tester);
              await tester.pumpMotionFrames(frames);
              // By then its springs have it in full, though they still move;
              // under Reduce Motion it still fades in.
              if (frames >= 20 && !reduced) {
                await goesAtOnce(tester, go);
                continue;
              }
              final probe = GlassContinuityProbe(tester)..sample();
              go();
              await goesEvenly(tester, probe);
            }
          });

          testWidgets('$other, as a row that is chosen has the page $how'
              '$variant', (tester) async {
            rename = await stage(tester);
            await tester.settleMotion();
            final probe = GlassContinuityProbe(tester)..sample();
            await tester.tap(find.text('Rename two'));
            await goesEvenly(tester, probe);
          });

          testWidgets('$other, as the page is $how while the menu closes'
              '$variant', (tester) async {
            for (final frames in [1, 4, 10, 16, 22, 28]) {
              final go = await stage(tester);
              await tester.settleMotion();
              final probe = GlassContinuityProbe(tester)..sample();
              await tester.tap(find.text('Rename two'));
              await probe.pump(frames);
              go();
              await goesEvenly(tester, probe);
            }
          });

          testWidgets('$other, as the page is $how before the menu opens'
              '$variant', (tester) async {
            final go = await stage(tester);
            await tester.pump(glassPumpStep);
            expect(find.text('Rename two'), findsNothing);
            go();
            for (var frame = 0; frame < 60; frame++) {
              await tester.pump(glassPumpStep);
              expect(find.textContaining('Rename'), findsNothing);
            }
            await tester.settleMotion();
            expect(_capsules(tester), [
              if (how == 'covered') 1,
              if (other != 'no item') 1,
            ]);
          });
        }
      }
    }

    for (final toolbar in [false, true]) {
      for (final MapEntry(key: how, value: leave) in leaves.entries) {
        testWidgets('but into its icon where a tap beside it closes it just '
            'before the page is $how${toolbar ? ', in a toolbar' : ''}', (
          tester,
        ) async {
          GlassTestWindows.iPhone.apply(tester);
          Widget icon(String page) => SizedBox.square(
            dimension: 20,
            child: ColoredBox(
              color: page == 'two'
                  ? const Color(0xFF305070)
                  : const Color(0xFF705030),
            ),
          );
          Widget named(String name) => page(
            name,
            (page) => GlassBarItem(
              icon: icon(page),
              semanticLabel: 'Menu $page',
              menuChildren: rows(page),
            ),
            toolbar: toolbar,
          );
          for (final frames in [0, 1, 2, 3, 6, 12, 20]) {
            final navigator = GlobalKey<NavigatorState>();
            await tester.pumpWidget(
              GlassTestApp(
                key: UniqueKey(),
                home: Navigator(
                  key: navigator,
                  onGenerateInitialRoutes: (_, _) => [
                    for (final name in ['one', 'two'])
                      GlassPageRoute<void>(builder: (_) => named(name)),
                  ],
                ),
              ),
            );
            await tester.settleMotion();
            await tester.tap(find.bySemanticsLabel('Menu two').last);
            await tester.settleMotion();
            expect(find.text('Rename two'), findsOneWidget);
            final probe = GlassContinuityProbe(tester)..sample();
            await tester.tapAt(const Offset(60, 420));
            await probe.pump(frames);
            leave(navigator.currentState!, named('three'));
            await probe.pump(90);
            expect(probe.takeJumps(), isEmpty, reason: 'after $frames');
            expect(find.text('Rename two'), findsNothing);
          }
        });
      }
    }

    for (final (how, act) in <(String, Future<void> Function(WidgetTester))>[
      ('chosen', (tester) => tester.tap(find.text('Rename two'))),
      (
        'run by its keys',
        (tester) => tester.sendKeyEvent(LogicalKeyboardKey.delete),
      ),
    ]) {
      for (final MapEntry(key: way, value: leave) in leaves.entries) {
        testWidgets('but into its button where a row of its own is what has '
            'the page $way, $how', (tester) async {
          GlassTestWindows.iPhone.apply(tester);
          final navigator = GlobalKey<NavigatorState>();
          Widget page(String name) => GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: Text('Page $name'),
              trailing: [
                GlassBarItem(
                  label: Text('Menu $name'),
                  menuChildren: [
                    GlassMenuItem(
                      title: 'Rename $name',
                      shortcut: name == 'two'
                          ? const KeyShortcut(LogicalKeyboardKey.delete)
                          : null,
                      onPressed: () =>
                          leave(navigator.currentState!, page('three')),
                    ),
                  ],
                ),
              ],
            ),
            child: const SizedBox.expand(),
          );
          await tester.pumpWidget(
            GlassTestApp(
              home: Navigator(
                key: navigator,
                onGenerateInitialRoutes: (_, _) => [
                  for (final name in ['one', 'two'])
                    GlassPageRoute<void>(builder: (_) => page(name)),
                ],
              ),
            ),
          );
          await tester.settleMotion();
          await tester.tap(find.text('Menu two').last);
          await tester.settleMotion();
          final row = tester.getCenter(find.text('Rename two'));
          final probe = GlassContinuityProbe(tester)..sample();
          await act(tester);
          await probe.pump(12);
          expect(
            (tester.getCenter(find.text('Rename two')) - row).distance,
            greaterThan(2),
            reason: 'one that fades stands still',
          );
          await probe.pump(100);
          expect(probe.takeJumps(), isEmpty);
          expect(find.text('Rename two'), findsNothing);
        });
      }
    }

    for (final (state, frames) in [('open', 60), ('opening', 14)]) {
      testWidgets('and the item that stands there opens its own as the menu '
          'that was $state goes', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          GlassTestApp(
            home: Navigator(
              key: navigator,
              onGenerateInitialRoutes: (_, _) => [
                for (final name in ['one', 'two'])
                  GlassPageRoute<void>(
                    builder: (_) => page(
                      name,
                      items['the same item']!,
                      toolbar: false,
                    ),
                  ),
              ],
            ),
          ),
        );
        await tester.settleMotion();
        final button = tester.getCenter(find.text('Menu').last);
        await tester.tapAt(button);
        await tester.pumpMotionFrames(frames);
        expect(find.text('Rename two'), findsOneWidget);
        navigator.currentState!.pop();
        await tester.pumpMotionFrames(12);
        await tester.tapAt(button);
        await tester.settleMotion();
        expect(find.text('Rename one'), findsOneWidget);
        expect(find.text('Archive two'), findsNothing);
      });
    }
  });

  group('a button that is gone as its menu has closed into it fades out with '
      'its label', () {
    for (final (how, leave)
        in <(String, void Function(NavigatorState, ValueNotifier<bool>))>[
          ('its page is popped', (navigator, _) => navigator.pop()),
          (
            'its page is covered',
            (navigator, _) => navigator
                .push(
                  GlassPageRoute<void>(
                    builder: (_) => const GlassPageScaffold(
                      navigationBar: GlassNavigationBar(title: Text('Next')),
                      child: SizedBox.expand(),
                    ),
                  ),
                )
                .ignore(),
          ),
          ('its page drops it', (_, shows) => shows.value = false),
        ]) {
      for (final (variant, rtl, reduced, toolbar) in [
        ('', false, false, false),
        (', right to left', true, false, false),
        (', under Reduce Motion', false, true, false),
        (', in a toolbar', false, false, true),
      ]) {
        testWidgets('as $how$variant', (tester) async {
          GlassTestWindows.iPhone.apply(tester);
          final navigator = GlobalKey<NavigatorState>();
          final shows = ValueNotifier(true);
          addTearDown(shows.dispose);
          final item = GlassBarItem(
            label: const Text('Sort'),
            menuChildren: [
              GlassMenuItem(
                title: 'Name',
                onPressed: () => leave(navigator.currentState!, shows),
              ),
            ],
          );
          await tester.pumpWidget(
            GlassTestApp(
              home: Directionality(
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                child: MotionTraitsOverride(
                  reduceMotion: reduced,
                  prefersCrossFade: reduced,
                  child: Navigator(
                    key: navigator,
                    onGenerateInitialRoutes: (_, _) => [
                      GlassPageRoute<void>(
                        builder: (_) => const GlassPageScaffold(
                          navigationBar: GlassNavigationBar(title: Text('One')),
                          child: SizedBox.expand(),
                        ),
                      ),
                      GlassPageRoute<void>(
                        builder: (_) => ValueListenableBuilder(
                          valueListenable: shows,
                          builder: (_, shows, _) => GlassPageScaffold(
                            navigationBar: GlassNavigationBar(
                              title: const Text('Two'),
                              trailing: [if (shows && !toolbar) item],
                            ),
                            toolbar: toolbar
                                ? GlassToolbar(items: [if (shows) item])
                                : null,
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.settleMotion();
          await tester.tap(find.text('Sort'));
          await tester.settleMotion();
          final probe = GlassContinuityProbe(tester)..sample();
          await tester.tap(find.text('Name'));
          await probe.pump(100);
          expect(probe.takeJumps(), isEmpty);
          await tester.settleMotion();
          expect(find.text('Sort').hitTestable(), findsNothing);
        });
      }
    }
  });

  group('while the menu closes', () {
    var plain = 0;
    var below = 0;

    Future<void> closing(WidgetTester tester) async {
      plain = 0;
      below = 0;
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Page'),
              trailing: [
                const GlassBarItem(
                  icon: SizedBox.square(key: Key('menu'), dimension: 22),
                  semanticLabel: 'Look',
                  menuChildren: [GlassMenuItem(title: 'Other')],
                ),
                GlassBarItem(
                  icon: const SizedBox.square(key: Key('plain'), dimension: 22),
                  onPressed: () => plain++,
                ),
              ],
            ),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => below++,
                child: const SizedBox(
                  key: Key('below'),
                  width: 200,
                  height: 60,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.tapAt(tester.getCenter(find.byKey(const Key('menu'))));
      await tester.settleMotion();
      await tester.tapAt(const Offset(40, 500));
      await tester.pumpMotionFrames(20);
      expect(find.text('Other'), findsOneWidget);
    }

    testWidgets('a neighbour in the capsule takes its tap, and the menu goes '
        'on closing', (tester) async {
      await closing(tester);
      final at = tester.getCenter(find.byKey(const Key('plain')).first);
      await tester.tapAt(at);
      await tester.settleMotion();
      expect(plain, 1);
      expect(find.text('Other'), findsNothing);
    });

    testWidgets('what is below the menu takes its tap', (tester) async {
      await closing(tester);
      await tester.tapAt(tester.getCenter(find.byKey(const Key('below'))));
      await tester.settleMotion();
      expect(below, 1);
      expect(find.text('Other'), findsNothing);
    });

    testWidgets('the capsule is back before the springs stop ringing', (
      tester,
    ) async {
      await closing(tester);
      await tester.pumpMotionFrames(25);
      expect(find.text('Other'), findsNothing);
      expect(_capsules(tester), [1]);
    });

    testWidgets('a tap on the item that opened it opens it again', (
      tester,
    ) async {
      await closing(tester);
      await tester.tapAt(tester.getCenter(find.byKey(const Key('menu')).first));
      await tester.settleMotion();
      expect(find.text('Other'), findsOneWidget);
      expect(plain, 0);
    });
  });

  testWidgets('the open menu follows the entries the page declares', (
    tester,
  ) async {
    await phone(tester);
    await tester.tapAt(tester.getCenter(find.byKey(const Key('menu'))));
    await tester.pump();
    await tester.settleMotion();
    await tester.tap(find.text('Off'));
    await tester.settleMotion();
    expect(find.text('On'), findsOneWidget);
    expect(find.text('Off'), findsNothing);
  });

  testWidgets('a navigation bar with no room for its trailing items keeps '
      'those nearest its leading side and an overflow button whose menu '
      'holds the rest, and gives up its title', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final pressed = <int>[];
    Widget page(int count) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: const Text('Title'),
        trailing: [
          for (var i = 0; i < count; i++)
            GlassBarItem(
              icon: SizedBox.square(key: Key('i$i'), dimension: 22),
              semanticLabel: 'Item $i',
              onPressed: () => pressed.add(i),
            ),
        ],
      ),
      child: const SizedBox.expand(),
    );
    await tester.pumpWidget(_app(page(6)));
    await tester.pump();
    await tester.pump();
    expect(find.bySemanticsLabel('More'), findsNothing);
    expect(find.bySemanticsLabel('Item 5'), findsOneWidget);

    await tester.pumpWidget(_app(page(8)));
    await tester.settleMotion();
    for (var i = 0; i < 6; i++) {
      expect(find.bySemanticsLabel('Item $i'), findsOneWidget);
    }
    expect(find.bySemanticsLabel('Item 6'), findsNothing);
    expect(find.bySemanticsLabel('Item 7'), findsNothing);
    final more = tester.getRect(find.bySemanticsLabel('More'));
    expect(
      more.right,
      greaterThan(tester.getRect(find.byKey(const Key('i5'))).right),
    );
    // The 38 point button ends 4 inside the capsule, 16 from the edge.
    expect(more.center.dx, moreOrLessEquals(402 - 16 - 4 - 19, epsilon: 0.5));

    await tester.tap(find.bySemanticsLabel('More'));
    await tester.pump(_barMenuOpens);
    await tester.settleMotion();
    final six = tester.getRect(find.text('Item 6'));
    final seven = tester.getRect(find.text('Item 7'));
    expect(six.top, lessThan(seven.top));
    await tester.tap(find.text('Item 7'));
    await tester.settleMotion();
    expect(pressed, [7]);
  });

  testWidgets("an item that shows its icon takes its label's text as its "
      'title, in its overflow row and for screen readers; an item with a '
      'menu representation shows that row, a custom item too', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final pressed = <String>[];
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Title'),
            trailing: [
              for (var i = 0; i < 6; i++)
                GlassBarItem(
                  icon: const SizedBox.square(dimension: 22),
                  label: Text('Item $i'),
                  onPressed: () => pressed.add('$i'),
                ),
              GlassBarItem(
                icon: const SizedBox.square(dimension: 22),
                label: const Text('Plain'),
                onPressed: () {},
                menuRepresentation: GlassMenuItem(
                  title: 'Represented',
                  onPressed: () => pressed.add('represented'),
                ),
              ),
              GlassBarItem.custom(
                child: const SizedBox.square(dimension: 22),
                menuRepresentation: GlassMenuItem(
                  title: 'Custom',
                  onPressed: () => pressed.add('custom'),
                ),
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.settleMotion();
    expect(find.bySemanticsLabel('Item 0'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('More'));
    await tester.pump(_barMenuOpens);
    await tester.settleMotion();
    expect(find.text('Represented'), findsOneWidget);
    expect(find.text('Plain'), findsNothing);
    expect(find.text('Custom'), findsOneWidget);
    await tester.tap(find.text('Custom'));
    await tester.settleMotion();
    expect(pressed, ['custom']);
  });

  testWidgets('leading items with no room beside the overflow button alone '
      'all go into its menu, before the trailing ones', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final pressed = <String>[];
    GlassBarItem item(String name) => GlassBarItem(
      icon: const SizedBox.square(dimension: 22),
      semanticLabel: name,
      onPressed: () => pressed.add(name),
    );
    Widget page(int leading) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: const Text('Title'),
        leading: [for (var i = 0; i < leading; i++) item('Lead $i')],
        trailing: [item('Trail')],
      ),
      child: const SizedBox.expand(),
    );
    // An item that went into the menu keeps an empty node.
    bool shows(String label) {
      final found = find.bySemanticsLabel(label);
      return found.evaluate().isNotEmpty && !tester.getRect(found).isEmpty;
    }

    await tester.pumpWidget(_app(page(6)));
    await tester.settleMotion();
    expect(shows('More'), isFalse);
    expect(shows('Lead 5'), isTrue);
    expect(shows('Trail'), isTrue);

    await tester.pumpWidget(_app(page(7)));
    await tester.settleMotion();
    for (var i = 0; i < 7; i++) {
      expect(shows('Lead $i'), isFalse);
    }
    expect(shows('Trail'), isFalse);
    await tester.tap(find.bySemanticsLabel('More'));
    await tester.pump(_barMenuOpens);
    await tester.settleMotion();
    final rows = [
      for (var i = 0; i < 7; i++) 'Lead $i',
      'Trail',
    ].map((name) => tester.getRect(find.text(name)).top).toList();
    for (var i = 1; i < rows.length; i++) {
      expect(rows[i], greaterThan(rows[i - 1]));
    }
    await tester.tap(find.text('Lead 2'));
    await tester.settleMotion();
    expect(pressed, ['Lead 2']);
  });

  for (final toolbar in [false, true]) {
    final name = toolbar ? 'toolbar' : 'navigation bar';
    // Items of a bar too narrow for them: views 110 points wide, those of
    // [rows] with one in the menu, and icons.
    Widget page(List<Object> items, {Set<int> rows = const {}}) {
      final entries = [
        for (final (i, item) in items.indexed)
          if (item == #icon)
            GlassBarItem(
              icon: const SizedBox.square(dimension: 22),
              semanticLabel: 'Icon $i',
              onPressed: () {},
            )
          else
            GlassBarItem.custom(
              menuRepresentation: rows.contains(i)
                  ? GlassMenuItem(title: 'Row $i', onPressed: () {})
                  : null,
              child: SizedBox(key: ValueKey(i), width: 110, height: 22),
            ),
      ];
      return GlassPageScaffold(
        navigationBar: toolbar
            ? null
            : GlassNavigationBar(title: const Text('Title'), trailing: entries),
        toolbar: toolbar ? GlassToolbar(items: entries) : null,
        child: const SizedBox.expand(),
      );
    }

    testWidgets('a $name whose views have no room shows the overflow button, '
        'and with no row for its menu a tap opens nothing', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_app(page([#view, #view, #view, #view])));
      await tester.settleMotion();
      expect(tester.getRect(find.byKey(const ValueKey(1))).width, 110);
      final more = tester.getRect(find.bySemanticsLabel('More'));
      expect(more.width, greaterThan(0));
      expect(
        more.center.dx - tester.getRect(find.byKey(const ValueKey(1))).right,
        // In the views' capsule, 16 points on; or in a circle of its own.
        closeTo(toolbar ? 5 + 12 + 24 : 16 + 19, 0.5),
      );
      for (final hold in [false, true]) {
        final touch = await tester.startGesture(more.center);
        if (hold) await tester.pump(const Duration(seconds: 1));
        await touch.up();
        await tester.pump(_barMenuOpens);
        await tester.settleMotion();
        expect(menuLayerMotion(tester), isNull);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets("a $name's overflow menu lists only what has a row", (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(page([#icon, #view, #icon, #view, #icon, #view], rows: {5})),
      );
      await tester.settleMotion();
      await tester.tap(find.bySemanticsLabel('More'));
      await tester.pump(_barMenuOpens);
      await tester.settleMotion();
      expect(find.text('Icon 4'), findsOneWidget);
      expect(find.text('Row 5'), findsOneWidget);
      expect(menuLayerMotion(tester)!.layout.elements, hasLength(2));
    });
  }

  group('a title with a menu', () {
    // An item that went into the menu keeps an empty node.
    bool shows(WidgetTester tester, String label) {
      final found = find.bySemanticsLabel(label);
      return found.evaluate().isNotEmpty && !tester.getRect(found).isEmpty;
    }

    GlassBarItem item(String name, [List<String>? pressed]) => GlassBarItem(
      icon: const SizedBox.square(dimension: 22),
      semanticLabel: name,
      onPressed: () => pressed?.add(name),
    );

    Widget page({
      required int leading,
      required int trailing,
      String title = 'Ti',
      bool menu = true,
      bool rich = false,
      List<String>? pressed,
    }) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: rich ? Text.rich(TextSpan(text: title)) : Text(title),
        titleMenu: menu
            ? [
                GlassMenuItem(
                  title: 'Rename',
                  onPressed: () => pressed?.add('Rename'),
                ),
              ]
            : null,
        leading: [for (var i = 0; i < leading; i++) item('Lead $i', pressed)],
        trailing: [
          for (var i = 0; i < trailing; i++) item('Item $i', pressed),
        ],
      ),
      child: const SizedBox.expand(),
    );

    testWidgets("opens a menu that grows with the text size past the title's "
        'cap', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(
          page(leading: 0, trailing: 0),
          textScaler: const TextScaler.linear(2),
        ),
      );
      await tester.settleMotion();
      await tester.tap(find.text('Ti'));
      await tester.settleMotion();
      final row = tester.renderObject<RenderParagraph>(
        find.text('Rename').last,
      );
      expect(row.textScaler.scale(17), greaterThan(17 * 1.25 + 1));
    });

    testWidgets('keeps its room while the trailing items overflow, where a '
        'plain title gives it up first', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_app(page(leading: 3, trailing: 6)));
      await tester.pump();
      expect(shows(tester, 'Item 0'), isTrue);
      expect(shows(tester, 'Item 1'), isFalse);
      expect(shows(tester, 'More'), isTrue);
      expect(shows(tester, 'Lead 2'), isTrue);
      expect(find.text('Ti'), paints..paragraph());

      await tester.pumpWidget(_app(page(leading: 3, trailing: 6, title: 'T')));
      await tester.settleMotion();
      expect(shows(tester, 'Item 1'), isTrue);
      expect(shows(tester, 'Item 2'), isFalse);

      await tester.pumpWidget(
        _app(page(leading: 3, trailing: 6, menu: false)),
      );
      await tester.settleMotion();
      expect(shows(tester, 'Item 2'), isTrue);
      expect(shows(tester, 'Item 3'), isFalse);
    });

    testWidgets('a rich title that grows sends the trailing items into the '
        'overflow as a plain one does', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(page(leading: 3, trailing: 6, title: 'T', rich: true)),
      );
      await tester.settleMotion();
      expect(shows(tester, 'Item 1'), isTrue);

      await tester.pumpWidget(
        _app(page(leading: 3, trailing: 6, rich: true)),
      );
      await tester.settleMotion();
      expect(shows(tester, 'Item 0'), isTrue);
      expect(shows(tester, 'Item 1'), isFalse);
    });

    testWidgets('squeezed narrower than its circle stays inside its room', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Ti'),
              titleMenu: [GlassMenuItem(title: 'Rename', onPressed: () {})],
              trailing: const [
                GlassBarItem.custom(
                  child: SizedBox(key: Key('wide'), width: 340),
                ),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
      // The title's room ends 12 points before the custom item's capsule,
      // whose content stands 4 points in.
      final end = tester.getRect(find.byKey(const Key('wide'))).left - 4 - 12;
      final button = tester.getRect(
        find
            .ancestor(
              of: find.text('Ti'),
              matching: find.byType(RawGlassButton),
            )
            .first,
      );
      expect(button.left, 16);
      expect(end - button.left, closeTo(10, 0.01));
      expect(button.right, lessThanOrEqualTo(end + 0.01));
      expect(shows(tester, 'More'), isFalse);
    });

    testWidgets('with no room left heads the overflow menu with its own, '
        'before the leading and trailing items', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final pressed = <String>[];
      await tester.pumpWidget(
        _app(page(leading: 7, trailing: 2, pressed: pressed)),
      );
      await tester.settleMotion();
      expect(shows(tester, 'More'), isTrue);
      expect(shows(tester, 'Lead 0'), isFalse);
      expect(shows(tester, 'Item 0'), isFalse);
      await tester.tap(find.bySemanticsLabel('More'));
      await tester.pump(_barMenuOpens);
      await tester.settleMotion();
      final rows = [
        'Rename',
        for (var i = 0; i < 7; i++) 'Lead $i',
        'Item 0',
        'Item 1',
      ].map((name) => tester.getRect(find.text(name).last).top).toList();
      for (var i = 1; i < rows.length; i++) {
        expect(rows[i], greaterThan(rows[i - 1]));
      }
      await tester.tap(find.text('Rename').last);
      await tester.settleMotion();
      expect(pressed, ['Rename']);
    });
  });

  testWidgets('Tab reaches the kept items and the overflow button, never a '
      'hidden one', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Widget page(int count) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: const Text('Title'),
        trailing: [
          for (var i = 0; i < count; i++)
            GlassBarItem(
              icon: SizedBox.square(key: Key('i$i'), dimension: 22),
              semanticLabel: 'Item $i',
              onPressed: () {},
            ),
        ],
      ),
      child: const SizedBox.expand(),
    );
    String? focused() {
      String? found;
      bool visit(SemanticsNode node) {
        final data = node.getSemanticsData();
        if (data.flagsCollection.isFocused == Tristate.isTrue) {
          found = data.label;
          return false;
        }
        node.visitChildren(visit);
        return found == null;
      }

      final root = tester
          .binding
          .renderViews
          .first
          .owner!
          .semanticsOwner!
          .rootSemanticsNode;
      if (root != null) visit(root);
      return found;
    }

    final handle = tester.ensureSemantics();
    for (final (count, expected) in [
      (6, ['Item 0', 'Item 1', 'Item 2', 'Item 3', 'Item 4', 'Item 5']),
      (
        8,
        ['Item 0', 'Item 1', 'Item 2', 'Item 3', 'Item 4', 'Item 5', 'More'],
      ),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(page(count)));
      await tester.settleMotion();
      final seen = <String>[];
      for (var i = 0; i < count + 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final label = focused();
        if (label != null && !seen.contains(label)) seen.add(label);
      }
      expect(seen, expected, reason: '$count items');
    }
    handle.dispose();
  });

  testWidgets("an item's button reads as collapsed, also as its menu closes, "
      'and not at all while the menu is open', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          toolbar: GlassToolbar(
            items: [
              GlassBarItem(
                semanticLabel: 'Sort',
                icon: const SizedBox.square(dimension: 22),
                menuChildren: [
                  GlassMenuItem(title: 'By name', onPressed: () {}),
                ],
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.settleMotion();
    // The item's button, not the menu it names.
    Set<Tristate> expanded() => {
      for (final node in find.semantics.byLabel('Sort').evaluate())
        if (node.getSemanticsData() case final data
            when data.hasAction(SemanticsAction.tap) &&
                !node.isMergedIntoParent)
          data.flagsCollection.isExpanded,
    };
    expect(expanded(), {Tristate.isFalse});
    await tester.tap(find.bySemanticsLabel('Sort').first);
    await tester.settleMotion();
    expect(find.text('By name'), findsOneWidget);
    expect(expanded(), isEmpty);
    await tester.tap(find.text('By name'));
    // Open until its row has flashed.
    var frames = 0;
    while (expanded().isEmpty) {
      await tester.pump(glassPumpStep);
      expect(++frames, lessThan(30));
    }
    expect(find.text('By name'), findsOneWidget);
    for (var frame = 0; frame < 60; frame++) {
      expect(expanded(), {Tristate.isFalse}, reason: 'frame $frame');
      await tester.pump(glassPumpStep);
    }
    handle.dispose();
  });

  testWidgets('an item on its way out of a capsule keeps going as a menu '
      'opens out of the capsule', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final extra = ValueNotifier(true);
    addTearDown(extra.dispose);
    const color = Color(0xFFFF0000);
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder(
          valueListenable: extra,
          builder: (context, on, _) => GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Page'),
              trailing: [
                const GlassBarItem(
                  icon: SizedBox.square(key: Key('menu'), dimension: 22),
                  semanticLabel: 'Look',
                  menuChildren: [GlassMenuItem(title: 'First')],
                ),
                if (on)
                  GlassBarItem(
                    key: const ValueKey('extra'),
                    icon: const SizedBox.square(
                      dimension: 22,
                      child: ColoredBox(color: color),
                    ),
                    semanticLabel: 'Extra',
                    onPressed: () {},
                  ),
              ],
            ),
            child: const SizedBox(),
          ),
        ),
      ),
    );
    for (var gap = 0; gap < 24; gap += 3) {
      extra.value = true;
      await tester.settleMotion();
      extra.value = false;
      await tester.pumpMotionFrames(gap);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('menu'))),
      );
      final probe = GlassContinuityProbe(tester);
      var last = 1.0;
      for (var frame = 0; frame < 40; frame++) {
        await tester.pump(glassPumpStep);
        if (frame == 3) await gesture.up();
        probe.sample();
        final shown = [
          for (final line in probe.drawn)
            if (line.startsWith('fill') &&
                line.contains('color 1.00 0.00 0.00'))
              double.parse(
                RegExp(r'opacity ([\d.]+)').firstMatch(line)!.group(1)!,
              ),
        ].fold<double>(0, (sum, opacity) => sum + opacity);
        expect(
          shown,
          lessThanOrEqualTo(last + 0.02),
          reason: 'opened after $gap frames, frame $frame',
        );
        last = shown;
      }
      expect(last, 0);
      expect(find.text('First'), findsOneWidget);
      await tester.tapAt(const Offset(20, 600));
      await tester.settleMotion();
      expect(find.text('First'), findsNothing);
    }
  });

  group('a menu closes into the capsule as it is now', () {
    const extra = Color(0xFFFF0000);
    const second = Color(0xFF00FF00);
    const menu = Color(0xFF0000FF);

    GlassBarItem item(String name, Color color, {VoidCallback? onChosen}) =>
        GlassBarItem(
          key: ValueKey(name),
          icon: SizedBox.square(
            key: Key('$name icon'),
            dimension: 22,
            child: ColoredBox(color: color),
          ),
          semanticLabel: name,
          onPressed: onChosen == null ? () {} : null,
          menuChildren: onChosen == null
              ? null
              : [GlassMenuItem(title: 'First', onPressed: onChosen)],
        );

    final modes = <String, List<GlassBarItem> Function(bool, VoidCallback)>{
      'an item its row took out': (turned, turn) => [
        if (!turned) item('extra', extra),
        item('second', second),
        item('menu', menu, onChosen: turn),
      ],
      'an item its row put in': (turned, turn) => [
        if (turned) item('extra', extra),
        item('second', second),
        item('menu', menu, onChosen: turn),
      ],
      'another button in its place': (turned, turn) => [
        if (turned)
          item('second', second)
        else ...[
          item('extra', extra),
          item('menu', menu, onChosen: turn),
        ],
      ],
    };

    for (final MapEntry(key: name, value: items) in modes.entries) {
      for (final reduced in [false, true]) {
        for (final chosen in [true, false]) {
          testWidgets('$name${reduced ? ', under Reduce Motion' : ''}'
              '${chosen ? '' : ', while it was open'}', (tester) async {
            GlassTestWindows.iPhone.apply(tester);
            final turned = ValueNotifier(false);
            addTearDown(turned.dispose);
            void turn() => turned.value = true;
            await tester.pumpWidget(
              _app(
                MotionTraitsOverride(
                  reduceMotion: reduced,
                  prefersCrossFade: reduced,
                  child: ValueListenableBuilder(
                    valueListenable: turned,
                    builder: (context, on, _) => GlassPageScaffold(
                      navigationBar: GlassNavigationBar(
                        title: const Text('Page'),
                        trailing: items(on, turn),
                      ),
                      child: const SizedBox(),
                    ),
                  ),
                ),
              ),
            );
            await tester.settleMotion();
            await tester.tap(find.byKey(const Key('menu icon')));
            await tester.settleMotion();
            expect(find.text('First'), findsOneWidget);
            if (chosen) {
              await tester.tap(find.text('First'));
            } else {
              turn();
              await tester.settleMotion();
              await tester.tapAt(const Offset(20, 600));
            }

            // The capsule's glass as it is drawn over the bar, and how much
            // of each color is.
            final probe = GlassContinuityProbe(tester);
            final line = RegExp(
              r'\): ([\d.-]+), ([\d.-]+), ([\d.]+) x ([\d.]+) '
              r'opacity ([\d.]+) blur \S+ (.*)',
            );
            Rect? was;
            final gone = <double>[];
            for (var frame = 0; frame < 90; frame++) {
              await tester.pump(glassPumpStep);
              probe.sample();
              Rect? glass;
              var red = 0.0;
              for (final drawn in probe.drawn) {
                if (!drawn.startsWith('fill')) continue;
                final match = line.firstMatch(drawn);
                if (match == null) continue;
                final [left, top, width, height, opacity] = [
                  for (var i = 1; i <= 5; i++) double.parse(match.group(i)!),
                ];
                if (drawn.contains('color 1.00 0.00 0.00')) red += opacity;
                // The glass itself, not its shadow.
                if (left < 120 ||
                    !drawn.startsWith('fill (RenderFlatGlass') ||
                    !drawn.endsWith('color 1.00 1.00 1.00')) {
                  continue;
                }
                // The menu's own glass goes in place where motion is reduced.
                if (reduced && width > 249) continue;
                final rect = Rect.fromLTWH(left, top, width, height);
                expect(
                  glass == null || !rect.overlaps(glass),
                  isTrue,
                  reason: 'frame $frame draws $glass and $rect',
                );
                glass = rect;
              }
              gone.add(red);
              // It closed by now, and only settles.
              if (frame >= 24) {
                expect(glass, isNotNull, reason: 'frame $frame');
                if (was != null) {
                  expect(
                    (glass!.left - was.left).abs() +
                        (glass.right - was.right).abs(),
                    lessThan(2),
                    reason: 'frame $frame: $was to $glass',
                  );
                }
                was = glass;
              }
            }
            if (!name.contains('put in')) {
              expect(gone.reduce(math.max), lessThan(0.4));
              expect(gone.last, 0);
            }
            expect(find.text('First'), findsNothing);
            expect(
              probe.drawn.where(
                (drawn) => drawn.contains('color 0.00 1.00 0.00'),
              ),
              hasLength(1),
            );
          });
        }
      }
    }

    for (final reduced in [false, true]) {
      for (final frames in [0, 5, 10, 20, 40]) {
        testWidgets('or goes with it, $frames frames after the bar let go of '
            'its item${reduced ? ', under Reduce Motion' : ''}', (
          tester,
        ) async {
          GlassTestWindows.iPhone.apply(tester);
          final turned = ValueNotifier(false);
          addTearDown(turned.dispose);
          await tester.pumpWidget(
            _app(
              MotionTraitsOverride(
                reduceMotion: reduced,
                prefersCrossFade: reduced,
                child: ValueListenableBuilder(
                  valueListenable: turned,
                  builder: (context, on, _) => GlassPageScaffold(
                    toolbar: GlassToolbar(
                      items: [
                        GlassBarItem(
                          key: const ValueKey('second'),
                          icon: const Text('S'),
                          semanticLabel: 'second',
                          onPressed: () {},
                        ),
                        if (!on) ...[
                          const GlassBarSpacer(),
                          item('menu', menu, onChosen: () {}),
                        ],
                      ],
                    ),
                    child: const SizedBox(),
                  ),
                ),
              ),
            ),
          );
          await tester.settleMotion();
          await tester.tap(find.byKey(const Key('menu icon')));
          await tester.settleMotion();
          final probe = GlassContinuityProbe(tester);
          turned.value = true;
          await probe.pump(frames);
          await tester.tapAt(const Offset(200, 300));
          final glass = <double>[];
          for (var frame = 0; frame < 120; frame++) {
            await probe.pump(1);
            glass.addAll([
              for (final drawn in probe.drawn)
                if (drawn.startsWith('fill') &&
                    drawn.contains('MenuBackground') &&
                    drawn.contains('color 1.00 1.00 1.00'))
                  if (RegExp(r'opacity ([\d.]+)').firstMatch(drawn)
                      case final at?)
                    double.parse(at[1]!),
            ]);
          }
          expect(probe.takeJumps(), isEmpty);
          expect(glass.first, 0.85);
          expect(glass.last, 0, reason: 'its glass goes as the item does');
          expect(find.text('First'), findsNothing);
          expect(
            probe.drawn.where((drawn) => drawn.contains('0.00 0.00 1.00')),
            isEmpty,
          );
        });
      }
    }

    final ways = <String, List<GlassBarItem> Function(bool)>{
      'grows': (on) => [
        if (on) item('extra', extra),
        item('second', second),
        item('menu', menu, onChosen: () {}),
      ],
      'gets shorter': (on) => [
        if (!on) item('extra', extra),
        item('second', second),
        item('menu', menu, onChosen: () {}),
      ],
      'moves aside': (on) => [
        item('menu', menu, onChosen: () {}),
        if (on)
          GlassBarItem.prominent(label: const Text('Done'), onPressed: () {}),
      ],
      'moves back': (on) => [
        item('menu', menu, onChosen: () {}),
        if (!on)
          GlassBarItem.prominent(label: const Text('Done'), onPressed: () {}),
      ],
      'moves back with another item in it': (on) => [
        item('second', second),
        item('menu', menu, onChosen: () {}),
        if (!on)
          GlassBarItem.prominent(label: const Text('Done'), onPressed: () {}),
      ],
    };

    for (final reduced in [false, true]) {
      for (final MapEntry(key: way, value: items) in ways.entries) {
        testWidgets(
          'also as that $way once the menu closes'
          '${reduced ? ', under Reduce Motion' : ''}',
          (tester) async {
            GlassTestWindows.iPhone.apply(tester);
            final turned = ValueNotifier(false);
            addTearDown(turned.dispose);
            await tester.pumpWidget(
              _app(
                MotionTraitsOverride(
                  reduceMotion: reduced,
                  prefersCrossFade: reduced,
                  child: ValueListenableBuilder(
                    valueListenable: turned,
                    builder: (context, on, _) => GlassPageScaffold(
                      navigationBar: GlassNavigationBar(
                        title: const Text('Page'),
                        trailing: items(on),
                      ),
                      child: const SizedBox(),
                    ),
                  ),
                ),
              ),
            );
            for (final frames in [6, 12, 16, 20, 24, 30]) {
              turned.value = false;
              await tester.settleMotion();
              await tester.tap(find.byKey(const Key('menu icon')));
              await tester.settleMotion();
              await tester.tapAt(const Offset(20, 600));
              final probe = GlassContinuityProbe(tester);
              await probe.pump(frames);
              turned.value = true;
              await probe.pump(90);
              expect(probe.takeJumps(), isEmpty, reason: '$frames frames in');
              expect(find.text('First'), findsNothing);
            }
          },
        );
      }
    }

    for (final direction in TextDirection.values) {
      for (final reduced in [false, true]) {
        testWidgets(
          'a word beside it that turns into a symbol, or back, as the menu '
          'opens, ${direction.name}${reduced ? ', under Reduce Motion' : ''}',
          (tester) async {
            GlassTestWindows.iPhone.apply(tester);
            // The word goes as its symbol joins the capsule of the menu's
            // button, which the menu has taken as it stood alone, and with it
            // the button beside the word; or the two leave that capsule.
            final turned = ValueNotifier(false);
            addTearDown(turned.dispose);
            await tester.pumpWidget(
              _app(
                Directionality(
                  textDirection: direction,
                  child: MotionTraitsOverride(
                    reduceMotion: reduced,
                    child: ValueListenableBuilder(
                      valueListenable: turned,
                      builder: (context, on, _) => GlassPageScaffold(
                        navigationBar: GlassNavigationBar(
                          title: const Text('Page'),
                          trailing: [
                            item('extra', extra),
                            if (on)
                              item('second', second)
                            else
                              GlassBarItem.prominent(
                                label: const Text('Done'),
                                onPressed: () {},
                              ),
                            item('menu', menu, onChosen: () {}),
                          ],
                        ),
                        child: const SizedBox(),
                      ),
                    ),
                  ),
                ),
              ),
            );
            for (final (symbol, frames) in [
              (false, 8),
              (false, 12),
              (true, 8),
              (true, 12),
            ]) {
              turned.value = symbol;
              await tester.settleMotion();
              await tester.tap(find.byKey(const Key('menu icon')));
              final probe = GlassContinuityProbe(tester);
              await probe.pump(frames);
              turned.value = !symbol;
              await probe.pump(90);
              expect(probe.takeJumps(), isEmpty, reason: '$symbol, $frames');
              expect(find.text('First'), findsOneWidget);
              await tester.tapAt(const Offset(20, 600));
              await tester.settleMotion();
            }
          },
        );
      }
    }

    for (final toolbar in [false, true]) {
      for (final direction in TextDirection.values) {
        for (final reduced in [false, true]) {
          testWidgets('one that was still growing or narrowing as the menu '
              'opened out of it, ${direction.name}'
              '${toolbar ? ', in a toolbar' : ''}'
              '${reduced ? ', under Reduce Motion' : ''}', (tester) async {
            GlassTestWindows.iPhone.apply(tester);
            const word = GlassBarItem(
              key: ValueKey('word'),
              label: Text('Edit'),
            );
            final turned = ValueNotifier<GlassBarItem?>(null);
            addTearDown(turned.dispose);
            await tester.pumpWidget(
              _app(
                Directionality(
                  textDirection: direction,
                  child: MotionTraitsOverride(
                    reduceMotion: reduced,
                    child: ValueListenableBuilder(
                      valueListenable: turned,
                      builder: (context, first, _) {
                        final items = [
                          ?first,
                          item('second', second),
                          item('menu', menu, onChosen: () {}),
                        ];
                        return GlassPageScaffold(
                          navigationBar: GlassNavigationBar(
                            title: const Text('Page'),
                            trailing: toolbar ? const [] : items,
                          ),
                          toolbar: toolbar ? GlassToolbar(items: items) : null,
                          child: const SizedBox.expand(),
                        );
                      },
                    ),
                  ),
                ),
              ),
            );
            for (final (from, to) in [
              (null, item('extra', extra)),
              (item('extra', extra), null),
              (null, word),
              (word, null),
            ]) {
              // Before the tap, and until the menu is dismissed: on its way in
              // and open in full.
              for (final (before, open) in [(3, 18), (3, 60), (12, 10)]) {
                turned.value = from;
                await tester.settleMotion();
                final probe = GlassContinuityProbe(tester)..sample();
                turned.value = to;
                await probe.pump(before);
                await tester.tap(find.byKey(const Key('menu icon')));
                await probe.pump(open);
                expect(find.text('First'), findsOneWidget);
                await tester.tapAt(const Offset(200, 400));
                await probe.pump(90);
                expect(
                  probe.takeJumps(),
                  isEmpty,
                  reason: '${from?.key} to ${to?.key}, $before, $open',
                );
                expect(find.text('First'), findsNothing);
              }
            }
          });
        }
      }
    }
  });
  group('a menu opened while its button fades over to its place on the next '
      'page', () {
    for (final toolbar in [false, true]) {
      for (final direction in TextDirection.values) {
        testWidgets(
          'fades out of that place, ${toolbar ? 'toolbar' : 'navigation bar'}, '
          '${direction.name}',
          (tester) async {
            GlassTestWindows.iPhone.apply(tester);
            final navigator = GlobalKey<NavigatorState>();
            Widget page({required bool next}) {
              final edit = barIcon('Edit', keyGlyph: false);
              final items = [
                if (next && toolbar) ...[
                  edit,
                  const GlassBarSpacer.flexible(),
                ],
                const GlassBarItem(
                  key: ValueKey('menu'),
                  icon: SizedBox.square(
                    dimension: 22,
                    child: ColoredBox(color: Color(0xFF305070)),
                  ),
                  semanticLabel: 'Menu',
                  menuChildren: [GlassMenuItem(title: 'First')],
                ),
                if (next && !toolbar) ...[const GlassBarSpacer(), edit],
              ];
              return GlassPageScaffold(
                navigationBar: GlassNavigationBar(
                  title: Text(next ? 'Two' : 'One'),
                  trailing: toolbar ? const [] : items,
                ),
                toolbar: toolbar ? GlassToolbar(items: items) : null,
                child: const SizedBox.expand(),
              );
            }

            await tester.pumpWidget(
              GlassTestApp(
                navigatorKey: navigator,
                textDirection: direction,
                builder: (context, child) => MotionTraitsOverride(
                  reduceMotion: true,
                  prefersCrossFade: true,
                  child: child!,
                ),
                home: page(next: false),
              ),
            );
            await tester.settleMotion();
            Rect button() => tester.getRect(find.bySemanticsLabel('Menu').last);
            // The capsule's glass, as the menu draws it.
            GlassFrame? held() => [
              for (final element in find.byType(GlassSurface).evaluate())
                if (_inMenu(element))
                  if (element.widget case GlassSurface(
                    role: GlassRole.panel,
                    :final frame?,
                  ))
                    frame.value,
            ].firstOrNull;

            for (final (wait, stay) in [(1, 90), (2, 12), (3, 90)]) {
              final was = button();
              navigator.currentState!
                  .push(
                    GlassPageRoute<void>(builder: (_) => page(next: true)),
                  )
                  .ignore();
              await tester.pumpMotionFrames(wait);
              final probe = GlassContinuityProbe(tester)..sample();
              final finger = await tester.startGesture(was.center);
              await probe.pump(3);
              await finger.up();
              final glass = <GlassFrame>[];
              for (var frame = 0; frame < stay; frame++) {
                await probe.pump(1);
                if (held() case final frame?) glass.add(frame);
              }
              expect(find.text('First'), findsOneWidget);
              await tester.tapAt(const Offset(200, 437));
              for (var frame = 0; frame < 90; frame++) {
                await probe.pump(1);
                if (held() case final frame?) glass.add(frame);
              }
              expect(find.text('First'), findsNothing);
              expect(probe.takeJumps(), isEmpty, reason: '$wait frames in');
              final place = button();
              expect((place.center - was.center).distance, greaterThan(40));
              for (final (i, frame) in glass.indexed) {
                expect(
                  (frame.rect!.center - place.center).distance,
                  lessThan(0.5),
                  reason: '$wait frames in, frame $i',
                );
              }
              expect(glass.first.opacity, lessThan(0.4));
              for (final (i, frame) in glass.indexed.skip(1)) {
                expect(
                  frame.opacity,
                  closeTo(glass[i - 1].opacity, 0.1),
                  reason: '$wait frames in, frame $i',
                );
              }
              navigator.currentState!.pop();
              await tester.settleMotion();
            }
          },
        );
      }
    }
  });
}
