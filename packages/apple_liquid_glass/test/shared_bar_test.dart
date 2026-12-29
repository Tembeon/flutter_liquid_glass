import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_navigators.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'conformance/harness.dart' show globalRect;
import 'motion/fixtures/work_meter.dart';
import 'presentations/support.dart' show backGesture, backTo;
import 'support/bar_items.dart';

Widget _app(
  GlobalKey<NavigatorState> navigator,
  Widget home, {
  GlassTestKeyboard? keyboardReader,
}) => WidgetsApp(
  navigatorKey: navigator,
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(padding: const EdgeInsets.only(top: 62, bottom: 34)),
    child: GlassTestScope(
      keyboardReader: keyboardReader,
      child: child!,
    ),
  ),
  home: home,
);

Widget _page(String title, {List<GlassBarEntry> trailing = const []}) =>
    GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: Text(title),
        trailing: trailing,
      ),
      child: const ColoredBox(color: Color(0xFFFFFFFF)),
    );

PageRoute<void> _foreign({RouteSettings? settings}) => PageRouteBuilder<void>(
  settings: settings,
  pageBuilder: (_, _, _) => const ColoredBox(color: Color(0xFFFFFFFF)),
  transitionsBuilder: (_, animation, _, child) =>
      FadeTransition(opacity: animation, child: child),
);

class const _BarPage(String name, {super.key}) extends Page<void> {
  this : super(name: name);

  @override
  Route<void> createRoute(BuildContext context) => switch (name) {
    'Foreign' => _foreign(settings: this),
    'Dialog' => RawDialogRoute<void>(
      settings: this,
      pageBuilder: (_, _, _) => const Center(child: Text('Dialog')),
    ),
    final name => GlassPageRoute<void>(
      settings: this,
      builder: (_) => _page(name!, trailing: [barIcon(name)]),
    ),
  };
}

// What a screen reader says, in the order it reads.
List<String> _spoken(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.label.isNotEmpty) node.label,
];

class const _Reads(final TextDirection direction)
    extends LocalizationsDelegate<WidgetsLocalizations> {
  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      SynchronousFuture(_Localizations(direction));

  @override
  bool shouldReload(_Reads old) => direction != old.direction;
}

class const _Localizations(@override final TextDirection textDirection)
    extends DefaultWidgetsLocalizations;

// The view of a navigator's navigation bar; its toolbar has a view of its
// own.
final _navigationBar = find.byWidgetPredicate(
  (widget) => widget is GlassBarView && widget.kind != GlassBarKind.toolbar,
);

// The opacity of each glass body the navigation bar's islands draw now,
// leaving ones included, under the fade of the bar's band.
List<double> _barBodies(WidgetTester tester) {
  final containers = find.descendant(
    of: _navigationBar,
    matching: find.byType(GlassContainer),
  );
  final probes = tester.probeGlassContainers(containers);
  return [
    for (final (i, element) in containers.evaluate().indexed)
      for (final body in probes[i].bodies)
        if (body.frame.rect != Rect.zero) body.opacity * _fadeAbove(element),
  ];
}

// Where each union body of the navigation bar's islands draws now, its
// lift's scale included, in global coordinates.
List<Rect> _barUnions(WidgetTester tester) => [
  for (final probe in tester.probeGlassContainers(
    find.descendant(of: _navigationBar, matching: find.byType(GlassContainer)),
  ))
    for (final body in probe.unions)
      if (body.frame.rect != null && body.isShown) body.scaledRect,
];

double _fadeAbove(Element element) {
  var fade = 1.0;
  element.visitAncestorElements((ancestor) {
    if (ancestor.widget case MotionTransition(:final opacity?)) {
      fade *= opacity.value;
    }
    return ancestor.widget is! GlassBarView;
  });
  return fade;
}

