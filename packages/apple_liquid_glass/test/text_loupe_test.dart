import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => Directionality(
    textDirection: TextDirection.ltr,
    child: GlassScope(renderer: const FlatGlassRenderer(), child: child!),
  ),
  home: Center(child: SizedBox(width: 300, child: child)),
);

final _lens = find.byWidgetPredicate(
  (widget) => widget is GlassSurface && widget.role == GlassRole.lens,
);

GlassFrame _loupe(WidgetTester tester) =>
    tester.widget<GlassSurface>(_lens).frame!.value;

List<RenderBackdropFilter> _magnifiers(WidgetTester tester) {
  final found = <RenderBackdropFilter>[];
  void visit(RenderObject node) {
    if (node is RenderBackdropFilter) found.add(node);
    node.visitChildren(visit);
  }

  tester.binding.renderViews.forEach(visit);
  return found;
}

Rect _caret(WidgetTester tester) {
  final state = tester.state<EditableTextState>(find.byType(EditableText));
  final editable = state.renderEditable;
  final local = editable.getLocalRectForCaret(
    state.textEditingValue.selection.extent,
  );
  return MatrixUtils.transformRect(editable.getTransformTo(null), local);
}

Future<TestGesture> _press(WidgetTester tester, Offset at) async {
  await tester.tapAt(at);
  await tester.pumpAndSettle();
  // Past the double tap's window, so the press is a long press.
  await tester.pump(const Duration(seconds: 1));
  return tester.startGesture(at);
}

void main() {
  setUp(MotionClock.debugReset);

  testWidgets(
    "a long press raises iOS 27's loupe 75 above the caret's line, 115 x "
    '85, it follows the finger, and the release shrinks it back into the '
    'caret and takes it away',
    (tester) async {
      final controller = TextEditingController(text: 'Hello wide world');
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(GlassTextField(controller: controller)));
      final text = tester.getRect(find.byType(EditableText));
      final finger = text.centerLeft + const Offset(30, 0);
      final gesture = await _press(tester, finger);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_lens, findsNothing);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 1));
      final caret = _caret(tester);
      var body = _loupe(tester).rect!;
      expect(body.width, closeTo(115, 0.01));
      expect(body.height, closeTo(85, 0.01));
      expect(body.center.dx, closeTo(caret.center.dx, 0.5));
      expect(body.center.dy, closeTo(caret.center.dy - 75, 0.5));
      expect(_loupe(tester).opacity, closeTo(1, 0.01));
      expect(_magnifiers(tester), hasLength(1));

      await gesture.moveBy(const Offset(57, 0));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(_caret(tester).center.dx, greaterThan(caret.center.dx + 40));
      body = _loupe(tester).rect!;
      expect(body.center.dx, closeTo(finger.dx + 57, 0.5));
      expect(body.center.dy, closeTo(caret.center.dy - 75, 0.5));

      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      body = _loupe(tester).rect!;
      expect(body.width, inExclusiveRange(2, 115));
      expect(_loupe(tester).opacity, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(_lens, findsNothing);
      expect(_magnifiers(tester), isEmpty);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'dragging a selection handle raises the loupe, and letting go takes it '
    'away',
    (tester) async {
      final lollipops = find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint &&
            '${widget.painter.runtimeType}' == '_Lollipop',
      );
      final controller = TextEditingController(text: 'Hello wide world');
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(GlassTextField(controller: controller)));
      final word =
          tester.getTopLeft(find.byType(EditableText)) + const Offset(15, 11);
      await tester.tapAt(word);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(word);
      await tester.pumpAndSettle();
      expect(lollipops, findsNWidgets(2));
      expect(_lens, findsNothing);
      final end = tester.getCenter(lollipops.last);
      final gesture = await tester.startGesture(end);
      for (var i = 0; i < 6; i++) {
        await gesture.moveBy(const Offset(10, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(seconds: 1));
      final body = _loupe(tester).rect!;
      expect(body.width, closeTo(115, 0.01));
      expect(body.height, closeTo(85, 0.01));
      expect(body.center.dy, closeTo(_caret(tester).center.dy - 75, 0.5));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_lens, findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'a long press in a search field raises the loupe too',
    (tester) async {
      final controller = TextEditingController(text: 'Hello wide world');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(GlassSearchField(controller: controller)),
      );
      final text = tester.getRect(find.byType(EditableText));
      final gesture = await _press(
        tester,
        text.centerLeft + const Offset(30, 0),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(seconds: 1));
      final caret = _caret(tester);
      final body = _loupe(tester).rect!;
      expect(body.width, closeTo(115, 0.01));
      expect(body.height, closeTo(85, 0.01));
      expect(body.center.dy, closeTo(caret.center.dy - 75, 0.5));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_lens, findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    "a long press in an alert's text field raises the loupe",
    (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      final controller = TextEditingController(text: 'Hello wide world');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        WidgetsApp(
          navigatorKey: navigator,
          color: const Color(0xFF000000),
          pageRouteBuilder: <T>(settings, builder) =>
              GlassPageRoute<T>(builder: builder, settings: settings),
          builder: (context, child) => Directionality(
            textDirection: TextDirection.ltr,
            child: GlassScope(
              renderer: const FlatGlassRenderer(),
              child: child!,
            ),
          ),
          home: const SizedBox.expand(),
        ),
      );
      showGlassAlert(
        navigator.currentContext!,
        title: const Text('Rename'),
        textFields: [GlassAlertTextField(controller: controller)],
        actions: const [GlassAlertAction.cancel(child: Text('Cancel'))],
      ).ignore();
      await tester.pumpAndSettle();
      final text = tester.getRect(find.byType(EditableText));
      final gesture = await _press(
        tester,
        text.centerLeft + const Offset(30, 0),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(seconds: 1));
      final caret = _caret(tester);
      final body = _loupe(tester).rect!;
      expect(body.width, closeTo(115, 0.01));
      expect(body.height, closeTo(85, 0.01));
      expect(body.center.dy, closeTo(caret.center.dy - 75, 0.5));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_lens, findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'a raw field whose look gives the loupe no look raises none',
    (tester) async {
      final controller = TextEditingController(text: 'Hello wide world');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          RawGlassTextField(
            controller: controller,
            builder: (context, details) => details.text(
              style: const TextStyle(fontSize: 17),
              cursorColor: const Color(0xFF0000FF),
              selectionColor: const Color(0x330000FF),
              scale: GlassTextScale.of(context),
            ),
          ),
        ),
      );
      final text = tester.getRect(find.byType(EditableText));
      final gesture = await _press(
        tester,
        text.centerLeft + const Offset(30, 0),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(seconds: 1));
      expect(_magnifiers(tester), isEmpty);
      await gesture.up();
      await tester.pumpAndSettle();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
