import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _tabular = TextStyle(
  fontFeatures: [FontFeature.tabularFigures()],
  fontFamilyFallback: ['Fallback'],
);

TextStyle _drawn(WidgetTester tester, String text) => tester
    .widgetList<RichText>(find.byType(RichText))
    .firstWhere((rich) => rich.text.toPlainText() == text)
    .text
    .style!;

Widget _app(GlassTextTheme? textTheme, {double textScale = 1}) => MediaQuery(
  data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassScope(
      theme: GlassThemeData(fontFamily: 'Brand', textTheme: textTheme),
      child: Column(
        children: [
          for (final role in GlassTextRole.values)
            GlassDefaultTextStyle(role: role, child: Text(role.name)),
          const GlassBadge.count(7),
        ],
      ),
    ),
  ),
);

void main() {
  for (final scale in [1.0, 2.5]) {
    testWidgets('it reaches every role and a text no role sizes, and leaves '
        'their size, weight and font, at a text scale of $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(4000, 6000);
      addTearDown(tester.view.reset);
      final texts = [for (final role in GlassTextRole.values) role.name, '7'];
      await tester.pumpWidget(_app(null, textScale: scale));
      final plain = [for (final text in texts) _drawn(tester, text)];
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(const GlassTextTheme(base: _tabular), textScale: scale),
      );
      for (final (i, text) in texts.indexed) {
        final style = _drawn(tester, text);
        expect(style.fontFeatures, _tabular.fontFeatures, reason: text);
        expect(style.fontFamilyFallback, ['Fallback'], reason: text);
        expect(style.fontFamily, 'Brand', reason: text);
        expect(style.fontSize, plain[i].fontSize, reason: text);
        expect(style.fontWeight, plain[i].fontWeight, reason: text);
      }
    });
  }

  testWidgets("a role's own style wins over it, and a nested theme's base "
      'over the one above', (tester) async {
    late TextStyle body;
    late TextStyle footnote;
    await tester.pumpWidget(
      GlassTheme(
        data: const GlassThemeData(
          textTheme: GlassTextTheme(
            base: TextStyle(letterSpacing: 1, height: 1.5),
            footnote: TextStyle(letterSpacing: 3),
          ),
        ),
        child: GlassTheme(
          data: const GlassThemeData(
            textTheme: GlassTextTheme(base: TextStyle(letterSpacing: 2)),
          ),
          child: Builder(
            builder: (context) {
              body = GlassTheme.textStyleOf(context, GlassTextRole.body);
              footnote = GlassTheme.textStyleOf(
                context,
                GlassTextRole.footnote,
              );
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect((body.letterSpacing, body.height), (2, 1.5));
    expect(footnote.letterSpacing, 3);
  });

  testWidgets('text is measured as it is drawn with it', (tester) async {
    late GlassTextScale scale;
    await tester.pumpWidget(
      GlassTheme(
        data: const GlassThemeData(
          textTheme: GlassTextTheme(base: TextStyle(letterSpacing: 5)),
        ),
        child: Builder(
          builder: (context) {
            scale = GlassTextScale.of(context, role: GlassTextRole.body);
            return const SizedBox();
          },
        ),
      ),
    );
    const style = TextStyle(fontSize: 17);
    double width(TextStyle style) => scale
        .measure('Four', style, textDirection: TextDirection.ltr)
        .size
        .width;
    expect(
      width(style) - width(style.copyWith(letterSpacing: 0)),
      closeTo(20, 0.01),
    );
  });
}
