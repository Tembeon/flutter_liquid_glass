// A stock list card on a floating sheet is the sheet a shade darker in light
// mode and a shade lighter in dark mode, whatever draws the sheet and whatever
// opaque body the app gives it. Reads pixels, so run it with
// `flutter test --enable-impeller --enable-flutter-gpu`.

import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

const _root = Key('root');
const _row = Key('row');

Widget _systemBackground(BuildContext context, Object? _) =>
    ColoredBox(color: GlassColors.systemBackground.resolveFrom(context));

Future<void> _present(
  WidgetTester tester, {
  required GlassRenderer renderer,
  required GlassTraitsOverrideData traits,
  GlassSheetStyle? style,
  bool page = false,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    RepaintBoundary(
      key: _root,
      child: WidgetsApp(
        key: UniqueKey(),
        navigatorKey: navigator,
        debugShowCheckedModeBanner: false,
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, child) =>
            GlassScope(renderer: renderer, traits: traits, child: child!),
        home: Builder(
          builder: (context) => ColoredBox(
            color: GlassColors.systemBackground.resolveFrom(context),
          ),
        ),
      ),
    ),
  );
  await loadGlass(tester);
  unawaited(
    showGlassSheet<void>(
      context: navigator.currentContext!,
      detents: const [GlassSheetDetent.medium],
      style: style,
      builder: (_) {
        final list = ListView(
          padding: const EdgeInsets.only(top: 60),
          children: [
            GlassListSection(
              children: [
                GlassListRow(
                  key: _row,
                  title: const Text('A'),
                  onPressed: () {},
                ),
                const GlassListRow(title: Text('B')),
              ],
            ),
          ],
        );
        return page ? GlassListBackground(child: list) : list;
      },
    ),
  );
  await tester.settleMotion();
  await pacedFrame(tester, glassPumpStep);
}

Future<List<int>> _at(WidgetTester tester, Offset at) async {
  final pixel = await boundaryPixelAt(tester, find.byKey(_root), at);
  return [pixel.r, pixel.g, pixel.b];
}

Future<({List<int> sheet, List<int> card})> _look(WidgetTester tester) async {
  final row = tester.getRect(find.byKey(_row));
  return (
    sheet: await _at(tester, row.topCenter + const Offset(60, -22)),
    card: await _at(tester, row.centerRight + const Offset(-40, 0)),
  );
}

List<int> _less(List<int> pixel, List<int> from) => [
  for (var c = 0; c < 3; c++) pixel[c] - from[c],
];

void main() {
  for (final (name, renderer) in <(String, GlassRenderer)>[
    ('flat', const FlatGlassRenderer()),
    ('fake', const FakeGlassRenderer()),
    ('liquid', const LiquidGlassRenderer()),
  ]) {
    for (final brightness in Brightness.values) {
      for (final reduceTransparency in [false, true]) {
        testWidgets('$name glass, ${brightness.name}'
            '${reduceTransparency ? ', Reduce Transparency' : ''}: a card and '
            'a pressed row on it stand out from the sheet', (tester) async {
          final traits = GlassTraitsOverrideData(
            brightness: brightness,
            reduceTransparency: reduceTransparency,
          );
          final shade = everyElement(
            brightness == Brightness.light
                ? inInclusiveRange(-16, -11)
                : inInclusiveRange(9, 16),
          );
          for (final style in [
            null,
            const GlassSheetStyle(backgroundBuilder: _systemBackground),
          ]) {
            await _present(
              tester,
              renderer: renderer,
              traits: traits,
              style: style,
            );
            final body = style == null ? 'the glass' : 'an opaque body';
            final (:sheet, :card) = await _look(tester);
            expect(_less(card, sheet), shade, reason: 'a card on $body');

            final finger = await tester.startGesture(
              tester.getRect(find.byKey(_row)).centerLeft.translate(60, 0),
            );
            await tester.pumpMotionFrames(60);
            final (sheet: _, card: pressed) = await _look(tester);
            expect(_less(pressed, card), shade, reason: 'a press on $body');
            await finger.up();
            await tester.settleMotion();
          }
        }, skip: skipWithoutCopies);
      }
    }
  }

  testWidgets('under Reduce Transparency the page of a grouped list in a '
      'floating sheet is opaque, and its cards are plain', (tester) async {
    for (final brightness in Brightness.values) {
      await _present(
        tester,
        renderer: const LiquidGlassRenderer(),
        traits: GlassTraitsOverrideData(
          brightness: brightness,
          reduceTransparency: true,
        ),
        page: true,
      );
      final context = tester.element(find.byKey(_row));
      List<int> rgb(GlassDynamicColor color) {
        final resolved = color.resolveFrom(context);
        return [
          for (final c in [resolved.r, resolved.g, resolved.b])
            (c * 255).round(),
        ];
      }

      final (:sheet, :card) = await _look(tester);
      expect(sheet, rgb(GlassColors.systemGroupedBackground));
      expect(card, rgb(GlassColors.secondarySystemGroupedBackground));
    }
  }, skip: skipWithoutCopies);
}
