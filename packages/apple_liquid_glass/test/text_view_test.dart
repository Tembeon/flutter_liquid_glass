import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, page) => GlassScope(
    renderer: const FlatGlassRenderer(),
    child: page!,
  ),
  home: Center(child: SizedBox(width: 300, height: 100, child: child)),
);

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('a text view fills its box with its text 8 inside the top '
      'and 5 inside the sides, and no border', (tester) async {
    final notes = TextEditingController(text: 'Water on Sundays.');
    addTearDown(notes.dispose);
    await tester.pumpWidget(_app(GlassTextView(controller: notes)));
    final view = tester.getRect(find.byType(GlassTextView));
    expect(view.size, const Size(300, 100));
    final text = tester.getRect(find.byType(EditableText));
    expect(text.top - view.top, 8);
    expect(text.left - view.left, 5);
    expect(view.bottom - text.bottom, 8);
    expect(find.byType(DecoratedBox), findsNothing);
  });

  testWidgets('text past its height scrolls within the view, under an '
      'indicator 3 wide, black at 0.35, that shows only while it scrolls', (
    tester,
  ) async {
    final notes = TextEditingController(
      text: [for (var i = 0; i < 30; i++) 'Line $i'].join('\n'),
    );
    addTearDown(notes.dispose);
    await tester.pumpWidget(_app(GlassTextView(controller: notes)));
    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(GlassTextView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(scrollable.position.maxScrollExtent, greaterThan(100));
    await tester.drag(find.byType(GlassTextView), const Offset(0, -80));
    await tester.pump(const Duration(milliseconds: 320));
    expect(scrollable.position.pixels, greaterThan(0));
    final indicator = tester.widget<RawScrollbar>(find.byType(RawScrollbar));
    expect(indicator.thickness, 3);
    expect(indicator.radius, const Radius.circular(1.5));
    expect(indicator.thumbColor!.toARGB32(), 0x59000000);
    expect(indicator.thumbVisibility, isNot(isTrue));
  });

  testWidgets('a text view restores its own text', (tester) async {
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        restorationScopeId: 'app',
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, page) => GlassScope(
          renderer: const FlatGlassRenderer(),
          child: page!,
        ),
        home: const Center(
          child: SizedBox(
            width: 300,
            height: 100,
            child: GlassTextView(restorationId: 'notes'),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'Repot in spring');
    await tester.pump();
    await tester.restartAndRestore();
    expect(find.text('Repot in spring'), findsOneWidget);
  });
}
