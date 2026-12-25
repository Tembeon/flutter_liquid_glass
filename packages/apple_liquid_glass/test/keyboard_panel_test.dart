import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _bar = Key('bar');
const _panel = Key('panel');
const _window = 874.0;

/// A page to write on whose bar has a panel of styles.
class const _Page({
  final bool panel = false,
  final double? panelHeight,
  final String text = 'Water at dusk',
}) extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState() extends State<_Page> {
  late final text = TextEditingController(text: widget.text);
  final focus = FocusNode();
  late bool panel = widget.panel;
  int dismissed = 0;
  EdgeInsets panelPadding = EdgeInsets.zero;

  void show({required bool panel}) => setState(() => this.panel = panel);

  @override
  void dispose() {
    text.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    resizeToAvoidBottomInset: false,
    child: GlassKeyboardBar(
      panelHeight: widget.panelHeight,
      onPanelDismissed: () => setState(() {
        dismissed++;
        panel = false;
      }),
      panel: panel
          ? Builder(
              key: _panel,
              builder: (context) {
                panelPadding = MediaQuery.paddingOf(context);
                return const ColoredBox(
                  color: Color(0xFFEEEEEE),
                  child: SizedBox.expand(child: Text('Styles')),
                );
              },
            )
          : null,
      bar: const SizedBox(key: _bar, height: 44, child: Text('Bold')),
      child: ListView(
        children: [
          GlassTextField(controller: text, focusNode: focus, maxLines: null),
        ],
      ),
    ),
  );
}

Future<(_PageState, GlassTestKeyboard)> _open(
  WidgetTester tester, {
  _Page page = const _Page(),
}) async {
  GlassTestWindows.iPhone.apply(tester);
  final keyboard = GlassTestKeyboard();
  await tester.pumpWidget(GlassTestApp(keyboardReader: keyboard, home: page));
  await tester.settleMotion();
  return (tester.state<_PageState>(find.byType(_Page)), keyboard);
}

double _bottom(WidgetTester tester) => tester.getRect(find.byKey(_bar)).bottom;

List<String> _keyboardCalls(WidgetTester tester) => [
  for (final call in tester.testTextInput.log)
    if (call.method case 'TextInput.hide' || 'TextInput.show') call.method,
];