void main() {
  testWidgets("a navigator's toolbar stays at the bottom under the keyboard "
      "as the platform announces it and once it rests, as UIKit's does "
      '(toolbar passport, which height when)', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final reader = GlassTestKeyboard();
    await tester.pumpWidget(
      _app(
        GlobalKey<NavigatorState>(),
        GlassPageScaffold(
          toolbar: GlassToolbar(items: [barIcon('edit')]),
          child: const ColoredBox(color: Color(0xFFFFFFFF)),
        ),
        keyboardReader: reader,
      ),
    );
    await tester.settleMotion();
    double item() => tester.getCenter(find.byKey(const Key('edit'))).dy;
    expect(item(), 874 - 28 - 24);
    reader.announce(
      const GlassKeyboard(
        phase: GlassKeyboardPhase.showing,
        restHeight: 336,
        duration: Duration(milliseconds: 250),
      ),
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 40 * 3);
    await tester.pump();
    expect(item(), 874 - 28 - 24);
    tester.view.viewInsets = const FakeViewPadding(bottom: 336 * 3);
    await tester.settleMotion();
    expect(item(), 874 - 28 - 24);
  });

  testWidgets('a navigator that starts with two glass pages shows the top '
      "page's bar with a back button to the one below", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, child) => GlassTestScope(
          child: Navigator(
            onGenerateInitialRoutes: (navigator, name) => [
              GlassPageRoute<void>(builder: (_) => _page('Home')),
              GlassPageRoute<void>(
                builder: (_) => _page('Next', trailing: [barIcon('share')]),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.settleMotion();
    expect(find.bySemanticsLabel('Home'), findsOneWidget);
    expect(tester.getCenter(find.byKey(const Key('share'))).dx, 364);
    semantics.dispose();
  });

  testWidgets('the title of a route names a page whose bar is yet to be laid '
      'out', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, child) => GlassTestScope(
          child: Navigator(
            onGenerateInitialRoutes: (navigator, name) => [
              GlassPageRoute<void>(builder: (_) => _page('Home')),
              GlassPageRoute<void>(
                title: 'Inbox',
                builder: (_) =>
                    LayoutBuilder(builder: (_, _) => _page('Not built')),
              ),
              GlassPageRoute<void>(builder: (_) => _page('Next')),
            ],
          ),
        ),
      ),
    );
    await tester.settleMotion();
    expect(find.text('Not built', skipOffstage: false), findsNothing);
    expect(find.bySemanticsLabel('Inbox'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a large title in the bar of a page with a back button '
      'starts past the button', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, child) => GlassTestScope(
          child: Navigator(
            onGenerateInitialRoutes: (navigator, name) => [
              GlassPageRoute<void>(builder: (_) => _page('Home')),
              GlassPageRoute<void>(
                builder: (_) => const GlassPageScaffold(
                  navigationBar: GlassNavigationBar(
                    largeTitle: Text('Library'),
                    largeTitleInBar: true,
                  ),
                  child: ColoredBox(color: Color(0xFFFFFFFF)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final back = tester.getRect(find.bySemanticsLabel('Home'));
    final title = tester.getRect(find.text('Library'));
    expect(title.left, greaterThan(back.right));
    semantics.dispose();
  });

  testWidgets('leading items replace the back button, or follow it in a '
      'capsule of their own with leadingSupplementsBackButton', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final semantics = tester.ensureSemantics();
    Future<void> show({required bool supplements}) async {
      await tester.pumpWidget(
        WidgetsApp(
          key: ValueKey(supplements),
          color: const Color(0xFF000000),
          builder: (context, child) => GlassTestScope(
            child: Navigator(
              onGenerateInitialRoutes: (navigator, name) => [
                GlassPageRoute<void>(builder: (_) => _page('Home')),
                GlassPageRoute<void>(
                  builder: (_) => GlassPageScaffold(
                    navigationBar: GlassNavigationBar(
                      title: const Text('Next'),
                      leading: [barIcon('edit')],
                      leadingSupplementsBackButton: supplements,
                    ),
                    child: const ColoredBox(color: Color(0xFFFFFFFF)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.settleMotion();
    }

    await show(supplements: false);
    expect(find.bySemanticsLabel('Home'), findsNothing);
    final alone = tester.getCenter(find.byKey(const Key('edit'))).dx;

    await show(supplements: true);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Home')),
      isSemantics(isButton: true),
    );
    final back = tester.getSemantics(find.bySemanticsLabel('Home')).rect;
    final edit = tester.getCenter(find.byKey(const Key('edit'))).dx;
    expect(edit, greaterThan(alone + back.width));
    semantics.dispose();
  });

  testWidgets("a page-based navigator shows the top page's bar with a back "
      'button to the page under it, from its first pages and after pages it '
      'adds or removes in one update', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final semantics = tester.ensureSemantics();
    final names = ValueNotifier<List<String>>(['Home', 'Inbox']);
    addTearDown(names.dispose);
    void expectBackTo(String below) => expect(
      tester.getSemantics(find.bySemanticsLabel(below)),
      isSemantics(isButton: true),
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, child) => GlassTestScope(
          child: ValueListenableBuilder<List<String>>(
            valueListenable: names,
            builder: (context, shown, _) => Navigator(
              pages: [for (final name in shown) _NamedPage(name)],
              onDidRemovePage: (page) =>
                  names.value = [...names.value]..remove(page.name),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    expectBackTo('Home');

    names.value = ['Home', 'Inbox', 'Thread', 'Reply'];
    await tester.settleMotion();
    expect(find.bySemanticsLabel('Reply'), findsOneWidget);
    expectBackTo('Thread');

    names.value = ['Home', 'Inbox'];
    await tester.settleMotion();
    expect(find.bySemanticsLabel('Inbox'), findsOneWidget);
    expectBackTo('Home');
    semantics.dispose();
  });

  testWidgets('pages share one bar: its capsules stay while the page '
      'slides, and the pushed page gets a back button named after the page '
      'below', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(navigator, _page('Home', trailing: [barIcon('plus')])),
    );
    await tester.pump();
    expect(_navigationBar, findsOneWidget);
    expect(tester.getCenter(find.byKey(const Key('plus'))).dx, 364);

    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => _page('Next', trailing: [barIcon('share')]),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpMotionFrames(4);
    expect(_navigationBar, findsOneWidget);
    expect(
      tester.getCenter(find.text('Next')).dx,
      greaterThan(201),
      reason: 'the page is still sliding in',
    );
    await tester.settleMotion();
    expect(_navigationBar, findsOneWidget);
    expect(tester.getCenter(find.byKey(const Key('share'))).dx, 364);
    expect(find.byKey(const Key('plus')), findsNothing);
    final back = find.bySemanticsLabel('Home');
    expect(back, findsOneWidget);
    final backRect = globalRect(tester, tester.getSemantics(back));
    expect(backRect.left, closeTo(16, 0.01));

    await tester.tapAt(backRect.center);
    await tester.settleMotion();
    expect(find.text('Next'), findsNothing);
    expect(tester.getCenter(find.byKey(const Key('plus'))).dx, 364);
    expect(
      find.bySemanticsLabel('Home'),
      findsOneWidget,
      reason: 'the title alone: the back button left',
    );
  });

  testWidgets('a pop in the same frame as the push waits for it: the page '
      'and the bar come in in full, then go back from rest, as iOS queues '
      'them', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(navigator, _page('Home', trailing: [barIcon('plus')])),
    );
    await tester.pump();
    String? result;
    unawaited(
      navigator.currentState!
          .push(
            GlassPageRoute<String>(
              builder: (_) => KeyedSubtree(
                key: const Key('next'),
                child: _page('Next', trailing: [barIcon('share')]),
              ),
            ),
          )
          .then((value) => result = value),
    );
    navigator.currentState!.pop('done');
    await tester.pump();
    final next = find.byKey(const Key('next'));
    // The bar where the page stands nearest full screen.
    var nearest = double.infinity;
    Rect? share;
    Rect? plus;
    var frames = 0;
    for (; frames < 150 && next.evaluate().isNotEmpty; frames++) {
      await tester.pump(glassPumpStep);
      if (next.evaluate().isEmpty) break;
      final left = tester.getRect(next).left;
      if (left.abs() < nearest) {
        nearest = left.abs();
        share = tester.getRect(find.byKey(const Key('share')));
        plus = tester.getRect(find.byKey(const Key('plus')));
      }
    }
    expect(nearest, lessThan(0.5), reason: 'the push ran in full');
    expect(share!.center.dx, moreOrLessEquals(364, epsilon: 0.5));
    expect(share.width, moreOrLessEquals(22, epsilon: 0.5));
    expect(plus!.width, lessThan(5), reason: 'the bar left the page below');
    expect(frames, greaterThan(40), reason: 'the pop ran after the push');
    await tester.settleMotion();
    expect(next, findsNothing);
    expect(tester.getSize(find.byKey(const Key('plus'))).width, 22);
    expect(result, 'done');
  });

  testWidgets('a page pushed while the page below goes back takes the back '
      'button that was leaving, in one place, named after the page below', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(navigator, _page('Home')));
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(builder: (_) => _page('First')),
      ),
    );
    await tester.settleMotion();
    navigator.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(builder: (_) => _page('Second')),
      ),
    );
    await tester.pump();
    await tester.pump(glassPumpStep);
    expect(tester.takeException(), isNull);
    await tester.settleMotion();
    expect(find.text('First'), findsNothing);
    expect(find.text('Second'), findsOneWidget);
    final back = find.bySemanticsLabel('Home');
    expect(back, findsOneWidget);
    expect(
      globalRect(tester, tester.getSemantics(back)).left,
      closeTo(16, 0.01),
    );
    expect(
      _barBodies(tester),
      [1.0],
      reason: 'one glass body, as a push from rest leaves the bar',
    );
    expect(_barUnions(tester), [const Rect.fromLTRB(16, 62, 60, 106)]);
  });

  testWidgets('pages pushed at once bring in what the page below has not as '
      'one page does', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(navigator, _page('Home')));
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester)..sample();
    for (final title in ['Middle', 'Top']) {
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(builder: (_) => _page(title)),
        ),
      );
    }
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(glassPumpStep);
      probe.sample();
    }
    expect(probe.takeJumps(), isEmpty);
    expect(find.text('Top'), findsOneWidget);
    expect(find.text('Home'), findsNothing);
  });

  testWidgets('an item that joins a bar as its page is popped off one without '
      'a bar leaves with it, though the page under goes too', (tester) async {
    const size = Size(320, 700);
    const GlassTestWindow('narrow', size: size).apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final large = ValueNotifier(false);
    addTearDown(large.dispose);
    await tester.pumpWidget(_app(navigator, const SizedBox.expand()));
    unawaited(
      showGlassSheet<void>(
        context: navigator.currentState!.overlay!.context,
        builder: (_) => const Text('sheet'),
      ),
    );
    await tester.settleMotion();
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          // An inline title with a menu leaves the last item no room, which
          // then stands in the overflow menu.
          builder: (_) => ValueListenableBuilder(
            valueListenable: large,
            builder: (_, large, _) => GlassPageScaffold(
              navigationBar: GlassNavigationBar(
                title: large ? null : const Text('A page'),
                largeTitle: large ? const Text('A page') : null,
                titleMenu: large
                    ? null
                    : [GlassMenuItem(title: 'Move', onPressed: () {})],
                leading: [
                  GlassBarItem(label: const Text('Edit'), onPressed: () {}),
                ],
                trailing: [
                  GlassBarItem(label: const Text('Done'), onPressed: () {}),
                ],
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    large.value = true;
    await tester.pumpMotionFrames(2);
    navigator.currentState!.pop();
    await tester.pumpMotionFrames(6);
    navigator.currentState!.pop();
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a page without a bar slides the whole bar a width aside with '
      'it, out on its push and in on its pop; a page with one over it brings '
      'its bar in from the other side', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    var pressed = 0;
    await tester.pumpWidget(
      _app(
        navigator,
        _page(
          'Home',
          trailing: [barIcon('plus', onPressed: () => pressed++)],
        ),
      ),
    );
    await tester.pump();
    double x(String key) => tester.getCenter(find.byKey(Key(key))).dx;
    double page(String text) => tester.getCenter(find.text(text)).dx;

    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => const ColoredBox(
            color: Color(0xFFFFFFFF),
            child: Center(child: Text('Bare')),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpMotionFrames(4);
    // The page's progress is 1 - (x - 201) / 402; the bar stands that many
    // widths to the left.
    expect(page('Bare'), inExclusiveRange(201, 603));
    expect(x('plus'), closeTo(364 - (603 - page('Bare')), 0.5));
    // No finger reaches a bar on its way out.
    await tester.tapAt(tester.getCenter(find.byKey(const Key('plus'))));
    expect(pressed, 0);
    await tester.settleMotion();
    expect(find.byKey(const Key('plus')), findsNothing);

    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => _page('Next', trailing: [barIcon('share')]),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpMotionFrames(4);
    expect(page('Next'), inExclusiveRange(201, 603));
    expect(x('share'), closeTo(364 + page('Next') - 201, 0.5));
    await tester.settleMotion();
    expect(x('share'), 364);

    navigator.currentState!.pop();
    await tester.settleMotion();
    expect(find.byKey(const Key('share')), findsNothing);
    navigator.currentState!.pop();
    await tester.pump();
    await tester.pumpMotionFrames(4);
    expect(page('Bare'), inExclusiveRange(201, 603));
    expect(x('plus'), closeTo(364 - (603 - page('Bare')), 0.5));
    await tester.settleMotion();
    expect(x('plus'), 364);
  });

  Widget bare(String text) => ColoredBox(
    color: const Color(0xFFFFFFFF),
    child: Center(child: Text(text)),
  );

  testWidgets('several pages popped at once from one without a bar slide the '
      'bar of the page they uncover', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(navigator, _page('Home', trailing: [barIcon('plus')])),
    );
    for (final page in [
      _page('Middle', trailing: [barIcon('share')]),
      bare('Bare'),
    ]) {
      await tester.settleMotion();
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(builder: (_) => page),
        ),
      );
    }
    // Before the last push drew its first frame, so it runs in full and the
    // page below it leaves first.
    navigator.currentState!.popUntil((route) => route.isFirst);
    await tester.pump();
    await tester.pumpMotionFrames(4);
    expect(tester.takeException(), isNull);
    final page = tester.getCenter(find.text('Bare')).dx;
    expect(page, inExclusiveRange(201, 603));
    expect(
      tester.getCenter(find.byKey(const Key('plus'))).dx,
      closeTo(364 - (603 - page), 0.5),
    );
    await tester.settleMotion();
    expect(tester.getCenter(find.byKey(const Key('plus'))).dx, 364);
  });

  testWidgets('a page removed under one that slides its bar out leaves the '
      'bar of the page now below, laid out for the window it is in', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(navigator, _page('Home', trailing: [barIcon('plus')])),
    );
    final middle = GlassPageRoute<void>(
      builder: (_) => _page('Middle', trailing: [barIcon('share')]),
    );
    unawaited(navigator.currentState!.push(middle));
    await tester.settleMotion();
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(builder: (_) => bare('Bare')),
      ),
    );
    await tester.pump();
    await tester.pumpMotionFrames(4);
    navigator.currentState!.removeRoute(middle);
    await tester.pump();
    expect(tester.takeException(), isNull);
    double x(String key) => tester.getCenter(find.byKey(Key(key))).dx;
    double page() => tester.getCenter(find.text('Bare')).dx;
    expect(page(), inExclusiveRange(201, 603));
    expect(x('plus'), closeTo(364 - (603 - page()), 0.5));
    expect(find.byKey(const Key('share')), findsNothing);
    tester.view.physicalSize = const Size(320, 874) * 3;
    await tester.pump();
    expect(x('plus'), closeTo(282 - (480 - page()), 0.5));
    await tester.settleMotion();
    expect(find.byKey(const Key('plus')), findsNothing);
  });

  for (final (frames, later) in [(1, 'a frame'), (30, 'half a second')]) {
    testWidgets('the bar of a page over one that is not a glass page goes on '
        'to the first page as that is popped $later after it', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      final plus = barIcon('plus', key: const ValueKey('add'));
      await tester.pumpWidget(
        _app(navigator, _page('Home', trailing: [plus])),
      );
      await tester.settleMotion();
      for (final route in [
        _foreign(),
        GlassPageRoute<void>(
          builder: (_) =>
              _page('Top', trailing: [barIcon('gear'), barIcon('bell'), plus]),
        ),
      ]) {
        unawaited(navigator.currentState!.push(route));
        await tester.settleMotion();
      }
      final probe = GlassContinuityProbe(tester)..sample();
      navigator.currentState!.pop();
      for (var frame = 0; frame < 120; frame++) {
        if (frame == frames) {
          expect(find.text('Top'), findsOneWidget);
          navigator.currentState!.pop();
        }
        await tester.pump(glassPumpStep);
        probe.sample();
      }
      expect(probe.takeJumps(), isEmpty);
      expect(find.text('Top'), findsNothing);
      expect(tester.getCenter(find.byKey(const Key('plus'))).dx, 364);
    });
  }

  for (final (name, next) in [
    ('to a page put over it', ['Home', 'Foreign', 'Next']),
    ('to the first page', ['Home']),
  ]) {
    testWidgets('a bar on its way out goes on from where it is $name, though '
        'the page under its own is gone', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final names = ValueNotifier(['Home', 'Foreign', 'Middle', 'Top']);
      addTearDown(names.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: ValueListenableBuilder(
            valueListenable: names,
            builder: (context, names, _) => Navigator(
              pages: [
                for (final name in names) _BarPage(name, key: ValueKey(name)),
              ],
              transitionDelegate: const GlassStackTransitions(),
              onDidRemovePage: (_) {},
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final probe = GlassContinuityProbe(tester)..sample();
      Future<void> frames(int count) async {
        for (var frame = 0; frame < count; frame++) {
          await tester.pump(glassPumpStep);
          probe.sample();
        }
      }

      names.value = ['Home', 'Foreign'];
      await frames(5);
      names.value = next;
      await frames(90);
      expect(probe.takeJumps(), isEmpty);
      expect(tester.getCenter(find.byKey(Key(next.last))).dx, 364);
    });
  }

  testWidgets('pages popped at once draw a toolbar that goes past one whose '
      'items have no room', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    Widget page(String title, List<GlassBarEntry> items) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(title: Text(title)),
      toolbar: GlassToolbar(items: items),
      child: const ColoredBox(color: Color(0xFFFFFFFF)),
    );
    await tester.pumpWidget(_app(navigator, page('Home', [barIcon('plus')])));
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => page('Middle', [
            for (var i = 0; i < 9; i++) ...[
              barIcon('item $i'),
              const GlassBarSpacer(),
            ],
          ]),
        ),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(builder: (_) => page('Top', [barIcon('share')])),
      ),
    );
    await tester.settleMotion();
    navigator.currentState!.popUntil((route) => route.isFirst);
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.settleMotion();
    expect(find.byKey(const Key('plus')), findsOneWidget);
    expect(find.byKey(const Key('item 0')), findsNothing);
  });

  for (final (mode, given, shown) in [
    (GlassBackButtonDisplayMode.title, null, null),
    (GlassBackButtonDisplayMode.title, 'Root', 'Root'),
    (GlassBackButtonDisplayMode.minimal, null, null),
    (GlassBackButtonDisplayMode.minimal, 'Root', null),
  ]) {
    testWidgets('a ${mode.name} back button with ${given ?? 'no'} previous '
        'page title shows ${shown ?? 'the chevron alone'}', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final semantics = tester.ensureSemantics();
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(navigator, _page('Home')));
      await tester.pump();
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) => GlassPageScaffold(
              navigationBar: GlassNavigationBar(
                title: const Text('Next'),
                previousPageTitle: given,
                backButtonDisplayMode: mode,
                trailing: [barIcon('share')],
              ),
              child: const ColoredBox(color: Color(0xFFFFFFFF)),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final bar = _navigationBar;
      for (final text in ['Home', 'Back', 'Root']) {
        expect(
          find.descendant(of: bar, matching: find.text(text)),
          text == shown ? findsOneWidget : findsNothing,
        );
      }
      final name = switch (mode) {
        GlassBackButtonDisplayMode.title => given ?? 'Home',
        _ => 'Back',
      };
      final back = tester
          .getSemantics(find.bySemanticsLabel(name).last)
          .getSemanticsData();
      expect(back.flagsCollection.isButton, isTrue);
      if (shown == null) {
        final rect = globalRect(
          tester,
          tester.getSemantics(find.bySemanticsLabel(name).last),
        );
        expect(rect.left, closeTo(16, 0.01));
        expect(rect.width, lessThanOrEqualTo(44));
      }
      semantics.dispose();
    });
  }

  testWidgets('a back title wider than 250 points leaves the chevron alone', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(navigator, _page('Home')));
    for (final (given, shows) in [
      ('Back', true),
      (List.filled(40, 'W').join(), false),
    ]) {
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) => GlassPageScaffold(
              navigationBar: GlassNavigationBar(
                title: const Text('Next'),
                previousPageTitle: given,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      expect(
        find.descendant(of: _navigationBar, matching: find.text(given)),
        shows ? findsOneWidget : findsNothing,
      );
      navigator.currentState!.pop();
      await tester.settleMotion();
    }
  });

  testWidgets('a back title fits in the style it is drawn in', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTheme(
        data: const GlassThemeData(
          styles: [
            GlassNavigationBarStyle(
              itemStyle: GlassBarItemStyle(textStyle: TextStyle(fontSize: 40)),
            ),
          ],
        ),
        child: _app(navigator, _page('Home')),
      ),
    );
    final given = List.filled(12, 'W').join();
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Next'),
              previousPageTitle: given,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    expect(
      find.descendant(of: _navigationBar, matching: find.text(given)),
      findsNothing,
    );
  });

  testWidgets("a back button's title is drawn in the theme's font, as the "
      "bar's title is", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      WidgetsApp(
        navigatorKey: navigator,
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, child) => GlassTestScope(
          theme: const GlassThemeData(fontFamily: 'Mono'),
          child: child!,
        ),
        home: _page('Home'),
      ),
    );
    await tester.pump();
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => const GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: Text('Next'),
              previousPageTitle: 'Root',
            ),
            child: ColoredBox(color: Color(0xFFFFFFFF)),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    String? familyOf(String text) => tester
        .renderObject<RenderParagraph>(find.text(text).last)
        .text
        .style
        ?.fontFamily;
    expect(familyOf('Next'), 'Mono');
    expect(familyOf('Root'), 'Mono');
  });

  testWidgets("a route's title names its page to assistive technology and "
      'names the back button of the page above when its bar shows no text '
      'title', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final semantics = tester.ensureSemantics();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(navigator, _page('Home')));
    await tester.pump();
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          title: 'Library',
          builder: (_) => const GlassPageScaffold(
            navigationBar: GlassNavigationBar(title: Icon(IconData(0xe000))),
            child: ColoredBox(color: Color(0xFFFFFFFF)),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final route = tester.getSemantics(
      find.bySemanticsLabel('Library').first,
    );
    expect(route.flagsCollection.scopesRoute, isTrue);
    expect(route.flagsCollection.namesRoute, isTrue);

    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(builder: (_) => _page('Book')),
      ),
    );
    await tester.settleMotion();
    expect(find.bySemanticsLabel('Library'), findsWidgets);
    final back = tester
        .getSemantics(find.bySemanticsLabel('Library').last)
        .getSemanticsData();
    expect(back.flagsCollection.isButton, isTrue);
    semantics.dispose();
  });

  testWidgets("a page's bar is read on while the app sets a trait and takes "
      'it back', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final semantics = tester.ensureSemantics();
    Widget app(GlassTraitsOverrideData traits) => WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, child) => GlassScope(
        renderer: const FlatGlassRenderer(),
        traits: traits,
        child: child!,
      ),
      home: _page('Home', trailing: [barIcon('Add')]),
    );
    for (final traits in const [
      GlassTraitsOverrideData(),
      GlassTraitsOverrideData(reduceMotion: true),
      GlassTraitsOverrideData(),
      GlassTraitsOverrideData(interfaceLevel: GlassInterfaceLevel.elevated),
    ]) {
      await tester.pumpWidget(app(traits));
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
      expect(_spoken(tester), unorderedEquals(['Home', 'Add']));
    }
    semantics.dispose();
  });

  testWidgets('the inline title reads between the leading and the trailing '
      'items, in either direction and as pages come and go', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final semantics = tester.ensureSemantics();
    GlassBarItem item(String label) =>
        GlassBarItem(label: Text(label), onPressed: () {});
    GlassNavigationBar bar({
      Widget title = const Text('Files'),
      Widget? largeTitle,
      bool inBar = false,
      List<GlassMenuEntry>? menu,
    }) => GlassNavigationBar(
      title: inBar ? null : title,
      largeTitle: largeTitle,
      largeTitleInBar: inBar,
      titleMenu: menu,
      leading: [item('Edit')],
      trailing: [item('Done')],
    );
    Widget page(GlassNavigationBar bar) =>
        GlassPageScaffold(navigationBar: bar, child: const Text('Page'));
    final navigator = GlobalKey<NavigatorState>();
    // Named nodes, and nameless ones that VoiceOver would stop at.
    List<String> read() => [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.getSemanticsData() case final data
            when data.label.isNotEmpty || data.flagsCollection.isHeader)
          data.label,
    ];
    for (final direction in TextDirection.values) {
      Future<void> show(GlassNavigationBar bar) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            navigatorKey: navigator,
            localizationsDelegates: [_Reads(direction)],
            pageRouteBuilder: <T>(settings, builder) =>
                GlassPageRoute<T>(builder: builder, settings: settings),
            builder: (context, child) => GlassTestScope(child: child!),
            home: page(bar),
          ),
        );
        await tester.settleMotion();
      }

      const files = Text('Files');
      await show(bar(largeTitle: files));
      expect(read(), ['Edit', 'Done', 'Files', 'Page'], reason: 'large');
      await show(bar(largeTitle: files, inBar: true));
      expect(read(), ['Edit', 'Files', 'Done', 'Page'], reason: 'in the bar');
      await show(
        bar(
          menu: [GlassMenuItem(title: 'Move', onPressed: () {})],
        ),
      );
      expect(read(), ['Edit', 'Files', 'Done', 'Page'], reason: 'with a menu');
      await show(bar());
      const inline = ['Edit', 'Files', 'Done', 'Page'];
      expect(read(), inline, reason: 'inline');
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(
            builder: (context) => page(bar(title: const Text('Note'))),
          ),
        ),
      );
      await tester.pump();
      for (var i = 0; i < 40; i++) {
        await tester.pump(glassPumpStep);
        expect(read(), ['Edit', 'Note', 'Done', 'Page'], reason: 'frame $i');
      }
      await tester.settleMotion();
      navigator.currentState!.pop();
      await tester.settleMotion();
      expect(read(), inline, reason: 'after the pop');
    }
    semantics.dispose();
  });

  for (final direction in TextDirection.values) {
    testWidgets('the navigation bar is read before the page and the toolbar '
        'after it, each along its line, ${direction.name}', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final semantics = tester.ensureSemantics();
      GlassBarItem item(String label) =>
          GlassBarItem(label: Text(label), onPressed: () {});
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          // A locale gives its direction to the layout and to semantics.
          localizationsDelegates: [_Reads(direction)],
          pageRouteBuilder: <T>(settings, builder) =>
              GlassPageRoute<T>(builder: builder, settings: settings),
          builder: (context, child) => GlassTestScope(child: child!),
          home: GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              leading: [item('Edit')],
              trailing: [item('Add')],
            ),
            toolbar: GlassToolbar(
              items: [
                item('Reply'),
                const GlassBarSpacer.flexible(),
                item('Archive'),
              ],
            ),
            child: const Center(child: Text('Body')),
          ),
        ),
      );
      await tester.settleMotion();
      expect(_spoken(tester), ['Edit', 'Add', 'Body', 'Reply', 'Archive']);
      semantics.dispose();
    });
  }

  testWidgets('a swipe back that is let go of leaves the bar the page below '
      'has aside, as it was', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            trailing: [
              GlassBarItem(label: const Text('Add'), onPressed: () {}),
            ],
          ),
          child: const Text('Below'),
        ),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => const GlassPageScaffold(child: Text('Bare')),
        ),
      ),
    );
    await tester.settleMotion();
    final finger = await tester.startGesture(const Offset(3, 300));
    for (final step in [8.0, -7.0]) {
      for (var i = 0; i < 6; i++) {
        await finger.moveBy(Offset(step, 0));
        await tester.pump(glassPumpStep);
        if (step < 0) expect(find.text('Add'), findsOneWidget);
      }
    }
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    expect(find.text('Bare'), findsOneWidget);

    navigator.currentState!.pop();
    await tester.settleMotion();
    expect(tester.getRect(find.text('Add')).right, lessThan(402));
  });

  // The navigation bar of a page a bare one covers rides aside with it, by
  // paint alone.
  for (final way in ['popped', 'swiped back', 'removed']) {
    testWidgets('a bar item is read where it stands once the bare page over '
        'it was $way', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final semantics = tester.ensureSemantics();
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          home: GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              trailing: [
                GlassBarItem(label: const Text('Add'), onPressed: () {}),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.settleMotion();
      Rect read() =>
          globalRect(tester, find.semantics.byLabel('Add').evaluate().single);
      final stands = read();
      final bare = GlassPageRoute<void>(
        builder: (_) => const GlassPageScaffold(child: Text('Bare')),
      );
      unawaited(navigator.currentState!.push(bare));
      await tester.settleMotion();
      expect(find.semantics.byLabel('Add'), findsNothing);
      switch (way) {
        case 'popped':
          navigator.currentState!.pop();
        case 'removed':
          navigator.currentState!.removeRoute(bare);
        default:
          final finger = await tester.startGesture(const Offset(3, 300));
          for (var i = 0; i < 20; i++) {
            await finger.moveBy(const Offset(15, 0));
            await tester.pump(glassPumpStep);
          }
          await finger.up();
      }
      await tester.settleMotion();
      expect(read(), rectMoreOrLessEquals(stands, epsilon: 0.01));
      expect(read().contains(tester.getCenter(find.text('Add'))), isTrue);
      semantics.dispose();
    });
  }

  testWidgets('a dialog pushed over a page covers its bar', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    var taps = 0;
    await tester.pumpWidget(
      _app(
        navigator,
        _page('Home', trailing: [barIcon('plus', onPressed: () => taps++)]),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('plus')));
    expect(taps, 1);
    unawaited(
      navigator.currentState!.push(
        RawDialogRoute<void>(
          pageBuilder: (context, _, _) => const SizedBox.expand(
            child: ColoredBox(color: Color(0x80000000)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.byKey(const Key('plus'))));
    expect(taps, 1);
  });

  testWidgets('an item whose label changes leaves and the new one arrives in '
      'the same capsule', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final editing = ValueNotifier(false);
    addTearDown(editing.dispose);
    await tester.pumpWidget(
      _app(
        navigator,
        ValueListenableBuilder(
          valueListenable: editing,
          builder: (context, value, _) => _page(
            'Notes',
            trailing: [
              GlassBarItem(
                label: Text(value ? 'Done' : 'Edit'),
                onPressed: () => editing.value = !editing.value,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Edit'), findsOneWidget);
    await tester.tap(find.text('Edit'));
    await tester.pump();
    await tester.pump(glassPumpStep);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget, reason: 'it is leaving');
    await tester.settleMotion();
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('an icon both pages have stays through a push, and one the '
      'next page lacks leaves', (tester) async {
    const share = IconData(0xe001);
    const plus = IconData(0xe002);
    const heart = IconData(0xe003);
    GlassBarItem item(IconData icon) =>
        GlassBarItem(icon: Icon(icon), onPressed: () {});
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(navigator, _page('Home', trailing: [item(plus), item(share)])),
    );
    await tester.pump();
    final shareAt = tester.getCenter(find.byIcon(share));

    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => _page('Next', trailing: [item(heart), item(share)]),
        ),
      ),
    );
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(glassPumpStep);
      expect(find.byIcon(share), findsOneWidget, reason: 'frame $i');
      expect(tester.getCenter(find.byIcon(share)), shareAt);
    }
    expect(find.byIcon(plus), findsOneWidget, reason: 'it is leaving');
    expect(find.byIcon(heart), findsOneWidget, reason: 'it is arriving');
    await tester.settleMotion();
    expect(find.byIcon(plus), findsNothing);
    expect(find.byIcon(share), findsOneWidget);
  });

  testWidgets('a push that cross-fades changes the whole bar in place, a '
      'sliding one grows the new trailing capsule out of the one that stays', (
    tester,
  ) async {
    // The bodies the bar draws apart from its fused capsules mid-push: the
    // groups that come and go in place.
    Future<int> apartMidPush({required bool crossFades}) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MotionTraitsOverride(
          reduceMotion: true,
          prefersCrossFade: crossFades,
          child: _app(navigator, _page('Home', trailing: [barIcon('plus')])),
        ),
      );
      await tester.pump();
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) =>
                _page('Next', trailing: [barIcon('heart'), barIcon('share')]),
          ),
        ),
      );
      await tester.pump();
      await tester.pumpMotionFrames(4);
      final shown = _barBodies(tester).where((opacity) => opacity > 0).length;
      await tester.settleMotion();
      await tester.pumpWidget(const SizedBox());
      return shown;
    }

    final sliding = await apartMidPush(crossFades: false);
    expect(await apartMidPush(crossFades: true), greaterThan(sliding));
  });

  group('an item matches the next page', () {
    // How many widgets [finder] finds a few frames into a push from a page
    // with [from] to a page with [to].
    Future<int> midPush(
      WidgetTester tester,
      List<GlassBarEntry> from,
      List<GlassBarEntry> to,
      Finder finder,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(navigator, _page('Home', trailing: from)));
      await tester.pump();
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(builder: (_) => _page('Next', trailing: to)),
        ),
      );
      await tester.pump();
      await tester.pumpMotionFrames(4);
      final found = finder.evaluate().length;
      await tester.settleMotion();
      return found;
    }

    GlassBarItem titled(String text) =>
        GlassBarItem(label: Text(text), onPressed: () {});

    testWidgets('by its title', (tester) async {
      final found = await midPush(
        tester,
        [titled('Edit')],
        [titled('Edit')],
        find.text('Edit'),
      );
      expect(found, 1);
    });

    testWidgets('by its key, whatever it shows', (tester) async {
      const key = ValueKey('action');
      final found = await midPush(
        tester,
        [barIcon('a').withKey(key)],
        [barIcon('a').withKey(key)],
        find.byKey(const Key('a')),
      );
      expect(found, 1);
    });

    testWidgets('not when it is known only by its place', (tester) async {
      final found = await midPush(
        tester,
        [barIcon('a')],
        [barIcon('a')],
        find.byKey(const Key('a')),
      );
      expect(found, 2, reason: 'one leaves, the other arrives');
    });

    testWidgets('not when it is a custom item', (tester) async {
      GlassBarItem custom() => const GlassBarItem.custom(
        child: SizedBox(key: Key('custom'), width: 60, height: 22),
      );
      final found = await midPush(
        tester,
        [custom()],
        [custom()],
        find.byKey(const Key('custom')),
      );
      expect(found, 2, reason: 'one leaves, the other arrives');
    });

    testWidgets('by its order among items of its identity', (tester) async {
      final found = await midPush(
        tester,
        [titled('Add'), titled('Add')],
        [titled('Add')],
        find.text('Add'),
      );
      expect(found, 2, reason: 'the first stays, the second leaves');
    });
  });

  testWidgets("a route of the app's own in a navigator inside a glass page has "
      'a bar of its own', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final nested = GlobalKey<NavigatorState>();
    final log = <String>[];
    Route<void> page(String name) => PageRouteBuilder<void>(
      opaque: false,
      pageBuilder: (_, _, _) => GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: Text('Title $name'),
          trailing: [
            GlassBarItem(
              label: Text('Do $name'),
              onPressed: () => log.add(name),
            ),
          ],
        ),
        child: const SizedBox.expand(),
      ),
    );
    await tester.pumpWidget(
      GlassTestApp(
        home: Navigator(key: nested, onGenerateRoute: (_) => page('a')),
      ),
    );
    await tester.settleMotion();
    await tester.tap(find.text('Do a'));
    unawaited(nested.currentState!.push(page('b')));
    await tester.settleMotion();
    expect(find.text('Do a'), findsOne);
    expect(find.text('Do b'), findsOne);
    await tester.tap(find.text('Do b'));
    nested.currentState!.pop();
    await tester.settleMotion();
    await tester.tap(find.text('Do a'));
    expect(log, ['a', 'b', 'a']);
  });

  testWidgets('a navigation bar outside a glass page route draws its own '
      'capsules', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(402, 874),
          padding: EdgeInsets.only(top: 62),
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: GlassTestScope(
            child: _page('Alone', trailing: [barIcon('plus')]),
          ),
        ),
      ),
    );
    await tester.pump();
    final plus = tester.getCenter(find.byKey(const Key('plus')));
    expect(plus.dx, 364);
    expect(plus.dy, 62 + 22);
  });

  testWidgets('a swipe leans the capsules the page below has and pops on a '
      'fling', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(navigator, _page('Home', trailing: [barIcon('plus')])),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => _page('Next', trailing: [barIcon('a'), barIcon('b')]),
        ),
      ),
    );
    await tester.settleMotion();
    final rest = tester.getCenter(find.byKey(const Key('a')));
    final gesture = await tester.createGesture();
    await gesture.down(const Offset(10, 400));
    for (var i = 0; i < 10; i++) {
      await tester.pump(glassPumpStep);
      await gesture.moveBy(const Offset(15, 0));
    }
    await tester.pump(glassPumpStep);
    expect(
      tester.getCenter(find.byKey(const Key('a'))).dx,
      isNot(rest.dx),
      reason: "the trailing capsule leans toward Home's",
    );
    await gesture.up();
    await tester.settleMotion();
    expect(find.text('Next'), findsNothing);
    expect(tester.getCenter(find.byKey(const Key('plus'))).dx, 364);
  });

  testWidgets("a swipe leans the glass of a capsule with its items, in the "
      'frame the finger moves, builds and lays out none of it, and the glass '
      'goes on from the lean as the finger lifts', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(navigator, _page('Home', trailing: [barIcon('plus')])),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => _page('Next', trailing: [barIcon('a'), barIcon('b')]),
        ),
      ),
    );
    await tester.settleMotion();
    // The trailing capsule: the union body that holds both items.
    Rect capsule() => _barUnions(tester).singleWhere(
      (rect) => rect.contains(tester.getCenter(find.byKey(const Key('a')))),
    );
    double items() =>
        (tester.getCenter(find.byKey(const Key('a'))).dx +
            tester.getCenter(find.byKey(const Key('b'))).dx) /
        2;
    final rest = capsule();
    final offset = rest.center.dx - items();
    final gesture = await tester.createGesture();
    await gesture.down(const Offset(10, 400));
    // The elements of the bar's glass, from under the scope of its motion
    // down: none builds again in a frame of the drag.
    final container = tester.element(
      find.descendant(
        of: _navigationBar,
        matching: find.byType(GlassContainer),
      ),
    );
    final glass = <Element>{container};
    container.visitAncestorElements((ancestor) {
      if (ancestor.widget is MotionScope) return false;
      glass.add(ancestor);
      return true;
    });
    void below(Element element) {
      glass.add(element);
      element.visitChildElements(below);
    }

    container.visitChildElements(below);
    final meter = WorkMeter()..start();
    for (var i = 0; i < 12; i++) {
      await gesture.moveBy(const Offset(15, 0));
      await tester.pump(glassPumpStep);
      expect(meter.rebuilt.where(glass.contains), isEmpty, reason: 'frame $i');
      expect(
        capsule().center.dx - items(),
        moreOrLessEquals(offset, epsilon: 0.01),
        reason: 'frame $i: the glass leans with its items',
      );
    }
    meter.stop();
    double fromLean(Rect leaned) => _barUnions(
      tester,
    ).map((rect) => (rect.center - leaned.center).distance).reduce(math.min);
    // A finger that turns back short of half the way across and lifts:
    // the page stays, and the glass slides home from where it leaned.
    for (var i = 0; i < 4; i++) {
      await gesture.moveBy(const Offset(-2, 0));
      await tester.pump(glassPumpStep);
    }
    final leaned = capsule();
    expect(leaned.center.dx, isNot(moreOrLessEquals(rest.center.dx)));
    await gesture.up();
    await tester.pump(glassPumpStep);
    expect(fromLean(leaned), lessThan(2), reason: 'the glass slides home');
    await tester.settleMotion();
    expect(find.text('Next'), findsOneWidget);
    expect(capsule().center.dx, moreOrLessEquals(rest.center.dx, epsilon: 0.5));
    // A fling pops: the change the lift commits starts from the lean.
    final fling = await tester.createGesture();
    await fling.down(const Offset(10, 400));
    for (var i = 0; i < 12; i++) {
      await fling.moveBy(const Offset(15, 0));
      await tester.pump(glassPumpStep);
    }
    final flung = capsule();
    await fling.up();
    await tester.pump(glassPumpStep);
    expect(fromLean(flung), lessThan(2), reason: 'the pop starts at the lean');
    await tester.settleMotion();
    expect(find.text('Next'), findsNothing);
  });

  testWidgets('a zoomed page dragged short of dismissing returns, and the '
      "bar's glass slides home from where it leaned", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(
      _app(
        navigator,
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Home'),
            trailing: [
              GlassBarItem(
                icon: const SizedBox.square(key: Key('plus'), dimension: 22),
                semanticLabel: 'plus',
                zoomSource: link,
                onPressed: () {},
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          source: link,
          builder: (_) => _page('Next', trailing: [barIcon('a'), barIcon('b')]),
        ),
      ),
    );
    await tester.settleMotion();
    Rect capsule() => _barUnions(tester).singleWhere(
      (rect) => rect.contains(tester.getCenter(find.byKey(const Key('a')))),
    );
    final rest = capsule();
    final gesture = await tester.startGesture(const Offset(200, 400));
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(const Offset(0, 8));
      await tester.pump(glassPumpStep);
    }
    await tester.pump(const Duration(milliseconds: 300));
    final leaned = capsule();
    expect((leaned.center - rest.center).distance, greaterThan(0.5));
    await gesture.up();
    await tester.pump(glassPumpStep);
    expect(
      (capsule().center - leaned.center).distance,
      lessThan(0.2),
      reason: 'the glass slides home rather than jumping there',
    );
    await tester.settleMotion();
    expect(find.text('Next'), findsOneWidget);
    expect(capsule().center.dx, moreOrLessEquals(rest.center.dx, epsilon: 0.1));
  });

  testWidgets("a press on one item lifts its capsule's glass and carries "
      'every item of the capsule with the glass', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(navigator, _page('Home', trailing: [barIcon('a'), barIcon('b')])),
    );
    await tester.settleMotion();
    Rect union() => _barUnions(tester).singleWhere(
      (rect) => rect.contains(tester.getCenter(find.byKey(const Key('b')))),
    );
    Offset placeOf(String item, Rect body) {
      final center = tester.getCenter(find.byKey(Key(item)));
      return Offset(
        (center.dx - body.left) / body.width,
        (center.dy - body.top) / body.height,
      );
    }

    final rest = union();
    final places = {
      for (final item in ['a', 'b']) item: placeOf(item, rest),
    };
    final restB = tester.getCenter(find.byKey(const Key('b')));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('a'))),
    );
    await tester.pumpMotionFrames(5);
    final lifted = union();
    expect(lifted.width, greaterThan(rest.width + 1));
    for (final MapEntry(key: item, value: place) in places.entries) {
      final now = placeOf(item, lifted);
      expect(now.dx, moreOrLessEquals(place.dx, epsilon: 0.01), reason: item);
      expect(now.dy, moreOrLessEquals(place.dy, epsilon: 0.01), reason: item);
    }
    expect(
      tester.getCenter(find.byKey(const Key('b'))),
      isNot(restB),
      reason: 'the item not pressed rides the lift too',
    );
    await gesture.up();
    await tester.settleMotion();
  });

  testWidgets("an open menu hides its capsule's glass in the frame the menu "
      'first shows', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(
        navigator,
        _page(
          'Home',
          trailing: [
            barIcon('plus'),
            const GlassBarItem(
              icon: SizedBox.square(key: Key('more'), dimension: 22),
              semanticLabel: 'More',
              menuChildren: [GlassMenuItem(title: 'First')],
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    final more = tester.getCenter(find.byKey(const Key('more')));
    bool drawn() => _barUnions(tester).any((rect) => rect.contains(more));
    expect(drawn(), isTrue);
    await tester.tap(find.byKey(const Key('more')));
    var frames = 0;
    while (true) {
      await tester.pump(glassPumpStep);
      final shows = find.text('First').evaluate().isNotEmpty;
      expect(
        drawn(),
        !shows,
        reason:
            'frame $frames: the glass shows exactly while the menu does not',
      );
      if (shows) break;
      expect(++frames, lessThan(20), reason: 'the menu never showed');
    }
    await tester.settleMotion();
    expect(drawn(), isFalse);
  });

  testWidgets('a navigation bar on a glass page route draws its capsules at '
      "its own style's metrics, and its title centres on them", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(navigator, _page('Home')));
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Next'),
              trailing: [barIcon('a'), barIcon('b')],
              style: const GlassNavigationBarStyle(
                metrics: GlassBarMetrics.tallNavigation,
              ),
            ),
            child: const ColoredBox(color: Color(0xFFFFFFFF)),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final capsule = _barUnions(tester).singleWhere(
      (rect) => rect.contains(tester.getCenter(find.byKey(const Key('a')))),
    );
    expect(
      capsule.height,
      moreOrLessEquals(
        GlassBarMetrics.tallNavigation.capsuleHeight,
        epsilon: 0.01,
      ),
    );
    expect(
      tester.getCenter(find.text('Next')).dy,
      moreOrLessEquals(capsule.center.dy, epsilon: 0.5),
    );
  });

  testWidgets("a push shows the items in the look of the page's bar it "
      'leaves until it starts, and in the look of the next one after', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    const red = Color(0xFFFF0000);
    const blue = Color(0xFF0000FF);
    Widget page(String title, String item, Color color) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: Text(title),
        trailing: [barIcon(item)],
        style: GlassNavigationBarStyle(
          itemStyle: GlassBarItemStyle(
            foregroundColor: WidgetStatePropertyAll(color),
          ),
        ),
      ),
      child: const ColoredBox(color: Color(0xFFFFFFFF)),
    );
    Color? glyph(String item) =>
        IconTheme.of(tester.element(find.byKey(Key(item)))).color;
    await tester.pumpWidget(_app(navigator, page('Home', 'a', red)));
    await tester.settleMotion();
    expect(glyph('a'), red);
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(builder: (_) => page('Next', 'b', blue)),
      ),
    );
    await tester.pump();
    await tester.pump(glassPumpStep);
    expect(glyph('b'), blue);
    await tester.settleMotion();
    expect(glyph('b'), blue);
    navigator.currentState!.pop();
    await tester.settleMotion();
    expect(glyph('a'), red);
  });

  testWidgets("a toolbar pads its page by its own style's metrics, and its "
      "capsules and their band stand at them, as at the window's", (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    double? padding;
    Widget page(GlassToolbarStyle? style) => GlassPageScaffold(
      navigationBar: const GlassNavigationBar(title: Text('Home')),
      toolbar: GlassToolbar(items: [barIcon('edit')], style: style),
      child: Builder(
        builder: (context) {
          padding = MediaQuery.paddingOf(context).bottom;
          return const ColoredBox(color: Color(0xFFFFFFFF));
        },
      ),
    );
    // The height of each capsule the toolbar draws, and of its band.
    void expectCapsules(double height, String reason) {
      final containers = find.byType(GlassContainer);
      final probes = tester.probeGlassContainers(containers);
      final drawn = [
        for (final (i, element) in containers.evaluate().indexed)
          for (final body in probes[i].unions)
            if (body.frame.rect != null && body.isShown)
              (
                body.rect.height,
                (element.renderObject! as RenderBox).size.height,
              ),
      ];
      expect(drawn, isNotEmpty, reason: reason);
      for (final (capsule, band) in drawn) {
        expect(
          capsule,
          moreOrLessEquals(height, epsilon: 0.01),
          reason: reason,
        );
        expect(band, moreOrLessEquals(height, epsilon: 0.01), reason: reason);
      }
    }

    await tester.pumpWidget(_app(navigator, page(null)));
    await tester.settleMotion();
    final plain = padding!;
    expectCapsules(GlassBarMetrics.toolbar.capsuleHeight, 'portrait');
    GlassTestWindows.iPhoneLandscape.apply(tester);
    await tester.settleMotion();
    expectCapsules(GlassBarMetrics.compactToolbar.capsuleHeight, 'landscape');
    GlassTestWindows.iPhone.apply(tester);
    await tester.settleMotion();
    await tester.pumpWidget(
      _app(
        navigator,
        page(const GlassToolbarStyle(metrics: GlassBarMetrics.compactToolbar)),
      ),
    );
    await tester.settleMotion();
    expect(
      plain - padding!,
      moreOrLessEquals(
        GlassBarMetrics.toolbar.capsuleHeight -
            GlassBarMetrics.compactToolbar.capsuleHeight,
        epsilon: 0.01,
      ),
    );
    expectCapsules(GlassBarMetrics.compactToolbar.capsuleHeight, 'own style');
  });

  testWidgets('a page put in place of the top one morphs the bar from it, '
      'without an empty frame', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(navigator, _page('Home', trailing: [barIcon('plus')])),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => _page('A', trailing: [barIcon('a')]),
        ),
      ),
    );
    await tester.settleMotion();
    unawaited(
      navigator.currentState!.pushReplacement(
        GlassPageRoute<void>(
          builder: (_) => _page('B', trailing: [barIcon('b')]),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(glassPumpStep);
    expect(
      find.byKey(const Key('a')).evaluate().isNotEmpty ||
          find.byKey(const Key('b')).evaluate().isNotEmpty,
      isTrue,
    );
    await tester.settleMotion();
    expect(find.byKey(const Key('a')), findsNothing);
    expect(tester.getCenter(find.byKey(const Key('b'))).dx, 364);
    expect(find.bySemanticsLabel('Home'), findsOneWidget, reason: 'back');
  });

  testWidgets('a page that is not glass covers the bar, and the glass page '
      'under it shows its bar again when it goes', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(navigator, _page('Home', trailing: [barIcon('plus')])),
    );
    await tester.pump();
    unawaited(
      navigator.currentState!.push(
        PageRouteBuilder<void>(
          pageBuilder: (context, _, _) => const ColoredBox(
            color: Color(0xFFFFFFFF),
            child: Center(child: Text('Foreign')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plus')), findsNothing);
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => _page('C', trailing: [barIcon('c')]),
        ),
      ),
    );
    await tester.settleMotion();
    expect(tester.getCenter(find.byKey(const Key('c'))).dx, 364);
    expect(find.bySemanticsLabel('Foreign'), findsNothing);
    navigator.currentState!.pop();
    await tester.settleMotion();
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    await tester.settleMotion();
    expect(tester.getCenter(find.byKey(const Key('plus'))).dx, 364);
  });

  testWidgets('a pop the page vetoes mid-swipe keeps the bar', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(navigator, _page('Home', trailing: [barIcon('plus')])),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => PopScope(
            canPop: false,
            child: _page('Next', trailing: [barIcon('a')]),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final gesture = await tester.createGesture();
    await gesture.down(const Offset(10, 400));
    for (var i = 0; i < 10; i++) {
      await tester.pump(glassPumpStep);
      await gesture.moveBy(const Offset(25, 0));
    }
    await gesture.up();
    await tester.settleMotion();
    expect(find.text('Next'), findsOneWidget);
    expect(tester.getCenter(find.byKey(const Key('a'))).dx, 364);
    expect(find.bySemanticsLabel('Home'), findsOneWidget, reason: 'back');
  });

  testWidgets('each navigator has a bar of its own', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(
        navigator,
        Row(
          children: [
            for (final name in ['left', 'right'])
              Expanded(
                child: Navigator(
                  onGenerateRoute: (settings) => GlassPageRoute<void>(
                    settings: settings,
                    builder: (_) => _page(name, trailing: [barIcon(name)]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(_navigationBar, findsNWidgets(3));
    expect(find.byKey(const Key('left')), findsOneWidget);
    expect(find.byKey(const Key('right')), findsOneWidget);
  });

  testWidgets("pages share one toolbar: its capsules stay and change into "
      "the next page's, and leave for a page without one", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    Widget page(String title, List<GlassBarEntry>? toolbar) =>
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(title: Text(title)),
          toolbar: toolbar == null ? null : GlassToolbar(items: toolbar),
          child: const ColoredBox(color: Color(0xFFFFFFFF)),
        );
    await tester.pumpWidget(
      _app(
        navigator,
        page('Home', [const GlassBarSpacer.flexible(), barIcon('compose')]),
      ),
    );
    await tester.pump();
    expect(
      tester.getCenter(find.byKey(const Key('compose'))),
      const Offset(350, 874 - 28 - 24),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => page('Next', [
            barIcon('trash'),
            const GlassBarSpacer.flexible(),
            barIcon('reply'),
          ]),
        ),
      ),
    );
    await tester.settleMotion();
    expect(find.byKey(const Key('compose')), findsNothing);
    expect(tester.getCenter(find.byKey(const Key('trash'))).dx, 52);
    expect(tester.getCenter(find.byKey(const Key('reply'))).dx, 350);
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(builder: (_) => page('Bare', null)),
      ),
    );
    await tester.settleMotion();
    expect(find.byKey(const Key('trash')), findsNothing);
    expect(find.byKey(const Key('reply')), findsNothing);
    navigator.currentState!.pop();
    await tester.settleMotion();
    navigator.currentState!.pop();
    await tester.settleMotion();
    expect(tester.getCenter(find.byKey(const Key('compose'))).dx, 350);
  });

  testWidgets('a toolbar hidden on a push dematerializes each capsule where '
      'it stands, swelling and fading; the pop that brings it back shows its '
      'capsules at once at full size (iOS 27.2 simulator)', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    Widget page(String title, List<GlassBarEntry>? toolbar) =>
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(title: Text(title)),
          toolbar: toolbar == null ? null : GlassToolbar(items: toolbar),
          child: const ColoredBox(color: Color(0xFFFFFFFF)),
        );
    await tester.pumpWidget(
      _app(
        navigator,
        page('Home', [
          barIcon('trash'),
          const GlassBarSpacer.flexible(),
          barIcon('compose'),
        ]),
      ),
    );
    await tester.pump();
    final toolbar = find.byWidgetPredicate(
      (widget) => widget is GlassBarView && widget.kind == GlassBarKind.toolbar,
    );
    // The capsules the toolbar's container draws, each the union of its
    // items' islands.
    List<GlassFrame> capsules() {
      final probe = tester.probeGlassContainer(
        find.descendant(of: toolbar, matching: find.byType(GlassContainer)),
      );
      expect(probe.islands, isEmpty, reason: 'every capsule is a union');
      return [
        for (final body in [...probe.unions, ...probe.leaving])
          if (body.isShown) body.frame,
      ];
    }

    final resting = [for (final frame in capsules()) frame.rect!];
    expect(resting, hasLength(2));
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(builder: (_) => page('Bare', null)),
      ),
    );
    await tester.pump();
    await tester.pumpMotionFrames(8);
    final leaving = capsules();
    expect(leaving, hasLength(resting.length));
    for (final frame in leaving) {
      expect(frame.opacity, lessThan(1));
      final at = resting.firstWhere(
        (rect) => (rect.center - frame.rect!.center).distance < 1,
      );
      expect(frame.rect!.width * frame.scaleX, greaterThan(at.width));
    }
    await tester.settleMotion();
    expect(capsules(), isEmpty);

    navigator.currentState!.pop();
    await tester.pump();
    await tester.pump(glassPumpStep);
    final back = capsules();
    expect([for (final frame in back) frame.rect], resting);
    for (final frame in back) {
      expect((frame.opacity, frame.scaleX, frame.scaleY), (1, 1, 1));
    }
  });

  testWidgets('a presented stacked search fades the shared capsules, glass '
      'and glyphs, where they stand, and they come back with its end', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final search = TextEditingController();
    addTearDown(search.dispose);
    await tester.pumpWidget(
      _app(
        navigator,
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            largeTitle: const Text('Notes'),
            trailing: [barIcon('plus')],
            searchField: GlassSearchField(
              key: const Key('field'),
              controller: search,
            ),
          ),
          child: const ColoredBox(color: Color(0xFFFFFFFF)),
        ),
      ),
    );
    await tester.pump();
    final plus = find.byKey(const Key('plus'));
    double glyphs() => tester
        .widget<MotionTransition>(
          find.ancestor(of: plus, matching: find.byType(MotionTransition)).last,
        )
        .opacity!
        .value;
    double glass() => _barBodies(tester).reduce(math.max);
    expect(tester.getCenter(plus).dy, 62 + 22);
    expect(glyphs(), 1);
    expect(glass(), 1);
    await tester.tap(find.byKey(const Key('field')));
    await tester.settleMotion();
    expect(tester.getCenter(plus).dy, 62 + 22);
    expect(glyphs(), lessThan(0.001));
    expect(glass(), lessThan(0.001));
    await tester.tap(find.bySemanticsLabel('Close'));
    await tester.settleMotion();
    expect(tester.getCenter(plus).dy, 62 + 22);
    expect(glyphs(), greaterThan(0.999));
    expect(glass(), greaterThan(0.999));
  });

  testWidgets('a prominent trailing item tints its own capsule', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(
        navigator,
        _page(
          'Home',
          trailing: [
            barIcon('share'),
            GlassBarItem.prominent(
              icon: const SizedBox(key: Key('done'), width: 22, height: 22),
              semanticLabel: 'done',
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    final tinted = [
      for (final surface in tester.widgetList<GlassSurface>(
        find.byType(GlassSurface),
      ))
        if (surface.frame?.value case GlassFrame(
          :final rect?,
          tint: _?,
        ))
          rect,
    ];
    expect(tinted, hasLength(1));
    final done = tester.getCenter(find.byKey(const Key('done'))).dx;
    final share = tester.getCenter(find.byKey(const Key('share'))).dx;
    expect(tinted.single.left < done && done < tinted.single.right, isTrue);
    expect(tinted.single.left < share && share < tinted.single.right, isFalse);
  });

  for (final (name, below) in [
    (
      'prominent',
      GlassBarItem.prominent(
        icon: const SizedBox.square(dimension: 22),
        semanticLabel: 'done',
        onPressed: () {},
      ),
    ),
    (
      'bare',
      GlassBarItem(
        icon: const SizedBox.square(dimension: 22),
        semanticLabel: 'done',
        sharesBackground: false,
        onPressed: () {},
      ),
    ),
  ]) {
    testWidgets('an item keeps its glass under a swipe back to a page with a '
        '$name one in its place', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      final items = ValueNotifier([barIcon('share')]);
      addTearDown(items.dispose);
      await tester.pumpWidget(
        _app(navigator, _page('Home', trailing: [below])),
      );
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) => ValueListenableBuilder(
              valueListenable: items,
              builder: (_, items, _) => _page('Detail', trailing: items),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      await backTo(tester, 0.2);
      items.value = [barIcon('share'), barIcon('plus')];
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final share = tester.getCenter(find.byKey(const Key('share'))).dx;
      final glass = [
        for (final surface in tester.widgetList<GlassSurface>(
          find.byType(GlassSurface),
        ))
          if (surface.frame?.value case GlassFrame(:final rect?, :final tint)
              when rect.left < share && share < rect.right)
            tint,
      ];
      expect(glass, [null]);
    });
  }

  testWidgets('a glass page popped from over a dialog gives the bar back to '
      'the glass page under the dialog', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(navigator, _page('Home', trailing: [barIcon('plus')])),
    );
    await tester.pump();
    unawaited(
      navigator.currentState!.push(
        RawDialogRoute<void>(
          pageBuilder: (_, _, _) => const Center(child: Text('Dialog')),
        ),
      ),
    );
    await tester.settleMotion();
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => _page('C', trailing: [barIcon('c')]),
        ),
      ),
    );
    await tester.settleMotion();
    expect(find.byKey(const Key('plus')), findsNothing);
    navigator.currentState!.pop();
    await tester.settleMotion();
    expect(find.text('Dialog'), findsOneWidget);
    expect(find.byKey(const Key('c')), findsNothing);
    expect(tester.getCenter(find.byKey(const Key('plus'))).dx, 364);
  });

  testWidgets('a glass page left alone as the pages over it go in one update '
      'shows its bar, a page that is not glass among them', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final names = ValueNotifier(['Home', 'Foreign', 'C']);
    addTearDown(names.dispose);
    await tester.pumpWidget(
      _app(
        GlobalKey<NavigatorState>(),
        ValueListenableBuilder(
          valueListenable: names,
          builder: (context, names, _) => Navigator(
            onDidRemovePage: (_) {},
            pages: [for (final name in names) _BarPage(name)],
          ),
        ),
      ),
    );
    await tester.settleMotion();
    expect(tester.getCenter(find.byKey(const Key('C'))).dx, 364);
    names.value = ['Home'];
    await tester.settleMotion();
    expect(find.byKey(const Key('C')), findsNothing);
    expect(tester.getCenter(find.byKey(const Key('Home'))).dx, 364);
  });

  testWidgets(
    'the bar is that of the page on top, wherever the app adds a page '
    'and however it orders them',
    (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final names = ValueNotifier(['Foreign', 'Dialog', 'A']);
      addTearDown(names.dispose);
      await tester.pumpWidget(
        _app(
          GlobalKey<NavigatorState>(),
          ValueListenableBuilder(
            valueListenable: names,
            builder: (context, names, _) => Navigator(
              onDidRemovePage: (_) {},
              pages: [
                for (final name in names) _BarPage(name, key: ValueKey(name)),
              ],
            ),
          ),
        ),
      );
      Future<void> show(List<String> pages) async {
        names.value = pages;
        await tester.settleMotion();
        expect(find.byKey(Key(pages.last)), findsOneWidget, reason: '$pages');
        expect(tester.getCenter(find.byKey(Key(pages.last))).dx, 364);
        for (final under in pages.take(pages.length - 1)) {
          expect(find.byKey(Key(under)), findsNothing, reason: '$pages');
        }
      }

      await tester.settleMotion();
      // Under a dialog, over a page that has no glass bar.
      await show(['Foreign', 'B', 'Dialog', 'A']);
      await show(['Foreign', 'B', 'C', 'Dialog', 'A']);
      await show(['Foreign', 'B', 'C', 'A']);
      await show(['Foreign', 'C', 'A', 'B']);
      await show(['A', 'B', 'Foreign', 'C']);
      await show(['C', 'B', 'A']);
      await show(['C', 'B']);
      await show(['B', 'C']);
    },
  );

  testWidgets('a page shows its bar under a dialog that came with it, and '
      'under one it was changed under', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final names = ValueNotifier(['Home', 'Dialog']);
    addTearDown(names.dispose);
    await tester.pumpWidget(
      _app(
        GlobalKey<NavigatorState>(),
        ValueListenableBuilder(
          valueListenable: names,
          builder: (context, names, _) => Navigator(
            onDidRemovePage: (_) {},
            pages: [
              for (final name in names) _BarPage(name, key: ValueKey(name)),
            ],
          ),
        ),
      ),
    );
    void shows(String name, {required List<String> not}) {
      expect(find.text('Dialog'), findsOneWidget);
      expect(tester.getCenter(find.byKey(Key(name))).dx, 364);
      expect(
        _barUnions(tester),
        contains(const Rect.fromLTRB(342, 62, 386, 106)),
      );
      for (final gone in not) {
        expect(find.byKey(Key(gone)), findsNothing);
      }
    }

    await tester.settleMotion();
    shows('Home', not: const []);
    names.value = ['Home'];
    await tester.settleMotion();
    names.value = ['Home', 'B', 'Dialog'];
    await tester.settleMotion();
    shows('B', not: ['Home']);
    names.value = ['Home', 'C', 'Dialog'];
    await tester.settleMotion();
    shows('C', not: ['Home', 'B']);
    names.value = ['Home', 'Dialog'];
    await tester.settleMotion();
    shows('Home', not: ['B', 'C']);
  });

  testWidgets('a custom item that changes its width changes its capsule', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final width = ValueNotifier<double>(40);
    addTearDown(width.dispose);
    await tester.pumpWidget(
      _app(
        GlobalKey<NavigatorState>(),
        _page(
          'Home',
          trailing: [
            GlassBarItem.custom(
              child: ValueListenableBuilder(
                valueListenable: width,
                builder: (context, width, _) =>
                    SizedBox(key: const Key('item'), width: width, height: 22),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    final rest = _barUnions(tester).single;
    for (final next in [160.0, 40.0]) {
      width.value = next;
      await tester.pump(glassPumpStep);
      final item = tester.getRect(find.byKey(const Key('item')));
      final glass = _barUnions(tester).single;
      expect(item.width, next);
      expect(glass.width, rest.width + next - 40, reason: 'at $next');
      expect(glass.center.dx, item.center.dx);
      expect(glass.right, rest.right);
      await tester.settleMotion();
      expect(_barUnions(tester).single, glass);
    }
  });

  testWidgets('an item that changes its width during a change of the bar '
      'leaves the change on its way', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final width = ValueNotifier<double>(0);
    addTearDown(width.dispose);
    final navigator = GlobalKey<NavigatorState>();
    Widget page({required bool changed}) => _app(
      navigator,
      _page(
        'Home',
        trailing: [
          GlassBarItem.custom(
            key: const ValueKey('late'),
            child: ValueListenableBuilder(
              valueListenable: width,
              builder: (context, width, _) =>
                  SizedBox(width: width, height: 22),
            ),
          ),
          if (changed)
            for (var i = 0; i < 3; i++)
              GlassBarItem(
                key: ValueKey(i),
                icon: const SizedBox.square(dimension: 22),
                onPressed: () {},
              ),
        ],
      ),
    );
    await tester.pumpWidget(page(changed: false));
    await tester.settleMotion();
    await tester.pumpWidget(page(changed: true));
    for (var i = 0; i < 4; i++) {
      await tester.pump(glassPumpStep);
    }
    final before = _barUnions(tester).single.width;
    width.value = 24;
    await tester.pump(glassPumpStep);
    final after = _barUnions(tester).single.width;
    await tester.settleMotion();
    final rest = _barUnions(tester).single.width;
    expect(rest - before, greaterThan(20));
    expect(after - before, lessThan((rest - before) / 2));
  });

  testWidgets('a page pushed while a back gesture leans the bar has its items '
      'in their places, one the page before it had there too', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    Widget page(String item) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: const Text('Title'),
        trailing: [GlassBarItem(label: Text(item), onPressed: () {})],
      ),
      child: const SizedBox.expand(),
    );
    void push() => unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(builder: (_) => page('Add')),
      ),
    );
    await tester.pumpWidget(
      GlassTestApp(navigatorKey: navigator, home: page('Something wider')),
    );
    push();
    await tester.settleMotion();
    final add = find.text('Add').hitTestable();
    final place = tester.getRect(add);

    await backGesture(tester, 'startBackGesture');
    await tester.pumpMotionFrames(1);
    await backGesture(tester, 'updateBackGestureProgress', progress: 0.9);
    await tester.pumpMotionFrames(2);
    expect((tester.getRect(add).left - place.left).abs(), greaterThan(1));
    push();
    await tester.pumpMotionFrames(1);
    await backGesture(tester, 'cancelBackGesture');
    await tester.settleMotion();
    expect(tester.getRect(add), rectMoreOrLessEquals(place));
  });
}

extension on GlassBarItem {
  GlassBarItem withKey(LocalKey key) => switch (this) {
    GlassBarButton(:final icon, :final label, :final onPressed) => GlassBarItem(
      key: key,
      icon: icon,
      label: label,
      onPressed: onPressed,
    ),
    _ => this,
  };
}

class const _NamedPage._({required super.key, required super.name})
    extends Page<void> {
  factory _NamedPage(String name) =>
      _NamedPage._(key: ValueKey(name), name: name);

  @override
  Route<void> createRoute(BuildContext context) =>
      GlassPageRoute<void>(settings: this, builder: (_) => _page(name!));
}
