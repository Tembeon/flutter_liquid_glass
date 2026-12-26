import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screens.dart';

/// How a test of the screens runs: its window, direction, traits, and with or
/// without semantics.
typedef _Setup = ({
  String name,
  GlassTestWindow window,
  TextDirection direction,
  GlassTraitsOverrideData traits,
  bool semantics,
});

const List<_Setup> _setups = [
  (
    name: 'on an iPhone',
    window: GlassTestWindows.iPhone,
    direction: TextDirection.ltr,
    traits: GlassTraitsOverrideData(),
    semantics: true,
  ),
  (
    name: 'right to left under Reduce Motion',
    window: GlassTestWindows.iPhone,
    direction: TextDirection.rtl,
    traits: GlassTraitsOverrideData(reduceMotion: true),
    semantics: true,
  ),
  (
    name: 'in landscape without semantics',
    window: GlassTestWindows.iPhoneLandscape,
    direction: TextDirection.ltr,
    traits: GlassTraitsOverrideData(),
    semantics: false,
  ),
  (
    name: 'on an iPad',
    window: GlassTestWindows.iPadFull,
    direction: TextDirection.ltr,
    traits: GlassTraitsOverrideData(),
    semantics: true,
  ),
];

/// Tests of whole screens, written as an app's developer writes them: with
/// the kit's actions and finders alone, and no pump, duration or position.
void main() {
  for (final setup in _setups) {
    void test(String name, WidgetTesterCallback body) => testWidgets(
      '$name, ${setup.name}',
      semanticsEnabled: setup.semantics,
      (tester) async {
        setup.window.apply(tester);
        await body(tester);
        expect(tester.takeException(), isNull);
        await tester.settleMotion();
      },
    );

    Future<void> pump(WidgetTester tester, Widget home) => tester.pumpWidget(
      GlassTestApp(
        textDirection: setup.direction,
        traits: setup.traits,
        builder: (context, page) => GlassToaster(child: page!),
        home: home,
      ),
    );

    test('a form is filled in, saved and reset', (tester) async {
      await pump(tester, const SettingsPage());
      await tester.submitGlassText(find.byType(GlassTextField), 'Ada');
      await tester.scrollGlassTo(find.text('Wi-Fi'));
      await tester.toggleGlassSwitch(find.glassListRow('Wi-Fi'));
      await tester.scrollGlassTo(find.text('Language'));
      await tester.pickGlassMenuItem(find.text('English'), 'Deutsch');
      await tester.scrollGlassTo(find.byType(GlassSlider));
      await tester.setGlassSlider(find.byType(GlassSlider), 0.8);
      await tester.scrollGlassTo(find.text('Copies'));
      await tester.stepGlassStepper(find.glassListRow('Copies'));
      await tester.scrollGlassTo(find.byType(GlassSegmentedControl<String>));
      await tester.selectGlassSegment(
        find.byType(GlassSegmentedControl<String>),
        'dark',
      );
      await tester.scrollGlassTo(find.byType(GlassCompactDatePicker));
      await tester.tap(find.byType(GlassCompactDatePicker));
      await tester.settleMotion();
      await tester.selectGlassDate(
        find.byType(RawGlassDatePicker),
        DateTime(2026, 11, 3),
      );
      await tester.dismissGlassPresentation();
      await tester.scrollGlassTo(find.byType(GlassPicker));
      await tester.selectGlassWheelRow(find.byType(GlassPicker), 3);
      await tester.tapGlassBarItem(const ValueKey('save'));
      expect(find.text('Saved'), findsOneWidget);
      await tester.dismissGlassToast(find.text('Saved'));

      await tester.scrollGlassTo(find.byKey(const Key('saved')));
      expect(
        find.text('wifi, volume 0.8, copies 2, dark, Deutsch, 11/3, Huge, Ada'),
        findsOneWidget,
      );
      await tester.scrollGlassTo(find.text('Reset'));
      await tester.tap(find.text('Reset'));
      await tester.settleMotion();
      await tester.pickGlassAlertAction('Reset');
      await tester.scrollGlassTo(find.byKey(const Key('saved')));
      expect(find.text('Reset'), findsNWidgets(2));
    });

    test('mails are swiped, searched, sorted and refreshed', (tester) async {
      await pump(tester, const MailPage());

      await tester.pickGlassSwipeAction(
        find.text('Trip'),
        'Pin',
        side: GlassSwipeSide.leading,
      );
      expect(find.text('Pinned'), findsOneWidget);
      await tester.pickGlassSwipeAction(find.text('Trip'), 'Delete');
      await tester.pickGlassAlertAction('Delete');
      expect(find.text('Trip'), findsNothing);

      await tester.pickGlassContextMenuItem(find.text('Lunch'), 'Archive');
      expect(find.glassListRow('Lunch'), findsNothing);
      await tester.tap(find.text('Undo'));
      await tester.settleMotion();
      expect(find.glassListRow('Lunch'), findsOneWidget);

      await tester.openGlassSearch();
      await tester.enterGlassText(find.byType(GlassSearchField), 'in');
      expect(find.glassListRow('Invoice'), findsOneWidget);
      expect(find.glassListRow('Photos'), findsNothing);
      await tester.closeGlassSearch();
      expect(find.glassListRow('Photos'), findsOneWidget);

      await tester.pickGlassMenuItem(
        find.glassBarItem(const ValueKey('sort')),
        'Name',
        submenus: ['Order by'],
      );
      expect(
        tester.getTopLeft(find.glassListRow('Invoice')).dy,
        lessThan(tester.getTopLeft(find.glassListRow('Lunch')).dy),
      );
      await tester.pullGlassRefresh(find.byKey(const Key('mails')));
      expect(find.glassListRow('News'), findsOneWidget);
    });

    test('a mail opens from its tab, is shared from a sheet and goes back', (
      tester,
    ) async {
      await pump(tester, const ScreensHome());
      await tester.selectGlassTab('settings');
      expect(find.byType(SettingsPage), findsOneWidget);
      await tester.selectGlassTab('mail');

      await tester.tap(find.glassListRow('Invoice'));
      await tester.settleMotion();
      await tester.tapGlassBarItem(const ValueKey('share'));
      await tester.pickGlassMenuItem(find.text('Ada'), 'Bo');
      await tester.tap(find.text('Send'));
      await tester.settleMotion();
      expect(find.text('Shared with Bo'), findsOneWidget);

      await tester.tapGlassBarItem(const ValueKey('share'));
      await tester.dragGlassSheetAway(find.text('Share with'));
      await tester.tapGlassBarItem(const ValueKey('picture'));
      expect(find.text('A picture'), findsOneWidget);
      await tester.closeGlassFullScreen();
      expect(find.text('A picture'), findsNothing);

      await tester.swipeGlassPageBack();
      expect(find.byType(MailView), findsNothing);
      await tester.tap(find.glassListRow('Invoice'));
      await tester.settleMotion();
      await tester.popGlassPage();
      expect(find.byType(MailView), findsNothing);
    });
  }
}
