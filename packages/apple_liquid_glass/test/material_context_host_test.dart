@Tags(['macos_pixels'])
library;

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _boundary = ValueKey('screen');
const _page = Color(0xFF6E9DFA);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 90; i++) {
    await tester.pump(glassPumpStep);
  }
}

Future<void> _present(WidgetTester tester, Brightness brightness) async {
  tester.view.physicalSize = const Size(402, 874) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  tester.view.viewPadding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, child) => GlassScope(
        renderer: const LiquidGlassRenderer(),
        traits: GlassTraitsOverrideData(brightness: brightness),
        child: RepaintBoundary(key: _boundary, child: child),
      ),
      home: Builder(
        builder: (context) => ColoredBox(
          color: _page,
          child: Center(
            child: GestureDetector(
              onTap: () => unawaited(
                showGlassSheet<void>(
                  context,
                  detents: const [
                    GlassSheetDetent.medium,
                    GlassSheetDetent.large,
                  ],
                  builder: (context) => ListView(
                    controller: GlassSheet.scrollControllerOf(context),
                    children: [
                      GlassListSection(
                        children: [
                          GlassListRow(
                            title: const Text('row'),
                            onPressed: () {},
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              child: const Text('present'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('present'));
  await _settle(tester);
}

Future<List<int> Function(Offset)> _capture(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  final image = (await tester.runAsync(boundary.toImage))!;
  final bytes = (await tester.runAsync(image.toByteData))!;
  final width = image.width;
  image.dispose();
  final pixels = Uint8List.view(bytes.buffer);
  return (Offset at) {
    final i = (at.dy.floor() * width + at.dx.floor()) * 4;
    return [pixels[i], pixels[i + 1], pixels[i + 2]];
  };
}

// The channels of [pixel] minus those of [from].
List<int> _less(List<int> pixel, List<int> from) => [
  for (var c = 0; c < 3; c++) pixel[c] - from[c],
];

Matcher _shift(double by) => everyElement(
  inInclusiveRange((by - 0.5).floor(), (by + 0.5).ceil()),
);

void main() {
  // A cell on a floating sheet as iOS 27.2 draws it (gallery host capture:
  // card 95,142,235, pressed 80,127,220): the card is the glass beside it
  // shifted by 0.06 of full white, darker in light and lighter in dark, a
  // pressed row 0.12 darker in light and 0.11 lighter in dark; once the
  // sheet docks both are their plain colours.
  for (final (brightness, card, pressed) in const [
    (Brightness.light, -15.3, -30.6),
    (Brightness.dark, 15.3, 28.05),
  ]) {
    testWidgets('${brightness.name}: a card on a floating sheet is the glass '
        'beside it ${card.abs()} levels '
        '${card < 0 ? 'darker' : 'lighter'}, a pressed row ${pressed.abs()}, '
        'and both are plain once the sheet docks', (tester) async {
      await _present(tester, brightness);
      final row = tester.getRect(find.byType(GlassListRow));
      final inCard = Offset(row.right - 30, row.center.dy);
      final beside = Offset(row.right - 30, row.top - 6);
      final press = row.centerLeft.translate(40, 0);

      var at = await _capture(tester);
      expect(_less(at(inCard), at(beside)), _shift(card));
      var finger = await tester.startGesture(press);
      await _settle(tester);
      at = await _capture(tester);
      expect(_less(at(inCard), at(beside)), _shift(pressed));
      await finger.up();
      await _settle(tester);

      final context = tester.element(find.byType(GlassListRow));
      GlassSheet.of(context).animateTo(GlassSheetDetent.large);
      await _settle(tester);
      Color resolve(Color color) => GlassDynamicColor.resolve(color, context);
      List<int> rgb(Color color) => [
        for (final c in [color.r, color.g, color.b]) (c * 255).round(),
      ];
      at = await _capture(tester);
      final docked = Offset(
        row.right - 30,
        tester.getCenter(find.byType(GlassListRow)).dy,
      );
      expect(
        at(docked),
        rgb(resolve(GlassColors.secondarySystemGroupedBackground)),
      );
      finger = await tester.startGesture(
        tester.getCenter(find.byType(GlassListRow)).translate(-120, 0),
      );
      await _settle(tester);
      at = await _capture(tester);
      expect(at(docked), rgb(resolve(GlassColors.systemGray4)));
      await finger.up();
      await _settle(tester);
    }, skip: !ui.ImageFilter.isShaderFilterSupported);
  }
}
