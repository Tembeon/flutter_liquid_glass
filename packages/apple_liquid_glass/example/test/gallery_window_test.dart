import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/components/components_page.dart';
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

// The tour runs on devices too (integration_test/gallery_device_test.dart).
void main() {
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
