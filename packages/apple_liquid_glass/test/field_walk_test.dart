import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/text_caret.dart';

const _count = 10;

/// A form of ten fields, each a node and a text of its own.
final class _Form() {
  this {
    addTearDown(() {
      for (final node in nodes) {
        node.dispose();
      }
      for (final text in texts) {
        text.dispose();
      }
    });
  }

  final nodes = [
    for (var i = 0; i < _count; i++) FocusNode(debugLabel: 'field $i'),
  ];
  final texts = [
    for (var i = 0; i < _count; i++) TextEditingController(text: 'Text $i'),
  ];

  /// The field with the focus, or -1.
  int get focused => nodes.indexWhere((node) => node.hasPrimaryFocus);

  Widget field(
    int i, {
    GlassClearButtonMode clear = GlassClearButtonMode.never,
    TextInputAction action = TextInputAction.next,
  }) => GlassTextField(
    focusNode: nodes[i],
    controller: texts[i],
    clearButtonMode: clear,
    textInputAction: action,
  );
}

void main() {
  testWidgets('Tab goes on from a field whose clear button shows while it is '
      'edited', (tester) async {
    final form = _Form();
    await tester.pumpWidget(
      GlassTestApp(
        home: Column(
          children: [
            for (var i = 0; i < 3; i++)
              form.field(i, clear: GlassClearButtonMode.whileEditing),
          ],
        ),
      ),
    );
    form.nodes.first.requestFocus();
    await tester.pump();
    for (final next in [1, 2]) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(form.focused, next);
    }
  });

  testWidgets("the keyboard's Next and Previous go from text to text, past the "
      'clear buttons between', (tester) async {
    final form = _Form();
    Widget page(TextInputAction action) => GlassTestApp(
      home: Column(
        children: [
          for (var i = 0; i < 3; i++)
            GlassTextField(
              focusNode: form.nodes[i],
              controller: form.texts[i],
              clearButtonMode: GlassClearButtonMode.always,
              textInputAction: action,
            ),
          GlassButton(
            onPressed: () {},
            child: const Text('Save'),
          ),
        ],
      ),
    );
    await tester.pumpWidget(page(TextInputAction.next));
    form.nodes.first.requestFocus();
    await tester.pump();
    for (final next in [1, 2]) {
      final left = form.texts[next - 1]
        ..value = const TextEditingValue(
          text: 'Text',
          composing: TextRange(start: 0, end: 4),
        );
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      expect(form.focused, next);
      expect(left.value.composing, TextRange.empty);
      expect(tester.testTextInput.isVisible, isTrue);
    }
    await tester.pumpWidget(page(TextInputAction.previous));
    for (final next in [1, 0]) {
      await tester.testTextInput.receiveAction(TextInputAction.previous);
      await tester.pump();
      expect(form.focused, next);
    }

    // Past the last text to what else takes the focus, as Flutter's.
    form.nodes[2].requestFocus();
    await tester.pumpWidget(page(TextInputAction.next));
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(form.focused, -1);
    expect(
      FocusManager.instance.primaryFocus!.context!
          .findAncestorWidgetOfExactType<GlassButton>(),
      isNotNull,
    );
  });

  for (final (name, bottom) in [
    ('a navigation bar', null),
    ('a navigation bar and a toolbar', _toolbar),
  ]) {
    testWidgets("the keyboard's Next and Previous walk a long form with each "
        'field clear of the keyboard and of $name', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final form = _Form();
      Widget page(TextInputAction action) => _page(
        form,
        toolbar: bottom,
        action: action,
      );
      await tester.pumpWidget(page(TextInputAction.next));
      await tester.settleMotion();
      final bar = tester.getRect(find.byType(GlassNavigationBar)).bottom;
      void expectClear(int i, double end) {
        expect(form.focused, i);
        final field = form.nodes[i].rect;
        expect(field.top, greaterThanOrEqualTo(bar), reason: 'field $i');
        expect(field.bottom, lessThanOrEqualTo(end), reason: 'field $i');
      }

      await tester.tap(find.byType(GlassTextField).first);
      await tester.pump();
      tester.view.viewInsets = FakeViewPadding(
        bottom: 336 * tester.view.devicePixelRatio,
      );
      await tester.pumpAndSettle();
      for (var i = 1; i < _count; i++) {
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pumpAndSettle();
        expectClear(i, 874 - 336);
      }
      await tester.pumpWidget(page(TextInputAction.previous));
      for (var i = _count - 2; i >= 0; i--) {
        await tester.testTextInput.receiveAction(TextInputAction.previous);
        await tester.pumpAndSettle();
        expectClear(i, 874 - 336);
      }

      // Put away, the keyboard leaves the toolbar over the end of the page.
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      final end = bottom == null
          ? 874.0
          : tester.getRect(find.byType(GlassToolbar)).top;
      for (var i = 1; i < _count; i++) {
        form.nodes[i].requestFocus();
        await tester.pumpAndSettle();
        expectClear(i, end);
      }
    });
  }

  testWidgets('the keyboard that rises with a bar on it brings the field clear '
      'of the bar', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final form = _Form();
    const bar = Key('bar');
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          resizeToAvoidBottomInset: false,
          child: GlassKeyboardBar(
            bar: const SizedBox(key: bar, height: 50),
            child: _fields(form),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    form.nodes[7].requestFocus();
    await tester.pumpAndSettle();
    for (final keyboard in [120.0, 240.0, 336.0]) {
      tester.setGlassKeyboardInset(keyboard);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(
      form.nodes[7].rect.bottom,
      lessThanOrEqualTo(tester.getRect(find.byKey(bar)).top),
    );
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(form.focused, 8);
    expect(
      form.nodes[8].rect.bottom,
      lessThanOrEqualTo(tester.getRect(find.byKey(bar)).top),
    );
  });

  testWidgets(
    'the arrow keys keep the caret of a long text clear of the bars',
    (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final text = TextEditingController(
        text: [for (var i = 0; i < 80; i++) 'Line $i'].join('\n'),
      );
      addTearDown(text.dispose);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassPageScaffold(
            navigationBar: const GlassNavigationBar(title: Text('Notes')),
            toolbar: _toolbar,
            child: GlassContentScroll(
              child: ListView(
                children: [
                  GlassTextField(
                    controller: text,
                    focusNode: focus,
                    maxLines: null,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final top = tester.getRect(find.byType(GlassNavigationBar)).bottom;
      final bottom = tester.getRect(find.byType(GlassToolbar)).top;
      focus.requestFocus();
      text.selection = const TextSelection.collapsed(offset: 0);
      await tester.pumpAndSettle();
      for (final (key, times) in [
        (LogicalKeyboardKey.arrowDown, 60),
        (LogicalKeyboardKey.arrowUp, 50),
      ]) {
        for (var i = 0; i < times; i++) {
          await tester.sendKeyEvent(key);
          await tester.pump();
          final caret = caretRect(tester);
          expect(caret.top, greaterThanOrEqualTo(top), reason: '$key $i');
          expect(caret.bottom, lessThanOrEqualTo(bottom), reason: '$key $i');
        }
      }
    },
  );

  testWidgets('a field in a small list inside the page shows whole in it', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final form = _Form();
    const inner = Key('inner');
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          navigationBar: const GlassNavigationBar(title: Text('Form')),
          toolbar: _toolbar,
          child: GlassContentScroll(
            child: ListView(
              children: [
                const SizedBox(height: 200),
                SizedBox(
                  key: inner,
                  height: 90,
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (var i = 0; i < _count; i++)
                          Padding(
                            padding: const EdgeInsets.all(30),
                            child: form.field(i),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final box = tester.getRect(find.byKey(inner));
    for (final i in [3, 5, 4, 2, 7, 6, 1]) {
      form.nodes[i].requestFocus();
      await tester.pumpAndSettle();
      final field = form.nodes[i].rect;
      expect(field.top, greaterThanOrEqualTo(box.top), reason: '$i');
      expect(field.bottom, lessThanOrEqualTo(box.bottom), reason: '$i');
    }
  });

  testWidgets("a field in a list inside the page's stands as clear of the bars "
      "and the keyboard as one in the page's own", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    // Where the caret stands once the field has the focus under each bar, and
    // as the keyboard comes over it.
    Future<List<Rect>> places(Widget Function(FocusNode focus) part) async {
      final focus = FocusNode();
      final scroll = ScrollController();
      addTearDown(focus.dispose);
      addTearDown(scroll.dispose);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassPageScaffold(
            navigationBar: const GlassNavigationBar(title: Text('Form')),
            toolbar: _toolbar,
            child: GlassContentScroll(
              child: ListView(
                controller: scroll,
                children: [
                  const SizedBox(height: 900),
                  part(focus),
                  const SizedBox(height: 900),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final top = tester.getRect(find.byType(GlassNavigationBar)).bottom;
      final bottom = tester.getRect(find.byType(GlassToolbar)).top;
      final all = <Rect>[];
      for (final (from, clear, keyboard) in [
        (top - 40, bottom, <double>[]),
        (bottom + 20, bottom, <double>[]),
        (bottom - 80, 874.0 - 336, [84.0, 168.0, 252.0, 336.0]),
        (top - 40, bottom, [20.0, 40.0, 60.0]),
      ]) {
        focus.unfocus();
        tester.setGlassKeyboardInset(0);
        await tester.settleMotion();
        final render = focus.context!.findRenderObject()! as RenderBox;
        final at = render.localToGlobal(Offset.zero).dy + scroll.offset;
        scroll.jumpTo(at - from);
        await tester.pump();
        focus.requestFocus();
        await tester.pump();
        for (final inset in keyboard) {
          tester.setGlassKeyboardInset(inset);
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pumpAndSettle();
        final caret = caretRect(tester);
        expect(caret.top, greaterThanOrEqualTo(top), reason: '$from');
        expect(caret.bottom, lessThanOrEqualTo(clear), reason: '$from');
        all.add(caret);
      }
      return all;
    }

    GlassTextField field(FocusNode focus) => GlassTextField(focusNode: focus);
    final own = await places(field);
    final still = await places(
      (focus) => ListView(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        children: [field(focus)],
      ),
    );
    for (final (i, place) in still.indexed) {
      expect(place.top, moreOrLessEquals(own[i].top, epsilon: 0.5));
    }
    await places(
      (focus) => SizedBox(
        height: 60,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [field(focus), const SizedBox(height: 90)],
        ),
      ),
    );
    // Text that scrolls by itself is a scroll view of its own.
    for (final part in <Widget Function(FocusNode)>[
      (focus) => GlassTextField(focusNode: focus, maxLines: 3),
      (focus) => SizedBox(height: 40, child: GlassTextView(focusNode: focus)),
    ]) {
      for (final (i, place) in (await places(part)).indexed) {
        expect(place.top, moreOrLessEquals(own[i].top, epsilon: 0.5));
      }
    }
  });

  testWidgets('what is typed in a field scrolled under a bar brings it out', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final form = _Form();
    await tester.pumpWidget(_page(form));
    await tester.settleMotion();
    form.nodes[2].requestFocus();
    await tester.pumpAndSettle();
    final list = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    list.jumpTo(list.pixels + form.nodes[2].rect.top - 60);
    await tester.pump();
    expect(form.nodes[2].rect.top, closeTo(60, 0.1));
    tester.testTextInput.enterText('Text 23');
    await tester.pumpAndSettle();
    expect(
      form.nodes[2].rect.top,
      greaterThan(tester.getRect(find.byType(GlassNavigationBar)).bottom),
    );
  });
}

final _toolbar = GlassToolbar(
  items: [GlassBarItem(label: const Text('Save'), onPressed: () {})],
);

Widget _page(
  _Form form, {
  GlassToolbar? toolbar,
  TextInputAction action = TextInputAction.next,
}) => GlassTestApp(
  home: GlassPageScaffold(
    navigationBar: const GlassNavigationBar(title: Text('Form')),
    toolbar: toolbar,
    child: _fields(form, action: action),
  ),
);

Widget _fields(_Form form, {TextInputAction action = TextInputAction.next}) =>
    GlassContentScroll(
      child: SingleChildScrollView(
        child: Builder(
          builder: (context) => Padding(
            padding: MediaQuery.paddingOf(context),
            child: Column(
              children: [
                for (var i = 0; i < _count; i++)
                  Padding(
                    padding: const EdgeInsets.all(40),
                    child: form.field(i, action: action),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
