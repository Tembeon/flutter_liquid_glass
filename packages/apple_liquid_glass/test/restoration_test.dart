import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget home) => WidgetsApp(
  color: const Color(0xFF000000),
  restorationScopeId: 'app',
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => GlassScope(
    renderer: const FlatGlassRenderer(),
    child: child!,
  ),
  home: home,
);

const _sheetText = Key('filters text');

@pragma('vm:entry-point')
Route<Object?> _sheet(BuildContext context, Object? arguments) =>
    glassSheetRoute<void>(
      context,
      restorationId: 'filters',
      detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
      builder: (context) => const Align(
        alignment: Alignment.topCenter,
        child: Text('Filters', key: _sheetText),
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 90; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  setUp(MotionClock.debugReset);

  testWidgets("a text field restores its own text and selection, as a "
      "TextField's", (tester) async {
    await tester.pumpWidget(
      _app(
        const Center(
          child: SizedBox(
            width: 300,
            child: GlassTextField(restorationId: 'name', placeholder: 'Name'),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'Fern');
    await tester.pump();
    await tester.restartAndRestore();
    expect(find.text('Fern'), findsOneWidget);
  });

  testWidgets('a search field restores its own text', (tester) async {
    await tester.pumpWidget(
      _app(
        const Center(
          child: SizedBox(
            width: 300,
            child: GlassSearchField(restorationId: 'query'),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'moss');
    await tester.pump();
    await tester.restartAndRestore();
    expect(find.text('moss'), findsOneWidget);
  });

  testWidgets("a tab scaffold restores its own selected tab", (tester) async {
    tester.view.physicalSize = const Size(402 * 3, 874 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        GlassTabScaffold(
          restorationId: 'tabs',
          tabs: [
            for (final name in ['One', 'Two'])
              GlassTab(
                icon: const SizedBox.square(dimension: 24),
                label: Text(name),
                builder: (context) => Center(child: Text('Page $name')),
              ),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Two'));
    await tester.pumpAndSettle();
    expect(find.text('Page Two'), findsOneWidget);
    await tester.restartAndRestore();
    await tester.pumpAndSettle();
    expect(find.text('Page Two'), findsOneWidget);
    expect(find.text('Page One'), findsNothing);
  });

  testWidgets('a sheet pushed restorably comes back at the detent it rested '
      'at', (tester) async {
    tester.view.physicalSize = const Size(402 * 3, 874 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => Center(
            child: GestureDetector(
              onTap: () => Navigator.restorablePush(context, _sheet),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await _settle(tester);
    final medium = tester.getTopLeft(find.byKey(_sheetText)).dy;
    GlassSheet.of(
      tester.element(find.byKey(_sheetText)),
    ).animateTo(GlassSheetDetent.large);
    await _settle(tester);
    final large = tester.getTopLeft(find.byKey(_sheetText)).dy;
    expect(large, lessThan(medium - 100));
    await tester.restartAndRestore();
    await _settle(tester);
    expect(find.byKey(_sheetText), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(_sheetText)).dy, large);
    expect(
      GlassSheet.of(tester.element(find.byKey(_sheetText))).detent,
      GlassSheetDetent.large,
    );
  });

  testWidgets('a calendar restores the month a chevron turned it to', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    tester.view.physicalSize = const Size(402 * 3, 874 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        Center(
          child: GlassDatePicker(
            value: DateTime(2026, 10, 14),
            today: DateTime(2026, 10, 14),
            restorationId: 'calendar',
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await _settle(tester);
    expect(find.text('October 2026'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Next month'));
    await _settle(tester);
    await tester.tap(find.bySemanticsLabel('Next month'));
    await _settle(tester);
    expect(find.text('December 2026'), findsOneWidget);
    await tester.restartAndRestore();
    await _settle(tester);
    expect(find.text('December 2026'), findsOneWidget);
    semantics.dispose();
  });
}
