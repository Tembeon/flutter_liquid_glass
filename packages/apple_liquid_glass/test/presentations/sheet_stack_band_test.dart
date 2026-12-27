// The band of a docked sheet that shows above the one shown from it: the upper
// sheet makes room for it and takes it back on its spring, whatever else moves
// in that frame, and as soon as the lower one leaves.
import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/presentation.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

PresentationRoute<void> _show(
  WidgetTester tester,
  GlobalKey content,
  BuildContext context,
  GlassSheetDetent detent,
) {
  final route = glassSheetRoute<void>(
    context: context,
    detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
    initialDetent: detent,
    // A sheet shown from content with a theme of its own takes that along, and
    // so hears of the keyboard after the one it is shown from.
    builder: (_) => IconTheme(
      data: const IconThemeData(size: 20),
      child: SizedBox.expand(key: content),
    ),
  );
  unawaited(Navigator.of(context).push(route));
  return route;
}

void main() {
  late GlobalKey<NavigatorState> navigator;
  late GlobalKey lower;
  late GlobalKey upper;
  setUp(() {
    navigator = GlobalKey();
    lower = GlobalKey();
    upper = GlobalKey();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(navigatorKey: navigator, home: const SizedBox()),
    );
  }

  double top(WidgetTester tester) => tester.getTopLeft(find.byKey(upper)).dy;

  // Where a sheet stands that is shown over none.
  Future<double> restsAlone(WidgetTester tester) async {
    await pumpApp(tester);
    _show(tester, upper, navigator.currentContext!, GlassSheetDetent.large);
    await tester.settleMotion();
    final rests = top(tester);
    await tester.pumpWidget(const SizedBox());
    return rests;
  }

  testWidgets('a sheet takes the band back on its spring as the docked one '
      'under it leaves', (tester) async {
    final alone = await restsAlone(tester);
    await pumpApp(tester);
    final below = _show(
      tester,
      lower,
      navigator.currentContext!,
      GlassSheetDetent.large,
    );
    await tester.settleMotion();
    _show(tester, upper, lower.currentContext!, GlassSheetDetent.large);
    await tester.settleMotion();
    var last = top(tester);
    expect(last, greaterThan(alone + 5));

    below.dismiss(DismissTrigger.programmatic);
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(glassPumpStep);
      final now = top(tester);
      expect(now, inInclusiveRange(last - 2, last), reason: 'frame $frame');
      last = now;
    }
    expect(last, moreOrLessEquals(alone, epsilon: 0.1));
  });

  testWidgets('a sheet does not jump as the one under it, on its way out, is '
      'raised by a keyboard that moves frame by frame', (tester) async {
    final alone = await restsAlone(tester);
    await pumpApp(tester);
    final below = _show(
      tester,
      lower,
      navigator.currentContext!,
      GlassSheetDetent.medium,
    );
    await tester.pumpMotionFrames(4);
    _show(tester, upper, lower.currentContext!, GlassSheetDetent.large);
    below.dismiss(DismissTrigger.programmatic);
    var last = double.infinity;
    for (var frame = 0; frame < 90; frame++) {
      final left = math.exp(-frame / 5);
      tester.setGlassKeyboardInset(290 * (1 - left));
      await tester.pump(glassPumpStep);
      final now = top(tester);
      expect(now, lessThanOrEqualTo(last + 0.5), reason: 'frame $frame');
      if (frame > 30) expect(now, greaterThan(last - 2), reason: '$frame');
      last = now;
    }
    expect(last, moreOrLessEquals(alone, epsilon: 0.1));
  });

  testWidgets('a sheet goes down for the band on its spring in the frame where '
      'a keyboard docks the one under it', (tester) async {
    await pumpApp(tester);
    _show(tester, lower, navigator.currentContext!, GlassSheetDetent.medium);
    await tester.settleMotion();
    _show(tester, upper, lower.currentContext!, GlassSheetDetent.large);
    await tester.settleMotion();
    final stood = top(tester);
    var last = stood;
    tester.setGlassKeyboardInset(450);
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(glassPumpStep);
      final now = top(tester);
      expect(now, inInclusiveRange(last - 0.1, last + 2), reason: '$frame');
      last = now;
    }
    expect(last, greaterThan(stood + 5));
  });
}
