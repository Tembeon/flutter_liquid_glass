// The edit menu a GlassTextField asks for, on a device's own engine: UIKit's
// through SystemContextMenu on iOS, Android's floating text toolbar through
// jni, and none where the package shows no menu.
//
// flutter test integration_test/edit_menu_device_test.dart -d <device>
//   --enable-impeller --enable-flutter-gpu --dart-define=GLASS_MENU=tap
//
// With GLASS_MENU the test prints GLASS_MENU_UP once the menu is up, for the
// run's script to read the menu's items off a screenshot of the device
// (Android's floating toolbar is a popup window uiautomator does not see).
// GLASS_MENU=look holds the menu up five seconds for it; GLASS_MENU=tap waits
// for the script to tap the menu's Copy, and the copied word then proves the
// platform's item ran the field's action. The word is selected as
// a person selects it, by a double tap, which shows the toolbar.
import 'dart:io' show Platform;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const _script = String.fromEnvironment('GLASS_MENU');

const _text = 'Liquid glass';

const _word = 'Liquid';

bool get _onDevice => !Platform.environment.containsKey('FLUTTER_TEST');

bool get _hasMenu => Platform.isIOS || Platform.isAndroid;

Future<EditableTextState> _selectWord(WidgetTester tester) async {
  final controller = TextEditingController(text: _text);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, page) => GlassScope(child: page!),
      home: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 120, 16, 0),
          child: GlassTextField(controller: controller),
        ),
      ),
    ),
  );
  await tester.tap(find.byType(EditableText));
  await tester.pump(const Duration(seconds: 1));
  final editable = tester.state<EditableTextState>(find.byType(EditableText));
  final word = editable.renderEditable.localToGlobal(
    editable.renderEditable
        .getLocalRectForCaret(const TextPosition(offset: 2))
        .center,
  );
  await tester.tapAt(word);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tapAt(word);
  await tester.pump(const Duration(milliseconds: 500));
  expect(controller.selection.textInside(_text), _word);
  return editable;
}

Future<void> _pumpUntil(
  WidgetTester tester,
  Future<bool> Function() done, {
  required Duration within,
  required String what,
}) async {
  final clock = Stopwatch()..start();
  while (!await done()) {
    if (clock.elapsed > within) fail('$what not within $within');
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    "a selection's toolbar shows the platform's own menu",
    (tester) async {
      final editable = await _selectWord(tester);
      expect(GlassEditMenu.isShownFor(editable), isTrue);
      expect(find.byType(GlassEditMenu), findsOneWidget);
      expect(
        find.byType(SystemContextMenu),
        Platform.isIOS ? findsOneWidget : findsNothing,
      );

      if (_script == 'look') {
        debugPrint('GLASS_MENU_UP');
        await tester.pump(const Duration(seconds: 5));
        expect(find.byType(GlassEditMenu), findsOneWidget);
      }
      if (_script == 'tap') {
        await Clipboard.setData(const ClipboardData(text: '-'));
        debugPrint('GLASS_MENU_UP');
        await _pumpUntil(
          tester,
          () async => (await Clipboard.getData('text/plain'))?.text == _word,
          within: const Duration(minutes: 2),
          what: "the menu's Copy",
        );
      }
      editable.hideToolbar();
      await tester.pump(const Duration(milliseconds: 300));
    },
    skip: !(_onDevice && _hasMenu),
  );

  testWidgets(
    'where the package shows no menu, a selection asks for none',
    (tester) async {
      final editable = await _selectWord(tester);
      expect(GlassEditMenu.isShownFor(editable), isFalse);
    },
    skip: !_onDevice || _hasMenu,
  );
}
