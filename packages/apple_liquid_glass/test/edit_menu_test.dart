import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/foundation/edit_menu.dart';
import 'package:apple_liquid_glass/src/foundation/edit_menu_modal.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Android's toolbar as the package drives it: what it shows, where, and
/// whether it is up.
final class _FakeAndroidMenu() implements SystemEditMenu {
  final List<_FakeSession> shown = [];

  @override
  bool get canShow => true;

  @override
  SystemEditMenuSession? show({
    required Rect rect,
    required Offset anchor,
    required double devicePixelRatio,
    required List<SystemEditMenuItem> items,
    required VoidCallback onClosed,
  }) {
    for (final open in shown) {
      open.close();
    }
    final session = _FakeSession(
      rect,
      anchor,
      devicePixelRatio,
      items,
      onClosed,
    );
    shown.add(session);
    return session;
  }
}

final class _FakeSession(
  var Rect rect,
  var Offset anchor,
  var double devicePixelRatio,
  var List<SystemEditMenuItem> items,
  final VoidCallback onClosed,
) implements SystemEditMenuSession {
  bool closed = false;

  List<String> get labels => [for (final item in items) item.label];

  @override
  void update({
    required Rect rect,
    required Offset anchor,
    required double devicePixelRatio,
    required List<SystemEditMenuItem> items,
  }) {
    this.rect = rect;
    this.anchor = anchor;
    this.devicePixelRatio = devicePixelRatio;
    this.items = items;
  }

  @override
  void close() => closed = true;
}

/// A desktop's modal menu as the package drives it: where it opens, with
/// what, and the index its loop returns.
final class _FakeModalMenu() extends ModalEditMenu {
  final List<({Offset anchor, List<String> titles})> opened = [];
  int cancels = 0;
  int Function(List<String> titles) choose = (_) => -1;

  @override
  bool get canShow => true;

  @override
  int open(Offset anchor, double devicePixelRatio, List<String> titles) {
    opened.add((anchor: anchor, titles: titles));
    return choose(titles);
  }

  @override
  void cancel() => cancels++;
}

List<SystemEditMenuItem> _logged(List<String> log, [VoidCallback? then]) => [
  for (final label in ['Cut', 'Copy', 'Paste'])
    SystemEditMenuItem(
      type: ContextMenuButtonType.custom,
      label: label,
      onPressed: () {
        log.add(label);
        then?.call();
      },
    ),
];

SystemEditMenuSession _showAt(
  ModalEditMenu menu,
  Offset anchor,
  List<SystemEditMenuItem> items,
  List<String> log,
) => menu.show(
  rect: Rect.zero,
  anchor: anchor,
  devicePixelRatio: 2,
  items: items,
  onClosed: () => log.add('closed'),
)!;

_FakeAndroidMenu _fakeAndroidMenu() {
  final menu = _FakeAndroidMenu();
  SystemEditMenu.debugInstance = menu;
  addTearDown(() => SystemEditMenu.debugInstance = null);
  return menu;
}

Widget _app(
  TextEditingController controller, {
  List<String>? defined,
  double top = 0,
  bool readOnly = false,
  FocusNode? focusNode,
  UndoHistoryController? undoController,
  EditableTextContextMenuBuilder? contextMenuBuilder,
}) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(supportsShowingSystemContextMenu: true),
    child: GlassTestScope(child: child!),
  ),
  home: Center(
    child: Padding(
      padding: EdgeInsets.only(top: top),
      child: SizedBox(
        width: 300,
        child: GlassTextField(
          controller: controller,
          readOnly: readOnly,
          focusNode: focusNode,
          undoController: undoController,
          contextMenuBuilder: defined == null
              ? contextMenuBuilder
              : (context, editable) => GlassEditMenu.editableText(
                  editableTextState: editable,
                  buttonItems: [
                    ...editable.contextMenuButtonItems,
                    ContextMenuButtonItem(
                      label: 'Define',
                      onPressed: () => defined.add('Define'),
                    ),
                    const ContextMenuButtonItem(
                      label: 'Off',
                      onPressed: null,
                    ),
                  ],
                ),
        ),
      ),
    ),
  ),
);

