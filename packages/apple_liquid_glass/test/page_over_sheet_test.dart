import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _navigator = GlobalKey<NavigatorState>();
const _home = ValueKey('home');
const _page = ValueKey('page');

Future<void> _pump(
  WidgetTester tester, {
  TextDirection direction = TextDirection.ltr,
  bool reduceMotion = false,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(
    GlassTestApp(
      navigatorKey: _navigator,
      textDirection: direction,
      traits: GlassTraitsOverrideData(reduceMotion: reduceMotion),
      home: const SizedBox.expand(key: _home),
    ),
  );
  await tester.settleMotion();
}

Route<Object?>? _sheet;

Future<void> _showSheet(WidgetTester tester) async {
  unawaited(
    showGlassSheet<void>(
      context: _navigator.currentContext!,
      builder: (context) {
        _sheet = ModalRoute.of(context);
        return const SizedBox.expand();
      },
    ),
  );
  await tester.settleMotion();
}

void _push() => unawaited(
  _navigator.currentState!.push(
    GlassPageRoute<void>(builder: (_) => const SizedBox.expand(key: _page)),
  ),
);

void _pop() => _navigator.currentState!.pop();

void _popAll() => _navigator.currentState!.popUntil((route) => route.isFirst);

double _left(WidgetTester tester, Key key) =>
    tester.getTopLeft(find.byKey(key, skipOffstage: false)).dx;

/// The furthest the page below goes in one frame from [act] until everything
/// rests.
Future<double> _furthestStep(WidgetTester tester, VoidCallback act) async {
  var last = _left(tester, _home);
  act();
  var furthest = 0.0;
  for (var i = 0; i < 90; i++) {
    await tester.pumpMotionFrames(1);
    final now = _left(tester, _home);
    if ((now - last).abs() > furthest) furthest = (now - last).abs();
    last = now;
  }
  return furthest;
}

/// How much of the page below the pages' cross-fades show.
double _shown(WidgetTester tester) {
  var shown = 1.0;
  var child = tester.renderObject(find.byKey(_home, skipOffstage: false));
  for (var o = child.parent; o != null; o = o.parent) {
    if (o case final MotionFadeHost host) shown *= host.fadeOf(child);
    child = o;
  }
  return shown;
}

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('a page on its way in over a sheet, popped with it, leaves the '
        'page below in place, ${direction.name}', (tester) async {
      await _pump(tester, direction: direction);
      await _showSheet(tester);
      _push();
      await tester.pumpMotionFrames(6);
      expect(_left(tester, _home), 0);
      expect(await _furthestStep(tester, _popAll), 0);
      expect(find.byKey(_page), findsNothing);
      expect(_left(tester, _home), 0);
    });
  }

  testWidgets('a page on its way out over a sheet that is popped meanwhile '
      'leaves the page below in place', (tester) async {
    await _pump(tester);
    await _showSheet(tester);
    _push();
    await tester.settleMotion();
    _pop();
    await tester.pumpMotionFrames(6);
    expect(await _furthestStep(tester, _pop), 0);
    expect(_left(tester, _home), 0);
  });

  testWidgets('a page on its way in over a sheet that goes meanwhile takes the '
      'page below once it covers it', (tester) async {
    await _pump(tester);
    await _showSheet(tester);
    _push();
    await tester.pumpMotionFrames(6);
    _navigator.currentState!.removeRoute(_sheet!);
    while (_left(tester, _page) > 0) {
      expect(_left(tester, _home), 0);
      await tester.pumpMotionFrames(1);
    }
    await tester.settleMotion();
    expect(_left(tester, _home), lessThan(-100));
    expect(await _furthestStep(tester, _pop), lessThan(40));
    expect(_left(tester, _home), 0);
  });

  testWidgets('under Reduce Motion a page on its way in over a sheet that goes '
      'meanwhile does not fade the page below', (tester) async {
    await _pump(tester, reduceMotion: true);
    await _showSheet(tester);
    _push();
    await tester.pumpMotionFrames(6);
    expect(_shown(tester), 1);
    _navigator.currentState!.removeRoute(_sheet!);
    for (var i = 0; i < 12; i++) {
      await tester.pumpMotionFrames(1);
      expect(_shown(tester), 1);
    }
    _pop();
    for (var i = 0; i < 90; i++) {
      await tester.pumpMotionFrames(1);
      expect(_shown(tester), 1);
    }
    expect(find.byKey(_page), findsNothing);
  });

  testWidgets('a page at rest over a sheet, popped with it, brings the page '
      'below back from beside it', (tester) async {
    await _pump(tester);
    await _showSheet(tester);
    _push();
    await tester.settleMotion();
    _popAll();
    await tester.pumpMotionFrames(1);
    expect(_left(tester, _page), lessThan(100));
    expect(_left(tester, _home), lessThan(-80));
    await tester.settleMotion();
    expect(_left(tester, _home), 0);
  });
}
