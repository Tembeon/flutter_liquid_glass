import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/foundation/edit_menu.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);

/// Android's toolbar as the package drives it: what it shows, where, and
/// whether it is up.
final class _FakeAndroidMenu() implements SystemEditMenu {
  final List<_FakeSession> shown = [];

  @override
  bool get canShow => true;

  @override
  SystemEditMenuSession? show({
    required Rect rect,
    required double devicePixelRatio,
    required List<SystemEditMenuItem> items,
    required VoidCallback onClosed,
  }) {
    for (final open in shown) {
      open.close();
    }
    final session = _FakeSession(rect, devicePixelRatio, items, onClosed);
    shown.add(session);
    return session;
  }
}

final class _FakeSession(
  var Rect rect,
  var double devicePixelRatio,
  var List<SystemEditMenuItem> items,
  final VoidCallback onClosed,
) implements SystemEditMenuSession {
  bool closed = false;

  List<String> get labels => [for (final item in items) item.label];

  @override
  void update({
    required Rect rect,
    required double devicePixelRatio,
    required List<SystemEditMenuItem> items,
  }) {
    this.rect = rect;
    this.devicePixelRatio = devicePixelRatio;
    this.items = items;
  }

  @override
  void close() => closed = true;
}

_FakeAndroidMenu _fakeAndroidMenu() {
  final menu = _FakeAndroidMenu();
  SystemEditMenu.debugInstance = menu;
  addTearDown(() => SystemEditMenu.debugInstance = null);
  return menu;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(_frame);
  }
}

Widget _app(
  TextEditingController controller, {
  List<String>? defined,
  double top = 0,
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
          contextMenuBuilder: defined == null
              ? null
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
  await _settle(tester);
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
    await _settle(tester);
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
    await _settle(tester);
    final open = [
      for (final session in menu.shown)
        if (!session.closed) session,
    ];
    expect(open, hasLength(1));
    expect(open.single.rect.top, moreOrLessEquals(before.top + 60, epsilon: 1));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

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
    await _settle(tester);
    expect(first.closed, isTrue);

    state.showToolbar();
    await _settle(tester);
    final second = menu.shown.last;
    expect(second, isNot(same(first)));
    second.onClosed();
    await _settle(tester);
    expect(second.closed, isTrue);
    expect(menu.shown, hasLength(2));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
