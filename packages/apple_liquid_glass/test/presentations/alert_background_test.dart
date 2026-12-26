import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart' show alertApp;

const _tint = Color(0x80FF0000);

Color? _panelTint(WidgetTester tester) => tester
    .widgetList<GlassSurface>(find.byType(GlassSurface))
    .where((surface) => surface.role == GlassRole.panel)
    .single
    .glass
    .tint;

void main() {
  const actions = [GlassAlertAction(value: 'Yes', child: Text('Yes'))];

  Future<BuildContext> pump(WidgetTester tester, GlassTestWindow window) async {
    window.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    return navigator.currentContext!;
  }

  testWidgets("an alert's glass takes the style's background, and none "
      'without one', (tester) async {
    final context = await pump(tester, GlassTestWindows.iPhone);
    for (final tint in [_tint, null]) {
      unawaited(
        showGlassAlert(
          context: context,
          title: const Text('Keep?'),
          actions: actions,
          style: GlassAlertStyle(backgroundColor: tint),
        ),
      );
      await tester.settleMotion();
      expect(_panelTint(tester), tint);
      await tester.pickGlassAlertAction('Yes');
    }
  });

  testWidgets("so does an action sheet's popover", (tester) async {
    final context = await pump(tester, GlassTestWindows.iPadPro11);
    unawaited(
      showGlassActionSheet(
        context: context,
        anchor: const GlassAnchor.rect(Rect.fromLTWH(180, 600, 40, 40)),
        actions: actions,
        style: const GlassAlertStyle(backgroundColor: _tint),
      ),
    );
    await tester.settleMotion();
    expect(_panelTint(tester), _tint);
  });
}
