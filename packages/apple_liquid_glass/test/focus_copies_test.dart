// What a page, a sheet or a menu draws of the control it came from is a
// picture: the keyboard never stops at it.

import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.settleMotion();
}

/// The names of the stops Tab goes through in the focused scope, from the one
/// that has the focus.
Future<List<String>> _stops(WidgetTester tester) async {
  final seen = <FocusNode>{};
  final names = <String>[];
  while (seen.add(FocusManager.instance.primaryFocus!)) {
    final context = FocusManager.instance.primaryFocus!.context;
    names.add(
      tester
          .getSemantics(find.byElementPredicate((e) => identical(e, context)))
          .getSemanticsData()
          .label,
    );
    await _press(tester, LogicalKeyboardKey.tab);
  }
  return names;
}

void main() {
  for (final sheet in [false, true]) {
    testWidgets(
      'a ${sheet ? 'sheet' : 'page'} that zooms out of a button starts at its '
      'own first control',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final source = MotionSource();
        final own = Center(
          child: GlassButton(onPressed: () {}, child: const Text('Own')),
        );
        await tester.pumpWidget(
          GlassTestApp(
            home: Builder(
              builder: (context) => Center(
                child: GlassZoomSource(
                  source: source,
                  child: GlassButton(
                    onPressed: () => unawaited(
                      sheet
                          ? showGlassSheet<void>(
                              context: context,
                              source: source,
                              builder: (_) => own,
                            )
                          : Navigator.of(context).push(
                              GlassPageRoute<void>(
                                source: source,
                                builder: (_) => own,
                              ),
                            ),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.settleMotion();
        await _press(tester, LogicalKeyboardKey.tab);
        await _press(tester, LogicalKeyboardKey.enter);
        expect(await _stops(tester), ['Own']);
        await _press(tester, LogicalKeyboardKey.escape);
        expect(await _stops(tester), ['Open']);
        semantics.dispose();
      },
    );
  }

  for (final built in [false, true]) {
    testWidgets(
      'a context menu over ${built ? 'a preview of its own' : 'a button'} '
      'keeps the focus in its rows',
      (tester) async {
        final semantics = tester.ensureSemantics();
        var pressed = 0;
        var copied = 0;
        final button = GlassButton(
          onPressed: () => pressed++,
          child: const Text('Photo'),
        );
        await tester.pumpWidget(
          GlassTestApp(
            home: Center(
              child: GlassContextMenu(
                menuChildren: [
                  GlassMenuItem(title: 'Copy', onPressed: () => copied++),
                  GlassMenuItem(title: 'Share', onPressed: () {}),
                ],
                previewBuilder: built ? (_) => button : null,
                child: button,
              ),
            ),
          ),
        );
        await tester.settleMotion();
        await _press(tester, LogicalKeyboardKey.tab);
        await _press(tester, LogicalKeyboardKey.contextMenu);
        expect(await _stops(tester), ['Copy']);
        await _press(tester, LogicalKeyboardKey.enter);
        expect(copied, 1);
        expect(await _stops(tester), ['Photo']);
        expect(pressed, 0);
        semantics.dispose();
      },
    );
  }
}
