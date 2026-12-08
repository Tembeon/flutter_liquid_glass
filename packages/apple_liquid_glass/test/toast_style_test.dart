import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _page = Key('page');
const _wide = Key('wide');

Widget _app([GlassToastStyle? style]) => WidgetsApp(
  color: const Color(0xFF000000),
  builder: (context, _) => GlassScope(
    renderer: const FlatGlassRenderer(),
    theme: GlassThemeData(styles: [?style]),
    child: const GlassToaster(child: SizedBox.expand(key: _page)),
  ),
);

void _screen(WidgetTester tester) {
  MotionClock.debugEngineNow = () =>
      Duration(microseconds: tester.binding.clock.now().microsecondsSinceEpoch);
  addTearDown(() => MotionClock.debugEngineNow = null);
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 50);
  addTearDown(tester.view.reset);
}

void _show(WidgetTester tester, Widget title, {GlassToastStyle? style}) =>
    showGlassToast(
      context: tester.element(find.byKey(_page)),
      duration: null,
      builder: (context, toast) => GlassToast(title: title, style: style),
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 90; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  setUp(MotionClock.debugReset);

  testWidgets("the theme's toast metrics round the body, bound its width and "
      'place the stack', (tester) async {
    _screen(tester);
    await tester.pumpWidget(
      _app(
        const GlassToastStyle(
          metrics: GlassToastMetrics(radius: 12, maxWidth: 300, margin: 20),
        ),
      ),
    );
    _show(tester, const SizedBox(key: _wide, width: double.infinity));
    await _settle(tester);
    final toast = find.byType(GlassToast);
    final rect = tester.getRect(toast);
    expect(rect.top, 50 + 20);
    expect(rect.width, 300);
    final body = tester.widget<FlatGlassSurface>(
      find.descendant(of: toast, matching: find.byType(FlatGlassSurface)),
    );
    expect(
      body.details.frame.value.shape,
      const LiquidRoundedSuperellipse(radius: 12),
    );
  });

  testWidgets("a toast's own style tints and rounds its body and leaves the "
      "stack to the theme's metrics", (tester) async {
    _screen(tester);
    await tester.pumpWidget(_app());
    _show(
      tester,
      const Text('Copied'),
      style: const GlassToastStyle(
        backgroundColor: Color(0x80FF0000),
        metrics: GlassToastMetrics(radius: 12, margin: 40),
      ),
    );
    await _settle(tester);
    final toast = find.byType(GlassToast);
    expect(tester.getRect(toast).top, 50 + const GlassToastMetrics().margin);
    final surface = find.descendant(
      of: toast,
      matching: find.byType(GlassSurface),
    );
    expect(
      tester.widget<GlassSurface>(surface).glass.tint,
      const Color(0x80FF0000),
    );
    final body = tester.widget<FlatGlassSurface>(
      find.descendant(of: toast, matching: find.byType(FlatGlassSurface)),
    );
    expect(
      body.details.frame.value.shape,
      const LiquidRoundedSuperellipse(radius: 12),
    );
  });

  testWidgets("the theme's title style merges before the role resolves: a "
      'bold title draws on the weight axis', (tester) async {
    _screen(tester);
    await tester.pumpWidget(
      _app(
        const GlassToastStyle(
          titleTextStyle: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
    _show(tester, const Text('Copied'));
    await _settle(tester);
    final style = tester
        .renderObject<RenderParagraph>(find.text('Copied'))
        .text
        .style!;
    expect(style.fontWeight, FontWeight.w700);
    expect(
      style.fontVariations
          ?.where((variation) => variation.axis == 'wght')
          .single
          .value,
      700,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
