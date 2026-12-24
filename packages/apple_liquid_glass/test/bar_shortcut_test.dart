import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _archive = KeyShortcut(LogicalKeyboardKey.keyE, command: true);

Widget _page(
  List<String> log, {
  bool toolbar = false,
  bool enabled = true,
}) {
  final items = [
    GlassBarItem(
      icon: const SizedBox.square(key: Key('archive'), dimension: 20),
      semanticLabel: 'Archive',
      shortcut: _archive,
      visibilityPriority: GlassBarItemPriority.low,
      onPressed: enabled ? () => log.add('archive') : null,
    ),
    GlassBarItem(
      icon: const SizedBox.square(key: Key('flag'), dimension: 20),
      tooltip: 'Flag',
      onPressed: () => log.add('flag'),
    ),
    GlassBarItem(
      icon: const SizedBox.square(key: Key('plain'), dimension: 20),
      semanticLabel: 'Plain',
      onPressed: () {},
    ),
  ];
  return GlassTestApp(
    home: GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: const Text('Mail'),
        trailing: toolbar ? const [] : items,
      ),
      toolbar: toolbar ? GlassToolbar(items: items) : null,
      child: const SizedBox.expand(),
    ),
  );
}

Future<void> _pressArchive(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.settleMotion();
}

final _linux = TargetPlatformVariant.only(TargetPlatform.linux);

void main() {
  for (final toolbar in [false, true]) {
    final bar = toolbar ? 'toolbar' : 'navigation bar';

    testWidgets('a mouse that rests on a button of a $bar shows its hint and '
        'its keys', (tester) async {
      await tester.pumpWidget(_page([], toolbar: toolbar));
      await tester.settleMotion();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(10, 300));
      addTearDown(mouse.removePointer);
      Future<void> rest(String key) async {
        await mouse.moveTo(tester.getCenter(find.byKey(Key(key))));
        await tester.pump();
        await tester.pump(GlassTooltip.waitDuration);
        await tester.pump();
      }

      await rest('archive');
      expect(find.text('Archive'), findsOneWidget);
      expect(find.text('Ctrl+E'), findsOneWidget);
      await rest('flag');
      expect(find.text('Archive'), findsNothing);
      expect(find.text('Flag'), findsOneWidget);
      expect(find.text('Ctrl+E'), findsNothing);
      await rest('plain');
      expect(find.text('Flag'), findsNothing);
      expect(find.text('Plain'), findsNothing, reason: 'it asked for no hint');
    }, variant: _linux);

    testWidgets('the keys of a button of a $bar press it while it is enabled', (
      tester,
    ) async {
      final log = <String>[];
      await tester.pumpWidget(_page(log, toolbar: toolbar));
      await _pressArchive(tester);
      expect(log, ['archive']);
      await tester.pumpWidget(_page(log, toolbar: toolbar, enabled: false));
      await _pressArchive(tester);
      expect(log, ['archive']);
    }, variant: _linux);
  }

  testWidgets('a button with a tooltip alone is named by it', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_page([]));
    await tester.settleMotion();
    expect(find.bySemanticsLabel('Flag'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a new tooltip shows in the bar that stands', (tester) async {
    Widget page(String tooltip) => GlassTestApp(
      home: GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: const Text('Mail'),
          trailing: [
            GlassBarItem(
              icon: const SizedBox.square(dimension: 20),
              tooltip: tooltip,
              onPressed: () {},
            ),
          ],
        ),
        child: const SizedBox.expand(),
      ),
    );
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(page('Flag'));
    await tester.settleMotion();
    await tester.pumpWidget(page('Unflag'));
    await tester.settleMotion();
    expect(find.bySemanticsLabel('Unflag'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a button in the overflow menu keeps its keys', (tester) async {
    tester.view
      ..physicalSize = const Size(150, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final log = <String>[];
    await tester.pumpWidget(_page(log));
    await tester.settleMotion();
    await _pressArchive(tester);
    expect(log, ['archive']);
    await tester.tap(find.bySemanticsLabel('More'));
    await tester.settleMotion();
    expect(find.text('Ctrl+E'), findsOneWidget);
  }, variant: _linux);
}
