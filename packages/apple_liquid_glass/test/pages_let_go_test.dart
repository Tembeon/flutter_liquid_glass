import 'dart:developer';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';

/// A page whose bar's items hold it by their callbacks, as an app's do.
class const _Page(final List<WeakReference<State>> states)
    extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState() extends State<_Page> {
  @override
  void initState() {
    super.initState();
    widget.states.add(WeakReference(this));
  }

  void _pressed() => setState(() {});

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: const Text('Page'),
      trailing: [
        for (final label in const ['Edit', 'Share'])
          GlassBarButton(label: Text(label), onPressed: _pressed),
      ],
    ),
    child: Center(
      child: GlassButton(onPressed: _pressed, child: const Text('Inside')),
    ),
  );
}

// Allocates until the garbage collector went over the whole heap three times.
Future<void> _collectGarbage() async {
  final until = reachabilityBarrier + 3;
  var garbage = <Object>[];
  while (reachabilityBarrier < until) {
    await Future<void>.delayed(Duration.zero);
    garbage = [
      for (var i = 0; i < 100; i++) List.filled(30000, garbage.length),
    ];
  }
}

const _opened = 6;

/// Opens and closes a page [_opened] times with [open], or puts each in place
/// of the last with [replaces], and gives which of the closed ones are still
/// held, but for the last.
Future<List<int>> _heldAfter(
  WidgetTester tester,
  Future<void> Function(BuildContext below, WidgetBuilder page) open, {
  required GlassRenderer renderer,
  bool replaces = false,
}) async {
  final navigator = GlobalKey<NavigatorState>();
  final below = GlobalKey();
  final states = <WeakReference<State>>[];
  await tester.pumpWidget(
    WidgetsApp(
      navigatorKey: navigator,
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, child) =>
          GlassScope(renderer: renderer, child: child!),
      home: GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: const Text('Home'),
          trailing: [
            GlassBarButton(label: const Text('Add'), onPressed: () {}),
          ],
        ),
        child: Center(
          key: below,
          child: GlassButton(onPressed: () {}, child: const Text('Open')),
        ),
      ),
    ),
  );
  for (var i = 0; i < _opened; i++) {
    if (replaces && i > 0) {
      navigator.currentState!
          .pushReplacement<void, void>(
            GlassPageRoute(builder: (_) => _Page(states)),
          )
          .ignore();
    } else {
      open(below.currentContext!, (_) => _Page(states)).ignore();
    }
    await tester.settleMotion();
    if (!replaces) navigator.currentState!.pop();
    await tester.settleMotion();
  }
  await tester.runAsync(_collectGarbage);
  expect(states, hasLength(_opened));
  // The navigator keeps the route last on top of it, the route below the
  // transition of the page last over it, and a route the one it took the place
  // of until it is gone too.
  final closed = _opened - (replaces ? 2 : 1);
  return [
    for (final (i, state) in states.take(closed).indexed)
      if (state.target != null) i,
  ];
}

Future<void> _push(BuildContext below, WidgetBuilder page) =>
    Navigator.of(below).push(GlassPageRoute<void>(builder: page));

Future<void> _sheet(BuildContext below, WidgetBuilder page) =>
    showGlassSheet<void>(context: below, builder: page);

Future<void> _fullScreen(BuildContext below, WidgetBuilder page) =>
    showGlassFullScreen<void>(context: below, builder: page);

void main() {
  testWidgets(
    'a page put in place of another lets it go, over a page that stays',
    semanticsEnabled: false,
    (tester) async {
      debugLiquidGlassReadsCopies = true;
      expect(
        await _heldAfter(
          tester,
          _push,
          renderer: const LiquidGlassRenderer(),
          replaces: true,
        ),
        isEmpty,
      );
    },
  );

  for (final (name, open) in const [
    ('a page popped', _push),
    ('a sheet closed', _sheet),
    ('a full screen closed', _fullScreen),
  ]) {
    testWidgets(
      '$name is let go of, whatever its bar showed',
      // Flutter's own debug checks of the semantics hold nodes long gone.
      semanticsEnabled: false,
      (tester) async {
        expect(
          await _heldAfter(tester, open, renderer: const FlatGlassRenderer()),
          isEmpty,
        );
      },
    );

    testWidgets(
      '$name is let go of at rest, whatever glass it showed',
      semanticsEnabled: false,
      (tester) async {
        debugLiquidGlassReadsCopies = true;
        expect(
          await _heldAfter(tester, open, renderer: const LiquidGlassRenderer()),
          isEmpty,
        );
      },
    );
  }
}
