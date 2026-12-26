import 'dart:developer';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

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
    child: const SizedBox.expand(),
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

void main() {
  testWidgets(
    'a page popped is let go of, whatever its bar showed',
    // Flutter's own debug checks of the semantics hold nodes long gone.
    semanticsEnabled: false,
    (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      final states = <WeakReference<State>>[];
      await tester.pumpWidget(
        WidgetsApp(
          navigatorKey: navigator,
          color: const Color(0xFF000000),
          pageRouteBuilder: <T>(settings, builder) =>
              GlassPageRoute<T>(builder: builder, settings: settings),
          builder: (context, child) => GlassTestScope(child: child!),
          home: const GlassPageScaffold(
            navigationBar: GlassNavigationBar(title: Text('Home')),
            child: SizedBox.expand(),
          ),
        ),
      );
      for (var i = 0; i < 6; i++) {
        navigator.currentState!
            .push(GlassPageRoute<void>(builder: (_) => _Page(states)))
            .ignore();
        await tester.settleMotion();
        navigator.currentState!.pop();
        await tester.settleMotion();
      }
      await tester.runAsync(_collectGarbage);
      final held = [
        for (final (i, state) in states.indexed)
          if (state.target != null) i,
      ];
      expect(states, hasLength(6));
      // The route below keeps the transition of the page last over it.
      expect(held.where((i) => i < 5), isEmpty);
    },
  );
}
