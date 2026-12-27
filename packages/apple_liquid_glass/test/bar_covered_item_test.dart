import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// What a page puts into its bar as custom content lives as long as the page,
// under another one too.

const _key = ValueKey('subject');

/// The content of an item, which counts its taps and tells its State's life.
class const _Content(
  final String name,
  final List<String> log, {
  final FocusNode? focusNode,
}) extends StatefulWidget {
  @override
  State<_Content> createState() => _ContentState();
}

/// Another kind of widget than [_Content], with the same State.
class const _Other(super.name, super.log) extends _Content;

class _ContentState()
    extends State<_Content>
    with SingleTickerProviderStateMixin {
  late final Ticker ticker = createTicker((_) => ticks++);
  final portal = OverlayPortalController();
  int taps = 0;
  int ticks = 0;
  int builds = 0;

  @override
  void initState() {
    super.initState();
    widget.log.add('+${widget.name}');
  }

  @override
  void dispose() {
    widget.log.add('-${widget.name}');
    ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    builds++;
    return OverlayPortal(
      controller: portal,
      overlayChildBuilder: (_) => Positioned(
        left: 20,
        top: 300,
        child: Text('popup ${widget.name}'),
      ),
      child: Focus(
        focusNode: widget.focusNode,
        child: GestureDetector(
          onTap: () => setState(() => taps++),
          child: SizedBox(
            width: 60,
            height: 20,
            child: Text('${widget.name} $taps'),
          ),
        ),
      ),
    );
  }
}

GlassBarItem _item(Widget child, {bool keyed = true}) =>
    GlassBarItem.custom(key: keyed ? _key : null, child: child);

Widget _page({
  GlassBarItem? titleItem,
  List<GlassBarEntry> trailing = const [],
  List<GlassBarEntry> toolbar = const [],
}) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: const Text('Page'),
    titleItem: titleItem,
    trailing: trailing,
  ),
  toolbar: toolbar.isEmpty ? null : GlassToolbar(items: toolbar),
  child: const ColoredBox(color: Color(0xFFFFFFFF)),
);

final class _App(final WidgetTester tester) {
  final navigator = GlobalKey<NavigatorState>();

  Future<void> pump(Widget home) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(GlassTestApp(navigatorKey: navigator, home: home));
    await tester.settleMotion();
  }

  Future<Route<void>> push(Widget page, {bool settles = true}) async {
    final route = GlassPageRoute<void>(builder: (_) => page);
    unawaited(navigator.currentState!.push(route));
    await tester.pump();
    if (settles) await tester.settleMotion();
    return route;
  }

  Future<void> pop() async {
    navigator.currentState!.pop();
    await tester.pump();
    await tester.settleMotion();
  }

  _ContentState state(String name) => tester.state(
    find.byWidgetPredicate(
      (widget) => widget is _Content && widget.name == name,
      skipOffstage: false,
    ),
  );
}

