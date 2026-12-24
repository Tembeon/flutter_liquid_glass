import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device_time.dart';

/// How many walks each field takes on each platform.
const _seeds = int.fromEnvironment('SEEDS', defaultValue: 8);

enum _Kind() {
  field,
  view,
  search,
}

class const _Page(final _Kind kind, {super.key}) extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState() extends State<_Page> {
  final controller = TextEditingController(text: 'some words to begin with');
  final focus = FocusNode();
  bool enabled = true;
  bool readOnly = false;
  bool shown = true;
  double scale = 1;
  double? line;
  TextDirection direction = TextDirection.ltr;
  int key = 0;

  void change(VoidCallback change) => setState(change);

  @override
  void dispose() {
    controller.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQueryData(
      size: MediaQuery.sizeOf(context),
      supportsShowingSystemContextMenu: true,
      lineHeightScaleFactorOverride: line,
      textScaler: TextScaler.linear(scale),
    ),
    child: Directionality(
      textDirection: direction,
      child: Offstage(
        offstage: !shown,
        child: TickerMode(
          enabled: shown,
          child: Center(
            child: SizedBox(
              width: 300,
              height: widget.kind == _Kind.view ? 340 : null,
              child: switch (widget.kind) {
                _Kind.field => GlassTextField(
                  key: ValueKey(key),
                  controller: controller,
                  focusNode: focus,
                  enabled: enabled,
                  readOnly: readOnly,
                ),
                _Kind.view => GlassTextView(
                  key: ValueKey(key),
                  controller: controller,
                  focusNode: focus,
                  enabled: enabled,
                  readOnly: readOnly,
                ),
                _Kind.search => GlassSearchField(
                  key: ValueKey(key),
                  controller: controller,
                  focusNode: focus,
                  enabled: enabled,
                  readOnly: readOnly,
                ),
              },
            ),
          ),
        ),
      ),
    ),
  );
}

int _pointer = 12000;

Future<void> _walk(WidgetTester tester, _Kind kind, int seed) async {
  final random = math.Random(seed);
  final now = pinDeviceTime(tester);
  final page = GlobalKey<_PageState>();
  final log = <String>[];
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
      home: _Page(kind, key: page),
    ),
  );
  await tester.settleMotion();
  final fingers = <TestGesture>[];
  // Flutter's long press asserts where it goes with a second finger still down
  // and the first lifted, and Android's text takes it.
  final most = defaultTargetPlatform == TargetPlatform.android ? 1 : 2;

  Future<void> frames(int count) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(glassPumpStep);
      final Object? fault = tester.takeException();
      if (fault == null) continue;
      fail('$fault\n${log.reversed.take(14).toList().reversed.join('\n')}');
    }
  }

  String words(int length) => ('word ' * length).substring(0, length);

  for (var step = 0; step < 50; step++) {
    final state = page.currentState!;
    final controller = state.controller;
    final field = find.byType(EditableText);
    switch (random.nextInt(18)) {
      case 0 || 1 || 2 || 3 when fingers.length < most && state.shown:
        final rect = tester.getRect(field);
        // On the text, or on a handle that hangs below it.
        final at = Offset(
          rect.left + random.nextDouble() * rect.width,
          rect.top + random.nextDouble() * (rect.height + 12),
        );
        // Each tap a pointer of its own, as a platform numbers them.
        Future<TestGesture> land() async {
          final finger = await tester.createGesture(pointer: _pointer++);
          await finger.down(at, timeStamp: now());
          return finger;
        }

        var finger = await land();
        final taps = random.nextInt(3);
        for (var i = 0; i < taps; i++) {
          await finger.up(timeStamp: now());
          await frames(2);
          finger = await land();
        }
        log.add('a finger lands at $at after $taps taps');
        fingers.add(finger);
      case 4 || 5 || 6 when fingers.isNotEmpty:
        final finger = fingers[random.nextInt(fingers.length)];
        final by = Offset(
          (random.nextDouble() - 0.5) * 50,
          (random.nextDouble() - 0.5) * 20,
        );
        log.add('a finger moves by ${by * 4}');
        for (var i = 0; i < 4; i++) {
          await finger.moveBy(by, timeStamp: now());
          await frames(1);
        }
      case 7 || 8 when fingers.isNotEmpty:
        log.add('a finger lifts');
        await fingers
            .removeAt(random.nextInt(fingers.length))
            .up(timeStamp: now());
      case 9:
        controller.text = words(random.nextInt(60));
        log.add('text of ${controller.text.length}');
      case 10:
        final length = random.nextInt(40);
        controller.value = TextEditingValue(
          text: words(length),
          selection: TextSelection(
            baseOffset: random.nextInt(length + 1),
            extentOffset: random.nextInt(length + 1),
          ),
        );
        log.add('value $length ${controller.selection}');
      case 11 when tester.testTextInput.hasAnyClients:
        final length = random.nextInt(40);
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: words(length),
            selection: TextSelection.collapsed(offset: length),
          ),
        );
        log.add('typed $length');
      case 12:
        final key = [
          LogicalKeyboardKey.arrowLeft,
          LogicalKeyboardKey.arrowRight,
          LogicalKeyboardKey.backspace,
          LogicalKeyboardKey.tab,
          LogicalKeyboardKey.escape,
        ][random.nextInt(5)];
        final shift = random.nextBool();
        if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(key);
        if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        log.add('${key.keyLabel}${shift ? ' with shift' : ''}');
      case 13:
        state.change(() {
          if (random.nextBool()) {
            state.enabled = !state.enabled;
          } else {
            state.readOnly = !state.readOnly;
          }
          log.add('enabled ${state.enabled} readOnly ${state.readOnly}');
        });
      case 14:
        state.change(() {
          state
            ..scale = [1.0, 2.0, 3.1][random.nextInt(3)]
            ..line = [null, null, 3.0][random.nextInt(3)];
          log.add('scale ${state.scale} line ${state.line}');
        });
      case 15:
        state.change(() {
          state.direction = state.direction == .ltr ? .rtl : .ltr;
          log.add('${state.direction}');
        });
      case 16:
        state.change(() {
          state.shown = !state.shown;
          log.add('shown ${state.shown}');
        });
      case 17 when random.nextInt(3) == 0:
        state.change(() {
          state.key++;
          log.add('a new key');
        });
      default:
        await frames(30);
    }
    await frames(1 + random.nextInt(9));
  }
  for (final finger in fingers) {
    await finger.up(timeStamp: now());
  }
  log.add('all lets go');
  await frames(60);
  FocusManager.instance.primaryFocus?.unfocus();
  await frames(60);
  await tester.settleMotion();
  expect(tester.takeException(), isNull);
}

void main() {
  for (final kind in _Kind.values) {
    testWidgets('a ${kind.name} whose text, state and place change under '
        'fingers and keys keeps going', (tester) async {
      for (var seed = 0; seed < _seeds; seed++) {
        MotionClock.debugReset();
        await tester.pumpWidget(const SizedBox());
        try {
          await _walk(tester, kind, seed);
        } on TestFailure catch (failure) {
          fail('$defaultTargetPlatform, seed $seed: ${failure.message}');
        }
      }
    }, variant: const TargetPlatformVariant({.iOS, .android, .macOS}));
  }
}
