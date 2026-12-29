import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/large_content.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

import 'paint_probe.dart';
import 'support/capturing_view.dart';
import 'support/duo_column.dart';
import 'support/tab_bar.dart';

const _largest = TextScaler.linear(53 / 17);
const _xxxLarge = TextScaler.linear(23 / 17);

Widget _app(
  Widget page, {
  TextScaler textScaler = _largest,
  GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),
  TextDirection direction = TextDirection.ltr,
  EdgeInsets keyboard = EdgeInsets.zero,
  GlobalKey<NavigatorState>? navigatorKey,
  GlassRenderer renderer = const FlatGlassRenderer(),
  GlassThemeData theme = const GlassThemeData(),
  Key? screen,
  Key? key,
}) => GlassTestApp(
  key: key,
  navigatorKey: navigatorKey,
  traits: traits,
  renderer: renderer,
  theme: theme,
  textDirection: direction,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: textScaler, viewInsets: keyboard),
    child: RepaintBoundary(key: screen, child: child),
  ),
  home: page,
);

const _names = ['Home', 'Mail', 'More'];

class const _Tabs({
  final bool Function(int index)? enabled,
  final GlassTabBarSearch? search,
  final GlassTabBarAction? action,
  final bool prominentLast = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassTabScaffold(
    search: search,
    searchBuilder: search == null ? null : (_) => const SizedBox.expand(),
    action: action,
    tabs: [
      for (final (index, name) in _names.indexed)
        GlassTab(
          id: name,
          icon: SizedBox.square(key: Key('glyph $name'), dimension: 24),
          label: Text(name),
          enabled: enabled?.call(index) ?? true,
          prominent: prominentLast && index == _names.length - 1,
          builder: (context) => const SizedBox.expand(),
        ),
    ],
  );
}

Finder get _card => find.byType(LargeContentCard);

String? _shown(WidgetTester tester) => switch (_card.evaluate().toList()) {
  [final element] => (element.widget as LargeContentCard).title,
  _ => null,
};

Finder get _fill =>
    find.descendant(of: _card, matching: find.byType(GlassBackdropFill));

Rect _cardRect(WidgetTester tester) => tester.getRect(_fill);

Color _textColor(WidgetTester tester, String title) => tester
    .widget<Text>(find.descendant(of: _card, matching: find.text(title)))
    .style!
    .color!;

double _opacity(WidgetTester tester) => tester
    .widget<MotionTransition>(
      find.ancestor(of: _card, matching: find.byType(MotionTransition)).first,
    )
    .opacity!
    .value;

Offset _tab(WidgetTester tester, String name) => tester.getCenter(
  find.descendant(
    of: find.byType(RawGlassSelector),
    matching: find.text(name),
  ),
);

Future<void> _frames(WidgetTester tester, double seconds) =>
    tester.pumpMotionFrames(
      (seconds * Duration.microsecondsPerSecond / glassPumpStep.inMicroseconds)
          .ceil(),
    );

Future<TestGesture> _hold(
  WidgetTester tester,
  Offset at, {
  double seconds = 1,
}) async {
  final finger = await tester.startGesture(at);
  await _frames(tester, seconds);
  return finger;
}

Future<void> _slide(
  WidgetTester tester,
  TestGesture finger,
  Offset from,
  Offset to,
) async {
  for (var step = 1; step <= 10; step++) {
    await finger.moveTo(Offset.lerp(from, to, step / 10)!);
    await tester.pump(glassPumpStep);
  }
}

String _selectedTab(WidgetTester tester) =>
    _names[tester
        .widget<RawGlassSelector>(find.byType(RawGlassSelector))
        .selectedIndex!];

void main() {
  group('tabs', () {
    testWidgets('a tab held at the largest text size shows its glyph over its '
        'title in a card in the middle of the window, as measured', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_app(const _Tabs()));
      await tester.settleMotion();
      expect(_card, findsNothing);

      final finger = await _hold(tester, _tab(tester, 'Mail'));
      expect(_shown(tester), 'Mail');
      expect(_opacity(tester), 1);
      final card = _cardRect(tester);
      expect(card.center, const Offset(201, 437));
      final title = tester.getRect(
        find.descendant(of: _card, matching: find.text('Mail')),
      );
      // The title's text takes its own width, 4 letters of 58 points in the
      // test font, 18 clear of each edge.
      expect(card.width, 4 * 58 + 36);
      expect(card.height, card.width);
      expect(card.bottom - title.bottom, closeTo(40, 2));
      final glyph = tester.getRect(
        find.descendant(
          of: _card,
          matching: find.byKey(const Key('glyph Mail')),
        ),
      );
      expect(glyph.size, const Size.square(68));
      expect(glyph.center.dx, 201);
      expect(glyph.center.dy, closeTo(card.top + 88, 0.01));

      await finger.up();
      await tester.settleMotion();
      expect(_card, findsNothing);
      expect(_selectedTab(tester), 'Mail');
    });

    testWidgets('the card shows 0.15 seconds into the hold and fades both '
        'ways in 0.1', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_app(const _Tabs()));
      await tester.settleMotion();
      final finger = await _hold(tester, _tab(tester, 'Mail'), seconds: 0.13);
      expect(_card, findsNothing);
      await _frames(tester, 0.07);
      expect(_opacity(tester), inExclusiveRange(0, 1));
      await _frames(tester, 0.07);
      expect(_opacity(tester), 1);
      await finger.up();
      await _frames(tester, 0.05);
      expect(_opacity(tester), inExclusiveRange(0, 1));
      await _frames(tester, 0.07);
      expect(_card, findsNothing);
    });

    testWidgets('a finger that moves 8 points before the card shows leaves it '
        'to show, and one that moves 12 does not', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_app(const _Tabs()));
      await tester.settleMotion();
      final at = _tab(tester, 'Mail');
      for (final (travel, shows) in [(8.0, true), (12.0, false)]) {
        final finger = await tester.startGesture(at);
        await tester.pump(glassPumpStep);
        await finger.moveTo(at + Offset(travel, 0));
        await _frames(tester, 0.5);
        expect(_shown(tester), shows ? 'Mail' : null, reason: '$travel');
        await finger.up();
        await tester.settleMotion();
      }
    });

    testWidgets(
      "a tab held in an iPhone Duo's column, and a button of the page "
      'above it, show theirs in the middle of the window',
      (tester) async {
        duoCover.window.apply(tester);
        tester.platformDispatcher.textScaleFactorTestValue = 53 / 17;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final log = <String>[];
        await tester.pumpWidget(
          duoApp(
            GlassTabScaffold(
              tabs: [
                for (final name in _names)
                  GlassTab(
                    id: name,
                    icon: SizedBox.square(
                      key: Key('glyph $name'),
                      dimension: 24,
                    ),
                    label: Text(name),
                    builder: (context) => GlassPageScaffold(
                      navigationBar: GlassNavigationBar(
                        trailing: [
                          GlassBarItem(
                            icon: const SizedBox.square(
                              key: Key('glyph Share'),
                              dimension: 24,
                            ),
                            semanticLabel: 'Share',
                            onPressed: () => log.add('Share'),
                          ),
                        ],
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
              ],
            ),
            duoCover,
          ),
        );
        await tester.settleMotion();
        Offset glyph(String name) =>
            tester.getCenter(find.byKey(Key('glyph $name')).first);
        final window = duoCover.window.size;

        final tab = await _hold(tester, glyph('Mail'));
        expect(_shown(tester), 'Mail');
        expect(_cardRect(tester).center, window.center(Offset.zero));
        await tab.up();
        await tester.settleMotion();
        expect(_card, findsNothing);
        expect(_selectedTab(tester), 'Mail');

        final button = await _hold(tester, glyph('Share'));
        expect(_shown(tester), 'Share');
        expect(_cardRect(tester).center, window.center(Offset.zero));
        await button.up();
        await tester.settleMotion();
        expect(_card, findsNothing);
        expect(log, ['Share']);
      },
    );

    testWidgets('a held tab shows nothing below the accessibility sizes', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      for (final scaler in [TextScaler.noScaling, _xxxLarge]) {
        await tester.pumpWidget(_app(const _Tabs(), textScaler: scaler));
        await tester.settleMotion();
        final finger = await _hold(tester, _tab(tester, 'Mail'));
        expect(_card, findsNothing, reason: '$scaler');
        await finger.up();
        await tester.settleMotion();
      }
    });

    testWidgets('a quick tap at the largest size shows nothing', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_app(const _Tabs()));
      await tester.settleMotion();
      await tester.tapAt(_tab(tester, 'Mail'));
      await _frames(tester, 1);
      expect(_card, findsNothing);
      expect(_selectedTab(tester), 'Mail');
    });

    for (final direction in TextDirection.values) {
      testWidgets('the card follows the finger along the bar, and the lift '
          'selects the tab it shows, ${direction.name}', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        await tester.pumpWidget(_app(const _Tabs(), direction: direction));
        await tester.settleMotion();
        final [home, mail, more] = [
          for (final name in _names) _tab(tester, name),
        ];
        expect(home.dx < more.dx, direction == TextDirection.ltr);
        final finger = await _hold(tester, home);
        expect(_shown(tester), 'Home');
        await _slide(tester, finger, home, mail);
        expect(_shown(tester), 'Mail');
        await _slide(tester, finger, mail, more);
        expect(_shown(tester), 'More');
        await finger.up();
        await tester.settleMotion();
        expect(_card, findsNothing);
        expect(_selectedTab(tester), 'More');
      });
    }

    testWidgets('a disabled circle beside the tabs shows nothing', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      for (final page in [
        const _Tabs(
          action: GlassTabBarAction(
            icon: SizedBox.square(dimension: 24),
            semanticLabel: 'New letter',
            onPressed: null,
          ),
        ),
        _Tabs(prominentLast: true, enabled: (index) => index != 2),
      ]) {
        await tester.pumpWidget(_app(key: UniqueKey(), page));
        await tester.settleMotion();
        final finger = await _hold(
          tester,
          tester.getCenter(find.byType(GlassLargeContentViewer)),
        );
        expect(_card, findsNothing);
        await finger.up();
        await tester.settleMotion();
      }
    });

    testWidgets('a disabled tab shows nothing, and the next one does', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(_Tabs(enabled: (index) => index != 1)),
      );
      await tester.settleMotion();
      final finger = await _hold(tester, _tab(tester, 'Mail'));
      expect(_card, findsNothing);
      await finger.up();
      await tester.settleMotion();
      final next = await _hold(tester, _tab(tester, 'More'));
      expect(_shown(tester), 'More');
      await next.up();
      await tester.settleMotion();
    });

    testWidgets('a bar collapsed into a circle shows the tab in it', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(
          GlassTabScaffold(
            minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
            tabs: [
              for (final name in _names)
                GlassTab(
                  id: name,
                  icon: const SizedBox.square(dimension: 24),
                  label: Text(name),
                  builder: (context) => GlassPageScaffold(
                    child: GlassContentScroll(
                      child: ListView(
                        children: const [SizedBox(height: 4000)],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
      await tester.settleMotion();
      await dragContentUp(tester, 400);
      final circle = tabBarBody(tester);
      expect(circle.width, lessThan(80));
      final finger = await _hold(tester, circle.center);
      expect(_shown(tester), 'Home');
      await finger.up();
      await tester.settleMotion();
      expect(_card, findsNothing);
      expect(tabBarBody(tester).width, greaterThan(200));
    });

    testWidgets('the circles beside the tabs show theirs', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final search = GlassSearchController();
      addTearDown(search.dispose);
      await tester.pumpWidget(
        _app(_Tabs(search: GlassTabBarSearch(controller: search))),
      );
      await tester.settleMotion();
      final circle = tester.getCenter(
        find.descendant(
          of: find.byType(GlassTabBar),
          matching: find.byType(GlassLargeContentViewer),
        ),
      );
      var finger = await _hold(tester, circle);
      expect(_shown(tester), 'Search');
      await finger.up();
      await tester.settleMotion();
      expect(_card, findsNothing);
      expect(search.isOpen, isTrue);

      var pressed = 0;
      await tester.pumpWidget(
        _app(
          key: UniqueKey(),
          _Tabs(
            action: GlassTabBarAction(
              icon: const SizedBox.square(dimension: 24),
              semanticLabel: 'New letter',
              onPressed: () => pressed++,
            ),
          ),
        ),
      );
      await tester.settleMotion();
      finger = await _hold(
        tester,
        tester.getCenter(find.byType(GlassLargeContentViewer)),
      );
      expect(_shown(tester), 'New letter');
      await finger.up();
      await tester.settleMotion();
      expect(pressed, 1);

      await tester.pumpWidget(
        _app(key: UniqueKey(), const _Tabs(prominentLast: true)),
      );
      await tester.settleMotion();
      finger = await _hold(
        tester,
        tester.getCenter(find.byType(GlassLargeContentViewer)),
      );
      expect(_shown(tester), 'More');
      await finger.up();
      await tester.settleMotion();
      expect(_card, findsNothing);
    });
  });

  group('bars', () {
    late List<String> log;
    setUp(() => log = []);

    GlassBarItem item(String name, {bool enabled = true}) => GlassBarItem(
      icon: SizedBox.square(key: Key('glyph $name'), dimension: 24),
      semanticLabel: name,
      onPressed: enabled ? () => log.add(name) : null,
    );

    Offset glyph(WidgetTester tester, String name) =>
        tester.getCenter(find.byKey(Key('glyph $name')).first);

    GlassBarItem menu() => GlassBarItem(
      icon: const SizedBox.square(key: Key('glyph Sort'), dimension: 24),
      semanticLabel: 'Sort',
      onPressed: () => log.add('Sort'),
      menuChildren: const [
        GlassMenuItem(title: 'By name'),
        GlassMenuItem(title: 'By date'),
      ],
    );

    for (final (name, page) in [
      (
        'navigation bar',
        (List<GlassBarItem> items) => GlassPageScaffold(
          navigationBar: GlassNavigationBar(trailing: items),
          child: const SizedBox.expand(),
        ),
      ),
      (
        'toolbar',
        (List<GlassBarItem> items) => GlassPageScaffold(
          toolbar: GlassToolbar(items: items),
          child: const SizedBox.expand(),
        ),
      ),
    ]) {
      testWidgets('a button held in the $name shows its card and answers the '
          'lift once', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        await tester.pumpWidget(_app(page([item('Share'), item('Flag')])));
        await tester.settleMotion();
        final finger = await _hold(tester, glyph(tester, 'Share'));
        expect(_shown(tester), 'Share');
        expect(_cardRect(tester).center, const Offset(201, 437));
        expect(log, isEmpty);
        await finger.up();
        await tester.settleMotion();
        expect(_card, findsNothing);
        expect(log, ['Share']);
      });

      testWidgets('a finger that slides to another button of the $name lifts '
          'from that one', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        await tester.pumpWidget(_app(page([item('Share'), item('Flag')])));
        await tester.settleMotion();
        final (share, flag) = (glyph(tester, 'Share'), glyph(tester, 'Flag'));
        final finger = await _hold(tester, share);
        await _slide(tester, finger, share, flag);
        expect(_shown(tester), 'Flag');
        await finger.up();
        await tester.settleMotion();
        expect(_card, findsNothing);
        expect(log, ['Flag']);
      });

      testWidgets('a finger that leaves the buttons of the $name hides the '
          'card and activates nothing', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        await tester.pumpWidget(_app(page([item('Share'), item('Flag')])));
        await tester.settleMotion();
        final (share, flag) = (glyph(tester, 'Share'), glyph(tester, 'Flag'));
        for (final slides in [false, true]) {
          final finger = await _hold(tester, share);
          if (slides) await _slide(tester, finger, share, flag);
          await _slide(
            tester,
            finger,
            slides ? flag : share,
            const Offset(201, 437),
          );
          await _frames(tester, 0.3);
          expect(_card, findsNothing);
          await finger.up();
          await tester.settleMotion();
          expect(log, isEmpty);
        }
      });

      testWidgets('a hold in the $name opens its menu once the card is gone, '
          'and a lift before runs the action', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        await tester.pumpWidget(_app(page([item('Share'), menu()])));
        await tester.settleMotion();
        for (final (seconds, title) in [(1.1, 'Sort'), (1.27, null)]) {
          log.clear();
          final finger = await _hold(
            tester,
            glyph(tester, 'Sort'),
            seconds: seconds,
          );
          expect(_shown(tester), title);
          expect(find.text('By name'), findsNothing);
          await finger.up();
          await tester.settleMotion();
          expect(log, ['Sort']);
          expect(find.text('By name'), findsNothing);
        }

        final finger = await _hold(
          tester,
          glyph(tester, 'Sort'),
          seconds: 1.35,
        );
        expect(find.text('By name'), findsOneWidget);
        await _frames(tester, 0.5);
        expect(_card, findsNothing);
        await finger.up();
        await tester.settleMotion();
        expect(log, ['Sort']);
        expect(find.text('By name'), findsOneWidget);
      });

      testWidgets('a button of the $name whose menu a finger slides away from '
          'shows its card again', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        await tester.pumpWidget(_app(page([item('Share'), menu()])));
        await tester.settleMotion();
        final (share, sort) = (glyph(tester, 'Share'), glyph(tester, 'Sort'));
        final finger = await _hold(tester, sort);
        await _slide(tester, finger, sort, share);
        expect(_shown(tester), 'Share');
        await _slide(tester, finger, share, sort);
        await _frames(tester, 1);
        expect(_shown(tester), 'Sort');
        expect(find.text('By name'), findsNothing);
        await finger.up();
        await tester.settleMotion();
        expect(log, ['Sort']);
      });

      testWidgets('a disabled button of the $name shows its card pale and does '
          'nothing', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        Widget build({required bool enabled}) =>
            _app(page([item('Share', enabled: enabled), item('Flag')]));
        await tester.pumpWidget(build(enabled: true));
        await tester.settleMotion();
        final (share, flag) = (glyph(tester, 'Share'), glyph(tester, 'Flag'));
        var finger = await _hold(tester, share);
        final plain = _textColor(tester, 'Share');
        await finger.up();
        await tester.settleMotion();
        expect(log, ['Share']);
        log.clear();

        await tester.pumpWidget(build(enabled: false));
        await tester.settleMotion();
        finger = await _hold(tester, share);
        expect(_shown(tester), 'Share');
        expect(_textColor(tester, 'Share').a, lessThan(plain.a / 3));
        await _slide(tester, finger, share, const Offset(201, 437));
        await _frames(tester, 0.2);
        expect(_card, findsNothing);
        await finger.up();
        await tester.settleMotion();

        finger = await _hold(tester, flag);
        expect(_textColor(tester, 'Flag'), plain);
        await _slide(tester, finger, flag, share);
        expect(_shown(tester), 'Share');
        await finger.up();
        await tester.settleMotion();
        expect(_card, findsNothing);
        expect(log, isEmpty);
      });
    }

    testWidgets('the button of the overflow menu shows its card and opens the '
        'menu', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              trailing: [
                for (var index = 0; index < 12; index++) item('Item $index'),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.settleMotion();
      final finger = await _hold(
        tester,
        tester.getCenter(find.bySemanticsLabel('More')),
      );
      expect(_shown(tester), 'More');
      await finger.up();
      await tester.settleMotion();
      expect(_card, findsNothing);
      expect(find.text('Item 11'), findsOneWidget);
    });

    testWidgets("an app's own control in a bar shows the card it is given", (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              trailing: [
                GlassBarItem.custom(
                  child: GlassLargeContentViewer(
                    title: 'Day',
                    child: GestureDetector(
                      onTap: () => log.add('Day'),
                      child: const ColoredBox(
                        key: Key('day'),
                        color: Color(0xFF3478F6),
                        child: SizedBox.square(dimension: 44),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.settleMotion();
      final finger = await _hold(
        tester,
        tester.getCenter(find.byKey(const Key('day'))),
      );
      expect(_shown(tester), 'Day');
      await finger.up();
      await tester.settleMotion();
      expect(_card, findsNothing);
      expect(log, ['Day']);
    });

    testWidgets('a text button shows its text alone', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              trailing: [
                GlassBarItem(label: const Text('Edit'), onPressed: () {}),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.settleMotion();
      final finger = await _hold(tester, tester.getCenter(find.text('Edit')));
      expect(_shown(tester), 'Edit');
      final card = _cardRect(tester);
      final title = tester.getRect(
        find.descendant(of: _card, matching: find.text('Edit')),
      );
      expect(title.center, card.center);
      await finger.up();
      await tester.settleMotion();
    });

    testWidgets('the back button shows its chevron and what is read for it, '
        'and its lift goes back', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _app(
          navigatorKey: navigator,
          const GlassPageScaffold(
            navigationBar: GlassNavigationBar(title: Text('Inbox')),
            child: Text('First'),
          ),
        ),
      );
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (context) => const GlassPageScaffold(
            navigationBar: GlassNavigationBar(title: Text('Letter')),
            child: Text('Second'),
          ),
        ),
      );
      await tester.settleMotion();
      final finger = await _hold(
        tester,
        tester.getCenter(find.backButton()),
      );
      expect(_shown(tester), 'Inbox');
      expect(
        find.descendant(of: _card, matching: find.byType(GlassBackChevron)),
        findsOneWidget,
      );
      await finger.up();
      await tester.settleMotion();
      expect(_card, findsNothing);
      expect(find.text('First'), findsOneWidget);
      expect(find.text('Second'), findsNothing);
    });

    group('that stand beside something', () {
      const names = ['Share', 'Flag', 'Mark', 'Sort', 'Print', 'Move'];
      Widget page() => GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          trailing: [for (final name in names.take(3)) item(name)],
        ),
        toolbar: GlassToolbar(
          items: [for (final name in names.skip(3)) item(name)],
        ),
        child: const SizedBox.expand(),
      );

      Future<void> showsEach(
        WidgetTester tester,
        Map<String, Offset> places,
      ) async {
        for (final MapEntry(key: name, value: at) in places.entries) {
          final finger = await _hold(tester, at);
          expect(_shown(tester), name);
          await finger.up();
          await tester.settleMotion();
          expect(_card, findsNothing);
          expect(log, [name]);
          log.clear();
        }
      }

      for (final direction in TextDirection.values) {
        final side = direction == TextDirection.ltr ? 'left' : 'right';
        testWidgets('a sidebar on the $side show the card of the button under '
            'the finger', (tester) async {
          GlassTestWindows.iPadFull.apply(tester);
          await tester.pumpWidget(
            _app(
              direction: direction,
              GlassTabScaffold(
                tabs: [
                  for (final name in _names)
                    GlassTab(
                      id: name,
                      icon: const SizedBox.square(dimension: 24),
                      label: Text(name),
                      builder: (context) => page(),
                    ),
                ],
              ),
            ),
          );
          await tester.settleMotion();
          await showsEach(tester, {
            for (final name in names) name: glyph(tester, name),
          });
        });

        testWidgets('a primary column on the $side show the card of the button '
            'under the finger', (tester) async {
          GlassTestWindows.iPadFull.apply(tester);
          await tester.pumpWidget(
            _app(
              direction: direction,
              GlassSplitView(
                primary: const SizedBox.expand(),
                secondary: page(),
              ),
            ),
          );
          await tester.settleMotion();
          await showsEach(tester, {
            for (final name in names) name: glyph(tester, name),
          });
        });
      }

      testWidgets('a column on the left show the card of the button under the '
          'finger', (tester) async {
        duoCoverCameraLeft.window.apply(tester);
        tester.platformDispatcher.textScaleFactorTestValue = 53 / 17;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        GlassBarItem text(String name) =>
            GlassBarItem(label: Text(name), onPressed: () => log.add(name));
        await tester.pumpWidget(
          duoApp(
            GlassPageScaffold(
              navigationBar: GlassNavigationBar(
                leading: [text('Cancel')],
                trailing: [text('Done'), item('Share')],
              ),
              toolbar: GlassToolbar(items: [item('Flag'), item('Mark')]),
              child: const SizedBox.expand(),
            ),
            duoCoverCameraLeft,
          ),
        );
        await tester.settleMotion();
        await showsEach(tester, {
          for (final name in ['Cancel', 'Done'])
            name: tester.getCenter(find.text(name)),
          for (final name in ['Share', 'Flag', 'Mark'])
            name: glyph(tester, name),
        });
      });
    });

    testWidgets('a bar whose page goes while its card is up takes the card '
        'with it', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(
            navigationBar: GlassNavigationBar(trailing: [item('Share')]),
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.settleMotion();
      final finger = await _hold(tester, glyph(tester, 'Share'));
      expect(_shown(tester), 'Share');
      await tester.pumpWidget(_app(const SizedBox.expand()));
      await tester.settleMotion();
      expect(_card, findsNothing);
      await finger.up();
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
    });
  });

  group('the segments of a selector', () {
    var picked = <int>[];
    setUp(() => picked = []);

    const names = ['Day', 'Week', 'Year'];
    const labels = <Widget>[
      Text('Day'),
      Text('Week'),
      SizedBox.square(key: Key('glyph Year'), dimension: 20),
    ];

    Widget segments({bool momentary = false}) {
      var value = 0;
      return StatefulBuilder(
        builder: (context, setState) => Center(
          child: SizedBox(
            width: 300,
            child: RawGlassSelector(
              itemCount: 3,
              layout: SegmentedSelectorLayout(momentary: momentary),
              selectedIndex: momentary ? null : value,
              onChanged: (next) {
                picked.add(next);
                setState(() => value = next);
              },
              itemBuilder: (context, item) => labels[item.index],
              largeContentBuilder: (context, index) =>
                  LargeContentCard.of(labels[index], title: names[index]),
              builder: (context, details) => details.items(),
            ),
          ),
        ),
      );
    }

    Offset segment(WidgetTester tester, int index) {
      final rect = tester.getRect(find.byType(RawGlassSelector));
      return Offset(
        rect.left + rect.width * (index + 0.5) / 3,
        rect.center.dy,
      );
    }

    testWidgets('a held segment shows its text or its glyph, and the card '
        'follows the finger', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_app(segments()));
      await tester.settleMotion();
      final finger = await _hold(tester, segment(tester, 0));
      expect(_shown(tester), 'Day');
      await _slide(tester, finger, segment(tester, 0), segment(tester, 1));
      expect(_shown(tester), 'Week');
      await _slide(tester, finger, segment(tester, 1), segment(tester, 2));
      expect(_shown(tester), 'Year');
      expect(
        find.descendant(
          of: _card,
          matching: find.byKey(const Key('glyph Year')),
        ),
        findsOneWidget,
      );
      await finger.up();
      await tester.settleMotion();
      expect(_card, findsNothing);
      expect(picked, [2]);
    });

    for (final direction in TextDirection.values) {
      testWidgets('the lift selects the segment the card shows, wherever the '
          'touch began, ${direction.name}', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        for (var from = 0; from < 3; from++) {
          for (var to = 0; to < 3; to++) {
            picked.clear();
            await tester.pumpWidget(
              _app(key: UniqueKey(), segments(), direction: direction),
            );
            await tester.settleMotion();
            final [start, end] = [
              for (final index in [from, to])
                segment(
                  tester,
                  direction == TextDirection.ltr ? index : 2 - index,
                ),
            ];
            final finger = await _hold(tester, start);
            await _slide(tester, finger, start, end);
            expect(_shown(tester), names[to]);
            await finger.up();
            await tester.settleMotion();
            expect(_card, findsNothing);
            expect(picked, to == 0 ? isEmpty : [to], reason: '$from to $to');
          }
        }
      });
    }

    testWidgets('a segment that selects nothing shows its card too', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_app(segments(momentary: true)));
      await tester.settleMotion();
      final finger = await _hold(tester, segment(tester, 1));
      expect(_shown(tester), 'Week');
      await finger.up();
      await tester.settleMotion();
      expect(_card, findsNothing);
      expect(picked, [1]);
    });

    testWidgets('a finger past the press reach hides the card', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_app(segments()));
      await tester.settleMotion();
      final at = segment(tester, 1);
      final finger = await _hold(tester, at);
      expect(_shown(tester), 'Week');
      await _slide(tester, finger, at, at + const Offset(0, 200));
      await _frames(tester, 0.3);
      expect(_card, findsNothing);
      await finger.up();
      await tester.settleMotion();
      expect(picked, isEmpty);
    });

    testWidgets('a list that scrolls under the finger shows nothing', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(
          ListView(
            children: [
              const SizedBox(height: 300),
              segments(),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      );
      await tester.settleMotion();
      final at = segment(tester, 1);
      final finger = await tester.startGesture(at);
      await _slide(tester, finger, at, at - const Offset(0, 80));
      await _frames(tester, 1);
      expect(_card, findsNothing);
      await finger.up();
      await tester.settleMotion();
      expect(picked, isEmpty);
    });
  });

  group('GlassLargeContentViewer', () {
    testWidgets('shows its card while its child is held, and the child '
        'answers the lift', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      var pressed = 0;
      await tester.pumpWidget(
        _app(
          Center(
            child: GlassLargeContentViewer(
              title: 'Day',
              child: GlassButton(
                onPressed: () => pressed++,
                child: const Text('12'),
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final finger = await _hold(tester, tester.getCenter(find.text('12')));
      expect(_shown(tester), 'Day');
      expect(pressed, 0);
      await finger.up();
      await tester.settleMotion();
      expect(_card, findsNothing);
      expect(pressed, 1);
    });

    testWidgets('leaves a small control its 44 points', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      for (final scaler in [TextScaler.noScaling, _largest]) {
        var taps = 0;
        await tester.pumpWidget(
          _app(
            textScaler: scaler,
            Center(
              child: GlassLargeContentViewer(
                title: 'Day',
                child: RawGlassButton(
                  onPressed: () => taps++,
                  builder: (context, details) => details.label,
                  child: const SizedBox.square(key: Key('own'), dimension: 20),
                ),
              ),
            ),
          ),
        );
        await tester.settleMotion();
        final box = tester.getRect(find.byKey(const Key('own')));
        await tester.tapAt(box.topCenter - const Offset(0, 11));
        await tester.settleMotion();
        expect(taps, 1);
        await tester.tapAt(box.topCenter - const Offset(0, 13));
        await tester.settleMotion();
        expect(taps, 1);
      }
    });

    testWidgets('keeps a menu that a hold opens closed until the card is '
        'gone', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(
          const Center(
            child: GlassLargeContentViewer(
              title: 'Sort',
              child: GlassMenuAnchor(
                semanticLabel: 'Sort',
                menuChildren: [GlassMenuItem(title: 'By name')],
                child: SizedBox.square(key: Key('source'), dimension: 60),
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final finger = await _hold(
        tester,
        tester.getCenter(find.byKey(const Key('source'))),
        seconds: 1.1,
      );
      expect(_shown(tester), 'Sort');
      expect(find.text('By name'), findsNothing);
      await _frames(tester, 0.17);
      expect(_card, findsNothing);
      expect(find.text('By name'), findsNothing);
      await _frames(tester, 0.08);
      expect(find.text('By name'), findsOneWidget);
      await finger.up();
      await tester.settleMotion();
    });

    testWidgets('a button of Flutter inside keeps its tap', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      var taps = 0;
      await tester.pumpWidget(
        _app(
          Center(
            child: GlassLargeContentViewer(
              title: 'Day',
              child: GestureDetector(
                onTap: () => taps++,
                child: const ColoredBox(
                  key: Key('own'),
                  color: Color(0xFF3478F6),
                  child: SizedBox.square(dimension: 60),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final at = tester.getCenter(find.byKey(const Key('own')));
      await tester.tapAt(at);
      await tester.settleMotion();
      expect(taps, 1);
      final finger = await _hold(tester, at);
      expect(_shown(tester), 'Day');
      await finger.up();
      await tester.settleMotion();
      expect(_card, findsNothing);
      expect(taps, 2);
    });

    testWidgets('shows nothing without an overlay above', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: GlassTestScope(
            child: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: _largest),
                child: const Center(
                  child: GlassLargeContentViewer(
                    title: 'Day',
                    child: SizedBox.square(key: Key('own'), dimension: 60),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final finger = await _hold(
        tester,
        tester.getCenter(find.byKey(const Key('own'))),
      );
      expect(_card, findsNothing);
      await finger.up();
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
    });

    testWidgets('needs a title or an icon', (tester) async {
      expect(
        () => GlassLargeContentViewer(
          icon: tester.view.physicalSize.isEmpty ? const SizedBox() : null,
          child: const SizedBox(),
        ),
        throwsAssertionError,
      );
    });
  });

  group('the card', () {
    Widget viewer({String? title = 'Day', Widget? icon}) => Center(
      child: GlassLargeContentViewer(
        title: title,
        icon: icon,
        child: const SizedBox.square(key: Key('own'), dimension: 60),
      ),
    );

    Future<TestGesture> hold(WidgetTester tester) => _hold(
      tester,
      tester.getCenter(find.byKey(const Key('own'))),
    );

    testWidgets('has the size and the place of its glyph measured at each '
        'accessibility size', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      const glyph = SizedBox.square(key: Key('large'), dimension: 24);
      for (final (body, title, size, center) in [
        (28, 'A', const Size.square(220), 87.7),
        (33, 'A', const Size.square(220), 87.7),
        (40, 'A', const Size.square(220), 85.7),
        (47, 'A', const Size.square(220), 79.7),
        (53, 'A', const Size.square(220), 74.0),
        (53, 'ab cd', const Size.square(284.3), null),
        (53, 'ab cd ef', const Size(306, 352.3), null),
      ]) {
        await tester.pumpWidget(
          _app(
            viewer(title: title, icon: glyph),
            textScaler: TextScaler.linear(body / 17),
            // The lines of iOS's font, taller than the test font's.
            theme: const GlassThemeData(
              textTheme: GlassTextTheme(title1: TextStyle(height: 1.193)),
            ),
          ),
        );
        await tester.settleMotion();
        final finger = await hold(tester);
        final card = _cardRect(tester);
        expect(card.width, closeTo(size.width, 0.5), reason: '$body $title');
        expect(card.height, closeTo(size.height, 2), reason: '$body $title');
        final large = tester.getRect(find.byKey(const Key('large')));
        if (center != null) {
          expect(large.center.dy - card.top, closeTo(center, 0.5));
        }
        await finger.up();
        await tester.settleMotion();
      }
    });

    testWidgets('of a title or a glyph alone holds it in the middle', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      const glyph = SizedBox.square(key: Key('large'), dimension: 24);
      for (final (page, content, size) in [
        (viewer(title: 'Edit'), find.text('Edit'), 4 * 58 + 36.0),
        (
          viewer(title: null, icon: glyph),
          find.byKey(const Key('large')),
          220.0,
        ),
      ]) {
        await tester.pumpWidget(_app(page));
        await tester.settleMotion();
        final finger = await hold(tester);
        final card = _cardRect(tester);
        expect(card.size, Size.square(size));
        expect(tester.getRect(content).center, card.center);
        await finger.up();
        await tester.settleMotion();
      }
    });

    testWidgets('a long title wraps in the window, and what still does not fit '
        'shrinks', (tester) async {
      for (final window in [
        GlassTestWindows.iPhone,
        GlassTestWindows.iPhoneLandscape,
      ]) {
        window.apply(tester);
        await tester.pumpWidget(
          _app(
            viewer(
              title: 'Mark every letter of the thread as read',
              icon: const SizedBox.square(dimension: 24),
            ),
          ),
        );
        await tester.settleMotion();
        final finger = await hold(tester);
        final card = _cardRect(tester);
        final area = Offset.zero & window.size;
        expect(area.deflate(16).contains(card.topLeft), isTrue);
        expect(card.right, lessThanOrEqualTo(area.right - 16));
        expect(card.bottom, lessThanOrEqualTo(area.bottom - 16));
        expect(tester.takeException(), isNull);
        await finger.up();
        await tester.settleMotion();
      }
    });

    testWidgets('stands in the middle of the whole window with a keyboard up, '
        'and no lower than its margin over that', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      for (final (keyboard, center) in const [
        (290.0, 874 / 2),
        (336.0, 874 - 336 - 16 - 220 / 2),
      ]) {
        await tester.pumpWidget(
          _app(viewer(), keyboard: EdgeInsets.only(bottom: keyboard)),
        );
        final finger = await hold(tester);
        expect(_cardRect(tester).center, Offset(201, center));
        await finger.up();
        await tester.settleMotion();
      }
    });

    testWidgets(
      'shrinks into the room over a keyboard on a phone on its side',
      (
        tester,
      ) async {
        GlassTestWindows.iPhoneLandscape.apply(tester);
        await tester.pumpWidget(
          _app(viewer(), keyboard: const EdgeInsets.only(bottom: 200)),
        );
        final finger = await hold(tester);
        expect(_cardRect(tester).top, moreOrLessEquals(16));
        expect(_cardRect(tester).bottom, moreOrLessEquals(402 - 200 - 16));
        await finger.up();
        await tester.settleMotion();
      },
    );

    testWidgets('is neither read nor hit, and at rest draws no frames', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_app(viewer(title: 'Only in the card')));
      await tester.settleMotion();
      final finger = await hold(tester);
      expect(_card, findsOneWidget);
      expect(find.bySemanticsLabel('Only in the card'), findsNothing);
      expect(_card.hitTestable(), findsNothing);
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
      await finger.up();
      await tester.settleMotion();
      expect(tester.binding.hasScheduledFrame, isFalse);
      semantics.dispose();
    });

    testWidgets('looks the same in the dark and under Increase Contrast', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final seen = <Object>{};
      for (final brightness in Brightness.values) {
        for (final contrast in [false, true]) {
          await tester.pumpWidget(
            _app(
              viewer(),
              traits: GlassTraitsOverrideData(
                brightness: brightness,
                highContrast: contrast,
              ),
            ),
          );
          await tester.settleMotion();
          final finger = await hold(tester);
          final fill = tester.widget<GlassBackdropFill>(_fill);
          seen.add((
            Object.hashAll(fill.matrix),
            fill.fallback,
            fill.blur,
            _textColor(tester, 'Day'),
          ));
          await finger.up();
          await tester.settleMotion();
        }
      }
      expect(seen, hasLength(1));
    });

    testWidgets('lets what lies under it through, blurred, from the first '
        'frame of its fade', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      const stripe = 16.0;
      final screen = GlobalKey();
      Widget page(Color even, Color odd) => _app(
        renderer: const LiquidGlassRenderer(),
        screen: screen,
        Stack(
          children: [
            Positioned.fill(
              child: Column(
                children: [
                  for (var index = 0; index < 874 / stripe; index++)
                    Flexible(
                      child: ColoredBox(
                        color: index.isEven ? even : odd,
                        child: const SizedBox.expand(),
                      ),
                    ),
                ],
              ),
            ),
            viewer(title: 'A'),
          ],
        ),
      );
      const black = Color(0xFF000000);
      const white = Color(0xFFFFFFFF);
      // Down the card, clear of its title and its corners.
      Future<List<int>> levels() async {
        final pixels = await boundaryPixels(tester, find.byKey(screen));
        final card = _cardRect(tester);
        return [
          for (var y = card.top + 40; y < card.bottom - 40; y++)
            pixels.at(Offset(card.left + 6, y)).g,
        ];
      }

      for (final (even, odd, level) in [
        (black, black, 197),
        (white, white, 245),
        (black, white, 221),
      ]) {
        await tester.pumpWidget(page(even, odd));
        await tester.settleMotion();
        final finger = await tester.startGesture(
          tester.getCenter(find.byKey(const Key('own'))),
        );
        await _frames(tester, 0.2);
        expect(_opacity(tester), inExclusiveRange(0.2, 0.9));
        final (low, high) = level == 197 ? (0, 197) : (221, 255);
        if (even == odd) {
          for (final value in await levels()) {
            expect(value, inInclusiveRange(low, high));
          }
        }
        await _frames(tester, 0.2);
        for (final value in await levels()) {
          expect(value, closeTo(level, 5), reason: '$even $odd');
        }
        await finger.up();
        await tester.settleMotion();
      }
    });

    testWidgets('is opaque under Reduce Transparency', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(
          viewer(),
          traits: const GlassTraitsOverrideData(reduceTransparency: true),
        ),
      );
      final finger = await hold(tester);
      expect(find.byType(LiquidGlassBackdropFilter), findsNothing);
      expect(
        tester.widget<GlassBackdropFill>(_fill).fallback,
        const Color(0xFFDEDEDE),
      );
      await finger.up();
      await tester.settleMotion();
    });

    testWidgets('fades under Reduce Motion as well', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(
          viewer(),
          traits: const GlassTraitsOverrideData(reduceMotion: true),
        ),
      );
      final finger = await hold(tester);
      expect(_opacity(tester), 1);
      await finger.up();
      await _frames(tester, 0.05);
      expect(_opacity(tester), inExclusiveRange(0, 1));
      await tester.settleMotion();
      expect(_card, findsNothing);
    });

    testWidgets('leaves nothing moving where its control goes while it is up', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      for (final (page, at) in [
        (viewer(), () => tester.getCenter(find.byKey(const Key('own')))),
        (const _Tabs(), () => _tab(tester, 'Mail')),
        (
          GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              trailing: [
                GlassBarItem(
                  icon: const SizedBox.square(key: Key('own'), dimension: 24),
                  semanticLabel: 'Share',
                  onPressed: () {},
                ),
              ],
            ),
            child: const SizedBox.expand(),
          ),
          () => tester.getCenter(find.byKey(const Key('own'))),
        ),
      ]) {
        await tester.pumpWidget(_app(key: UniqueKey(), page));
        await tester.settleMotion();
        final finger = await _hold(tester, at());
        expect(_card, findsOneWidget);
        await tester.pumpWidget(const SizedBox.expand());
        await tester.pump(glassPumpStep);
        expect(tester.binding.transientCallbackCount, 0);
        await finger.up();
      }
    });

    testWidgets('leaves a glyph that is matched to another view its identity', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final names = MotionNamespace(debugLabel: 'test');
      var painted = 0;
      final glyph = Matched(
        id: 'glyph',
        namespace: names,
        child: Builder(
          builder: (context) => CustomPaint(
            key: const Key('matched'),
            size: const Size.square(24),
            painter: PaintProbe(() {
              if (context.findAncestorWidgetOfExactType<LargeContentCard>() ==
                  null) {
                painted++;
              }
            }),
          ),
        ),
      );
      for (final page in [
        Center(
          child: GlassLargeContentViewer(icon: glyph, child: glyph),
        ),
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            trailing: [
              GlassBarItem(
                icon: glyph,
                semanticLabel: 'Share',
                onPressed: () {},
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ]) {
        await tester.pumpWidget(_app(key: UniqueKey(), page));
        await tester.settleMotion();
        final own = find.byKey(const Key('matched'));
        final at = tester.getRect(own);
        final finger = await tester.startGesture(at.center);
        while (_card.evaluate().isEmpty) {
          await tester.pump(glassPumpStep);
        }
        final large = find.descendant(of: _card, matching: own);
        final shown = tester.getRect(large);
        expect(shown.center.dx, moreOrLessEquals(_cardRect(tester).center.dx));
        await _frames(tester, 0.5);
        expect(tester.getRect(large), shown);
        painted = 0;
        await repaint(tester, own);
        expect(painted, 1);
        await finger.up();
        await tester.settleMotion();
        expect(tester.getRect(own), at);
      }
    });

    testWidgets('goes with the text size that shows it', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_app(viewer()));
      final finger = await hold(tester);
      expect(_card, findsOneWidget);
      await tester.pumpWidget(_app(viewer(), textScaler: TextScaler.noScaling));
      await finger.up();
      await tester.settleMotion();
      expect(_card, findsNothing);
      final again = await hold(tester);
      expect(_card, findsNothing);
      await again.up();
      await tester.settleMotion();
    });
  });
}
