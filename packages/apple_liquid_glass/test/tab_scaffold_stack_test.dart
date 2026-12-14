import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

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
          onTap: () => GlassTabStack.of(context).push(_Opener(name)),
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
          onTap: () => GlassTabStack.of(context).push(_page('$name.next')),
          child: Text('deeper $name'),
        ),
      ],
    ),
  );
}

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
      home: GlassScope(
        renderer: const FlatGlassRenderer(),
        child: GlassTabScaffold(
          controller: controller,
          tabs: [
            GlassTab(
              id: 'mail',
              icon: const SizedBox.square(dimension: 24),
              label: const Text('Mail'),
              builder: (context) => _List(scrolls: scrolls),
              detailPlaceholder: (context) => const Text('Nothing open'),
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

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 90; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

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
const _pad = Size(834, 1210);

void main() {
  setUp(MotionClock.debugReset);

  group('GlassTabController', () {
    test('pushes, pops and sets the pages of each tab apart', () {
      final controller = GlassTabController();
      addTearDown(controller.dispose);
      var heard = 0;
      controller.addListener(() => heard++);
      final a = GlassTabPage(child: const SizedBox());
      final b = GlassTabPage(child: const SizedBox());
      controller
        ..push('mail', a)
        ..push('mail', b)
        ..push('plain', GlassTabPage(child: const SizedBox()));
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
    await _settle(tester);
    expect(controller.pagesOf('mail'), hasLength(1));
    expect(find.text('A 0'), findsOneWidget);
    expect(find.text('List 0'), findsNothing);
    expect(_backs(tester), ['List bar']);
    final handled = await tester.binding.handlePopRoute();
    expect(handled, isTrue);
    await _settle(tester);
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
    await _pump(tester, controller, _pad);
    expect(find.text('List bar'), findsOneWidget);
    expect(find.text('Nothing open'), findsOneWidget);
    await tester.tap(find.text('open A'));
    await _settle(tester);
    expect(find.text('Nothing open'), findsNothing);
    expect(find.text('A 0'), findsOneWidget);
    expect(find.text('List 0'), findsOneWidget);
    expect(
      _backs(tester),
      isEmpty,
      reason: 'the first page of the detail column has no back button',
    );
    await tester.tap(find.text('open B'));
    await _settle(tester);
    expect(controller.pagesOf('mail'), hasLength(1));
    expect(find.text('B 0'), findsOneWidget);
    expect(find.text('A 0'), findsNothing);
    await tester.tap(find.text('deeper B'));
    await _settle(tester);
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
    await _settle(tester);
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
    await _pump(tester, controller, _pad);
    tester.semantics.tap(_splitSidebar('Hide Sidebar'));
    await _settle(tester);
    expect(_splitSidebar('Show Sidebar'), findsOneWidget);
    expect(find.semantics.byLabel('List bar'), findsNothing);

    await _pump(tester, controller, _phone);
    await _settle(tester);
    expect(find.semantics.byLabel('List bar'), findsOneWidget);
    await _pump(tester, controller, _pad);
    await _settle(tester);
    expect(_splitSidebar('Show Sidebar'), findsOneWidget);

    await tester.tap(find.text('Plain').last);
    await _settle(tester);
    await tester.tap(find.text('Mail').last);
    await _settle(tester);
    expect(_splitSidebar('Show Sidebar'), findsOneWidget);
    tester.semantics.tap(_splitSidebar('Show Sidebar'));
    await _settle(tester);
    expect(find.semantics.byLabel('List bar'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('on an iPad a route the list pushes with its navigator stays '
      'in the list column and goes back with the system back', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _pad);
    final column = tester.getCenter(find.text('List 0')).dx;
    await tester.tap(find.text('route List'));
    await _settle(tester);
    expect(find.text('Nothing open'), findsOneWidget);
    expect(
      tester.getCenter(find.text('List.routed 0')).dx,
      moreOrLessEquals(column, epsilon: 1),
      reason: 'the route covers the column alone',
    );
    expect(controller.pagesOf('mail'), isEmpty);
    final handled = await tester.binding.handlePopRoute();
    expect(handled, isTrue);
    await _settle(tester);
    expect(find.text('List.routed 0'), findsNothing);
    expect(find.text('List 0'), findsOneWidget);
  });

  testWidgets('a page set again with the same key keeps its state, and a '
      'page reads the arguments it was pushed with', (tester) async {
    final controller = GlassTabController(initialTab: 'plain');
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    GlassTabPage thread(int id) => GlassTabPage(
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
    await _settle(tester);
    expect(find.text('arguments 7'), findsOneWidget);
    await tester.tap(find.text('Thread 0'));
    await tester.pump();
    controller.setPages('plain', [thread(7)]);
    await _settle(tester);
    expect(find.text('Thread 1'), findsOneWidget);
    expect(controller.pagesOf('plain').single.key, const ValueKey('thread 7'));
    controller.setPages('plain', [thread(8)]);
    await _settle(tester);
    expect(find.text('Thread 0'), findsOneWidget);
    expect(find.text('arguments 8'), findsOneWidget);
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
    await _settle(tester);
    await tester.tap(find.text('A 0'));
    await tester.pump();
    await tester.tap(find.text('A 1'));
    await tester.pump();
    final page = tester.state<_CounterState>(
      find.ancestor(of: find.text('A 2'), matching: find.byType(_Counter)),
    );

    await _pump(tester, controller, _pad);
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
    await _settle(tester);
    expect(controller.pagesOf('mail'), isEmpty);
    expect(find.text('List 1'), findsOneWidget);
  });

  testWidgets('a list that scrolls goes under its page as the width '
      'narrows, with semantics on', (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _pad, scrolls: true);
    await tester.tap(find.text('open A'));
    await _settle(tester);
    for (final size in [_phone, _pad, _phone]) {
      await _pump(tester, controller, size, scrolls: true);
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(
        find.text('List 0'),
        size == _pad ? findsOneWidget : findsNothing,
        reason: 'the list beside its page only where regular',
      );
    }
    expect(find.text('A 0'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _settle(tester);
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
    await _pump(tester, controller, _pad);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('A 0'), findsOneWidget);
    await _pump(tester, controller, _phone);
    await _settle(tester);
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
    await _settle(tester);
    await tester.tap(find.text('Plain'));
    await _settle(tester);
    expect(find.text('Plain 0'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _settle(tester);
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
    await _settle(tester);
    await tester.tap(find.text('Plain').last);
    await _settle(tester);
    await tester.tap(find.text('route Plain'));
    await _settle(tester);
    expect(find.text('Plain.routed 0'), findsOneWidget);
    final handled = await tester.binding.handlePopRoute();
    expect(handled, isTrue);
    await _settle(tester);
    expect(find.text('Plain 0'), findsOneWidget);
    expect(controller.pagesOf('mail'), hasLength(1));
  });

  testWidgets('on an iPad one system back pops one page, the detail '
      'column first', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _pad);
    await tester.tap(find.text('route List'));
    await _settle(tester);
    controller.push('mail', GlassTabPage(child: _page('Pushed')));
    await _settle(tester);
    await tester.tap(find.text('route Pushed'));
    await _settle(tester);
    expect(find.text('Pushed.routed 0'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.text('Pushed.routed 0'), findsNothing);
    expect(find.text('Pushed 0'), findsOneWidget);
    expect(find.text('List.routed 0'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _settle(tester);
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
    await _settle(tester);
    expect(find.text('Plain.routed 0'), findsOneWidget);
    expect(find.text('Mail'), findsWidgets, reason: 'the tab bar stays');
    final handled = await tester.binding.handlePopRoute();
    expect(handled, isTrue);
    await _settle(tester);
    expect(find.text('Plain.routed 0'), findsNothing);
    expect(find.text('Plain 0'), findsOneWidget);
  });

  testWidgets('selecting the selected tab again pops it to its root', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    await tester.tap(find.text('open A'));
    await _settle(tester);
    await tester.tap(find.text('deeper A'));
    await _settle(tester);
    expect(controller.pagesOf('mail'), hasLength(2));
    await tester.tap(find.text('Mail').last);
    await _settle(tester);
    expect(controller.pagesOf('mail'), isEmpty);
    expect(
      controller.selectedTab,
      isNull,
      reason: 'the first tab shown for a controller that selects none is the '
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
    await _pump(tester, controller, _pad);
    await tester.tap(find.text('open A'));
    await _settle(tester);
    await tester.tap(find.text('deeper A'));
    await _settle(tester);
    tester.semantics.tap(_splitSidebar('Hide Sidebar'));
    await _settle(tester);
    expect(find.semantics.byLabel('List bar'), findsNothing);
    expect(find.text('A.next 0'), findsOneWidget);
    expect(_backs(tester), ['A bar']);
    final list = _globalRect(_splitSidebar('Show Sidebar').evaluate().single);
    final back = _globalRect(find.semantics.byLabel('A bar').evaluate().single);
    expect(list.top, back.top);
    expect(back.left - list.right, greaterThanOrEqualTo(12));

    await tester.tap(find.text('Mail').last);
    await _settle(tester);
    expect(controller.pagesOf('mail'), isEmpty);
    expect(find.text('Nothing open'), findsOneWidget);
    expect(_splitSidebar('Show Sidebar'), findsOneWidget);
    tester.semantics.tap(_splitSidebar('Show Sidebar'));
    await _settle(tester);
    expect(find.semantics.byLabel('List bar'), findsOneWidget);
    semantics.dispose();
  });

  for (final (device, size) in const [('a phone', _phone), ('an iPad', _pad)]) {
    testWidgets('on $device pages set in place of two pages replace both '
        'at once', (tester) async {
      final controller = GlassTabController();
      addTearDown(controller.dispose);
      await _pump(tester, controller, size);
      await tester.tap(find.text('open A'));
      await _settle(tester);
      await tester.tap(find.text('deeper A'));
      await _settle(tester);
      expect(controller.pagesOf('mail'), hasLength(2));
      controller.setPages('mail', [GlassTabPage(child: const _Opener('B'))]);
      await _settle(tester);
      expect(find.text('B bar'), findsWidgets);
      expect(find.text('A.next bar'), findsNothing);
    });
  }
}
