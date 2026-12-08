import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _button = Key('button');
const _panel = Key('panel');

Widget _app({GlassTooltipStyle? theme, GlassTooltipStyle? style}) => WidgetsApp(
  color: const Color(0xFF000000),
  builder: (context, _) => GlassScope(
    renderer: const FlatGlassRenderer(),
    theme: GlassThemeData(styles: [?theme]),
    child: Overlay(
      initialEntries: [
        OverlayEntry(
          builder: (context) => Align(
            alignment: const Alignment(0, -0.5),
            child: DefaultTextStyle(
              style: const TextStyle(fontWeight: FontWeight.w700),
              maxLines: 1,
              child: GlassTooltip(
                message: 'New letter',
                shortcut: const Text('N'),
                style: style,
                child: const SizedBox(
                  key: _button,
                  width: 44,
                  height: 44,
                  child: ColoredBox(color: Color(0xFF3478F6)),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  ),
);

void _screen(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 600) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

Future<void> _rest(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  await mouse.moveTo(tester.getCenter(find.byKey(_button)));
}

Future<void> _wait(WidgetTester tester, int milliseconds) async {
  for (var t = 0; t < milliseconds; t += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Finder get _tip => find.text('New letter');

void main() {
  setUp(MotionClock.debugReset);

  testWidgets("the theme's wait delays the hint", (tester) async {
    _screen(tester);
    await tester.pumpWidget(
      _app(theme: const GlassTooltipStyle(waitDuration: Duration(seconds: 1))),
    );
    await _rest(tester);
    await _wait(tester, 900);
    expect(_tip, findsNothing);
    await _wait(tester, 200);
    expect(_tip, findsOneWidget);
  });

  testWidgets("the tooltip's own style wins over the theme's", (
    tester,
  ) async {
    _screen(tester);
    await tester.pumpWidget(
      _app(
        theme: const GlassTooltipStyle(waitDuration: Duration(seconds: 1)),
        style: const GlassTooltipStyle(
          waitDuration: Duration(milliseconds: 200),
        ),
      ),
    );
    await _rest(tester);
    await _wait(tester, 100);
    expect(_tip, findsNothing);
    await _wait(tester, 200);
    expect(_tip, findsOneWidget);
  });

  testWidgets("an app's panel shows inside the presentation boundary, placed "
      'by the metrics', (tester) async {
    _screen(tester);
    GlassTooltipDetails? given;
    DefaultTextStyle? text;
    await tester.pumpWidget(
      _app(
        theme: GlassTooltipStyle(
          metrics: const GlassTooltipMetrics(gap: 10),
          builder: (context, details) {
            given = details;
            text = DefaultTextStyle.of(context);
            return SizedBox(
              key: _panel,
              width: 120,
              height: 30,
              child: Text(details.message),
            );
          },
        ),
      ),
    );
    await _rest(tester);
    await _wait(tester, 600);
    final panel = find.byKey(_panel);
    expect(panel, findsOneWidget);
    expect(_tip, findsOneWidget);
    expect(find.byType(GlassSurface), findsNothing);
    expect(
      find.ancestor(
        of: panel,
        matching: find.byType(GlassPresentationBoundary),
      ),
      findsOneWidget,
    );
    expect(text!.maxLines, isNull, reason: 'the builder reads the boundary');
    expect(text!.style.fontWeight, isNot(FontWeight.w700));
    expect(given!.message, 'New letter');
    expect(given!.metrics, const GlassTooltipMetrics(gap: 10));
    final button = tester.getRect(find.byKey(_button));
    final rect = tester.getRect(panel);
    expect(rect.top, button.bottom + 10);
    expect(rect.center.dx, closeTo(button.center.dx, 1e-9));
  });

  testWidgets("the style's text and shortcut color draw the default panel", (
    tester,
  ) async {
    _screen(tester);
    const red = Color(0xFFFF0000);
    await tester.pumpWidget(
      _app(
        theme: const GlassTooltipStyle(
          textStyle: TextStyle(fontWeight: FontWeight.w600),
          shortcutColor: red,
          metrics: GlassTooltipMetrics(radius: 6),
        ),
      ),
    );
    await _rest(tester);
    await _wait(tester, 600);
    expect(
      DefaultTextStyle.of(tester.element(_tip)).style.fontWeight,
      FontWeight.w600,
    );
    expect(
      DefaultTextStyle.of(tester.element(find.text('N'))).style.color,
      red,
    );
    final body = tester.widget<FlatGlassSurface>(find.byType(FlatGlassSurface));
    expect(
      body.details.frame.value.shape,
      const LiquidRoundedSuperellipse(radius: 6),
    );
  });
}
