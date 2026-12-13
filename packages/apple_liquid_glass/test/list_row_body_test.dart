import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);

Widget _app(Widget child) => MediaQuery(
  data: const MediaQueryData(devicePixelRatio: 3),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassScope(
      renderer: const FlatGlassRenderer(),
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(width: 402, child: child),
      ),
    ),
  ),
);

void main() {
  setUp(MotionClock.debugReset);

  testWidgets("a style's builder builds the row's body around the row's "
      'content and sees a press as its highlight', (tester) async {
    final seen = <GlassListRowBodyDetails>[];
    await tester.pumpWidget(
      _app(
        GlassListSection(
          style: GlassListStyle(
            builder: (context, details) {
              seen.add(details);
              return DecoratedBox(
                key: const Key('body'),
                decoration: const BoxDecoration(color: Color(0xFF00FF00)),
                child: details.content,
              );
            },
          ),
          children: [
            GlassListRow(
              title: const Text('Row'),
              accessories: const [GlassListAccessory.disclosureIndicator()],
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('body')),
        matching: find.text('Row'),
      ),
      findsOneWidget,
    );
    expect(seen.last.highlights, isTrue);
    expect(seen.last.onCard, isTrue);
    expect(find.byType(GlassListRowBody), findsNothing);
    final highlight = seen.last.highlight;
    expect(highlight.value, 0);
    final builds = seen.length;
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Row')),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(_frame);
    }
    expect(highlight.value, greaterThan(0.5));
    expect(seen.last.states, contains(WidgetState.pressed));
    expect(seen.length - builds, lessThanOrEqualTo(2));
    await gesture.up();
    for (var i = 0; i < 60; i++) {
      await tester.pump(_frame);
    }
  });

  testWidgets('without a builder the row draws the default body, and a row '
      'that does not highlight shows its content as it is', (tester) async {
    await tester.pumpWidget(
      _app(
        GlassListSection(
          children: [
            GlassListRow(title: const Text('Pressable'), onPressed: () {}),
            const GlassListRow(title: Text('Still')),
          ],
        ),
      ),
    );
    final bodies = tester
        .widgetList<GlassListRowBody>(find.byType(GlassListRowBody))
        .toList();
    expect(bodies, hasLength(2));
    expect(bodies.map((body) => body.details.highlights), [true, false]);
    expect(
      find.descendant(
        of: find.byWidget(bodies.last),
        matching: find.byType(GlassHighlightPaint),
      ),
      findsNothing,
    );
  });

  testWidgets("a section's styleFrom gives a disabled row its disabled "
      'colors and an enabled row the plain ones', (tester) async {
    const enabled = Color(0xFF112233);
    const disabled = Color(0xFF445566);
    await tester.pumpWidget(
      _app(
        GlassListSection(
          style: GlassListSection.styleFrom(
            foregroundColor: enabled,
            disabledForegroundColor: disabled,
          ),
          children: [
            GlassListRow(title: const Text('On'), onPressed: () {}),
            GlassListRow(
              title: const Text('Off'),
              onPressed: () {},
              enabled: false,
            ),
          ],
        ),
      ),
    );
    Color? colorOf(String text) => tester
        .widget<RichText>(
          find.descendant(of: find.text(text), matching: find.byType(RichText)),
        )
        .text
        .style
        ?.color;
    expect(colorOf('On'), enabled);
    expect(colorOf('Off'), disabled);
  });
}
