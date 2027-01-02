import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/islands.dart' show contentOpacityOf;

class const _Counter(final String name) extends StatefulWidget {
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState() extends State<_Counter> {
  int taps = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => taps++),
    child: Text('${widget.name} $taps'),
  );
}

Widget _page(String name) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(title: Text('$name bar')),
  child: Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Counter(name),
        Builder(
          builder: (context) => GestureDetector(
            onTap: () => Navigator.of(context).push(
              GlassPageRoute<void>(
                builder: (context) => _page('$name.routed'),
              ),
            ),
            child: Text('route $name'),
          ),
        ),
      ],
    ),
  ),
);

class const _List({final bool scrolls = false}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final rows = [
      const _Counter('List'),
      for (final name in ['A', 'B'])
        GestureDetector(
          onTap: () =>
              GlassTabStack.of(context).push(GlassPage(child: _Opener(name))),
          child: Text('open $name'),
        ),
      GestureDetector(
        onTap: () => Navigator.of(context).push(
          GlassPageRoute<void>(builder: (context) => _page('List.routed')),
        ),
        child: const Text('route List'),
      ),
    ];
    return GlassPageScaffold(
      navigationBar: const GlassNavigationBar(title: Text('List bar')),
      child: scrolls
          ? ListView(children: rows)
          : Column(mainAxisAlignment: MainAxisAlignment.center, children: rows),
    );
  }
}

class const _Opener(final String name) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(title: Text('$name bar')),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _Counter(name),
        GestureDetector(
          onTap: () =>
              GlassTabStack.of(context)
                  .push(GlassPage(child: _page('$name.next'))),
          child: Text('deeper $name'),
        ),
      ],
    ),
  );
}

Future<void> _mail(
  WidgetTester tester,
  GlassTabController controller,
  TextDirection direction,
) => tester.pumpWidget(
  GlassTestApp(
    textDirection: direction,
    home: GlassTabScaffold(
      controller: controller,
      tabs: [
        GlassTab(
          id: 'mail',
          icon: const SizedBox.square(dimension: 24),
          label: const Text('Mail'),
          builder: (context) => _page('Root'),
        ),
      ],
    ),
  ),
);

Future<void> _pump(
  WidgetTester tester,
  GlassTabController controller,
  Size size, {
  bool scrolls = false,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: GlassTestScope(
        child: GlassTabScaffold(
          controller: controller,
          tabs: [
            GlassTab(
              id: 'mail',
              icon: const SizedBox.square(dimension: 24),
              label: const Text('Mail'),
              builder: (context) => _List(scrolls: scrolls),
              detailPlaceholderBuilder: (context) => const Text('Nothing open'),
            ),
            GlassTab(
              id: 'plain',
              icon: const SizedBox.square(dimension: 24),
              label: const Text('Plain'),
              builder: (context) => _page('Plain'),
            ),
          ],
        ),
      ),
    ),
  );
}