void main() {
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);
  final android = TargetPlatformVariant.only(TargetPlatform.android);

  testWidgets(
    'a panel takes the place of the keyboard and gives it back, and '
    'the bar moves in no frame',
    variant: ios,
    (tester) async {
      final (page, keyboard) = await _open(tester);
      await tester.tap(find.byType(GlassTextField));
      await tester.raiseGlassKeyboard(keyboard, height: 336);
      final seat = _bottom(tester);
      expect(seat, _window - 336 - 8);

      // The panel comes and goes under the keyboard, which the probe does not
      // see.
      final probe = GlassContinuityProbe(tester)
        ..cuts = (jump) =>
            jump.widget.startsWith('"Styles') ||
            jump.widget.contains("Builder[<'panel'>]");
      await probe.pump(2);
      tester.testTextInput.log.clear();
      page.show(panel: true);
      await probe.pump(1);
      expect(_keyboardCalls(tester), ['TextInput.hide']);
      expect(
        tester.getRect(find.byKey(_panel)),
        const Rect.fromLTRB(0, _window - 336, 402, _window),
        reason: 'under the keyboard from the first frame, to be uncovered',
      );
      keyboard.announce(
        const GlassKeyboard(
          phase: GlassKeyboardPhase.hiding,
          duration: glassKeyboardDuration,
        ),
      );
      for (final inset in <double>[280, 180, 90, 30, 4, 0]) {
        tester.setGlassKeyboardInset(inset);
        await probe.pump(4);
        expect(_bottom(tester), seat, reason: 'keyboard at $inset');
      }
      keyboard.announce(GlassKeyboard.hidden);
      await probe.pump(60);
      expect(_bottom(tester), seat);
      expect(page.focus.hasFocus, isTrue);
      expect(page.dismissed, 0);
      expect(page.panelPadding.bottom, 34, reason: 'the home indicator');

      tester.testTextInput.log.clear();
      page.show(panel: false);
      await probe.pump(3);
      expect(_keyboardCalls(tester), ['TextInput.show']);
      keyboard.announce(
        const GlassKeyboard(
          phase: GlassKeyboardPhase.showing,
          restHeight: 336,
          duration: glassKeyboardDuration,
        ),
      );
      for (final inset in <double>[30, 120, 250, 310, 332, 336]) {
        tester.setGlassKeyboardInset(inset);
        await probe.pump(4);
        expect(_bottom(tester), seat, reason: 'keyboard at $inset');
      }
      keyboard.announce(
        const GlassKeyboard(phase: GlassKeyboardPhase.shown, restHeight: 336),
      );
      await probe.pump(60);
      expect(_bottom(tester), seat);
      expect(find.byKey(_panel), findsNothing, reason: 'covered, it is gone');
      expect(probe.takeJumps(), isEmpty);
    },
  );

  testWidgets('where nothing announces the keyboard the bar stays as well', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const GlassTestApp(home: _Page()));
    final page = tester.state<_PageState>(find.byType(_Page));
    await tester.tap(find.byType(GlassTextField));
    for (final inset in <double>[100, 200, 290, 300]) {
      tester.setGlassKeyboardInset(inset);
      await tester.pump(glassPumpStep);
    }
    final seat = _bottom(tester);
    expect(seat, _window - 300 - 8);
    page.show(panel: true);
    for (final inset in <double>[300, 200, 60, 0, 0, 0]) {
      tester.setGlassKeyboardInset(inset);
      await tester.pump(glassPumpStep);
      expect(_bottom(tester), seat, reason: 'down at $inset');
    }
    page.show(panel: false);
    for (final inset in <double>[0, 0, 0, 0, 90, 200, 300]) {
      tester.setGlassKeyboardInset(inset);
      await tester.pump(const Duration(milliseconds: 60));
      expect(_bottom(tester), seat, reason: 'up at $inset');
    }
    await tester.settleMotion();
    expect(_bottom(tester), seat);
    expect(find.byKey(_panel), findsNothing);
  }, variant: android);

  testWidgets(
    'with a hardware keyboard the panel comes up on its own and goes '
    'once no keyboard has come',
    variant: ios,
    (tester) async {
      final (page, _) = await _open(tester);
      await tester.tap(find.byType(GlassTextField));
      await tester.settleMotion();
      final rest = _bottom(tester);
      expect(rest, _window - 34);
      page.show(panel: true);
      await tester.pumpMotionFrames(6);
      expect(_bottom(tester), inExclusiveRange(_window - 336 - 8, rest));
      await tester.settleMotion();
      expect(_bottom(tester), _window - 336 - 8);

      page.show(panel: false);
      await tester.settleMotion();
      expect(_bottom(tester), rest);
      expect(find.byKey(_panel), findsNothing);
    },
  );

  testWidgets(
    'without a text that has the focus the keyboard is not asked '
    'for',
    variant: ios,
    (tester) async {
      final (page, _) = await _open(tester);
      tester.testTextInput.log.clear();
      page.show(panel: true);
      await tester.settleMotion();
      page.show(panel: false);
      await tester.pumpMotionFrames(8);
      expect(
        _bottom(tester),
        greaterThan(_window - 336 - 8),
        reason: 'it goes at once',
      );
      await tester.settleMotion();
      expect(_bottom(tester), _window - 34);
      expect(_keyboardCalls(tester), isEmpty);
    },
  );

  testWidgets(
    'a tap in the text brings the keyboard back, which dismisses '
    'the panel once',
    variant: ios,
    (tester) async {
      final (page, keyboard) = await _open(tester);
      await tester.tap(find.byType(GlassTextField));
      await tester.raiseGlassKeyboard(keyboard, height: 336);
      page.show(panel: true);
      await tester.lowerGlassKeyboard(keyboard);
      expect(page.dismissed, 0);
      final seat = _bottom(tester);
      await tester.tap(find.byType(GlassTextField));
      await tester.raiseGlassKeyboard(keyboard, height: 336);
      expect(page.dismissed, 1);
      expect(_bottom(tester), seat);
      expect(find.byKey(_panel), findsNothing);
    },
  );

  testWidgets("Android's Back closes the panel and leaves the page", (
    tester,
  ) async {
    final (page, _) = await _open(tester);
    page.show(panel: true);
    await tester.settleMotion();
    await tester.binding.handlePopRoute();
    await tester.settleMotion();
    expect(page.dismissed, 1);
    expect(find.byKey(_panel), findsNothing);
  }, variant: android);

  testWidgets(
    'a panel that comes up over the caret scrolls it clear of the '
    'bar',
    variant: ios,
    (tester) async {
      final (page, _) = await _open(
        tester,
        page: _Page(text: List.filled(60, 'a line').join('\n')),
      );
      await tester.tapAt(const Offset(60, 700));
      await tester.settleMotion();
      page.show(panel: true);
      await tester.settleMotion();
      final text = tester
          .state<EditableTextState>(find.byType(EditableText))
          .renderEditable;
      final caret = MatrixUtils.transformRect(
        text.getTransformTo(null),
        text.getLocalRectForCaret(page.text.selection.extent),
      );
      expect(
        caret.bottom,
        lessThanOrEqualTo(tester.getRect(find.byKey(_bar)).top),
      );
    },
  );

  testWidgets('a click on the bar or the panel keeps the focus in the text', (
    tester,
  ) async {
    final (page, _) = await _open(tester, page: const _Page(panel: true));
    page.focus.requestFocus();
    await tester.settleMotion();
    for (final place in [find.text('Bold'), find.text('Styles')]) {
      await tester.tap(place, kind: PointerDeviceKind.mouse);
      await tester.pump();
      expect(page.focus.hasFocus, isTrue, reason: '$place');
    }
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('a height of its own moves the bar on the spring', variant: ios, (
    tester,
  ) async {
    final (page, keyboard) = await _open(
      tester,
      page: const _Page(panelHeight: 240),
    );
    await tester.tap(find.byType(GlassTextField));
    await tester.raiseGlassKeyboard(keyboard, height: 336);
    page.show(panel: true);
    await tester.lowerGlassKeyboard(keyboard);
    expect(_bottom(tester), _window - 240 - 8);
  });
}
