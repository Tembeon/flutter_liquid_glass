import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/motion/widgets/motion_numeric_text.dart'
    show RenderMotionNumericText;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// Text laid out by the motion widgets picks its fonts as the Text beside it
// does. From Flutter 3.52 on that is by the platform's locale in an app that
// chose none, and by the app's in one that did.
void main() {
  Widget app({List<Locale>? supported}) => WidgetsApp(
    color: const Color(0xFF000000),
    supportedLocales: supported ?? const [Locale('en', 'US')],
    locale: supported?.first,
    builder: (context, _) => Column(
      children: [
        const Text('直'),
        MotionText('直', style: ValueNotifier(const TextStyle())),
        const MotionNumericText('1'),
      ],
    ),
  );

  Locale? localeOf(WidgetTester tester, Finder text) =>
      tester.renderObject<RenderParagraph>(text).locale;

  for (final (name, supported) in [
    ('that chose no locale', null),
    ('in Japanese', const [Locale('ja')]),
  ]) {
    testWidgets('text in an app $name has the locale of a Text', (
      tester,
    ) async {
      await tester.pumpWidget(app(supported: supported));
      final expected = localeOf(
        tester,
        find.descendant(of: find.byType(Text), matching: find.byType(RichText)),
      );
      if (supported != null) expect(expected, supported.single);
      expect(localeOf(tester, find.byType(MotionText)), expected);
      expect(
        tester
            .renderObject<RenderMotionNumericText>(
              find.byType(MotionNumericText),
            )
            .debugLocale,
        expected,
      );
    });
  }
}
