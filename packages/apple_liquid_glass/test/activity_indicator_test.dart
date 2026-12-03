import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: GlassScope(
    renderer: const FlatGlassRenderer(),
    child: Center(child: child),
  ),
);

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('small is 14 across, medium 20 and large 37, read as loading '
      'while it turns', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_app(const GlassActivityIndicator()));
    expect(
      tester.getSize(find.byType(GlassActivityIndicator)),
      const Size(20, 20),
    );
    expect(find.bySemanticsLabel('Loading...'), findsOneWidget);
    await tester.pumpWidget(
      _app(
        const GlassActivityIndicator(size: GlassActivityIndicatorSize.large),
      ),
    );
    expect(
      tester.getSize(find.byType(GlassActivityIndicator)),
      const Size(37, 37),
    );
    await tester.pumpWidget(
      _app(
        const GlassActivityIndicator(size: GlassActivityIndicatorSize.small),
      ),
    );
    expect(
      tester.getSize(find.byType(GlassActivityIndicator)),
      const Size(14, 14),
    );
    semantics.dispose();
  });

  testWidgets('a label stands centered 6.33 under it in the body style, '
      'the current value 2 under the label in the caption style, both '
      'secondary; they stay while a stopped indicator hides', (tester) async {
    Future<void> pump({required bool animating}) => tester.pumpWidget(
      _app(
        GlassActivityIndicator(
          animating: animating,
          label: const Text('Loading files'),
          currentValueLabel: const Text('3 of 8'),
        ),
      ),
    );
    await pump(animating: true);
    final spinner = tester.getRect(
      find.descendant(
        of: find.byType(GlassActivityIndicator),
        matching: find.byWidgetPredicate(
          (widget) => widget.runtimeType.toString() == '_Spokes',
        ),
      ),
    );
    final label = tester.getRect(find.text('Loading files'));
    final value = tester.getRect(find.text('3 of 8'));
    expect(spinner.size, const Size(20, 20));
    expect(label.top - spinner.bottom, moreOrLessEquals(6.33, epsilon: 0.01));
    expect(value.top - label.bottom, moreOrLessEquals(2, epsilon: 0.01));
    expect(label.center.dx, moreOrLessEquals(spinner.center.dx));
    expect(value.center.dx, moreOrLessEquals(spinner.center.dx));
    TextStyle styleOf(String text) => tester
        .widget<RichText>(
          find.descendant(of: find.text(text), matching: find.byType(RichText)),
        )
        .text
        .style!;
    expect(styleOf('Loading files').fontSize, 17);
    expect(styleOf('3 of 8').fontSize, 12);
    for (final text in ['Loading files', '3 of 8']) {
      expect(
        styleOf(text).color!.toARGB32(),
        GlassColors.secondaryLabel.color.toARGB32(),
      );
    }
    await pump(animating: false);
    expect(find.text('Loading files'), findsOneWidget);
    expect(find.text('3 of 8'), findsOneWidget);
  });

  testWidgets('stopped, it hides in place and is not read; kept, it stays '
      'on its step', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const GlassActivityIndicator(animating: false)),
    );
    expect(
      tester.getSize(find.byType(GlassActivityIndicator)),
      const Size(20, 20),
    );
    expect(find.byType(GlassActivityIndicator), paintsNothing);
    expect(find.bySemanticsLabel('Loading...'), findsNothing);
    await tester.pumpWidget(
      _app(
        const GlassActivityIndicator(animating: false, hidesWhenStopped: false),
      ),
    );
    expect(find.byType(GlassActivityIndicator), paints..line());
    semantics.dispose();
  });
}
