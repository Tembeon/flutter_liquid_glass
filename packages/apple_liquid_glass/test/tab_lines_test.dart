// The way Tab goes through lists side by side whose rows touch.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _lists = ['A', 'B', 'C'];
const _rows = 8;

// The third row of each list ends a rounding error past the start of the
// fourth.
final _board = Row(
  children: [
    for (final list in _lists)
      Expanded(
        child: ListView(
          padding: const EdgeInsets.only(top: 0.7),
          children: [
            for (var row = 0; row < _rows; row++)
              Focus(
                debugLabel: '$list$row',
                child: SizedBox(height: 52.4, child: Text('$list$row')),
              ),
          ],
        ),
      ),
  ],
);

final _byLines = [
  for (var row = 0; row < _rows; row++)
    for (final list in _lists) '$list$row',
];

Future<List<String?>> _tabbed(WidgetTester tester) async {
  final stops = <String?>[];
  while (stops.length < _lists.length * _rows) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    stops.add(FocusManager.instance.primaryFocus?.debugLabel);
  }
  return stops;
}

Widget _plainApp(Widget Function(Widget navigator) around) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, navigator) => GlassTestScope(child: around(navigator!)),
  home: GlassPageScaffold(child: _board),
);

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('Tab goes along the lines of lists whose rows touch, in a '
        'glass page of any app, ${direction.name}', (tester) async {
      GlassTestWindows.iPadFull.apply(tester);
      await tester.pumpWidget(
        _plainApp(
          (navigator) =>
              Directionality(textDirection: direction, child: navigator),
        ),
      );
      await tester.settleMotion();
      expect(await _tabbed(tester), _byLines);
    });

    testWidgets('Tab goes along the lines of lists whose rows touch, in a '
        'sheet of a GlassApp with no page in it, ${direction.name}', (
      tester,
    ) async {
      GlassTestWindows.iPadFull.apply(tester);
      late BuildContext home;
      await tester.pumpWidget(
        GlassApp(
          home: Builder(
            builder: (context) {
              home = context;
              return const SizedBox.expand();
            },
          ),
        ),
      );
      final sheet = showGlassSheet<void>(
        context: home,
        builder: (_) => Directionality(textDirection: direction, child: _board),
      );
      await tester.settleMotion();
      expect(await _tabbed(tester), _byLines);
      Navigator.of(home).pop();
      await tester.settleMotion();
      await sheet;
    });
  }

  testWidgets('in a glass page Tab goes by the policy of the app', (
    tester,
  ) async {
    GlassTestWindows.iPadFull.apply(tester);
    await tester.pumpWidget(
      _plainApp(
        (navigator) => FocusTraversalGroup(
          policy: WidgetOrderTraversalPolicy(),
          child: navigator,
        ),
      ),
    );
    await tester.settleMotion();
    expect(await _tabbed(tester), [
      for (final list in _lists)
        for (var row = 0; row < _rows; row++) '$list$row',
    ]);
  });
}
