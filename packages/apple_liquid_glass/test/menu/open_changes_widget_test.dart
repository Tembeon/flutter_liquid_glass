import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'menu_stage.dart';

final class const _German() extends DefaultGlassLocalizations {
  @override
  String get loadingLabel => 'Lade';
}

class const _Delegate(final bool german)
    extends LocalizationsDelegate<GlassLocalizations> {
  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<GlassLocalizations> load(Locale locale) => SynchronousFuture(
    german ? const _German() : const DefaultGlassLocalizations(),
  );

  @override
  bool shouldReload(_Delegate old) => old.german != german;
}

/// Shows a menu whose anchor, language or control changes with [changed], and
/// opens it at rest.
Future<GlassMenuController> _open(
  WidgetTester tester,
  ValueNotifier<bool> changed, {
  required Widget Function(VoidCallback open) control,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  addTearDown(changed.dispose);
  final controller = GlassMenuController();
  final entries = [
    const GlassMenuItem(title: 'Copy'),
    GlassMenuDeferred(
      () => Future.delayed(const Duration(days: 1), () => const []),
    ),
  ];
  final anchor = Center(
    child: GlassMenuAnchor(
      controller: controller,
      menuChildren: entries,
      builder: (context, controller, _) => control(controller.open),
    ),
  );
  await tester.pumpWidget(
    GlassTestApp(
      builder: (context, child) => ValueListenableBuilder<bool>(
        valueListenable: changed,
        builder: (context, changed, _) => Localizations(
          locale: const Locale('en'),
          delegates: [
            DefaultWidgetsLocalizations.delegate,
            _Delegate(changed),
          ],
          child: child,
        ),
      ),
      home: anchor,
    ),
  );
  controller.open();
  await tester.settleMotion();
  return controller;
}

void main() {
  testWidgets('an open menu speaks the language its app changes to', (
    tester,
  ) async {
    final changed = ValueNotifier(false);
    await _open(
      tester,
      changed,
      control: (open) =>
          GlassButton(onPressed: open, child: const Text('Edit')),
    );
    expect(find.text('Lade'), findsNothing);
    changed.value = true;
    await tester.settleMotion();
    expect(find.text('Lade'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(days: 1));
  });

  testWidgets('an open menu takes the tint and the name its control changes to '
      'in a build of its own', (tester) async {
    const red = Color(0xFFFF0000);
    final changed = ValueNotifier(false);
    final controller = await _open(
      tester,
      changed,
      control: (open) => ValueListenableBuilder(
        valueListenable: changed,
        builder: (context, changed, _) => GlassButton(
          onPressed: open,
          semanticLabel: changed ? 'After' : 'Before',
          style: changed
              ? const GlassButtonStyle(
                  backgroundColor: WidgetStatePropertyAll(red),
                )
              : null,
          child: const Text('Edit'),
        ),
      ),
    );
    expect(find.semantics.byLabel('Before'), findsWidgets);
    changed.value = true;
    await tester.settleMotion();
    expect(menuPanels(tester).single.tint, red);
    expect(find.semantics.byLabel('After'), findsWidgets);
    expect(find.semantics.byLabel('Before'), findsNothing);
    // The menu's glass hands over to the button's in one color.
    controller.close();
    await tester.pumpMotionFrames(8);
    expect(menuPanels(tester).single.tint, red);
    await tester.settleMotion();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(days: 1));
  });

  testWidgets('an open menu draws whole a control that gave its glass up', (
    tester,
  ) async {
    final changed = ValueNotifier(false);
    final controller = await _open(
      tester,
      changed,
      control: (open) => ValueListenableBuilder(
        valueListenable: changed,
        builder: (context, changed, _) => changed
            ? GlassButton.plain(onPressed: open, child: const Text('Edit'))
            : GlassButton(onPressed: open, child: const Text('Edit')),
      ),
    );
    changed.value = true;
    await tester.settleMotion();
    controller.close();
    // The menu's glass goes as the control comes back, rather than turning
    // into glass the control has none of.
    var least = 1.0;
    while (menuPanels(tester).isNotEmpty) {
      least = menuPanels(tester).single.opacity;
      await tester.pump(glassPumpStep);
    }
    expect(least, lessThan(0.1));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(days: 1));
  });
}
