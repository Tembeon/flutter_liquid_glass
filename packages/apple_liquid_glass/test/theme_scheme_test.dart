import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/sheet.dart'
    show GlassSheetStyleInternal;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// What a brand says once in its color scheme, and where it draws.
const _rust = GlassDynamicColor.withBrightnessAndContrast(
  color: Color(0xFF9C3B1B),
  darkColor: Color(0xFFFFD0C0),
  highContrastColor: Color(0xFF6B2109),
  darkHighContrastColor: Color(0xFFFFE9E1),
);

Color? _textColor(WidgetTester tester, String text) => tester
    .widgetList<RichText>(find.byType(RichText))
    .firstWhere((rich) => rich.text.toPlainText() == text)
    .text
    .style
    ?.color;

Widget _app({
  required Widget child,
  GlassColorScheme? scheme,
  bool dark = false,
  bool highContrast = false,
  TextScaler textScaler = TextScaler.noScaling,
  Key? key,
}) => WidgetsApp(
  key: key,
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: textScaler, highContrast: highContrast),
    child: GlassScope(
      theme: GlassThemeData(colorScheme: scheme),
      traits: GlassTraitsOverrideData(
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
      child: child!,
    ),
  ),
  home: child,
);

void main() {
  group('destructive', () {
    const scheme = GlassColorScheme(destructive: _rust);
    final page = Builder(
      builder: (context) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const GlassTextField(errorText: 'No such street'),
          GlassButton(
            onPressed: () => showGlassAlert(
              context: context,
              title: const Text('Sure?'),
              actions: const [
                GlassAlertAction(
                  value: 'Erase',
                  destructive: true,
                  child: Text('Erase'),
                ),
              ],
            ),
            child: const Text('Ask'),
          ),
          GlassMenuAnchor(
            menuChildren: [
              GlassMenuItem(
                title: 'Remove',
                destructive: true,
                onPressed: () {},
              ),
            ],
            builder: (context, menu, _) => GlassButton(
              onPressed: menu.open,
              child: const Text('Menu'),
            ),
          ),
        ],
      ),
    );

    for (final (dark, highContrast, color) in [
      (false, false, _rust.color),
      (true, false, _rust.darkColor),
      (false, true, _rust.highContrastColor),
      (true, true, _rust.darkHighContrastColor),
    ]) {
      testWidgets('an error, an alert and a menu draw it, dark: $dark, '
          'Increase Contrast: $highContrast, at a large text size', (
        tester,
      ) async {
        await tester.pumpWidget(
          _app(
            scheme: scheme,
            dark: dark,
            highContrast: highContrast,
            textScaler: const TextScaler.linear(2),
            child: page,
          ),
        );
        expect(_textColor(tester, 'No such street'), isSameColorAs(color));
        await tester.tap(find.text('Menu'));
        await tester.settleMotion();
        expect(_textColor(tester, 'Remove'), isSameColorAs(color));
        await tester.tapAt(const Offset(2, 2));
        await tester.settleMotion();
        await tester.tap(find.text('Ask'));
        await tester.settleMotion();
        expect(_textColor(tester, 'Erase'), isSameColorAs(color));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets("a swiped row's label reads on it, and stays white on the "
        "system's red", (tester) async {
      Future<Color?> label(GlassColorScheme? scheme) async {
        final controller = GlassSwipeActionsController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _app(
            scheme: scheme,
            dark: true,
            child: Center(
              child: GlassSwipeActions(
                key: ValueKey(scheme),
                controller: controller,
                trailing: [
                  GlassSwipeAction(
                    title: 'Bin',
                    destructive: true,
                    onPressed: () {},
                  ),
                ],
                child: const SizedBox(height: 60, width: 400),
              ),
            ),
          ),
        );
        await tester.settleMotion();
        await tester.drag(
          find.byType(GlassSwipeActions),
          const Offset(-120, 0),
          warnIfMissed: false,
        );
        await tester.settleMotion();
        return _textColor(tester, 'Bin');
      }

      expect(await label(null), isSameColorAs(const Color(0xFFFFFFFF)));
      expect(await label(scheme), isSameColorAs(const Color(0xFF000000)));
    });

    testWidgets('without one every reader gets the system red', (tester) async {
      late GlassResolvedColorScheme colors;
      await tester.pumpWidget(
        _app(
          child: Builder(
            builder: (context) {
              colors = GlassTheme.colorsOf(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(colors.destructive, isSameColorAs(GlassColors.systemRed.color));
    });

    test('it merges, lerps and compares with the rest of the scheme', () {
      const other = GlassColorScheme(label: Color(0xFF111111));
      expect(other.merge(scheme).destructive, _rust);
      expect(scheme, isNot(const GlassColorScheme()));
      expect(
        GlassColorScheme.lerp(
          const GlassColorScheme(destructive: Color(0xFF000000)),
          const GlassColorScheme(destructive: Color(0xFFFFFFFF)),
          0.5,
        )!.destructive!.r,
        closeTo(0.5, 0.01),
      );
    });
  });

  group('background', () {
    const paper = GlassDynamicColor.withBrightness(
      color: Color(0xFFF5F3EE),
      darkColor: Color(0xFF121513),
    );
    const scheme = GlassColorScheme(background: paper);

    // The fills under [text], the nearest first.
    List<Color> fills(WidgetTester tester, String text) => [
      for (final fill in tester.widgetList<GlassVibrantFill>(
        find.ancestor(
          of: find.text(text),
          matching: find.byType(GlassVibrantFill),
        ),
      ))
        fill.color,
    ];

    for (final (dark, color) in [
      (false, paper.color),
      (true, paper.darkColor),
    ]) {
      testWidgets('a page and a grouped list stand on it, dark: $dark', (
        tester,
      ) async {
        await tester.pumpWidget(
          _app(
            scheme: scheme,
            dark: dark,
            child: const GlassPageScaffold(
              child: GlassListBackground(child: Text('Here')),
            ),
          ),
        );
        expect(fills(tester, 'Here'), [
          isSameColorAs(color),
          isSameColorAs(color),
        ]);
      });
    }

    testWidgets('a color given to the page or the list wins', (tester) async {
      const own = Color(0xFF336699);
      await tester.pumpWidget(
        _app(
          scheme: scheme,
          child: const GlassPageScaffold(
            backgroundColor: own,
            child: GlassListBackground(color: own, child: Text('Here')),
          ),
        ),
      );
      expect(fills(tester, 'Here'), [isSameColorAs(own), isSameColorAs(own)]);
    });

    testWidgets("a page asked for iOS's grouped gray stands on it, as a "
        'grouped list does', (tester) async {
      Future<List<Color>> fillsUnder(GlassColorScheme? scheme) async {
        await tester.pumpWidget(
          _app(
            key: ValueKey(scheme),
            scheme: scheme,
            child: const GlassPageScaffold(
              backgroundColor: GlassColors.systemGroupedBackground,
              child: Text('Here'),
            ),
          ),
        );
        return fills(tester, 'Here');
      }

      expect(await fillsUnder(scheme), [isSameColorAs(paper.color)]);
      expect(await fillsUnder(null), [
        isSameColorAs(GlassColors.systemGroupedBackground.color),
      ]);
    });

    testWidgets("a sheet asked for iOS's grouped gray docks into it", (
      tester,
    ) async {
      late Color docked;
      await tester.pumpWidget(
        _app(
          scheme: scheme,
          child: Builder(
            builder: (context) {
              docked = GlassSheetStyleInternal.resolve(
                context,
                const GlassSheetStyle(
                  backgroundColor: GlassColors.systemGroupedBackground,
                ),
              ).backgroundColor!;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(docked, isSameColorAs(paper.color));
    });

    testWidgets('without one a page is white and a grouped list gray', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          child: const GlassPageScaffold(
            child: GlassListBackground(child: Text('Here')),
          ),
        ),
      );
      expect(fills(tester, 'Here'), [
        isSameColorAs(GlassColors.systemGroupedBackground.color),
        isSameColorAs(GlassColors.systemBackground.color),
      ]);
    });
  });

  testWidgets("a tab outside the lens takes the scheme's label, and the "
      'near black of iOS without one', (tester) async {
    Future<Color?> title(GlassColorScheme? scheme) async {
      await tester.pumpWidget(
        _app(
          key: ValueKey(scheme),
          scheme: scheme,
          child: Center(
            child: GlassTabBar(
              selectedIndex: 0,
              onDestinationSelected: (_) {},
              destinations: const [
                GlassTabDestination(icon: SizedBox(), label: Text('One')),
                GlassTabDestination(icon: SizedBox(), label: Text('Two')),
              ],
            ),
          ),
        ),
      );
      await tester.settleMotion();
      return _textColor(tester, 'Two');
    }

    const plum = Color(0xFF2E1A66);
    expect(await title(null), isNot(isSameColorAs(plum)));
    expect(
      await title(const GlassColorScheme(label: plum)),
      isSameColorAs(plum),
    );
  });
}
