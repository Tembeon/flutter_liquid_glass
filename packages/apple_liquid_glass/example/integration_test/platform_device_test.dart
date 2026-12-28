// What GlassPlatformScope reads on a device's own engine, against what the
// system says: the settings Flutter does not report and, on iOS, the window
// UIKit reports. Under flutter test the scope reads nothing, so these run only
// on a device.
//
// flutter test integration_test/platform_device_test.dart -d <device>
//   --enable-impeller --enable-flutter-gpu
//   --dart-define=GLASS_EXPECT=reduceMotion=false,reduceTransparency=true
//
// GLASS_EXPECT holds what the run's script read from the device's settings
// before the run. A read that agrees only with a setting left off proves
// nothing a quiet reader would not also give, so a run that proves the read
// turns one on first. What UIKit reserves in the window moves only on the
// iPhone Duo.
import 'dart:io' show Platform;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const _expect = String.fromEnvironment('GLASS_EXPECT');

Map<String, String> get _expected => {
  for (final pair in _expect.split(',').where((pair) => pair.isNotEmpty))
    pair.split('=').first: pair.split('=').last,
};

bool get _onDevice => !Platform.environment.containsKey('FLUTTER_TEST');

bool get _reads => Platform.isIOS || Platform.isMacOS || Platform.isWindows;

typedef _Seen = ({
  GlassTraits traits,
  GlassEnvironment environment,
  MediaQueryData media,
});

Future<_Seen> _pumpScope(
  WidgetTester tester, {
  Key? key,
  GlassBarColumnBehavior? barColumn,
  Duration? settle,
}) async {
  late _Seen seen;
  await tester.pumpWidget(
    GlassScope(
      key: key,
      barColumnBehavior: barColumn,
      child: Builder(
        builder: (context) {
          seen = (
            traits: GlassTraits.of(context),
            environment: GlassEnvironment.of(context),
            media: MediaQuery.of(context),
          );
          return const SizedBox.expand();
        },
      ),
    ),
  );
  await tester.pump(settle);
  return seen;
}

Object? _traitOf(_Seen seen, String name) => switch (name) {
  'reduceMotion' => seen.traits.reduceMotion,
  'reduceTransparency' => seen.traits.reduceTransparency,
  'highContrast' => seen.traits.highContrast,
  'showBorders' => seen.traits.showBorders,
  'prefersCrossFade' => seen.traits.prefersCrossFade,
  'formFactor' => seen.environment.formFactor.name,
  'horizontalSizeClass' => seen.environment.horizontalSizeClass.name,
  'verticalSizeClass' => seen.environment.verticalSizeClass.name,
  _ => throw ArgumentError.value(name, 'GLASS_EXPECT', 'no such reading'),
};

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'the scope reports what the system says',
    (tester) async {
      final seen = await _pumpScope(tester);
      for (final MapEntry(key: name, value: value) in _expected.entries) {
        expect('${_traitOf(seen, name)}', value, reason: name);
      }
    },
    skip: !(_onDevice && _reads && _expect.isNotEmpty),
  );

  testWidgets(
    'where the scope reads nothing, the traits are what Flutter reports',
    (tester) async {
      final seen = await _pumpScope(tester);
      expect(seen.traits.reduceMotion, seen.media.disableAnimations);
      expect(seen.traits.highContrast, seen.media.highContrast);
      expect(seen.traits.reduceTransparency, isFalse);
      expect(seen.traits.showBorders, isFalse);
      expect(seen.traits.prefersCrossFade, isFalse);
      expect(
        seen.environment.formFactor,
        Platform.isLinux
            ? GlassFormFactor.desktop
            : isNot(GlassFormFactor.desktop),
      );
    },
    skip: !_onDevice || _reads,
  );

  testWidgets(
    'on iOS UIKit reports the window: its class, and a safe area at the top, '
    'or beside the page where the status stands over the side column',
    (tester) async {
      final seen = await _pumpScope(tester);
      expect(seen.environment.formFactor, isNot(GlassFormFactor.desktop));
      final MediaQueryData(:padding) = seen.media;
      expect(switch (seen.environment.barColumn.side) {
        null => padding.top,
        GlassBarColumnSide.left => padding.left,
        GlassBarColumnSide.right => padding.right,
      }, greaterThan(0));
    },
    skip: !_onDevice || !Platform.isIOS,
  );

  testWidgets(
    'on iOS a scope that saw the side column go and come knows the window as '
    'one that reads it anew',
    (tester) async {
      for (final behavior in const [
        GlassBarColumnBehavior.disabled,
        GlassBarColumnBehavior.automatic,
        GlassBarColumnBehavior.disabled,
      ]) {
        final kept = await _pumpScope(
          tester,
          barColumn: behavior,
          settle: const Duration(seconds: 2),
        );
        final anew = await _pumpScope(
          tester,
          key: UniqueKey(),
          barColumn: behavior,
        );
        debugPrint('GLASS_WINDOW $behavior ${anew.environment}');
        expect(kept.environment, anew.environment, reason: '$behavior');
      }
    },
    skip: !_onDevice || !Platform.isIOS,
  );
}
