import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/widgets.dart' show ScopeCommands;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _archive = KeyShortcut(LogicalKeyboardKey.keyE, command: true);
const _delete = KeyShortcut(LogicalKeyboardKey.delete);

bool get _apple => switch (defaultTargetPlatform) {
  TargetPlatform.iOS || TargetPlatform.macOS => true,
  _ => false,
};

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  final command = _apple
      ? LogicalKeyboardKey.metaLeft
      : LogicalKeyboardKey.controlLeft;
  await tester.sendKeyDownEvent(command);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(command);
  await tester.settleMotion();
}

List<GlassMenuEntry> _menu(List<String> log, {bool enabled = true}) => [
  GlassMenuItem(
    title: 'Archive',
    shortcut: _archive,
    enabled: enabled,
    onPressed: () => log.add('archive'),
  ),
  GlassSubmenu(
    title: 'More',
    children: [
      GlassMenuItem(
        title: 'Delete',
        shortcut: _delete,
        onPressed: () => log.add('delete'),
      ),
    ],
  ),
];

void main() {
  test('a shortcut is written as its platform writes it', () {
    const keys = [
      _archive,
      _delete,
      KeyShortcut(.keyK, command: true, shift: true, alt: true),
      KeyShortcut(.f5),
    ];
    String written(TargetPlatform platform) {
      debugDefaultTargetPlatformOverride = platform;
      final labels = keys.map((key) => key.label).join(' ');
      debugDefaultTargetPlatformOverride = null;
      return labels;
    }

    expect(written(TargetPlatform.macOS), '⌘E ⌦ ⌥⇧⌘K F5');
    expect(written(TargetPlatform.iOS), '⌘E ⌦ ⌥⇧⌘K F5');
    for (final platform in [TargetPlatform.windows, TargetPlatform.linux]) {
      expect(written(platform), 'Ctrl+E Del Ctrl+Alt+Shift+K F5');
    }
  });

  testWidgets('a row shows its keys on a desktop, and its title keeps clear of '
      'them', (tester) async {
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassMenuAnchor(
            menuChildren: [
              GlassMenuItem(
                title: 'Move to the archive of this year',
                shortcut: _archive,
                onPressed: () {},
              ),
            ],
            builder: (context, controller, _) => GlassButton(
              onPressed: controller.open,
              child: const Text('Mail'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mail'));
    await tester.settleMotion();
    final keys = find.text(_archive.label);
    if (defaultTargetPlatform case .iOS || .android || .fuchsia) {
      expect(keys, findsNothing);
      return;
    }
    final title = tester.getRect(find.textContaining('Move to'));
    expect(tester.getRect(keys).left, greaterThan(title.right));
    expect(title.height, greaterThan(30), reason: 'the title wraps for them');
  }, variant: TargetPlatformVariant.all());

  testWidgets('the keys of a button run its rows, with the menu closed and '
      'open, and not a disabled one', (tester) async {
    final log = <String>[];
    Widget app({bool enabled = true}) => GlassTestApp(
      home: Center(
        child: GlassMenuAnchor(
          menuChildren: _menu(log, enabled: enabled),
          builder: (context, controller, _) => GlassButton(
            onPressed: controller.open,
            child: const Text('Mail'),
          ),
        ),
      ),
    );
    await tester.pumpWidget(app());
    await _press(tester, LogicalKeyboardKey.keyE);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    expect(log, ['archive', 'delete']);

    log.clear();
    await tester.tap(find.text('Mail'));
    await tester.settleMotion();
    expect(find.text('Archive'), findsOneWidget);
    await _press(tester, LogicalKeyboardKey.keyE);
    expect(log, ['archive']);
    expect(find.text('Archive'), findsNothing, reason: 'as chosen by a click');

    log.clear();
    await tester.pumpWidget(app(enabled: false));
    await _press(tester, LogicalKeyboardKey.keyE);
    expect(log, isEmpty);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets("the keys of a bar button's menu work in its page", (
    tester,
  ) async {
    final log = <String>[];
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Mail'),
            trailing: [
              GlassBarItem(label: const Text('More'), menuChildren: _menu(log)),
            ],
          ),
          child: Center(
            child: GlassButton(
              autofocus: true,
              onPressed: () {},
              child: const Text('Reply'),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    await _press(tester, LogicalKeyboardKey.keyE);
    expect(log, ['archive']);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets("the keys of a list's menu act on the selected rows while the "
      'list has the focus', (tester) async {
    final selection = GlassListSelectionController<String>();
    addTearDown(selection.dispose);
    final log = <String>[];
    const ids = ['Fern', 'Fig', 'Jade'];
    await tester.pumpWidget(
      GlassTestApp(
        home: Column(
          children: [
            const SizedBox(width: 200, child: GlassTextField()),
            Expanded(
              child: GlassListContextMenu<String>(
                menuBuilder: (context, chosen) => [
                  GlassMenuItem(
                    title: 'Archive',
                    shortcut: _archive,
                    onPressed: () => log.add('archive ${chosen.join(',')}'),
                  ),
                ],
                child: GlassListSelection<String>(
                  controller: selection,
                  ids: ids,
                  child: ListView(
                    children: [
                      for (final id in ids)
                        GlassListRow(id: id, title: Text(id)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Fern'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    await _press(tester, LogicalKeyboardKey.keyE);
    expect(log, ['archive Fern,Fig']);

    await tester.tap(find.byType(GlassTextField));
    await tester.settleMotion();
    await _press(tester, LogicalKeyboardKey.keyE);
    expect(log, hasLength(1), reason: 'the focus is not in the list');
  }, variant: TargetPlatformVariant.desktop());

  testWidgets("a key a list's menu shows does what the menu says, though the "
      'list has a use for it', (tester) async {
    final selection = GlassListSelectionController<String>({'Fig'});
    addTearDown(selection.dispose);
    final log = <String>[];
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassListContextMenu<String>(
          menuBuilder: (context, chosen) => [
            for (final (title, key) in const [
              ('Open', KeyShortcut(LogicalKeyboardKey.enter)),
              ('Look', KeyShortcut(LogicalKeyboardKey.space)),
            ])
              GlassMenuItem(
                title: title,
                shortcut: key,
                onPressed: () => log.add('$title ${chosen.join(',')}'),
              ),
          ],
          child: GlassListSelection<String>(
            controller: selection,
            ids: const ['Fern', 'Fig'],
            autofocus: true,
            child: ListView(
              children: const [
                GlassListRow(id: 'Fern', title: Text('Fern')),
                GlassListRow(id: 'Fig', title: Text('Fig')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(log, ['Open Fig', 'Look Fig']);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('Enter and Space choose the lit row of an open menu, and are the '
      'keys of an item while none is', (tester) async {
    final log = <String>[];
    final menu = GlassMenuController();
    await tester.pumpWidget(
      GlassTestApp(
        home: ScopeCommands(
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.space): _PageIntent(),
          },
          actions: {
            _PageIntent: CallbackAction<_PageIntent>(
              onInvoke: (_) => log.add('page'),
            ),
          },
          child: Center(
            child: GlassMenuAnchor(
              controller: menu,
              menuChildren: [
                GlassMenuItem(title: 'Keep', onPressed: () => log.add('keep')),
                GlassMenuItem(
                  title: 'Delete',
                  shortcut: const KeyShortcut(LogicalKeyboardKey.enter),
                  onPressed: () => log.add('delete'),
                ),
              ],
              builder: (context, controller, child) => GlassButton(
                onPressed: controller.open,
                child: const Text('More'),
              ),
            ),
          ),
        ),
      ),
    );
    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
      menu.open();
      await tester.settleMotion();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.settleMotion();
      await tester.sendKeyEvent(key);
      await tester.settleMotion();
      expect(menu.isOpen, isFalse);
    }
    expect(log, ['keep', 'keep']);

    // Opened by a mouse the menu lights none.
    await tester.tapAt(const Offset(5, 5), kind: PointerDeviceKind.mouse);
    menu.open();
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.settleMotion();
    expect(log.last, 'delete');
  }, variant: TargetPlatformVariant.desktop());
}

class const _PageIntent() extends Intent;