// A scaffold whose mail tab shows the app's own pages, one [_Opener] for
// each of [names], made afresh on every build; a removal the scaffold
// reports is added to [removed] and taken out of [names].
Future<void> _pumpOwned(
  WidgetTester tester,
  ValueNotifier<List<String>> names,
  List<String> removed,
  Size size, {
  bool keyed = false,
  GlassTabController? controller,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: GlassTestScope(
        child: ValueListenableBuilder(
          valueListenable: names,
          builder: (context, shown, _) {
            final pages = [
              for (final name in shown)
                GlassPage<Object?>(
                  key: keyed ? ValueKey(name) : null,
                  child: _Opener(name),
                ),
            ];
            return GlassTabScaffold(
              controller: controller,
              tabs: [
                GlassTab(
                  id: 'mail',
                  icon: const SizedBox.square(dimension: 24),
                  label: const Text('Mail'),
                  builder: (context) => const _List(),
                  detailPlaceholderBuilder: (context) =>
                      const Text('Nothing open'),
                  pages: pages,
                  onDidRemovePage: (page) {
                    final at = pages.indexOf(page);
                    removed.add(shown[at]);
                    names.value = [...names.value]..removeAt(at);
                  },
                ),
                GlassTab(
                  id: 'plain',
                  icon: const SizedBox.square(dimension: 24),
                  label: const Text('Plain'),
                  builder: (context) => _page('Plain'),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

// In logical points.
Rect _globalRect(SemanticsNode node) {
  var rect = node.rect;
  for (SemanticsNode? at = node; at != null; at = at.parent) {
    final transform = at.transform;
    if (transform != null) rect = MatrixUtils.transformRect(transform, rect);
  }
  final ratio = TestWidgetsFlutterBinding
      .instance
      .platformDispatcher
      .implicitView!
      .devicePixelRatio;
  return MatrixUtils.transformRect(
    Matrix4.diagonal3Values(1 / ratio, 1 / ratio, 1),
    rect,
  );
}

// The split view's sidebar button: an iPad in portrait keeps the tab bar
// at the bottom, so no tab sidebar's button reads the same.
FinderBase<SemanticsNode> _splitSidebar(String label) =>
    find.semantics.byLabel(label);

int _taps(WidgetTester tester, String name) => tester
    .state<_CounterState>(
      find.ancestor(
        of: find.textContaining(RegExp('^$name [0-9]+\$')),
        matching: find.byType(_Counter),
      ),
    )
    .taps;

// The back buttons on screen, named as the bar names them: after the page
// below.
Iterable<String> _backs(WidgetTester tester) => find.semantics
    .byPredicate(
      (node) =>
          node.flagsCollection.isButton &&
          node.label.endsWith(' bar') &&
          !node.label.startsWith('open'),
    )
    .evaluate()
    .map((node) => node.label);

const _phone = Size(402, 874);
const _iPadPro11 = Size(834, 1210);

void main() {
  testWidgets('a link that opens two pages at once leaves the islands of the '
      'one below alone until it shows, and there they stand whole', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = GlassTabController()
      ..setPages('mail', [
        GlassPage(
          child: GlassPageScaffold(
            navigationBar: const GlassNavigationBar(title: Text('Folder')),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: GlassContainer(
                child: Row(
                  children: [
                    for (final id in ['field', 'send'])
                      GlassIsland(
                        id: id,
                        child: SizedBox.square(
                          dimension: 50,
                          child: Text(id),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        GlassPage(child: _page('Thread')),
      ]);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          controller: controller,
          tabs: [
            GlassTab(
              id: 'mail',
              icon: const SizedBox.square(dimension: 24),
              label: const Text('Mail'),
              builder: (context) => _page('Root'),
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    final field = find.text('field', skipOffstage: false);
    expect(tester.renderObject<RenderBox>(field).hasSize, isFalse);
    controller.pop('mail');
    await tester.pump();
    await tester.pump(glassPumpStep);
    for (final id in ['field', 'send']) {
      expect(contentOpacityOf(tester, find.text(id)), 1, reason: id);
    }
  });

  testWidgets('of any count of pages an app gives a tab at once the top one '
      'has its bars', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final pages = ValueNotifier(<String>[]);
    addTearDown(pages.dispose);
    var pressed = <String>[];
    Widget page(String name) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(title: Text(name)),
      toolbar: GlassToolbar(
        items: [
          GlassBarItem(
            label: Text('Reply to $name'),
            onPressed: () => pressed.add(name),
          ),
        ],
      ),
      child: const SizedBox.expand(),
    );
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: pages,
          builder: (context, names, _) => GlassTabScaffold(
            tabs: [
              GlassTab(
                id: 'mail',
                icon: const SizedBox.square(dimension: 24),
                label: const Text('Mail'),
                builder: (context) => page('Mail'),
                pages: [
                  for (final name in names)
                    GlassPage<void>(key: ValueKey(name), child: page(name)),
                ],
                onDidRemovePage: (_) {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.settleMotion();
    for (final names in [
      ['Folder', 'Thread', 'Letter'],
      ['Folder'],
      ['Folder', 'a', 'b', 'c', 'd'],
      <String>[],
    ]) {
      pressed = [];
      pages.value = names;
      await tester.settleMotion();
      final top = names.lastOrNull ?? 'Mail';
      tester.semantics.tap(find.semantics.byLabel('Reply to $top'));
      await tester.settleMotion();
      expect(pressed, [top], reason: '$names');
    }
  });

  group('GlassTabController', () {
    test('pushes, pops and sets the pages of each tab apart', () {
      final controller = GlassTabController();
      addTearDown(controller.dispose);
      var heard = 0;
      controller.addListener(() => heard++);
      const a = GlassPage<void>(key: ValueKey('a'), child: SizedBox());
      const b = GlassPage<void>(key: ValueKey('b'), child: SizedBox());
      controller
        ..push('mail', a)
        ..push('mail', b)
        ..push('plain', const GlassPage(child: SizedBox()));
      expect(controller.pagesOf('mail'), [a, b]);
      expect(controller.pagesOf('plain'), hasLength(1));
      controller.pop('mail');
      expect(controller.pagesOf('mail'), [a]);
      controller.popToRoot('plain');
      expect(controller.pagesOf('plain'), isEmpty);
      controller
        ..setPages('mail', [b])
        ..selectedTab = 'plain';
      expect(controller.pagesOf('mail'), [b]);
      expect(controller.selectedTab, 'plain');
      expect(heard, 7);
      controller
        ..pop('plain')
        ..selectedTab = 'plain'
        ..setPages('mail', [b]);
      expect(heard, 7, reason: 'nothing changed');
    });
  });

  testWidgets('on a phone a push covers the list and a back pops it', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    expect(find.text('List bar'), findsOneWidget);
    await tester.tap(find.text('open A'));
    await tester.settleMotion();
    expect(controller.pagesOf('mail'), hasLength(1));
    expect(find.text('A 0'), findsOneWidget);
    expect(find.text('List 0'), findsNothing);
    expect(_backs(tester), ['List bar']);
    final handled = await tester.binding.handlePopRoute();
    expect(handled, isTrue);
    await tester.settleMotion();
    expect(controller.pagesOf('mail'), isEmpty);
    expect(find.text('List 0'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('on an iPad a list tab shows its root beside the placeholder, '
      'a push from the list replaces the detail and a push from the detail '
      'goes on top', (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11);
    expect(find.text('List bar'), findsOneWidget);
    expect(find.text('Nothing open'), findsOneWidget);
    await tester.tap(find.text('open A'));
    await tester.settleMotion();
    expect(find.text('Nothing open'), findsNothing);
    expect(find.text('A 0'), findsOneWidget);
    expect(find.text('List 0'), findsOneWidget);
    expect(
      _backs(tester),
      isEmpty,
      reason: 'the first page of the detail column has no back button',
    );
    await tester.tap(find.text('open B'));
    await tester.settleMotion();
    expect(controller.pagesOf('mail'), hasLength(1));
    expect(find.text('B 0'), findsOneWidget);
    expect(find.text('A 0'), findsNothing);
    await tester.tap(find.text('deeper B'));
    await tester.settleMotion();
    expect(controller.pagesOf('mail'), hasLength(2));
    expect(find.text('B.next 0'), findsOneWidget);
    expect(find.text('List 0'), findsOneWidget);
    expect(_backs(tester), ['B bar']);
    semantics.dispose();
  });

  testWidgets('an iPad window too narrow for the list beside its pages keeps '
      'the bottom bar and hides the list until its button shows it', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, const Size(700, 834));
    expect(find.byType(GlassFloatingTabBar), findsOneWidget);
    expect(find.semantics.byLabel('List bar'), findsNothing);
    tester.semantics.tap(_splitSidebar('Show Sidebar'));
    await tester.settleMotion();
    expect(find.semantics.byLabel('List bar'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('on an iPad the sidebar button hides the list column, which '
      'stays hidden across a flip of the width and a change of tab', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11);
    tester.semantics.tap(_splitSidebar('Hide Sidebar'));
    await tester.settleMotion();
    expect(_splitSidebar('Show Sidebar'), findsOneWidget);
    expect(find.semantics.byLabel('List bar'), findsNothing);

    await _pump(tester, controller, _phone);
    await tester.settleMotion();
    expect(find.semantics.byLabel('List bar'), findsOneWidget);
    await _pump(tester, controller, _iPadPro11);
    await tester.settleMotion();
    expect(_splitSidebar('Show Sidebar'), findsOneWidget);

    await tester.tap(find.text('Plain').last);
    await tester.settleMotion();
    await tester.tap(find.text('Mail').last);
    await tester.settleMotion();
    expect(_splitSidebar('Show Sidebar'), findsOneWidget);
    tester.semantics.tap(_splitSidebar('Show Sidebar'));
    await tester.settleMotion();
    expect(find.semantics.byLabel('List bar'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('on an iPad a route the list pushes with its navigator stays '
      'in the list column and goes back with the system back', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11);
    final column = tester.getCenter(find.text('List 0')).dx;
    await tester.tap(find.text('route List'));
    await tester.settleMotion();
    expect(find.text('Nothing open'), findsOneWidget);
    expect(
      tester.getCenter(find.text('List.routed 0')).dx,
      moreOrLessEquals(column, epsilon: 1),
      reason: 'the route covers the column alone',
    );
    expect(controller.pagesOf('mail'), isEmpty);
    final handled = await tester.binding.handlePopRoute();
    expect(handled, isTrue);
    await tester.settleMotion();
    expect(find.text('List.routed 0'), findsNothing);
    expect(find.text('List 0'), findsOneWidget);
  });

  testWidgets('a page set again with the same key keeps its state, and a '
      'page reads the arguments it was pushed with', (tester) async {
    final controller = GlassTabController(initialTab: 'plain');
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    GlassPage<Object?> thread(int id) => GlassPage(
      key: ValueKey('thread $id'),
      arguments: id,
      child: Builder(
        builder: (context) => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const _Counter('Thread'),
            Text('arguments ${GlassTabStack.of(context).page?.arguments}'),
          ],
        ),
      ),
    );
    controller.setPages('plain', [thread(7)]);
    await tester.settleMotion();
    expect(find.text('arguments 7'), findsOneWidget);
    await tester.tap(find.text('Thread 0'));
    await tester.pump();
    controller.setPages('plain', [thread(7)]);
    await tester.settleMotion();
    expect(find.text('Thread 1'), findsOneWidget);
    expect(controller.pagesOf('plain').single.key, const ValueKey('thread 7'));
    controller.setPages('plain', [thread(8)]);
    await tester.settleMotion();
    expect(find.text('Thread 0'), findsOneWidget);
    expect(find.text('arguments 8'), findsOneWidget);
  });

  testWidgets('a page pushed onto a tab stays while its canPop is false, and '
      'tells its onPopInvoked in its own type', (tester) async {
    final controller = GlassTabController(initialTab: 'plain');
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    final kept = <(bool, String?)>[];
    controller.push(
      'plain',
      GlassPage<String>(
        canPop: false,
        onPopInvoked: (didPop, result) => kept.add((didPop, result)),
        child: _page('Draft'),
      ),
    );
    await tester.settleMotion();
    await tester.binding.handlePopRoute();
    await tester.settleMotion();
    expect(find.text('Draft 0'), findsOneWidget);
    expect(kept, [(false, null)]);
    expect(controller.pagesOf('plain'), hasLength(1));
  });

  testWidgets('on an iPad a row that opens another page in the detail '
      'column opens a page of its own, not the one open there', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11);
    await tester.tap(find.text('open A'));
    await tester.settleMotion();
    await tester.tap(find.text('A 0'));
    await tester.pump();
    expect(find.text('A 1'), findsOneWidget);
    await tester.tap(find.text('open B'));
    await tester.settleMotion();
    expect(find.text('B 0'), findsOneWidget);
    expect(controller.pagesOf('mail'), hasLength(1));
  });

  testWidgets('a page keeps its state when the width flips under it', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    await tester.tap(find.text('List 0'));
    await tester.pump();
    await tester.tap(find.text('open A'));
    await tester.settleMotion();
    await tester.tap(find.text('A 0'));
    await tester.pump();
    await tester.tap(find.text('A 1'));
    await tester.pump();
    final page = tester.state<_CounterState>(
      find.ancestor(of: find.text('A 2'), matching: find.byType(_Counter)),
    );

    await _pump(tester, controller, _iPadPro11);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('A 2'), findsOneWidget);
    expect(find.text('List 1'), findsOneWidget);
    expect(
      tester.state<_CounterState>(
        find.ancestor(of: find.text('A 2'), matching: find.byType(_Counter)),
      ),
      same(page),
    );

    await _pump(tester, controller, _phone);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('A 2'), findsOneWidget);
    expect(_taps(tester, 'A'), 2);
    await tester.binding.handlePopRoute();
    await tester.settleMotion();
    expect(controller.pagesOf('mail'), isEmpty);
    expect(find.text('List 1'), findsOneWidget);
  });

  testWidgets('a list that scrolls goes under its page as the width '
      'narrows, with semantics on', (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11, scrolls: true);
    await tester.tap(find.text('open A'));
    await tester.settleMotion();
    for (final size in [_phone, _iPadPro11, _phone]) {
      await _pump(tester, controller, size, scrolls: true);
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
      expect(
        find.text('List 0'),
        size == _iPadPro11 ? findsOneWidget : findsNothing,
        reason: 'the list beside its page only where regular',
      );
    }
    expect(find.text('A 0'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    expect(find.text('List 0'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a flip in the middle of a push lands the page at rest', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    await tester.tap(find.text('open A'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    await _pump(tester, controller, _iPadPro11);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('A 0'), findsOneWidget);
    await _pump(tester, controller, _phone);
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('A bar')).dx,
      lessThan(_phone.width / 2),
      reason: 'the page stands at rest over the list',
    );
  });

  testWidgets('the system back pops the shown tab alone', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    await tester.tap(find.text('open A'));
    await tester.settleMotion();
    await tester.tap(find.text('Plain'));
    await tester.settleMotion();
    expect(find.text('Plain 0'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.settleMotion();
    expect(
      controller.pagesOf('mail'),
      hasLength(1),
      reason: 'the tab left keeps its page',
    );
  });

  testWidgets('the system back leaves the pages of a tab left alone while '
      'it pops the shown one', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    await tester.tap(find.text('open A'));
    await tester.settleMotion();
    await tester.tap(find.text('Plain').last);
    await tester.settleMotion();
    await tester.tap(find.text('route Plain'));
    await tester.settleMotion();
    expect(find.text('Plain.routed 0'), findsOneWidget);
    final handled = await tester.binding.handlePopRoute();
    expect(handled, isTrue);
    await tester.settleMotion();
    expect(find.text('Plain 0'), findsOneWidget);
    expect(controller.pagesOf('mail'), hasLength(1));
  });

  testWidgets('on an iPad one system back pops one page, the detail '
      'column first', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11);
    await tester.tap(find.text('route List'));
    await tester.settleMotion();
    controller.push('mail', GlassPage(child: _page('Pushed')));
    await tester.settleMotion();
    await tester.tap(find.text('route Pushed'));
    await tester.settleMotion();
    expect(find.text('Pushed.routed 0'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.settleMotion();
    expect(find.text('Pushed.routed 0'), findsNothing);
    expect(find.text('Pushed 0'), findsOneWidget);
    expect(find.text('List.routed 0'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.settleMotion();
    expect(find.text('List.routed 0'), findsOneWidget);
    expect(
      controller.pagesOf('mail'),
      hasLength(1),
      reason:
          'the first page '
          'of the detail column stays',
    );
  });

  testWidgets('a route a page pushes on its tab goes back with the system '
      'back, under the tab bar', (tester) async {
    final controller = GlassTabController(initialTab: 'plain');
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    await tester.tap(find.text('route Plain'));
    await tester.settleMotion();
    expect(find.text('Plain.routed 0'), findsOneWidget);
    expect(find.text('Mail'), findsWidgets, reason: 'the tab bar stays');
    final handled = await tester.binding.handlePopRoute();
    expect(handled, isTrue);
    await tester.settleMotion();
    expect(find.text('Plain.routed 0'), findsNothing);
    expect(find.text('Plain 0'), findsOneWidget);
  });

  for (final (name, window) in [('phone', _phone), ('iPad', _iPadPro11)]) {
    testWidgets('selecting the selected tab again takes off what a page pushed '
        'on its navigator, $name', (tester) async {
      final controller = GlassTabController();
      addTearDown(controller.dispose);
      await _pump(tester, controller, window);
      await tester.tap(find.text('route List'));
      await tester.settleMotion();
      expect(find.text('List.routed 0'), findsOneWidget);
      await tester.selectGlassTab('Mail');
      expect(find.text('List.routed 0'), findsNothing);
      expect(find.text('List 0'), findsOneWidget);

      await tester.tap(find.text('open A'));
      await tester.settleMotion();
      expect(find.text('A 0'), findsOneWidget);
      await tester.selectGlassTab('Mail');
      expect(controller.pagesOf('mail'), isEmpty);
      expect(find.text('List 0'), findsOneWidget);

      // With a page the controller pushed above that route, both go at once.
      await tester.tap(find.text('route List'));
      await tester.settleMotion();
      controller.push(
        'mail',
        const GlassPage(title: 'Above', child: Text('Above body')),
      );
      await tester.settleMotion();
      expect(find.text('Above body'), findsOneWidget);
      await tester.selectGlassTab('Mail');
      expect(find.text('Above body'), findsNothing);
      expect(find.text('List.routed 0'), findsNothing);
      expect(find.text('List 0'), findsOneWidget);
    });
  }

  testWidgets('selecting the selected tab again pops it to its root', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    await tester.tap(find.text('open A'));
    await tester.settleMotion();
    await tester.tap(find.text('deeper A'));
    await tester.settleMotion();
    expect(controller.pagesOf('mail'), hasLength(2));
    await tester.tap(find.text('Mail').last);
    await tester.settleMotion();
    expect(controller.pagesOf('mail'), isEmpty);
    expect(
      controller.selectedTab,
      isNull,
      reason:
          'the first tab shown for a controller that selects none is the '
          'selected tab, and a tap on it writes nothing',
    );
    expect(find.text('List 0'), findsOneWidget);
  });

  testWidgets('on an iPad in portrait with the list hidden, a page '
      'deep in the detail keeps the list button before its back button, and '
      'selecting the selected tab again pops it to its root', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11);
    await tester.tap(find.text('open A'));
    await tester.settleMotion();
    await tester.tap(find.text('deeper A'));
    await tester.settleMotion();
    tester.semantics.tap(_splitSidebar('Hide Sidebar'));
    await tester.settleMotion();
    expect(find.semantics.byLabel('List bar'), findsNothing);
    expect(find.text('A.next 0'), findsOneWidget);
    expect(_backs(tester), ['A bar']);
    final list = _globalRect(_splitSidebar('Show Sidebar').evaluate().single);
    final back = _globalRect(find.semantics.byLabel('A bar').evaluate().single);
    expect(list.top, back.top);
    expect(back.left - list.right, greaterThanOrEqualTo(12));

    await tester.tap(find.text('Mail').last);
    await tester.settleMotion();
    expect(controller.pagesOf('mail'), isEmpty);
    expect(find.text('Nothing open'), findsOneWidget);
    expect(_splitSidebar('Show Sidebar'), findsOneWidget);
    tester.semantics.tap(_splitSidebar('Show Sidebar'));
    await tester.settleMotion();
    expect(find.semantics.byLabel('List bar'), findsOneWidget);
    semantics.dispose();
  });

  for (final (device, size) in const [
    ('a phone', _phone),
    ('an iPad', _iPadPro11),
  ]) {
    testWidgets('on $device pages set in place of two pages replace both '
        'at once', (tester) async {
      final controller = GlassTabController();
      addTearDown(controller.dispose);
      await _pump(tester, controller, size);
      await tester.tap(find.text('open A'));
      await tester.settleMotion();
      await tester.tap(find.text('deeper A'));
      await tester.settleMotion();
      expect(controller.pagesOf('mail'), hasLength(2));
      controller.setPages('mail', [const GlassPage(child: _Opener('B'))]);
      await tester.settleMotion();
      await tester.pump();
      expect(find.text('B bar'), findsWidgets);
      expect(find.text('A.next bar', skipOffstage: false), findsNothing);
      expect(find.text('A bar', skipOffstage: false), findsNothing);
    });
  }

  for (final (what, change, left) in [
    (
      'takes the one under it out',
      (List<GlassPage<void>> pages) => [pages.last],
      <String>[],
    ),
    (
      'pushes another',
      (List<GlassPage<void>> pages) => [
        ...pages,
        GlassPage<void>(name: 'Three', child: _page('Three')),
      ],
      ['One', 'Three'],
    ),
  ]) {
    testWidgets('a page popped by the system back as the app $what is the one '
        'that leaves the stack', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final controller = GlassTabController();
      addTearDown(controller.dispose);
      await _mail(tester, controller, TextDirection.ltr);
      final pages = [
        for (final name in ['One', 'Two'])
          GlassPage<void>(name: name, child: _page(name)),
      ];
      controller.setPages('mail', pages);
      await tester.settleMotion();

      controller.setPages('mail', change(pages));
      await tester.binding.handlePopRoute();
      await tester.settleMotion();
      expect(
        [for (final page in controller.pagesOf('mail')) page.name],
        left,
      );
      expect(find.text('Two 0'), findsNothing);
      expect(find.text('${left.lastOrNull ?? 'Root'} 0'), findsOneWidget);
    });
  }

  testWidgets('a page leaving keeps its state until it is gone', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    await tester.tap(find.text('open A'));
    await tester.settleMotion();
    await tester.tap(find.text('A 0'));
    await tester.pump();
    controller.popToRoot('mail');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('A 1'), findsOneWidget);
    expect(find.text('A 0'), findsNothing);
    await tester.settleMotion();
    expect(find.text('A 1'), findsNothing);
  });

  for (final left in ['before', 'in the middle of the change']) {
    testWidgets('pages replaced in a tab left $left do not live on in it', (
      tester,
    ) async {
      Finder kept(String name) => find.text('$name 0', skipOffstage: false);
      final controller = GlassTabController();
      addTearDown(controller.dispose);
      await _pump(tester, controller, _phone);
      controller
        ..push('mail', GlassPage(child: _page('One')))
        ..push('mail', GlassPage(child: _page('Two')));
      await tester.settleMotion();
      void replace() => controller.setPages('mail', [
        GlassPage(child: _page('Three')),
        GlassPage(child: _page('Four')),
      ]);
      Future<void> leave() async {
        await tester.tap(find.text('Plain').hitTestable());
        await tester.settleMotion();
      }

      if (left == 'before') {
        await leave();
        replace();
        await tester.pump();
      } else {
        replace();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await leave();
      }
      await tester.pump();
      expect(kept('One'), findsNothing);
      expect(kept('Two'), findsNothing);
      expect(kept('Three'), findsOneWidget);
      expect(kept('Four'), findsOneWidget);

      await tester.tap(find.text('Mail').hitTestable());
      await tester.settleMotion();
      expect(tester.getCenter(find.text('Four 0')).dx, _phone.width / 2);
      controller.pop('mail');
      await tester.settleMotion();
      expect(find.text('Three 0'), findsOneWidget);
    });
  }

  testWidgets('a tab left and shown again while a page comes in shows the page '
      'below it', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    controller.push('mail', GlassPage(child: _page('One')));
    await tester.settleMotion();
    controller.setPages('mail', [GlassPage(child: _page('Two'))]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('Plain').hitTestable());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.tap(find.text('Mail').hitTestable());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final comes = tester.getCenter(find.text('Two 0')).dx;
    expect(comes, greaterThan(_phone.width / 2 + 10));
    expect(find.text('List 0'), findsOneWidget);
    await tester.settleMotion();
    expect(tester.getCenter(find.text('Two 0')).dx, _phone.width / 2);
    expect(find.text('List 0'), findsNothing);
  });

  for (final (what, routed, takesOff) in [
    ('popped', false, (GlassTabController tabs) => tabs.pop('mail')),
    (
      'popped with the page below it',
      false,
      (GlassTabController tabs) => tabs.popToRoot('mail'),
    ),
    (
      'popped from under a route of a navigator',
      true,
      (GlassTabController tabs) => tabs.pop('mail'),
    ),
  ]) {
    for (final direction in TextDirection.values) {
      testWidgets('a page $what while the one over it goes out follows it '
          '(${direction.name})', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final controller = GlassTabController();
        addTearDown(controller.dispose);
        await _mail(tester, controller, direction);
        controller
          ..push('mail', GlassPage(child: _page('One')))
          ..push('mail', GlassPage(child: _page('Two')));
        await tester.settleMotion();
        if (routed) {
          await tester.tap(find.text('route Two'));
        } else {
          controller.push('mail', GlassPage(child: _page('Two.routed')));
        }
        await tester.settleMotion();

        final probe = GlassContinuityProbe(tester);
        await probe.pump(2);
        Navigator.of(tester.element(find.text('Two.routed 0'))).pop();
        await probe.pump(12);
        final two = find.text('Two 0');
        final middle = tester.getCenter(two).dx;
        takesOff(controller);
        final way = <double>[];
        for (var frame = 0; frame < 90; frame++) {
          await probe.pump(1);
          if (two.evaluate().isEmpty) break;
          way.add(tester.getCenter(two).dx - middle);
        }
        expect(two, findsNothing);
        final width = GlassTestWindows.iPhone.size.width;
        expect(
          way.last,
          moreOrLessEquals(
            direction == TextDirection.ltr ? width : -width,
            epsilon: 10,
          ),
        );
        expect(probe.takeJumps(), isEmpty);
      });
    }
  }

  for (final direction in TextDirection.values) {
    final width = GlassTestWindows.iPhone.size.width;
    // How far the middle of what [name] says stands from the window's toward
    // the side its page comes from.
    double aside(WidgetTester tester, String name) {
      final away = tester.getCenter(find.text('$name 0')).dx - width / 2;
      return direction == TextDirection.ltr ? away : -away;
    }

    for (final (what, over) in [
      (
        'one that comes in',
        (WidgetTester tester, GlassTabController tabs) async {
          tabs.push('mail', GlassPage(child: _page('Three')));
          for (var frame = 0; frame < 6; frame++) {
            await tester.pump(glassPumpStep);
          }
          return null;
        },
      ),
      (
        'one a finger holds',
        (WidgetTester tester, GlassTabController tabs) async {
          tabs.push('mail', GlassPage(child: _page('Three')));
          await tester.settleMotion();
          final toward = direction == TextDirection.ltr ? 1.0 : -1.0;
          final finger = await tester.startGesture(
            Offset(toward > 0 ? 5 : width - 5, 500),
          );
          for (var frame = 0; frame < 6; frame++) {
            await finger.moveBy(Offset(30 * toward, 0));
            await tester.pump(glassPumpStep);
          }
          return finger;
        },
      ),
      (
        'a dialog',
        (WidgetTester tester, GlassTabController tabs) async {
          unawaited(
            Navigator.of(tester.element(find.text('Two 0'))).push(
              RawDialogRoute<void>(
                pageBuilder: (_, _, _) => const Center(child: Text('Dialog')),
              ),
            ),
          );
          await tester.settleMotion();
          return null;
        },
      ),
    ]) {
      testWidgets('a page seen under $what goes out as the stack goes to its '
          'root (${direction.name})', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final controller = GlassTabController();
        addTearDown(controller.dispose);
        await _mail(tester, controller, direction);
        controller
          ..push('mail', GlassPage(child: _page('One')))
          ..push('mail', GlassPage(child: _page('Two')));
        await tester.settleMotion();
        final finger = await over(tester, controller);

        controller.popToRoot('mail');
        await finger?.up();
        var stood = aside(tester, 'Two');
        for (var frame = 0; frame < 90; frame++) {
          await tester.pump(glassPumpStep);
          expect(find.text('One 0'), findsNothing);
          if (find.text('Two 0').evaluate().isEmpty) break;
          final stands = aside(tester, 'Two');
          // The page over it still comes on for the frame that hears of it.
          expect(stands - stood, inInclusiveRange(-12, width / 3));
          stood = stands;
        }
        expect(find.text('Two 0'), findsNothing);
        expect(stood, greaterThan(width * 0.95));
      });
    }

    testWidgets('of pages put on a stack together the last, taken off before '
        'it has come in, leaves the one below coming in (${direction.name})', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final controller = GlassTabController();
      addTearDown(controller.dispose);
      await _mail(tester, controller, direction);
      await tester.settleMotion();
      controller
        ..push('mail', GlassPage(child: _page('One')))
        ..push('mail', GlassPage(child: _page('Two')));
      for (var frame = 0; frame < 5; frame++) {
        await tester.pump(glassPumpStep);
      }
      final came = aside(tester, 'Two');
      controller.pop('mail');
      await tester.pump(glassPumpStep);
      expect(aside(tester, 'One'), inExclusiveRange(width / 8, came));
      await tester.settleMotion();
      expect(find.text('Two 0'), findsNothing);
      expect(aside(tester, 'One'), moreOrLessEquals(0));
    });
  }

  testWidgets('a page put under one that comes in and taken off with it leaves '
      'the page below them', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _mail(tester, controller, TextDirection.ltr);
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester)..sample();
    final [one, two] = [
      for (final name in ['One', 'Two']) GlassPage<void>(child: _page(name)),
    ];
    controller.setPages('mail', [two]);
    await probe.pump(6);
    controller.setPages('mail', [one, two]);
    await probe.pump(6);
    controller.popToRoot('mail');
    await probe.pump(60);
    expect(probe.takeJumps(), isEmpty);
    expect(find.text('Root 0'), findsOneWidget);
    expect(find.text('Two 0'), findsNothing);
    controller.push('mail', one);
    await tester.settleMotion();
    expect(find.text('One 0'), findsOneWidget);
  });

  testWidgets('a page taken from under one that comes in leaves the page '
      'below on its way', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _mail(tester, controller, TextDirection.ltr);
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester)..sample();
    final [one, two] = [
      for (final name in ['One', 'Two']) GlassPage<void>(child: _page(name)),
    ];
    controller.setPages('mail', [one, two]);
    await probe.pump(6);
    controller.setPages('mail', [two]);
    await probe.pump(60);
    expect(probe.takeJumps(), isEmpty);
    expect(find.text('Two 0'), findsOneWidget);
  });

  testWidgets('a page pushed carries its arguments to its route, and its '
      'stack answers with the page', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    final page = GlassPage<Object?>(
      arguments: 7,
      child: Builder(
        builder: (context) => Text(
          'arguments ${ModalRoute.settingsOf(context)!.arguments}',
        ),
      ),
    );
    GlassTabStack.of(tester.element(find.text('open A'))).push(page);
    await tester.settleMotion();
    expect(find.text('arguments 7'), findsOneWidget);
    expect(
      GlassTabStack.of(tester.element(find.text('arguments 7'))).page,
      same(page),
    );
  });

  testWidgets('one const page pushed twice is two pages', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    const page = GlassPage<Object?>(child: _Opener('Twice'));
    controller
      ..push('mail', page)
      ..push('mail', page);
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    expect(_backs(tester), ['Twice bar']);
    await tester.tap(find.text('Twice 0'));
    await tester.pump();
    controller.pop('mail');
    await tester.settleMotion();
    expect(find.text('Twice 0'), findsOneWidget);
    expect(_backs(tester), ['List bar']);
  });

  testWidgets('one const page pushed again while it goes back is a page of '
      'its own', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    const page = GlassPage<Object?>(child: _Opener('Again'));
    controller.push('mail', page);
    await tester.settleMotion();
    await tester.tap(find.text('Again 0'));
    await tester.pump();
    controller.pop('mail');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    controller.push('mail', page);
    await tester.pump();
    await tester.pump(glassPumpStep);
    expect(tester.takeException(), isNull);
    expect(find.text('Again 1'), findsOneWidget);
    expect(find.text('Again 0'), findsOneWidget);
    await tester.settleMotion();
    expect(find.text('Again 0'), findsOneWidget);
    expect(find.text('Again 1'), findsNothing);
  });

  testWidgets('a page with a source zooms out of it', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    final link = MotionSource();
    await _pump(tester, controller, _phone);
    GlassTabStack.of(tester.element(find.text('open A'))).push(
      GlassPage(
        child: GlassPageScaffold(
          child: Center(
            child: GlassZoomSource(
              source: link,
              borderRadius: BorderRadius.circular(16),
              child: const SizedBox(
                width: 160,
                height: 100,
                child: ColoredBox(color: Color(0xFF3478F6)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final source = tester.getRect(find.byType(GlassZoomSource));
    GlassTabStack.of(tester.element(find.byType(GlassZoomSource))).push(
      GlassPage(source: link, child: _page('Zoomed')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final page = find.ancestor(
      of: find.text('Zoomed bar'),
      matching: find.byType(GlassPageScaffold),
    );
    final mid = tester.getRect(page);
    expect(mid.width, inExclusiveRange(source.width, _phone.width));
    expect(mid.height, inExclusiveRange(source.height, _phone.height));
    expect(mid.center.dx, moreOrLessEquals(source.center.dx, epsilon: 1));
    await tester.settleMotion();
    expect(find.text('Zoomed 0'), findsOneWidget);
    expect(tester.getRect(page), Offset.zero & _phone);
  });

  testWidgets('cards stay in the list while the pages they open stand beside '
      'it, and hide under one that covers it', (tester) async {
    final cards = [MotionSource(), MotionSource()];
    Future<void> show(Size window) async {
      tester.view
        ..physicalSize = window
        ..devicePixelRatio = 1;
      await tester.pumpWidget(
        GlassTestApp(
          key: ValueKey(window),
          home: GlassTabScaffold(
            tabs: [
              GlassTab(
                id: 'a',
                icon: const SizedBox(),
                label: const Text('A'),
                detailPlaceholderBuilder: (_) => const Text('Nothing open'),
                builder: (_) => GlassPageScaffold(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final (i, card) in cards.indexed)
                        GlassZoomSource(
                          source: card,
                          child: SizedBox.square(
                            dimension: 100,
                            child: Text('card $i'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              GlassTab(
                id: 'b',
                icon: const SizedBox(),
                label: const Text('B'),
                builder: (_) => _page('B'),
              ),
            ],
          ),
        ),
      );
      await tester.settleMotion();
    }

    Future<void> open(int i) async {
      GlassTabStack.of(
        tester.element(find.text('card $i')),
      ).push(GlassPage(source: cards[i], child: _page('Open $i')));
      await tester.settleMotion();
      expect(find.text('Open $i 0'), findsOneWidget);
    }

    addTearDown(tester.view.reset);
    const wide = Size(1366, 1024);
    await show(wide);
    for (final i in [0, 1]) {
      await open(i);
      expect([for (final card in cards) card.isHidden], [false, false]);
    }
    await show(_phone);
    await open(0);
    expect(cards.first.isHidden, isTrue);
    tester.view.physicalSize = wide;
    await tester.settleMotion();
    expect(find.text('Open 0 0'), findsOneWidget);
    expect(cards.first.isHidden, isFalse, reason: 'in a window made wide');
  });

  group("an app's own pages", () {
    late ValueNotifier<List<String>> names;
    late List<String> removed;
    setUp(() {
      names = ValueNotifier([]);
      removed = [];
    });
    tearDown(() => names.dispose());

    testWidgets('are the stack: a back swipe reports its page once', (
      tester,
    ) async {
      names.value = ['A'];
      await _pumpOwned(tester, names, removed, _phone);
      await tester.settleMotion();
      expect(find.text('A 0'), findsOneWidget);
      await tester.timedDragFrom(
        const Offset(2, 437),
        const Offset(360, 0),
        const Duration(milliseconds: 300),
      );
      await tester.settleMotion();
      expect(removed, ['A']);
      expect(names.value, isEmpty);
      expect(find.text('List 0'), findsOneWidget);
    });

    testWidgets('a selection of the selected tab reports each page, top '
        'first', (tester) async {
      names.value = ['A', 'B'];
      await _pumpOwned(tester, names, removed, _phone);
      await tester.settleMotion();
      expect(find.text('B 0'), findsOneWidget);
      await tester.tap(find.text('Mail').last);
      await tester.settleMotion();
      expect(removed, ['B', 'A']);
      expect(find.text('List 0'), findsOneWidget);
    });

    testWidgets('a navigator that pops two pages in one call reports each '
        'once, top first', (tester) async {
      names.value = ['A', 'B'];
      await _pumpOwned(tester, names, removed, _phone);
      await tester.settleMotion();
      Navigator.of(
        tester.element(find.text('B 0')),
      ).popUntil((route) => route.isFirst);
      await tester.settleMotion();
      expect(removed, ['B', 'A']);
      expect(find.text('List 0'), findsOneWidget);
    });

    testWidgets('a cached page pushed again while it goes back is a page of '
        'its own', (tester) async {
      const page = GlassPage<Object?>(
        key: ValueKey('cached'),
        child: _Opener('Cached'),
      );
      final pages = ValueNotifier<List<GlassPage<Object?>>>([page]);
      addTearDown(pages.dispose);
      tester.view.physicalSize = _phone * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFFFFFFFF),
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
          ),
          home: GlassTestScope(
            child: ValueListenableBuilder(
              valueListenable: pages,
              builder: (context, shown, _) => GlassTabScaffold(
                tabs: [
                  GlassTab(
                    id: 'mail',
                    icon: const SizedBox.square(dimension: 24),
                    label: const Text('Mail'),
                    builder: (context) => const _List(),
                    pages: shown,
                    onDidRemovePage: (_) => pages.value = const [],
                  ),
                  GlassTab(
                    id: 'plain',
                    icon: const SizedBox.square(dimension: 24),
                    label: const Text('Plain'),
                    builder: (context) => _page('Plain'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      await tester.tap(find.text('Cached 0'));
      await tester.pump();
      pages.value = const [];
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      pages.value = const [page];
      await tester.pump();
      await tester.pump(glassPumpStep);
      expect(tester.takeException(), isNull);
      await tester.settleMotion();
      expect(find.text('Cached 0'), findsOneWidget);
    });

    testWidgets('a list that holds one page twice asserts', (tester) async {
      const page = GlassPage<Object?>(child: SizedBox());
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFFFFFFFF),
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
          ),
          home: GlassTestScope(
            child: GlassTabScaffold(
              tabs: [
                GlassTab(
                  id: 'mail',
                  icon: const SizedBox.square(dimension: 24),
                  label: const Text('Mail'),
                  builder: (context) => const _List(),
                  pages: const [page, page],
                  onDidRemovePage: (_) {},
                ),
              ],
            ),
          ),
        ),
      );
      expect(
        tester.takeException(),
        isA<AssertionError>().having(
          (error) => '${error.message}',
          'message',
          contains('one page twice'),
        ),
      );
    });

    testWidgets('its stack pops through the app', (tester) async {
      names.value = ['A', 'B'];
      await _pumpOwned(tester, names, removed, _phone);
      await tester.settleMotion();
      GlassTabStack.of(tester.element(find.text('B 0'))).pop();
      await tester.settleMotion();
      expect(removed, ['B']);
      expect(find.text('A 0'), findsOneWidget);
    });

    testWidgets('a push on their tab asserts, naming them, through the '
        "tab's stack and through the controller", (tester) async {
      final controller = GlassTabController();
      addTearDown(controller.dispose);
      await _pumpOwned(
        tester,
        names,
        removed,
        _phone,
        controller: controller,
      );
      expect(
        () => controller.push('mail', const GlassPage(child: SizedBox())),
        throwsA(
          isA<AssertionError>().having(
            (error) => '${error.message}',
            'message',
            contains('GlassTab.pages'),
          ),
        ),
      );
      controller.popToRoot('mail');
      expect(
        () => GlassTabStack.of(
          tester.element(find.text('open A')),
        ).push(const GlassPage(child: SizedBox())),
        throwsA(
          isA<AssertionError>().having(
            (error) => '${error.message}',
            'message',
            contains('GlassTab.pages'),
          ),
        ),
      );
    });

    for (final keyed in [false, true]) {
      testWidgets('a ${keyed ? 'keyed' : 'keyless'} page made afresh on '
          'every build keeps its state as the width flips', (tester) async {
        names.value = ['A'];
        await _pumpOwned(tester, names, removed, _iPadPro11, keyed: keyed);
        await tester.settleMotion();
        await tester.tap(find.text('A 0'));
        await tester.pump();
        await _pumpOwned(tester, names, removed, _phone, keyed: keyed);
        await tester.settleMotion();
        expect(tester.takeException(), isNull);
        expect(find.text('A 1'), findsOneWidget);
        names.value = [...names.value];
        await tester.settleMotion();
        expect(find.text('A 1'), findsOneWidget);
        await _pumpOwned(tester, names, removed, _iPadPro11, keyed: keyed);
        await tester.settleMotion();
        expect(find.text('A 1'), findsOneWidget);
        expect(removed, isEmpty);
      });
    }

    // Navigator matches pages without keys by their place: once A goes from
    // under B, the route that showed A shows B, with the state A had, and
    // B's own route leaves with its state. Keys keep each page its own.
    for (final keyed in [false, true]) {
      testWidgets('a ${keyed ? 'keyed' : 'keyless'} page whose page below '
          'goes ${keyed ? 'keeps its state' : 'takes the state of the page '
                    'it replaces'}', (tester) async {
        names.value = ['A', 'B'];
        await _pumpOwned(tester, names, removed, _phone, keyed: keyed);
        await tester.settleMotion();
        await tester.tap(find.text('B 0'));
        await tester.pump();
        await tester.tap(find.text('B 1'));
        await tester.pump();
        names.value = ['B'];
        await tester.settleMotion();
        expect(find.text(keyed ? 'B 2' : 'B 0'), findsOneWidget);
        expect(removed, isEmpty);
      });
    }
  });
}
