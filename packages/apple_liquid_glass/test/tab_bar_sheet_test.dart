import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(402, 874) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  tester.view.viewPadding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
}

void _tablet(WidgetTester tester) {
  const size = Size(834, 1210);
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  tester.view.padding = const FakeViewPadding(top: 32 * 2, bottom: 20 * 2);
  tester.view.viewPadding = const FakeViewPadding(top: 32 * 2, bottom: 20 * 2);
  tester.view.display.size = size * 2;
  tester.view.display.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  addTearDown(tester.view.display.reset);
}

Widget _tabs(BuildContext context) => GlassTabScaffold(
  tabs: [
    for (final name in ['One', 'Two', 'Three'])
      GlassTab(
        id: name,
        icon: const SizedBox.square(dimension: 24),
        label: Text(name),
        builder: (context) => const SizedBox.expand(),
      ),
  ],
);

Future<void> _present(WidgetTester tester) async {
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, child) =>
          GlassTestScope(child: child!),
      home: Builder(
        builder: (context) => GestureDetector(
          onTap: () => unawaited(
            showGlassSheet<void>(
              context,
              builder: _tabs,
              sizing: GlassSheetSizing.form,
            ),
          ),
          child: const Text('present'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('present'));
  await tester.pumpAndSettle();
}

// How far the bar's platter stands above the sheet's bottom, and the side
// inset its metrics give it there (a bar of three tabs sizes to them and
// centres, so its sides show the inset only once it fills the width).
({double bottom, double side}) _insets(WidgetTester tester) {
  final sheet = tester.getRect(find.byType(GlassTabScaffold));
  final bar = find.byType(RawGlassSelector);
  return (
    bottom: sheet.bottom - tester.getRect(bar).bottom,
    side: GlassTabBar.metricsOf(tester.element(bar)).sideInset,
  );
}

void main() {
  testWidgets('in a form card, which ends above the screen bottom, the tab '
      'bar stands 13 above the bottom and at least 18 from the sides, as '
      'UIKit gives a bar in a sheet', (tester) async {
    _tablet(tester);
    await _present(tester);
    final insets = _insets(tester);
    expect(insets.bottom, moreOrLessEquals(13));
    expect(insets.side, 18);
  });

  testWidgets('in an iPhone sheet, which reaches the screen bottom, the tab '
      'bar stands 21 from the bottom and the sides, as outside one', (
    tester,
  ) async {
    _phone(tester);
    await _present(tester);
    final insets = _insets(tester);
    expect(insets.bottom, moreOrLessEquals(21));
    expect(insets.side, 21);
  });
}
