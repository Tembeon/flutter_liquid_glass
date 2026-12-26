import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/glass_failure.dart';
import 'support/screens.dart';

/// The actions with a mouse, as a desktop's user works (`glassPointer`).
void main() {
  Future<void> pump(WidgetTester tester, Widget home) => tester.pumpWidget(
    GlassTestApp(
      builder: (context, page) => GlassToaster(child: page!),
      home: home,
    ),
  );

  testWidgets('every touch of an action is a click of one mouse', (
    tester,
  ) async {
    final heard = <String>[];
    var on = false;
    await pump(
      tester,
      Listener(
        onPointerDown: (down) => heard.add(
          '${down.kind.name} ${down.buttons == kSecondaryButton ? 2 : 1}',
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            StatefulBuilder(
              builder: (context, set) => GlassSwitch(
                value: on,
                onChanged: (value) => set(() => on = value),
              ),
            ),
            GlassContextMenu(
              menuChildren: [
                GlassMenuItem(
                  title: 'Copy',
                  onPressed: () => heard.add('copy'),
                ),
              ],
              child: const SizedBox(
                width: 90,
                height: 60,
                child: Text('Photo'),
              ),
            ),
          ],
        ),
      ),
    );
    tester.glassPointer = PointerDeviceKind.mouse;
    await tester.toggleGlassSwitch(find.byType(GlassSwitch));
    expect(on, isTrue);
    await tester.pickGlassContextMenuItem(find.text('Photo'), 'Copy');
    expect(heard, ['mouse 1', 'mouse 2', 'copy']);
    tester.glassPointer = PointerDeviceKind.touch;
    await tester.toggleGlassSwitch(find.byType(GlassSwitch));
    expect(heard.last, 'touch 1');
  });

  testWidgets('the next test starts with a finger again', (tester) async {
    expect(tester.glassPointer, PointerDeviceKind.touch);
    expect(
      () => tester.glassPointer = PointerDeviceKind.trackpad,
      throwsArgumentError,
    );
  });

  testWidgets('scrollGlassContent and scrollGlassTo turn the wheel, a pull and '
      'a loupe fail', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await pump(tester, const SettingsPage());
    tester.glassPointer = PointerDeviceKind.mouse;
    final list = find.byKey(const Key('settings'));
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)).first,
        )
        .position;
    await tester.scrollGlassContent(list, 150);
    expect(position.pixels, 150);
    await tester.scrollGlassTo(find.byType(GlassPicker));
    await tester.selectGlassWheelRow(find.byType(GlassPicker), 3);
    await tester.scrollGlassTo(find.byType(GlassTextField));
    await tester.submitGlassText(find.byType(GlassTextField), 'Ada');
    await tester.tapGlassBarItem(const ValueKey('save'));
    await tester.scrollGlassTo(find.byKey(const Key('saved')));
    expect(find.textContaining('Huge, Ada'), findsOneWidget);
    await expectLater(
      () => tester.raiseGlassLoupe(find.byType(GlassSlider)),
      throwsGlassFailure('A mouse raises no loupe'),
    );
    await pump(tester, const MailPage());
    await expectLater(
      () => tester.pullGlassRefresh(find.byKey(const Key('mails'))),
      throwsGlassFailure('A mouse pulls no content down'),
    );
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('showGlassTooltip and the actions share the mouse', (
    tester,
  ) async {
    var pressed = 0;
    await pump(
      tester,
      Center(
        child: GlassTooltip(
          message: 'New letter',
          child: GlassButton(
            onPressed: () => pressed++,
            child: const Text('Compose'),
          ),
        ),
      ),
    );
    tester.glassPointer = PointerDeviceKind.mouse;
    await tester
        .pickGlassMenuItem(find.text('Compose'), 'Copy')
        .then<void>(
          (_) => fail('a button without a menu shows none'),
          onError: (Object error) => expect(error, isA<FlutterError>()),
        );
    expect(pressed, 1);
    await tester.showGlassTooltip(find.text('Compose'));
    expect(find.text('New letter'), findsOneWidget);
  });
}