Future<void> _doubleTap(WidgetTester tester) async {
  final word =
      tester.getTopLeft(find.byType(EditableText)) + const Offset(15, 11);
  await tester.tapAt(word);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tapAt(word);
  await tester.settleMotion();
}

void main() {
  testWidgets("on iOS a text field's edit menu is the system's own, the "
      "app's items with it and an item without an action left out", (
    tester,
  ) async {
    final shown = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'ContextMenu.showSystemContextMenu') {
          shown.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final controller = TextEditingController(text: 'Hello world');
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller, defined: []));
    await _doubleTap(tester);
    expect(find.byType(GlassEditMenu), findsOneWidget);
    expect(find.byType(SystemContextMenu), findsOneWidget);
    expect(shown, isNotEmpty);
    final items = (shown.last! as Map<Object?, Object?>)['items']! as List;
    final titles = [for (final item in items) (item! as Map)['title']];
    expect(titles, contains('Define'));
    expect(titles, isNot(contains('Off')));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets("on iOS a read-only field's edit menu is UIKit's from the "
      "package's responder, its Copy the system's, and that Copy copies the "
      'selection', (tester) async {
    final menu = _fakeAndroidMenu();
    final copied = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') copied.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final controller = TextEditingController(text: 'Hello world');
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller, readOnly: true));
    await _doubleTap(tester);
    expect(controller.selection.textInside('Hello world'), 'Hello');
    expect(find.byType(SystemContextMenu), findsNothing);
    final session = menu.shown.where((shown) => !shown.closed).single;
    final types = [for (final item in session.items) item.type];
    expect(types, [
      ContextMenuButtonType.copy,
      ContextMenuButtonType.lookUp,
      ContextMenuButtonType.searchWeb,
      ContextMenuButtonType.share,
    ]);
    expect(types, isNot(contains(ContextMenuButtonType.cut)));
    expect(types, isNot(contains(ContextMenuButtonType.paste)));
    session.items
        .singleWhere((item) => item.type == ContextMenuButtonType.copy)
        .onPressed();
    await tester.pump();
    expect(copied, [
      {'text': 'Hello'},
    ]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('where the platform has no menu of its own the package draws '
      'none', (tester) async {
    final controller = TextEditingController(text: 'Hello world');
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    await _doubleTap(tester);
    expect(find.byType(SystemContextMenu), findsNothing);
    expect(find.text('Copy'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets("on Android a text field's edit menu is the system's floating "
      'toolbar over the selection, its items in order', (tester) async {
    final menu = _fakeAndroidMenu();
    final controller = TextEditingController(text: 'Hello world');
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    await _doubleTap(tester);
    expect(find.byType(SystemContextMenu), findsNothing);
    final session = menu.shown.single;
    expect(session.closed, isFalse);
    expect(
      [for (final item in session.items) item.type],
      containsAllInOrder([
        ContextMenuButtonType.cut,
        ContextMenuButtonType.copy,
        ContextMenuButtonType.selectAll,
      ]),
    );
    expect(session.labels, containsAllInOrder(['Cut', 'Copy', 'Select all']));
    final field = tester.getRect(find.byType(EditableText));
    expect(field.inflate(1).contains(session.rect.topLeft), isTrue);
    expect(field.inflate(1).contains(session.rect.bottomRight), isTrue);
    expect(session.rect.width, greaterThan(0));
    expect(
      session.devicePixelRatio,
      tester.view.devicePixelRatio,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets("on Android the app's items come with the system's, an item "
      'without an action left out, and a tap on one runs it', (tester) async {
    final menu = _fakeAndroidMenu();
    final defined = <String>[];
    final controller = TextEditingController(text: 'Hello world');
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller, defined: defined));
    await _doubleTap(tester);
    final session = menu.shown.single;
    expect(session.labels, contains('Define'));
    expect(session.labels, isNot(contains('Off')));
    session.items.singleWhere((item) => item.label == 'Define').onPressed();
    expect(defined, ['Define']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('on Android a new selection under the open toolbar moves it and '
      'gives it the new items in place', (tester) async {
    final menu = _fakeAndroidMenu();
    final controller = TextEditingController(text: 'Hello world');
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    await _doubleTap(tester);
    final session = menu.shown.single;
    final word = session.rect;
    expect(
      [for (final item in session.items) item.type],
      contains(ContextMenuButtonType.selectAll),
    );
    tester
        .state<EditableTextState>(find.byType(EditableText))
        .selectAll(SelectionChangedCause.toolbar);
    await tester.settleMotion();
    expect(menu.shown.single, same(session));
    expect(session.closed, isFalse);
    expect(
      [for (final item in session.items) item.type],
      isNot(contains(ContextMenuButtonType.selectAll)),
    );
    expect(session.rect.width, greaterThan(word.width));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('on Android the toolbar follows a field that moves under it', (
    tester,
  ) async {
    final menu = _fakeAndroidMenu();
    final controller = TextEditingController(text: 'Hello world');
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    await _doubleTap(tester);
    final before = menu.shown.last.rect;
    await tester.pumpWidget(_app(controller, top: 120));
    await tester.settleMotion();
    final open = [
      for (final session in menu.shown)
        if (!session.closed) session,
    ];
    expect(open, hasLength(1));
    expect(open.single.rect.top, moreOrLessEquals(before.top + 60, epsilon: 1));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('the edit menu of a field that turns read-only or obscured under '
      'it offers what the field still can', (tester) async {
    final menu = _fakeAndroidMenu();
    final controller = TextEditingController(text: 'Hello world');
    addTearDown(controller.dispose);
    Widget app({bool readOnly = false, bool obscured = false}) => GlassTestApp(
      home: Center(
        child: GlassTextField(
          controller: controller,
          readOnly: readOnly,
          obscureText: obscured,
        ),
      ),
    );
    await tester.pumpWidget(app());
    await _doubleTap(tester);
    List<String> offered() =>
        menu.shown.singleWhere((shown) => !shown.closed).labels;
    expect(offered(), containsAll(['Cut', 'Copy']));
    await tester.pumpWidget(app(readOnly: true));
    await tester.settleMotion();
    expect(offered(), isNot(contains('Cut')));
    expect(offered(), contains('Copy'));
    await tester.pumpWidget(app(obscured: true));
    await tester.settleMotion();
    expect(offered(), isNot(contains('Copy')));
    await tester.pumpWidget(app());
    await tester.settleMotion();
    expect(offered(), containsAll(['Cut', 'Copy']));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('on iOS the menu over an input of the app without the focus is '
      "UIKit's from the package's own responder", (tester) async {
    final menu = _fakeAndroidMenu();
    final controller = TextEditingController(text: 'Hello world');
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(supportsShowingSystemContextMenu: true),
          child: GlassTestScope(child: child!),
        ),
        home: Center(
          child: EditableText(
            controller: controller,
            focusNode: focus,
            style: const TextStyle(fontSize: 17),
            cursorColor: const Color(0xFF000000),
            backgroundCursorColor: const Color(0xFF000000),
            contextMenuBuilder: (context, editable) =>
                GlassEditMenu.editableText(editableTextState: editable),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final text = tester.state<EditableTextState>(find.byType(EditableText));

    text.toggleToolbar();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(SystemContextMenu), findsNothing);
    expect(menu.shown.single.closed, isFalse);
    text.hideToolbar();
    await tester.pump();
    expect(menu.shown.single.closed, isTrue);

    focus.requestFocus();
    await tester.pump();
    text.showToolbar();
    await tester.pump();
    expect(find.byType(SystemContextMenu), findsOneWidget);
    expect(menu.shown, hasLength(1));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  for (final given in [false, true]) {
    testWidgets('a finger that lifts off a field that lost the focus under it '
        "brings up no edit menu${given ? ' of the app' : ''}", (tester) async {
      final menu = _fakeAndroidMenu();
      final controller = TextEditingController(text: 'some words to begin');
      final focus = FocusNode();
      final undo = UndoHistoryController();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      addTearDown(undo.dispose);
      var built = 0;
      await tester.pumpWidget(
        _app(
          controller,
          focusNode: focus,
          undoController: undo,
          contextMenuBuilder: given
              ? (context, editable) {
                  built++;
                  return GlassEditMenu.editableText(
                    editableTextState: editable,
                  );
                }
              : null,
        ),
      );
      // Flutter's undo keeps what stood for half a second under a caret.
      focus.requestFocus();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      final word =
          tester.getTopLeft(find.byType(EditableText)) + const Offset(60, 11);
      await tester.tapAt(word);
      await tester.pump(const Duration(milliseconds: 50));
      final finger = await tester.startGesture(word);
      await tester.pump(const Duration(milliseconds: 150));
      for (var i = 0; i < 4; i++) {
        await finger.moveBy(const Offset(12, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'typed',
          selection: TextSelection.collapsed(offset: 5),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      focus.unfocus();
      await tester.pump();
      undo.undo();
      await tester.pump();
      expect(controller.text, 'some words to begin');
      expect(focus.hasFocus, isFalse);

      built = 0;
      menu.shown.clear();
      await finger.up();
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
      expect(built, 0);
      expect(menu.shown, isEmpty);
      expect(find.byType(SystemContextMenu), findsNothing);
      expect(find.byType(GlassEditMenu), findsNothing);
    }, variant: const TargetPlatformVariant({.iOS, .android}));
  }

  for (final (name, open) in <(String, Future<void> Function(WidgetTester))>[
    ('a double tap', _doubleTap),
    (
      'a hold',
      (tester) async {
        await tester.longPress(find.byType(EditableText));
        for (var i = 0; i < 40; i++) {
          await tester.pump(glassPumpStep);
        }
      },
    ),
  ]) {
    testWidgets('the edit menu $name opened goes while the page under it '
        'scrolls, and is back over its text at the end', (tester) async {
      final menu = _fakeAndroidMenu();
      final controller = TextEditingController(text: 'Hello world');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassPageScaffold(
            child: GlassContentScroll(
              child: ListView(
                children: [
                  const SizedBox(height: 300),
                  GlassTextField(controller: controller),
                  const SizedBox(height: 1500),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      await open(tester);
      final first = menu.shown.single;
      expect(first.closed, isFalse);
      final finger = await tester.startGesture(const Offset(400, 500));
      for (var i = 0; i < 5; i++) {
        await finger.moveBy(const Offset(0, -20));
        await tester.pump(glassPumpStep);
      }
      expect(first.closed, isTrue);
      expect(menu.shown, hasLength(1));
      await finger.up();
      await tester.pumpAndSettle();
      final field = tester.getRect(find.byType(EditableText));
      expect(field.top, lessThan(first.rect.top - 50));
      expect(menu.shown.last.closed, isFalse);
      expect(menu.shown.last.rect.top, moreOrLessEquals(field.top, epsilon: 1));
    }, variant: const TargetPlatformVariant({.android, .iOS}));
  }

  testWidgets('the edit menu goes after a field that is moved and not built, '
      'once it rests', (tester) async {
    final menu = _fakeAndroidMenu();
    final controller = TextEditingController(text: 'Hello world');
    addTearDown(controller.dispose);
    final place = ValueNotifier(Offset.zero);
    addTearDown(place.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: place,
          builder: (context, offset, child) =>
              Transform.translate(offset: offset, child: child),
          child: Center(child: GlassTextField(controller: controller)),
        ),
      ),
    );
    await _doubleTap(tester);
    final session = menu.shown.single;
    final from = session.rect;
    for (var i = 1; i <= 5; i++) {
      place.value = Offset(0, -20.0 * i);
      await tester.pump(glassPumpStep);
      expect(session.rect, from);
    }
    await tester.pumpAndSettle();
    expect(session.closed, isFalse);
    expect(session.rect.top, moreOrLessEquals(from.top - 100));
    expect(menu.shown, hasLength(1));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('the edit menu of a field that a list scrolls out of view at '
      'once goes, and the keys go on selecting', (tester) async {
    final menu = _fakeAndroidMenu();
    final controller = TextEditingController(text: 'Hello world');
    addTearDown(controller.dispose);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ListView(
          controller: scroll,
          children: [
            GlassTextField(controller: controller),
            const SizedBox(height: 4000),
          ],
        ),
      ),
    );
    await _doubleTap(tester);
    expect(menu.shown.single.closed, isFalse);
    scroll.jumpTo(3000);
    await tester.pumpAndSettle();
    expect(menu.shown.single.closed, isTrue);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(menu.shown, hasLength(1));
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('on Android the toolbar goes when the selection does, and '
      "Flutter's menu goes when the system closes the toolbar", (
    tester,
  ) async {
    final menu = _fakeAndroidMenu();
    final controller = TextEditingController(text: 'Hello world');
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    await _doubleTap(tester);
    final first = menu.shown.single;
    final state = tester.state<EditableTextState>(find.byType(EditableText));
    state.hideToolbar();
    await tester.settleMotion();
    expect(first.closed, isTrue);

    state.showToolbar();
    await tester.settleMotion();
    final second = menu.shown.last;
    expect(second, isNot(same(first)));
    second.onClosed();
    await tester.settleMotion();
    expect(second.closed, isTrue);
    expect(menu.shown, hasLength(2));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  group('a desktop context menu', () {
    testWidgets('opens from a timer of its own, not inside the show that '
        'asks for it, where the last update put it', (tester) async {
      final menu = _FakeModalMenu();
      final log = <String>[];
      final session = _showAt(menu, const Offset(10, 20), _logged(log), log);
      expect(menu.opened, isEmpty);
      session.update(
        rect: Rect.zero,
        anchor: const Offset(30, 40),
        devicePixelRatio: 2,
        items: _logged(log).sublist(0, 2),
      );
      await tester.pump(Duration.zero);
      expect(menu.opened.single.anchor, const Offset(30, 40));
      expect(menu.opened.single.titles, ['Cut', 'Copy']);
      expect(log, ['closed']);
    });

    testWidgets('runs the item chosen, then tells the field it closed', (
      tester,
    ) async {
      final menu = _FakeModalMenu()
        ..choose = (titles) => titles.indexOf('Copy');
      final log = <String>[];
      _showAt(menu, Offset.zero, _logged(log), log);
      await tester.pump(Duration.zero);
      expect(log, ['Copy', 'closed']);
    });

    testWidgets('an item that throws still tells the field the menu closed, '
        'and its error goes to the zone', (tester) async {
      final menu = _FakeModalMenu()..choose = (titles) => 0;
      final log = <String>[];
      final errors = <Object>[];
      runZonedGuarded(
        () => _showAt(
          menu,
          Offset.zero,
          _logged(log, () => throw StateError('the app')),
          log,
        ),
        (error, _) => errors.add(error),
      );
      await tester.pump(Duration.zero);
      expect(log, ['Cut', 'closed']);
      expect(errors.single, isStateError);
    });

    testWidgets('an item that closes the menu itself, as the field hides its '
        'menu after a copy, is not told the menu closed', (tester) async {
      final menu = _FakeModalMenu()
        ..choose = (titles) => titles.indexOf('Copy');
      final log = <String>[];
      late final SystemEditMenuSession session;
      session = _showAt(
        menu,
        Offset.zero,
        _logged(log, () => session.close()),
        log,
      );
      await tester.pump(Duration.zero);
      expect(log, ['Copy']);
      expect(menu.cancels, 0);
    });

    testWidgets('closed before its timer, never opens and tells nothing', (
      tester,
    ) async {
      final menu = _FakeModalMenu();
      final log = <String>[];
      _showAt(menu, Offset.zero, _logged(log), log).close();
      await tester.pump(Duration.zero);
      expect(menu.opened, isEmpty);
      expect(log, isEmpty);
    });

    testWidgets('closed from a frame inside its loop, ends the loop and runs '
        'nothing after it', (tester) async {
      final menu = _FakeModalMenu();
      final log = <String>[];
      late final SystemEditMenuSession session;
      menu.choose = (titles) {
        session.update(
          rect: Rect.zero,
          anchor: const Offset(50, 50),
          devicePixelRatio: 2,
          items: const [],
        );
        session.close();
        return titles.indexOf('Copy');
      };
      session = _showAt(menu, Offset.zero, _logged(log), log);
      await tester.pump(Duration.zero);
      expect(menu.cancels, 1);
      expect(log, isEmpty);
    });

    testWidgets('a second menu closes the first before it opens', (
      tester,
    ) async {
      final menu = _FakeModalMenu();
      final log = <String>[];
      _showAt(menu, const Offset(1, 1), _logged(log), log);
      _showAt(menu, const Offset(2, 2), _logged(log), log);
      await tester.pump(Duration.zero);
      expect(
        [for (final open in menu.opened) open.anchor],
        [
          const Offset(2, 2),
        ],
      );
      expect(log, ['closed']);
    });
  });

  testWidgets("on macOS a secondary click on a text field opens the system's "
      'context menu at the click, and its Copy copies the word clicked', (
    tester,
  ) async {
    final menu = _FakeModalMenu()..choose = (titles) => titles.indexOf('Copy');
    SystemEditMenu.debugInstance = menu;
    addTearDown(() => SystemEditMenu.debugInstance = null);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        if (call.method == 'Clipboard.hasStrings') {
          return <String, Object?>{'value': true};
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final controller = TextEditingController(text: 'Hello world');
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    final word =
        tester.getTopLeft(find.byType(EditableText)) + const Offset(15, 11);
    await tester.tapAt(
      word,
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(Duration.zero);
    await tester.pump(Duration.zero);
    expect(menu.opened.single.anchor, word);
    expect(
      menu.opened.single.titles,
      containsAllInOrder(<String>['Cut', 'Copy', 'Paste']),
    );
    expect(copied, 'Hello');
    final editable = tester.state<EditableTextState>(find.byType(EditableText));
    expect(editable.selectionOverlay?.toolbarIsVisible ?? false, isFalse);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets("a desktop's menu offers Paste for what was copied after the "
      'field asked the clipboard', (tester) async {
    final menu = _FakeModalMenu()..choose = (_) => -1;
    SystemEditMenu.debugInstance = menu;
    addTearDown(() => SystemEditMenu.debugInstance = null);
    var copied = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method != 'Clipboard.hasStrings') return null;
        final answer = {'value': copied};
        // As a real clipboard's, the answer comes after the menu has opened.
        await Future<void>.delayed(const Duration(milliseconds: 5));
        return answer;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final controller = TextEditingController(text: 'Hello world');
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    final word =
        tester.getTopLeft(find.byType(EditableText)) + const Offset(15, 11);
    await tester.tapAt(word, kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(seconds: 1));
    copied = true;
    await tester.tapAt(
      word,
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(Duration.zero);
    await tester.pump(Duration.zero);
    expect(menu.opened.single.titles, contains('Paste'));
    await tester.pump(const Duration(seconds: 1));
  }, variant: TargetPlatformVariant.desktop());

  group('where a secondary click toggles the menu', () {
    const desktops = TargetPlatformVariant({
      TargetPlatform.linux,
      TargetPlatform.windows,
    });

    Future<void> click(WidgetTester tester) async {
      await tester.tapAt(
        tester.getTopLeft(find.byType(EditableText)) + const Offset(15, 11),
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(kDoubleTapTimeout);
      await tester.pump();
    }

    testWidgets('a click opens it again once the system closed it', (
      tester,
    ) async {
      final menu = _fakeAndroidMenu();
      final controller = TextEditingController(text: 'Hello world');
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(controller));
      await click(tester);
      menu.shown.single.onClosed();
      await tester.pump();
      expect(menu.shown.single.closed, isTrue);
      await click(tester);
      expect(menu.shown, hasLength(2));
      expect(menu.shown.last.closed, isFalse);
    }, variant: desktops);

    testWidgets('it cuts and copies only a selection', (tester) async {
      final menu = _fakeAndroidMenu();
      final controller = TextEditingController(text: 'Hello world');
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(controller));
      await click(tester);
      expect(controller.selection.isCollapsed, isTrue);
      expect(menu.shown.single.labels, isNot(contains('Cut')));
      expect(menu.shown.single.labels, isNot(contains('Copy')));
      menu.shown.single.onClosed();
      await tester.pump();
      controller.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 5,
      );
      await tester.pump();
      await click(tester);
      expect(menu.shown.last.labels, containsAllInOrder(['Cut', 'Copy']));
    }, variant: desktops);

    testWidgets('with nothing to do it does not open', (tester) async {
      final menu = _fakeAndroidMenu();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => call.method == 'Clipboard.hasStrings'
            ? <String, Object?>{'value': false}
            : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(controller));
      await click(tester);
      expect(menu.shown.where((session) => !session.closed), isEmpty);
    }, variant: desktops);
  });
}