void main() {
  for (final (name, below, above) in [
    (
      'a title item under a page with none',
      (Widget child) => _page(titleItem: _item(child)),
      (List<String> log) => _page(),
    ),
    (
      'a title item under one of another key',
      (Widget child) => _page(titleItem: _item(child)),
      (List<String> log) => _page(
        titleItem: GlassBarItem.custom(
          key: const ValueKey('other'),
          child: _Content('B', log),
        ),
      ),
    ),
    (
      'a title item under another kind of content of its key',
      (Widget child) => _page(titleItem: _item(child)),
      (List<String> log) => _page(titleItem: _item(_Other('B', log))),
    ),
    (
      'a title item under a button of its key',
      (Widget child) => _page(titleItem: _item(child)),
      (List<String> log) => _page(
        titleItem: GlassBarItem(
          key: _key,
          label: const Text('B'),
          onPressed: () {},
        ),
      ),
    ),
    (
      'a trailing item without a key',
      (Widget child) => _page(trailing: [_item(child, keyed: false)]),
      (List<String> log) =>
          _page(trailing: [_item(_Content('B', log), keyed: false)]),
    ),
    (
      'an item of a toolbar',
      (Widget child) => _page(toolbar: [_item(child)]),
      (List<String> log) => _page(),
    ),
  ]) {
    testWidgets('$name keeps its State, out of sight', (tester) async {
      final app = _App(tester);
      final log = <String>[];
      final semantics = tester.ensureSemantics();
      await app.pump(below(_Content('A', log)));
      await tester.tap(find.text('A 0'));
      await tester.pump();
      expect(find.text('A 1'), findsOneWidget);
      final state = app.state('A');

      await app.push(above(log));
      expect(log.where((line) => line.endsWith('A')), ['+A']);
      expect(find.text('A 1'), findsNothing, reason: 'it is out of sight');
      expect(find.semantics.byLabel('A 1'), findsNothing);
      final builds = state.builds;

      await app.pop();
      expect(find.text('A 1'), findsOneWidget);
      expect(find.semantics.byLabel('A 1'), findsOne);
      expect(app.state('A'), same(state));
      expect(state.builds, lessThanOrEqualTo(builds + 2));
      await tester.tap(find.text('A 1'));
      await tester.pump();
      expect(find.text('A 2'), findsOneWidget);
      expect(log.where((line) => line.endsWith('A')), ['+A']);
      semantics.dispose();
    });
  }

  testWidgets('content out of sight rests: its tickers wait, and it is neither '
      'built nor laid out', (tester) async {
    final app = _App(tester);
    final log = <String>[];
    await app.pump(_page(titleItem: _item(_Content('A', log))));
    final state = app.state('A');
    unawaited(state.ticker.start());
    unawaited(
      app.navigator.currentState!.push(
        GlassPageRoute<void>(builder: (_) => _page()),
      ),
    );
    await tester.pump();
    await tester.pumpMotionFrames(90);
    final (ticks, builds) = (state.ticks, state.builds);
    expect(ticks, greaterThan(5));
    await tester.pumpMotionFrames(10);
    expect((state.ticks, state.builds), (ticks, builds));
    app.navigator.currentState!.pop();
    await tester.pump();
    await tester.pumpMotionFrames(10);
    expect(state.ticks, greaterThan(ticks), reason: 'they go on');
    state.ticker.stop();
    await tester.settleMotion();
  });

  testWidgets('items of two pages under one key share a State where both show '
      'the same kind of content', (tester) async {
    final app = _App(tester);
    final log = <String>[];
    await app.pump(_page(titleItem: _item(_Content('A', log))));
    await tester.tap(find.text('A 0'));
    await app.push(_page(titleItem: _item(_Content('B', log))));
    expect(find.text('B 1'), findsOneWidget);
    await app.push(_page());
    await tester.pump();
    expect(find.text('B 1'), findsNothing);
    await app.pop();
    expect(find.text('B 1'), findsOneWidget);
    await app.pop();
    expect(find.text('A 1'), findsOneWidget);
    expect(log, ['+A']);
  });

  testWidgets('each of three pages under one key comes back with its own', (
    tester,
  ) async {
    final app = _App(tester);
    final log = <String>[];
    await app.pump(_page(titleItem: _item(_Content('A', log))));
    await tester.tap(find.text('A 0'));
    await app.push(_page(titleItem: _item(_Other('B', log))));
    await tester.tap(find.text('B 0'));
    await tester.tap(find.text('B 0'));
    await app.push(_page(titleItem: _item(_Content('C', log))));
    expect(find.text('C 0'), findsOneWidget);
    expect(log, ['+A', '+B', '+C']);
    await app.pop();
    expect(find.text('B 2'), findsOneWidget);
    expect(log, ['+A', '+B', '+C', '-C']);
    await app.pop();
    expect(find.text('A 1'), findsOneWidget);
    expect(log, ['+A', '+B', '+C', '-C', '-B']);
  });

  testWidgets('a swipe back let go of leaves both pages their content', (
    tester,
  ) async {
    final app = _App(tester);
    final log = <String>[];
    await app.pump(_page(titleItem: _item(_Content('A', log))));
    await app.push(_page(titleItem: _item(_Other('B', log))));
    await tester.tap(find.text('B 0'));
    await tester.pump();
    final finger = await tester.startGesture(const Offset(2, 400));
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(const Offset(10, 0));
      await tester.pump(glassPumpStep);
    }
    expect(find.text('A 0', skipOffstage: false), findsOneWidget);
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(-3, 0));
      await tester.pump(glassPumpStep);
    }
    await finger.up();
    await tester.settleMotion();
    expect(find.text('B 1'), findsOneWidget);
    expect(log, ['+A', '+B']);
  });

  testWidgets('what an item opened in the overlay goes out of sight with it', (
    tester,
  ) async {
    final app = _App(tester);
    final log = <String>[];
    await app.pump(_page(titleItem: _item(_Content('A', log))));
    app.state('A').portal.show();
    await tester.pump();
    expect(find.text('popup A'), findsOneWidget);
    await app.push(_page());
    expect(find.text('popup A'), findsNothing);
    await app.pop();
    expect(find.text('popup A'), findsOneWidget);
  });

  testWidgets('an item out of sight has no focus and takes none', (
    tester,
  ) async {
    final app = _App(tester);
    final log = <String>[];
    final node = FocusNode();
    addTearDown(node.dispose);
    await app.pump(
      _page(titleItem: _item(_Content('A', log, focusNode: node))),
    );
    node.requestFocus();
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
    await app.push(_page(titleItem: _item(_Other('B', log))));
    expect(node.hasFocus, isFalse);
    node.requestFocus();
    await tester.pump();
    expect(node.hasFocus, isFalse);
    await app.pop();
    node.requestFocus();
    await tester.pump();
    expect(node.hasFocus, isTrue);
  });

  testWidgets('content goes with its page and with its item, out of sight '
      'too', (tester) async {
    final app = _App(tester);
    final log = <String>[];
    await app.pump(_page());
    final middle = await app.push(
      _page(titleItem: _item(_Content('A', log))),
    );
    await app.push(_page());
    app.navigator.currentState!.removeRoute(middle);
    await tester.pump();
    await tester.pump();
    expect(log, ['+A', '-A']);
    await app.pop();

    log.clear();
    late StateSetter setState;
    var has = true;
    await app.push(
      StatefulBuilder(
        builder: (context, set) {
          setState = set;
          return _page(titleItem: has ? _item(_Content('A', log)) : null);
        },
      ),
    );
    await app.push(_page());
    expect(log, ['+A']);
    setState(() => has = false);
    await tester.pump();
    await tester.pump();
    expect(log, ['+A', '-A']);
  });

  testWidgets('content out of sight takes what its page gives it meanwhile', (
    tester,
  ) async {
    final app = _App(tester);
    final log = <String>[];
    late StateSetter setState;
    var name = 'A';
    await app.pump(
      StatefulBuilder(
        builder: (context, set) {
          setState = set;
          return _page(titleItem: _item(_Content(name, log)));
        },
      ),
    );
    await tester.tap(find.text('A 0'));
    await app.push(_page());
    setState(() => name = 'Z');
    await tester.pump();
    await app.pop();
    expect(find.text('Z 1'), findsOneWidget);
    expect(log, ['+A']);
  });

  testWidgets("a toolbar's content stays while its search has the bar", (
    tester,
  ) async {
    final app = _App(tester);
    final log = <String>[];
    final search = GlassSearchController();
    addTearDown(search.dispose);
    await app.pump(
      _page(
        toolbar: [
          _item(_Content('A', log)),
          GlassBarItem.search(controller: search),
        ],
      ),
    );
    await tester.tap(find.text('A 0'));
    search.openView();
    await tester.pump();
    await tester.settleMotion();
    search.closeView();
    await tester.pump();
    await tester.settleMotion();
    expect(find.text('A 1'), findsOneWidget);
    expect(log, ['+A']);
  });

  for (final (name, titleItem) in [
    ('with none', null),
    (
      'with a button in its place',
      GlassBarItem(key: _key, label: const Text('Next'), onPressed: () {}),
    ),
  ]) {
    testWidgets('a menu in an item is closed for good once its choice has '
        'pushed a page $name', (tester) async {
      final app = _App(tester);
      await app.pump(
        _page(
          titleItem: _item(
            GlassMenuAnchor(
              menuChildren: [
                GlassMenuItem(
                  title: 'Open',
                  onPressed: () => unawaited(
                    app.push(_page(titleItem: titleItem), settles: false),
                  ),
                ),
              ],
              builder: (context, controller, _) => GlassButton(
                onPressed: controller.open,
                child: const Text('More'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('More'));
      await tester.settleMotion();
      expect(find.text('Open'), findsWidgets);
      await tester.tapAt(tester.getCenter(find.text('Open').last));
      await tester.pump();
      await tester.settleMotion();
      expect(find.text('Open'), findsNothing);
      app.navigator.currentState!.pop();
      for (var frame = 0; frame < 5; frame++) {
        await tester.pump(frame == 0 ? null : glassPumpStep);
        expect(find.text('Open'), findsNothing, reason: 'frame $frame');
      }
      await tester.settleMotion();
      expect(find.text('More'), findsOneWidget);
    });
  }
}
