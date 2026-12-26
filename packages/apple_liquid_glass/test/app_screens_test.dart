import 'dart:io';

import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_screens/calendar_screen.dart';
import 'app_screens/chat_screen.dart';
import 'app_screens/checkout_screen.dart';
import 'app_screens/empty_screen.dart';
import 'app_screens/map_screen.dart';
import 'app_screens/onboarding_screen.dart';
import 'app_screens/photos_screen.dart';
import 'app_screens/player_screen.dart';
import 'app_screens/profile_screen.dart';
import 'app_screens/search_screen.dart';
import 'app_screens/settings_screen.dart';
import 'app_screens/sign_in_screen.dart';

/// Twelve screens an app has, written as its author writes them: they hold what
/// a call site looks like, on the main import alone.
const _screens = <String, Widget>{
  'calendar': CalendarScreen(),
  'chat': ChatScreen(),
  'checkout': CheckoutScreen(),
  'empty': EmptyScreen(),
  'map': MapScreen(),
  'onboarding': OnboardingScreen(),
  'photos': PhotosScreen(),
  'player': PlayerScreen(),
  'profile': ProfileScreen(),
  'search': SearchScreen(),
  'settings': SettingsScreen(),
  'sign_in': SignInScreen(),
};

void main() {
  test('a screen of an app needs one import of the package', () {
    for (final name in _screens.keys) {
      final imports = [
        for (final line in File(
          'test/app_screens/${name}_screen.dart',
        ).readAsLinesSync())
          if (line.startsWith("import 'package:apple_liquid_glass")) line,
      ];
      expect(imports, [
        "import 'package:apple_liquid_glass/apple_liquid_glass.dart';",
      ], reason: name);
    }
  });

  for (final MapEntry(key: name, value: screen) in _screens.entries) {
    testWidgets('the $name screen lays out, scrolls and logs no mistake', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final printed = <String>[];
      final print = debugPrint;
      debugPrint = (message, {wrapWidth}) => printed.add('$message');
      addTearDown(() => debugPrint = print);
      await tester.pumpWidget(GlassTestApp(home: screen));
      await tester.settleMotion();
      if (find.byType(ListView).evaluate().isNotEmpty) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -80));
        await tester.settleMotion();
      }
      debugPrint = print;
      expect(printed, isEmpty);
    });
  }
}
