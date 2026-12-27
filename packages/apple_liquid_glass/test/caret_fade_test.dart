import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _caret = Color(0xFF00AA00);

Widget _field({
  required TextEditingController text,
  required FocusNode focus,
  Radius? radius,
  bool readOnly = false,
  bool obscure = false,
  bool ticks = true,
}) => GlassTestApp(
  home: Center(
    child: TickerMode(
      enabled: ticks,
      child: SizedBox(
        width: 300,
        child: GlassTextField(
          controller: text,
          focusNode: focus,
          style: const GlassTextFieldStyle(
            cursorColor: WidgetStatePropertyAll(_caret),
          ),
          cursorRadius: radius,
          readOnly: readOnly,
          obscureText: obscure,
        ),
      ),
    ),
  ),
);

RenderEditable _render(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText)).renderEditable;

/// The carets the field draws: their corners and how opaque they are.
List<(RRect, double)> _carets(WidgetTester tester) {
  final carets = <(RRect, double)>[];
  expect(
    _render(tester),
    paints..everything((method, arguments) {
      final Color color;
      final RRect shape;
      switch ((method, arguments)) {
        case (#drawRRect, [final RRect rrect, final Paint paint]):
          (shape, color) = (rrect, paint.color);
        case (#drawRect, [final Rect rect, final Paint paint]):
          (shape, color) = (
            RRect.fromRectAndRadius(rect, Radius.zero),
            paint.color,
          );
        default:
          return true;
      }
      if (color.withAlpha(255).toARGB32() == _caret.toARGB32() &&
          color.a > 0 &&
          shape.width <= 2) {
        carets.add((shape, color.a));
      }
      return true;
    }),
  );
  return carets;
}

double _opacity(WidgetTester tester) => switch (_carets(tester)) {
  [] => 0,
  [(_, final opacity)] => double.parse(opacity.toStringAsFixed(3)),
  final several => throw StateError('$several'),
};

/// The frames asked for in [time], with the opacity each draws the caret at.
Future<List<(int, double)>> _frames(WidgetTester tester, Duration time) async {
  final frames = <(int, double)>[];
  for (var ms = 1; ms <= time.inMilliseconds; ms++) {
    await tester.binding.delayed(const Duration(milliseconds: 1));
    if (!tester.binding.hasScheduledFrame) continue;
    await tester.pump();
    frames.add((ms, _opacity(tester)));
  }
  return frames;
}

void main() {
  late TextEditingController text;
  late FocusNode focus;

  void own() {
    text = TextEditingController(text: 'Water the ferns');
    addTearDown(text.dispose);
    focus = FocusNode();
    addTearDown(focus.dispose);
  }

  Future<void> focused(WidgetTester tester, {Widget? field}) async {
    await tester.pumpWidget(field ?? _field(text: text, focus: focus));
    focus.requestFocus();
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    // A change starts the blink over, solid.
    text.selection = const TextSelection.collapsed(offset: 3);
    await tester.pump();
    expect(_opacity(tester), 1);
  }

  testWidgets("a field's caret is 2 wide with corners of 1, and an app's "
      'own radius wins', (tester) async {
    own();
    await focused(tester);
    var (caret, _) = _carets(tester).single;
    expect(caret.width, 2);
    expect(caret.tlRadius, const Radius.circular(1));
    for (final radius in [Radius.zero, const Radius.circular(0.5)]) {
      await tester.pumpWidget(_field(text: text, focus: focus, radius: radius));
      (caret, _) = _carets(tester).single;
      expect(caret.tlRadius, radius);
    }
  });

  testWidgets('the caret blinks in steps, and a focused field draws a frame '
      'at each of them alone', (tester) async {
    own();
    await focused(tester);
    for (var i = 0; i < 2; i++) {
      final frames = await _frames(tester, const Duration(seconds: 1));
      expect(
        [for (final (_, opacity) in frames) opacity],
        [1, 0.75, 0.5, 0.25, 0, 0.25, 0.5, 0.75, 1],
      );
      for (final (i, at) in const [
        500.0, 537.5, 575.0, 612.5, 650.0, 887.5, 925.0, 962.5, 1000.0, //
      ].indexed) {
        expect(frames[i].$1, closeTo(at, 1.5));
      }
    }
  });

  testWidgets('what moves the caret on its way out shows it solid again', (
    tester,
  ) async {
    own();
    await focused(tester);
    await _frames(tester, const Duration(milliseconds: 580));
    expect(_opacity(tester), 0.5);
    text.selection = const TextSelection.collapsed(offset: 5);
    await tester.pump();
    expect(_opacity(tester), 1);
    var seen = await _frames(tester, const Duration(milliseconds: 900));
    expect([for (final (_, opacity) in seen) opacity], everyElement(1));

    await _frames(tester, const Duration(milliseconds: 100));
    expect(_opacity(tester), lessThan(1));
    tester.testTextInput.enterText('Water the fern');
    await tester.pump();
    seen = await _frames(tester, const Duration(milliseconds: 499));
    expect([for (final (_, opacity) in seen) opacity], everyElement(1));
  });

  testWidgets('a caret on its way out goes with the focus, a selected range, '
      'an input turned off and a muted ticker, and leaves no timer', (
    tester,
  ) async {
    own();
    for (final (name, stop) in <(String, Future<void> Function())>[
      ('unfocused', () async => focus.unfocus()),
      (
        'range',
        () async => text.selection = const TextSelection(
          baseOffset: 0,
          extentOffset: 5,
        ),
      ),
      (
        'read-only',
        () =>
            tester.pumpWidget(_field(text: text, focus: focus, readOnly: true)),
      ),
      (
        'muted',
        () => tester.pumpWidget(_field(text: text, focus: focus, ticks: false)),
      ),
    ]) {
      await focused(tester);
      await _frames(tester, const Duration(milliseconds: 580));
      expect(_opacity(tester), 0.5, reason: name);
      await stop();
      await tester.pump();
      expect(_opacity(tester), 0, reason: name);
      await tester.pump(const Duration(seconds: 1));
      expect(_opacity(tester), 0, reason: name);
      // The field again as it was, on its way out as it leaves.
      await focused(tester);
      await _frames(tester, const Duration(milliseconds: 580));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the caret blinks on once the app is back on the screen', (
    tester,
  ) async {
    own();
    await focused(tester);
    await _frames(tester, const Duration(milliseconds: 580));
    const leaving = [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ];
    leaving.forEach(tester.binding.handleAppLifecycleStateChanged);
    expect(await _frames(tester, const Duration(seconds: 3)), isEmpty);
    [
      ...leaving.reversed.skip(1),
      AppLifecycleState.resumed,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    await _frames(tester, const Duration(seconds: 1));
    final frames = await _frames(tester, const Duration(seconds: 2));
    expect(
      [for (final (_, opacity) in frames) opacity],
      containsAllInOrder([1, 0.75, 0.5, 0.25, 0, 0.25, 0.5, 0.75, 1]),
    );
  });

  testWidgets('the caret of an obscured field blinks as any other, and the '
      'last character it takes still shows for a while', (tester) async {
    own();
    await focused(
      tester,
      field: _field(text: text, focus: focus, obscure: true),
    );
    await _frames(tester, const Duration(milliseconds: 580));
    expect(_opacity(tester), 0.5);
    text.selection = TextSelection.collapsed(offset: text.text.length);
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'Water the fernsy',
        selection: TextSelection.collapsed(offset: 16),
      ),
    );
    await tester.pump();
    String shown() => _render(tester).text!.toPlainText();
    expect(shown(), endsWith('y'));
    await tester.pump(const Duration(seconds: 2));
    expect(shown(), endsWith('•'));
  });
}
