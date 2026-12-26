import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/foundation/edit_menu.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _fields = <String, Widget Function(TextEditingController controller)>{
  'text field': (controller) => GlassTextField(controller: controller),
  'text view': (controller) => SizedBox(
    height: 200,
    child: GlassTextView(controller: controller),
  ),
  'search field': (controller) => GlassSearchField(controller: controller),
};

Widget _app(Widget field) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(supportsShowingSystemContextMenu: true),
    child: GlassTestScope(child: child!),
  ),
  home: Center(child: SizedBox(width: 380, child: field)),
);

const _long = 'several words that stand in the field';

/// Selects the word at [offset] by a double tap, which raises the handles and
/// the edit menu.
Future<void> _selectWord(WidgetTester tester, int offset) async {
  final render = tester
      .state<EditableTextState>(find.byType(EditableText))
      .renderEditable;
  final at = render.localToGlobal(
    render.getLocalRectForCaret(TextPosition(offset: offset)).center,
  );
  await tester.tapAt(at);
  await tester.pump(const Duration(milliseconds: 60));
  await tester.tapAt(at);
  await tester.pumpAndSettle();
}

void main() {
  for (final MapEntry(key: name, value: field) in _fields.entries) {
    for (final next in ['', 'ab', 'other words of about that very length.']) {
      testWidgets('a $name whose text the app replaces by "$next" under the '
          'open edit menu, or as a handle is dragged', (tester) async {
        final controller = TextEditingController(text: _long);
        addTearDown(controller.dispose);
        await tester.pumpWidget(_app(field(controller)));
        await tester.pumpAndSettle();
        final menu = defaultTargetPlatform == TargetPlatform.iOS
            ? find.byType(SystemContextMenu)
            : find.byType(GlassEditMenu);
        final render = tester
            .state<EditableTextState>(find.byType(EditableText))
            .renderEditable;

        await _selectWord(tester, 10);
        const word = TextSelection(baseOffset: 8, extentOffset: 13);
        expect(controller.selection, word);
        expect(menu, findsWidgets);
        controller.text = next;
        await tester.pump();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(menu, findsNothing);

        for (final framed in [false, true]) {
          controller.text = _long;
          await tester.pumpAndSettle(const Duration(seconds: 1));
          await _selectWord(tester, 10);
          final end = render.getEndpointsForSelection(word).last.point;
          final drag = await tester.startGesture(
            render.localToGlobal(end) + const Offset(0, 6),
          );
          for (var i = 0; i < 3; i++) {
            await drag.moveBy(const Offset(20, 0));
            await tester.pump();
          }
          expect(controller.selection.end, greaterThan(word.end));
          controller.text = next;
          if (framed) await tester.pump();
          for (final by in [-10.0, 12.0]) {
            await drag.moveBy(Offset(by, 0));
            await tester.pump();
          }
          await drag.up();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'framed $framed');
          expect(controller.text, next);
        }
      }, variant: const TargetPlatformVariant({.iOS, .android}));
    }
  }

  for (final MapEntry(key: name, value: field) in _fields.entries) {
    testWidgets('keys typed into a $name leave the overlay as it is', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(field(controller)));
      await tester.showKeyboard(find.byType(EditableText));
      await tester.pumpAndSettle();
      final overlays = <Widget>[];
      debugOnRebuildDirtyWidget = (element, _) {
        if (element.widget is Overlay) overlays.add(element.widget);
      };
      addTearDown(() => debugOnRebuildDirtyWidget = null);
      // The first key puts Flutter's handles there, which do not show.
      tester.testTextInput.enterText('w');
      await tester.pump();
      overlays.clear();
      for (var i = 2; i <= 8; i++) {
        tester.testTextInput.enterText('watering'.substring(0, i));
        await tester.pump();
      }
      debugOnRebuildDirtyWidget = null;
      expect(controller.text, 'watering');
      expect(overlays, isEmpty);
    }, variant: const TargetPlatformVariant({.iOS, .android, .linux}));
  }

  testWidgets("a menu built in another's place takes UIKit's from it", (
    tester,
  ) async {
    final controller = TextEditingController(text: _long);
    addTearDown(controller.dispose);
    Widget app(int menu) => _app(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlassTextField(controller: controller),
          if (menu > 0)
            Builder(
              key: ValueKey(menu),
              builder: (context) => PlatformEditMenu.editableText(
                editableTextState: tester.state(find.byType(EditableText)),
              ),
            ),
        ],
      ),
    );
    await tester.pumpWidget(app(0));
    await tester.pumpAndSettle();
    await tester.showKeyboard(find.byType(EditableText));
    controller.selection = const TextSelection(
      baseOffset: 8,
      extentOffset: 13,
    );
    await tester.pumpAndSettle();
    for (final menu in [1, 2, 3]) {
      controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: 6 * menu,
      );
      await tester.pumpWidget(app(menu));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(SystemContextMenu), findsOneWidget);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a long press goes on as a read-only field takes input, or one '
      'that takes it turns read-only', (tester) async {
    final controller = TextEditingController(text: _long);
    addTearDown(controller.dispose);
    for (final readOnly in [true, false]) {
      Widget app({required bool readOnly}) =>
          _app(GlassTextField(controller: controller, readOnly: readOnly));
      await tester.pumpWidget(app(readOnly: readOnly));
      await tester.pumpAndSettle();
      final press = await tester.startGesture(
        tester.getTopLeft(find.byType(EditableText)) + const Offset(60, 8),
      );
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpWidget(app(readOnly: !readOnly));
      for (var i = 0; i < 4; i++) {
        await press.moveBy(const Offset(12, 0));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'readOnly $readOnly');
      }
      await press.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'readOnly $readOnly');
    }
  }, variant: const TargetPlatformVariant({.iOS, .android, .macOS}));

  testWidgets('a controller put in place of one whose handle is dragged', (
    tester,
  ) async {
    final controllers = [
      for (final text in [_long, 'other']) TextEditingController(text: text),
    ];
    for (final controller in controllers) {
      addTearDown(controller.dispose);
    }
    await tester.pumpWidget(_app(GlassTextField(controller: controllers[0])));
    await tester.pumpAndSettle();
    await _selectWord(tester, 10);
    final render = tester
        .state<EditableTextState>(find.byType(EditableText))
        .renderEditable;
    final end = render
        .getEndpointsForSelection(controllers[0].selection)
        .last
        .point;
    final drag = await tester.startGesture(
      render.localToGlobal(end) + const Offset(0, 6),
    );
    for (var i = 0; i < 3; i++) {
      await drag.moveBy(const Offset(20, 0));
      await tester.pump();
    }
    expect(controllers[0].selection.end, greaterThan(13));
    await tester.pumpWidget(_app(GlassTextField(controller: controllers[1])));
    for (var i = 0; i < 3; i++) {
      await drag.moveBy(const Offset(-20, 0));
      await tester.pump();
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(controllers[1].text, 'other');
  }, variant: const TargetPlatformVariant({.iOS, .android}));

  for (final first in ['start', 'end']) {
    testWidgets('either handle drags on after the app replaced the text under '
        "the $first one's drag", (tester) async {
      final controller = TextEditingController(text: _long);
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(GlassTextField(controller: controller)));
      await tester.pumpAndSettle();
      final render = tester
          .state<EditableTextState>(find.byType(EditableText))
          .renderEditable;
      const word = TextSelection(baseOffset: 8, extentOffset: 13);
      Future<TestGesture> grab(String handle) async {
        controller.text = _long;
        await tester.pumpAndSettle(const Duration(seconds: 1));
        await _selectWord(tester, 10);
        expect(controller.selection, word);
        final points = render.getEndpointsForSelection(word);
        final drag = await tester.startGesture(
          handle == 'end'
              ? render.localToGlobal(points.last.point) + const Offset(0, 6)
              : render.localToGlobal(points.first.point) - const Offset(0, 24),
        );
        final by = handle == 'end' ? 20.0 : -20.0;
        for (var i = 0; i < 3; i++) {
          await drag.moveBy(Offset(by, 0));
          await tester.pump();
        }
        expect(tester.takeException(), isNull, reason: handle);
        expect(controller.selection, isNot(word), reason: handle);
        return drag;
      }

      for (final then in ['start', 'end']) {
        final drag = await grab(first);
        controller.text = 'other';
        await tester.pump();
        await drag.up();
        await tester.pumpAndSettle(const Duration(seconds: 1));
        await (await grab(then)).up();
        await tester.pumpAndSettle(const Duration(seconds: 1));
      }
    }, variant: const TargetPlatformVariant({.iOS, .android}));
  }

  testWidgets('text the app adds after the selection leaves the edit menu '
      'open', (tester) async {
    final controller = TextEditingController(text: _long);
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(GlassTextField(controller: controller)));
    await tester.pumpAndSettle();
    await _selectWord(tester, 10);
    expect(find.byType(SystemContextMenu), findsOneWidget);
    controller.value = controller.value.copyWith(text: '$_long, and more');
    await tester.pump();
    expect(find.byType(SystemContextMenu), findsOneWidget);
    controller.text = 'other';
    await tester.pump();
    expect(find.byType(SystemContextMenu), findsNothing);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
