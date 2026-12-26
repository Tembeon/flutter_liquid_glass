import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/brands/brand.dart';
import 'package:apple_liquid_glass_example/brands/brand_app.dart';
import 'package:apple_liquid_glass_example/brands/brands.dart';
import 'package:apple_liquid_glass_example/brands/brands_page.dart';
import 'package:apple_liquid_glass_example/settings.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/gallery.dart';

// The app of the brands page, in each of its themes.
void main() {
  Future<void> pumpBrand(
    WidgetTester tester,
    Brand brand, {
    required bool dark,
    required bool highContrast,
    required double textScale,
    bool inWindow = false,
  }) async {
    if (inWindow) {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
    } else {
      tester.view.physicalSize = const Size(402, 874) * 3;
      tester.view.devicePixelRatio = 3;
      tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
    }
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            highContrast: highContrast,
            textScaler: TextScaler.linear(textScale),
          ),
          child: GlassTestScope(
            theme: brand.theme,
            traits: GlassTraitsOverrideData(
              brightness: dark ? Brightness.dark : Brightness.light,
            ),
            child: GlassToaster(child: child!),
          ),
        ),
        home: BrandApp(brand: brand),
      ),
    );
    await tester.settleMotion();
  }

  for (final brand in brands) {
    testWidgets('${brand.name} shows its figure and its buttons beside the '
        'sidebar of a wide window, not under it', (tester) async {
      await pumpBrand(
        tester,
        brand,
        dark: false,
        highContrast: false,
        textScale: 1,
        inWindow: true,
      );
      final beside = MediaQuery.paddingOf(
        tester.element(find.byType(GlassListSection).first),
      ).left;
      expect(beside, greaterThan(200));
      for (final text in [brand.figure, brand.figureNote, brand.action]) {
        expect(
          tester.getRect(find.text(text, skipOffstage: false).first).left,
          greaterThanOrEqualTo(beside),
          reason: text,
        );
      }
    });

    for (final (dark, highContrast, textScale) in [
      (false, false, 1.0),
      (true, false, 1.0),
      (false, true, 2.0),
      (true, true, 2.0),
    ]) {
      testWidgets('${brand.name} lays out on every tab, dark: $dark, Increase '
          'Contrast: $highContrast, text at $textScale', (tester) async {
        await pumpBrand(
          tester,
          brand,
          dark: dark,
          highContrast: highContrast,
          textScale: textScale,
        );
        for (final (_, title) in brand.tabs.reversed) {
          await tester.tap(find.text(title).last);
          await tester.settleMotion();
          expect(tester.takeException(), isNull, reason: title);
        }
        final traits = GlassTraits(
          brightness: dark ? Brightness.dark : Brightness.light,
          highContrast: highContrast,
        );
        Color at(Color? color) => GlassDynamicColor.resolveWith(color!, traits);
        final GlassThemeData(:colorScheme, :primaryColor) = brand.theme;
        final page = at(colorScheme!.background);
        expect(_contrast(at(colorScheme.label), page), greaterThan(7));
        for (final color in [
          primaryColor,
          colorScheme.secondaryLabel,
          colorScheme.destructive,
          brand.theme
              .variant<GlassButtonStyle>(BrandLook.danger)!
              .backgroundColor!
              .resolve({}),
        ]) {
          expect(_contrast(at(color), page), greaterThan(4.5));
        }
        // A button's bold label stays white from 3 on, as on iOS's own blue.
        expect(
          _contrast(at(brand.theme.primaryContrastingColor), at(primaryColor)),
          greaterThanOrEqualTo(highContrast ? 4.5 : 3),
        );
      });
    }
  }

  testWidgets('its page, alert and toast open in the brand', (tester) async {
    await pumpBrand(
      tester,
      bank,
      dark: false,
      highContrast: false,
      textScale: 1,
    );
    await tester.tap(find.text(bank.action));
    await tester.settleMotion();
    await tester.tap(find.text('Say it is saved'));
    await tester.settleMotion();
    expect(find.text('Saved'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.settleMotion();
    expect(find.text('Keep'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the gallery opens a brand and comes back', (tester) async {
    final settings = await launchGallery(tester);
    expect(settings.value.renderer, GalleryRenderer.flat);
    await openComponent(tester, 'Brands');
    expect(find.byType(BrandsPage), findsOneWidget);
    await tester.tap(find.text(desk.name));
    await frames(tester, 90);
    expect(find.byType(BrandApp), findsOneWidget);
    await tester.tapAt(centerOf(tester, find.bySemanticsLabel('Close')));
    await frames(tester, 90);
    expect(find.byType(BrandApp), findsNothing);
    expect(find.byType(BrandsPage), findsOneWidget);
  });
}

double _contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}
