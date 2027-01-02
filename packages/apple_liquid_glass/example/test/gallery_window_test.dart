import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/app.dart';
import 'package:apple_liquid_glass_example/components/components_page.dart';
import 'package:apple_liquid_glass_example/components/keyboard_page.dart';
import 'package:apple_liquid_glass_example/components/navigation_bar_page.dart';
import 'package:apple_liquid_glass_example/components/refresh_page.dart';
import 'package:apple_liquid_glass_example/components/split_view_page.dart';
import 'package:apple_liquid_glass_example/components/tab_bar_page.dart';
import 'package:apple_liquid_glass_example/components/tab_sidebar_page.dart';
import 'package:apple_liquid_glass_example/settings.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/gallery.dart';

/// Stands the app on a [device] in portrait, whatever window the test lays
/// out: there the scope reads these classes from UIKit.
Widget _on(GlassFormFactor device, Widget app) => GlassEnvironmentOverride(
  formFactor: device,
  horizontalSizeClass: device == GlassFormFactor.phone
      ? GlassSizeClass.compact
      : GlassSizeClass.regular,
  verticalSizeClass: GlassSizeClass.regular,
  child: app,
);

/// What the page on the screen says, and where.
List<(String?, Rect)> _said(WidgetTester tester) => [
  for (final text in find.byType(Text).hitTestable().evaluate())
    (
      (text.widget as Text).data,
      tester.getRect(find.byElementPredicate((element) => element == text)),
    ),
];

// The tour runs on devices too (integration_test/gallery_device_test.dart).
void main() {
  for (final (page, open) in <(Widget, String)>[
    (const KeyboardPage(), 'Open the conversation'),
    (const NavigationBarPage(), 'Open the journal'),
    (const RefreshControlPage(), 'Open the letters'),
    (const SplitViewPage(), 'Open the mail'),
    (const TabBarPage(), 'Open the greenhouse'),
    (const TabSidebarPage(), 'Open the plants'),
  ]) {
    testWidgets('"$open" is there as the phone turns on its side and back', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        GalleryApp(
          settings: const GallerySettings(renderer: GalleryRenderer.flat),
          home: page,
        ),
      );
      await frames(tester, 30);
      await bringOnPage(tester, find.text(open));
      await tester.tap(find.text(open));
      await frames(tester, 90);
      final upright = _said(tester);
      expect(upright, isNotEmpty);

      for (final window in [
        GlassTestWindows.iPhoneLandscape,
        GlassTestWindows.iPhone,
      ]) {
        window.apply(tester);
        await frames(tester);
        expect(find.byType(ErrorWidget), findsNothing, reason: window.name);
      }
      expect(_said(tester), upright);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  for (final device in [GlassFormFactor.phone, GlassFormFactor.tablet]) {
    testWidgets('on a ${device.name} the gallery in the window of an iPad is '
        'a list with a component beside it', (tester) async {
      await launchGallery(
        tester,
        iPad: true,
        within: (app) => _on(device, app),
      );
      expect(find.text('Choose a component'), findsOneWidget);
      expect(
        tester.getSize(find.byType(ComponentsPage)).width,
        lessThan(500),
      );
    });

    testWidgets('on a ${device.name} the gallery in the window of an iPhone '
        'is the list alone, as wide as the window', (tester) async {
      await launchGallery(tester, within: (app) => _on(device, app));
      expect(find.text('Choose a component'), findsNothing);
      expect(tester.getSize(find.byType(ComponentsPage)).width, 402);
    });
  }
}
