import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/widgets/controls/scroll_indicator.dart'
    show RenderGlassScrollIndicator;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(
  Widget child, {
  GlassThemeData theme = const GlassThemeData(),
  Brightness brightness = Brightness.light,
}) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, page) => GlassTestScope(
    theme: theme,
    traits: GlassTraitsOverrideData(brightness: brightness),
    child: page!,
  ),
  home: Center(child: SizedBox(width: 300, height: 100, child: child)),
);

EditableText _editable(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText));

final _indicator = find.byType(GlassScrollIndicator);

PaintPattern _paintsThumb(Color color) => paints..rrect(color: color);

void Function() _used(ChangeNotifier notifier) =>
    () => ChangeNotifier.debugAssertNotDisposed(notifier);

void main() {
  testWidgets('a text view fills its box with its text 8 inside the top '
      'and 5 inside the sides, and no border', (tester) async {
    final notes = TextEditingController(text: 'Water on Sundays.');
    addTearDown(notes.dispose);
    await tester.pumpWidget(_app(GlassTextView(controller: notes)));
    final view = tester.getRect(find.byType(GlassTextView));
    expect(view.size, const Size(300, 100));
    final text = tester.getRect(find.byType(EditableText));
    expect(text.top - view.top, 8);
    expect(text.left - view.left, 5);
    expect(view.bottom - text.bottom, 8);
    expect(find.byType(DecoratedBox), findsNothing);
  });

  testWidgets('text past its height scrolls within the view, under an '
      'indicator 3 wide and 3 from the edge, 36 long at least, that shows '
      'while it scrolls and hides a second after', (tester) async {
    final notes = TextEditingController(
      text: [for (var i = 0; i < 30; i++) 'Line $i'].join('\n'),
    );
    addTearDown(notes.dispose);
    await tester.pumpWidget(_app(GlassTextView(controller: notes)));
    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(GlassTextView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(scrollable.position.maxScrollExtent, greaterThan(100));
    await tester.drag(find.byType(GlassTextView), const Offset(0, -80));
    await tester.pump(const Duration(milliseconds: 320));
    expect(scrollable.position.pixels, greaterThan(0));
    final box = tester.renderObject<RenderGlassScrollIndicator>(_indicator);
    final edge = tester.getRect(find.byType(GlassTextView));
    final thumb = box.thumb!.shift(box.localToGlobal(Offset.zero));
    expect(edge.right - thumb.right, moreOrLessEquals(3));
    expect(thumb.width, moreOrLessEquals(3));
    expect(thumb.height, moreOrLessEquals(36));
    expect(box.position!.isScrollingNotifier.value, isFalse);
    await tester.pump(const Duration(milliseconds: 630));
    expect(box.motion.opacity, 1);
    expect(box, _paintsThumb(const Color(0x59000000)));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 200));
    expect(box.motion.opacity, inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 350));
    expect(box.motion.opacity, 0);
  });

  testWidgets("a text view's indicator shows from its first scroll on, and "
      'wherever the view moves to', (tester) async {
    final notes = TextEditingController(text: 'Line\n' * 30);
    addTearDown(notes.dispose);
    final key = GlobalKey();
    for (final inset in [0.0, 1.0, 2.0, 3.0]) {
      await tester.pumpWidget(
        _app(
          inset == 0
              ? GlassTextView(key: key, controller: notes)
              : Padding(
                  key: ValueKey(inset),
                  padding: EdgeInsets.all(inset),
                  child: GlassTextView(key: key, controller: notes),
                ),
        ),
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(GlassTextView)),
      );
      for (var i = 0; i < 40; i++) {
        await finger.moveBy(Offset(0, i < 20 ? -4 : 4));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(
        tester
            .renderObject<RenderGlassScrollIndicator>(_indicator)
            .motion
            .opacity,
        1,
        reason: '$inset',
      );
      await finger.up();
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets("a text view's indicator is white at 0.5 in dark mode", (
    tester,
  ) async {
    final notes = TextEditingController(text: 'Line\n' * 30);
    addTearDown(notes.dispose);
    await tester.pumpWidget(
      _app(
        GlassTextView(controller: notes),
        brightness: Brightness.dark,
      ),
    );
    await tester.drag(find.byType(GlassTextView), const Offset(0, -80));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      tester.renderObject(_indicator),
      _paintsThumb(const Color(0x80FFFFFF)),
    );
  });

  testWidgets('a finger held on the indicator scrubs the text, and neither '
      'selects any nor takes the focus', (tester) async {
    final notes = TextEditingController(text: 'Line\n' * 60);
    addTearDown(notes.dispose);
    await tester.pumpWidget(_app(GlassTextView(controller: notes)));
    await tester.drag(find.byType(GlassTextView), const Offset(0, -40));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final box = tester.renderObject<RenderGlassScrollIndicator>(_indicator);
    final was = box.position!.pixels;
    final selection = notes.selection;
    final top = box.thumb!.top;
    final finger = await tester.startGesture(
      box.localToGlobal(box.thumb!.center),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    for (var i = 0; i < 4; i++) {
      await finger.moveBy(const Offset(0, 5));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(box.thumb!.top - top, closeTo(20, 0.5));
    expect(box.position!.pixels, greaterThan(was + 100));
    await finger.up();
    await tester.pumpAndSettle();
    expect(notes.selection, selection);
    expect(
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .widget
          .focusNode
          .hasFocus,
      isFalse,
    );
  });

  testWidgets('a finger held on the indicator beside the caret scrubs the '
      'text and leaves the caret alone', (tester) async {
    final notes = TextEditingController(
      text: [for (var i = 0; i < 60; i++) 'Line $i'].join('\n'),
    );
    addTearDown(notes.dispose);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      _app(
        GlassTextView(
          controller: notes,
          focusNode: focus,
          textAlign: TextAlign.end,
        ),
      ),
    );
    focus.requestFocus();
    notes.selection = const TextSelection.collapsed(offset: 6);
    await tester.pumpAndSettle();
    final text = tester.state<EditableTextState>(find.byType(EditableText));
    final scroll = tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(GlassTextView),
            matching: find.byType(Scrollable),
          ),
        )
        .position;
    final box = tester.renderObject<RenderGlassScrollIndicator>(_indicator);
    Offset thumb() => box.localToGlobal(box.thumb!.center) - const Offset(5, 0);

    // The scroll shows the indicator, and the caret then stands beside it.
    await tester.drag(find.byType(GlassTextView), const Offset(0, -40));
    await tester.pump(const Duration(milliseconds: 600));
    expect(box.motion.opacity, 1);
    final render = text.renderEditable;
    notes.selection = render.getPositionForPoint(thumb()).asCaret;
    await tester.pump();
    final caret = render.getLocalRectForCaret(notes.selection.extent);
    expect(
      (render.localToGlobal(caret.center) - thumb()).distance,
      lessThan(40),
    );
    final before = scroll.pixels;
    final finger = await tester.startGesture(thumb());
    await tester.pump(const Duration(milliseconds: 80));
    expect(render.floatingCursorOn, isFalse);
    await tester.pump(const Duration(milliseconds: 80));
    await finger.moveBy(const Offset(0, 20));
    await tester.pump();
    expect(render.floatingCursorOn, isFalse);
    expect(scroll.pixels, greaterThan(before + 100));
    await finger.up();
    await tester.pumpAndSettle();

    // With the indicator gone the same press takes the caret.
    await tester.pump(const Duration(seconds: 2));
    notes.selection = render.getPositionForPoint(thumb()).asCaret;
    await tester.pump();
    final press = await tester.startGesture(thumb());
    await tester.pump(const Duration(milliseconds: 80));
    expect(render.floatingCursorOn, isTrue);
    await press.up();
    await tester.pumpAndSettle();
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets(
    'a text view draws its own indicator alone, on a desktop and in a '
    'content scroll too',
    (tester) async {
      final notes = TextEditingController(text: 'Line\n' * 30);
      addTearDown(notes.dispose);
      for (final page in <Widget Function(Widget view)>[
        (view) => view,
        (view) => GlassContentScroll(
          child: ListView(children: [SizedBox(height: 90, child: view)]),
        ),
      ]) {
        await tester.pumpWidget(_app(page(GlassTextView(controller: notes))));
        final view = find.byType(GlassTextView);
        expect(
          find.descendant(of: view, matching: _indicator),
          findsOneWidget,
        );
        expect(
          find.descendant(of: view, matching: find.byType(RawScrollbar)),
          findsNothing,
        );
      }
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    }),
  );

  testWidgets('a text view restores its own text', (tester) async {
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        restorationScopeId: 'app',
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, page) => GlassTestScope(
          child: page!,
        ),
        home: const Center(
          child: SizedBox(
            width: 300,
            height: 100,
            child: GlassTextView(restorationId: 'notes'),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'Repot in spring');
    await tester.pump();
    await tester.restartAndRestore();
    expect(find.text('Repot in spring'), findsOneWidget);
  });

  testWidgets('a text view scrolls by the scroll controller it is given, '
      'writes its states to the states controller it is given and leaves '
      'both undisposed; the scroll controller it makes is its own to '
      'dispose', (tester) async {
    final notes = TextEditingController(
      text: [for (var i = 0; i < 30; i++) 'Line $i'].join('\n'),
    );
    final scroll = ScrollController();
    final states = WidgetStatesController();
    addTearDown(notes.dispose);
    addTearDown(scroll.dispose);
    addTearDown(states.dispose);
    Widget given() => _app(
      GlassTextView(
        controller: notes,
        scrollController: scroll,
        statesController: states,
      ),
    );
    ScrollController indicated() =>
        tester.widget<GlassScrollIndicator>(_indicator).controller;
    ScrollPosition position() => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(GlassTextView),
            matching: find.byType(Scrollable),
          ),
        )
        .position;

    await tester.pumpWidget(given());
    expect(indicated(), same(scroll));
    scroll.jumpTo(40);
    await tester.pump();
    expect(position().pixels, 40);
    await tester.tap(find.byType(GlassTextView));
    await tester.pump();
    expect(states.value, contains(WidgetState.focused));

    await tester.pumpWidget(_app(GlassTextView(controller: notes)));
    expect(scroll.hasClients, isFalse);
    final own = indicated();
    expect(own, isNot(same(scroll)));
    expect(own.position, same(position()));

    await tester.pumpWidget(given());
    expect(indicated(), same(scroll));
    expect(scroll.position, same(position()));

    await tester.pumpWidget(const SizedBox());
    expect(_used(scroll), returnsNormally);
    expect(_used(states), returnsNormally);
    expect(_used(own), throwsFlutterError);
  });

  testWidgets("a text view's style sets the text's style, the caret, from "
      'which the selection follows, and the space around the text', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const GlassTextView()));
    expect(_editable(tester).style.fontSize, 17);

    await tester.pumpWidget(
      _app(
        const GlassTextView(
          style: GlassTextViewStyle(
            foregroundColor: WidgetStatePropertyAll(Color(0xFF00AA00)),
            textStyle: WidgetStatePropertyAll(
              TextStyle(fontSize: 21, color: Color(0xFFAA0000)),
            ),
            cursorColor: WidgetStatePropertyAll(Color(0xFFFF383C)),
            padding: EdgeInsets.fromLTRB(11, 13, 17, 19),
          ),
        ),
      ),
    );
    final editable = _editable(tester);
    expect(editable.style.fontSize, 21);
    expect(editable.style.color, const Color(0xFF00AA00));
    expect(editable.cursorColor, const Color(0xFFFF383C));
    expect(editable.selectionColor!.toARGB32(), 0x33FF383C);
    final view = tester.getRect(find.byType(GlassTextView));
    final text = tester.getRect(find.byType(EditableText));
    expect(text.left - view.left, 11);
    expect(text.top - view.top, 13);
    expect(view.right - text.right, 17);
    expect(view.bottom - text.bottom, 19);
  });

  testWidgets("a text view's text style and caret fall through state by "
      "state from its own style to the theme's to its defaults, and text "
      'styles merge attribute by attribute', (tester) async {
    await tester.pumpWidget(_app(const GlassTextView()));
    final label = _editable(tester).style.color;
    // A fresh scope, so the theme's styles stand without a spring to them.
    await tester.pumpWidget(const SizedBox());

    await tester.pumpWidget(
      _app(
        const GlassTextView(
          style: GlassTextViewStyle(
            textStyle: WidgetStateMapper<TextStyle?>({
              WidgetState.focused: TextStyle(fontSize: 25),
            }),
            cursorColor: WidgetStateMapper<Color?>({
              WidgetState.focused: Color(0xFFFF383C),
            }),
          ),
        ),
        theme: const GlassThemeData(
          styles: [
            GlassTextViewStyle(
              textStyle: WidgetStateMapper<TextStyle?>({
                WidgetState.focused: TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w700,
                ),
                WidgetState.any: TextStyle(fontWeight: FontWeight.w300),
              }),
              cursorColor: WidgetStatePropertyAll(Color(0xFF00AA00)),
            ),
          ],
        ),
      ),
    );
    var editable = _editable(tester);
    expect(editable.style.fontSize, 17);
    expect(editable.style.fontWeight, FontWeight.w300);
    expect(editable.style.color, label);
    expect(editable.cursorColor, const Color(0xFF00AA00));

    await tester.tap(find.byType(GlassTextView));
    await tester.pump();
    editable = _editable(tester);
    expect(editable.style.fontSize, 25);
    expect(editable.style.fontWeight, FontWeight.w700);
    expect(editable.style.color, label);
    expect(editable.cursorColor, const Color(0xFFFF383C));
  });

  testWidgets('a placeholder stands where the text will, wraps in the view, is '
      'read as its hint and goes with the first letter', (tester) async {
    final semantics = tester.ensureSemantics();
    final notes = TextEditingController();
    addTearDown(notes.dispose);
    await tester.pumpWidget(
      _app(
        GlassTextView(
          controller: notes,
          semanticLabel: 'Notes',
          placeholder: 'What did you see on the way to the lake this morning?',
        ),
      ),
    );
    final placeholder = find.textContaining('What did you see');
    final view = tester.getRect(find.byType(GlassTextView));
    final shown = tester.getRect(placeholder);
    expect(shown.topLeft - view.topLeft, const Offset(5, 8));
    expect(shown.right, view.right - 5);
    final editable = tester.state(find.byType(EditableText));
    expect(
      tester.getSemantics(find.byType(EditableText)),
      isSemantics(
        label: 'Notes',
        hint: 'What did you see on the way to the lake this morning?',
      ),
    );
    await tester.enterText(find.byType(EditableText), 'a');
    await tester.pump();
    expect(placeholder, findsNothing);
    await tester.enterText(find.byType(EditableText), '');
    await tester.pump();
    expect(placeholder, findsOneWidget);
    await tester.pumpWidget(_app(GlassTextView(controller: notes)));
    expect(tester.state(find.byType(EditableText)), same(editable));
    semantics.dispose();
  });

  testWidgets('a placeholder follows the reading direction and the largest '
      'text', (tester) async {
    await tester.pumpWidget(
      _app(
        const Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(3)),
            child: GlassTextView(placeholder: 'Notes'),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.text('Notes'),
        matching: find.byType(RichText),
      ),
    );
    expect(paragraph.textDirection, TextDirection.rtl);
    expect(paragraph.textAlign, TextAlign.start);
    expect(
      paragraph.textScaler,
      _editable(tester).textScaler,
    );
  });

  testWidgets('a text view holds a limit, its formatters and an edit menu of '
      "the app's", (tester) async {
    const own = Key('own');
    Widget menu(BuildContext context, EditableTextState state) =>
        const SizedBox(key: own);
    await tester.pumpWidget(
      _app(
        GlassTextView(
          maxLength: 5,
          inputFormatters: [
            FilteringTextInputFormatter.deny(RegExp('[0-9]')),
          ],
          textAlign: TextAlign.center,
          contextMenuBuilder: menu,
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'a1b2cdefgh');
    await tester.pump();
    final editable = _editable(tester);
    expect(editable.controller.text, 'abcde');
    expect(editable.textAlign, TextAlign.center);
    expect(find.byKey(own), findsNothing);
    await tester.longPress(find.byType(EditableText));
    await tester.pumpAndSettle();
    expect(find.byKey(own), findsOneWidget);
    expect(find.byType(GlassEditMenu), findsNothing);
  });

  testWidgets("a placeholder's color comes from the view's style, then the "
      "theme's, then a text field's", (tester) async {
    const own = Color(0xFF102030);
    const themed = Color(0xFF405060);
    Color shown() => tester.widget<Text>(find.text('Notes')).style!.color!;
    GlassTextViewStyle style(Color color) =>
        GlassTextViewStyle(placeholderColor: WidgetStatePropertyAll(color));
    await tester.pumpWidget(_app(const GlassTextField(placeholder: 'Notes')));
    final native = shown();
    await tester.pumpWidget(_app(const GlassTextView(placeholder: 'Notes')));
    expect(shown(), native);
    await tester.pumpWidget(
      _app(
        const GlassTextView(placeholder: 'Notes'),
        theme: GlassThemeData(styles: [style(themed)]),
      ),
    );
    await tester.settleMotion();
    expect(shown(), themed);
    await tester.pumpWidget(
      _app(
        GlassTextView(placeholder: 'Notes', style: style(own)),
        theme: GlassThemeData(styles: [style(themed)]),
      ),
    );
    expect(shown(), own);
  });

  testWidgets('a text view with an action key tells its app the text it '
      'submits, and a tap on it', (tester) async {
    final heard = <String>[];
    await tester.pumpWidget(
      _app(
        GlassTextView(
          textInputAction: TextInputAction.send,
          keyboardType: TextInputType.text,
          onTap: () => heard.add('tap'),
          onEditingComplete: () => heard.add('complete'),
          onSubmitted: heard.add,
        ),
      ),
    );
    await tester.tap(find.byType(GlassTextView));
    await tester.enterGlassText(find.byType(GlassTextView), 'On my way');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.settleMotion();
    expect(heard.first, 'tap');
    expect(heard, containsAllInOrder(['complete', 'On my way']));
  });

  testWidgets('a text view for code keeps its quotes and dashes straight, and '
      'wears the cursor its app gives', (tester) async {
    await tester.pumpWidget(
      _app(
        const GlassTextView(
          smartDashesType: SmartDashesType.disabled,
          smartQuotesType: SmartQuotesType.disabled,
          autofillHints: [AutofillHints.addressCity],
          cursorWidth: 8,
          cursorRadius: Radius.zero,
          mouseCursor: SystemMouseCursors.cell,
        ),
      ),
    );
    final text = _editable(tester);
    expect(text.smartDashesType, SmartDashesType.disabled);
    expect(text.smartQuotesType, SmartQuotesType.disabled);
    expect(text.autofillHints, [AutofillHints.addressCity]);
    expect(text.cursorWidth, 8);
    expect(text.cursorRadius, Radius.zero);
  });
}

extension on TextPosition {
  TextSelection get asCaret => TextSelection.fromPosition(this);
}
