import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('each presentation carries the route settings it was shown '
      'with, so an app can tell its sheet from an alert on one navigator', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402 * 3, 874 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final navigator = GlobalKey<NavigatorState>();
    late BuildContext page;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => GlassScope(
          renderer: const FlatGlassRenderer(),
          child: Navigator(
            key: navigator,
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (context, _, _) {
                page = context;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    );
    final shown = <String?>[];
    String? top() {
      String? name;
      navigator.currentState!.popUntil((route) {
        name = route.settings.name;
        return true;
      });
      return name;
    }

    Future<void> show(Future<Object?> Function() present) async {
      unawaited(present());
      await tester.pumpAndSettle();
      shown.add(top());
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
    }

    await show(
      () => showGlassSheet<void>(
        page,
        routeSettings: const RouteSettings(name: 'sheet'),
        builder: (_) => const SizedBox(),
      ),
    );
    await show(
      () => showGlassAlert(
        page,
        title: const Text('Alert'),
        routeSettings: const RouteSettings(name: 'alert'),
      ),
    );
    await show(
      () => showGlassActionSheet(
        page,
        title: const Text('Actions'),
        routeSettings: const RouteSettings(name: 'actions'),
      ),
    );
    await show(
      () => showGlassPopover<void>(
        page,
        anchor: const GlassAnchor.rect(Rect.fromLTWH(10, 100, 44, 44)),
        routeSettings: const RouteSettings(name: 'popover'),
        builder: (_) => const SizedBox(),
      ),
    );
    await show(
      () => showGlassFullScreen<void>(
        page,
        routeSettings: const RouteSettings(name: 'cover'),
        builder: (_) => const SizedBox(),
      ),
    );
    expect(shown, ['sheet', 'alert', 'actions', 'popover', 'cover']);
  });
}
