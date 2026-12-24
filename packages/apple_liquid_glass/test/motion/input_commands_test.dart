import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class const _Toggle() extends Intent;

const _keys = {SingleActivator(LogicalKeyboardKey.keyS, meta: true): _Toggle()};

Future<bool> _press(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
  final handled = await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
  return handled;
}

void main() {
  test('the commands describe their keys for the inspector', () {
    final described = const InputCommands(
      shortcuts: {SingleActivator(LogicalKeyboardKey.keyA): _Toggle()},
      child: SizedBox(),
    ).toStringDeep();
    expect(described, contains('shortcuts:'));
    expect(described, isNot(contains('actions:')));
  });

  testWidgets('a key reaches the innermost part that answers its intent, and '
      'goes on to the part above where the inner one has no action', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final heard = <String>[];
    Action<Intent> action(String name) => CallbackAction<_Toggle>(
      onInvoke: (_) {
        heard.add(name);
        return null;
      },
    );
    Future<void> pump({required bool innerAnswers}) => tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => InputCommands(
          shortcuts: _keys,
          actions: {_Toggle: action('outer')},
          child: InputCommands(
            actions: {if (innerAnswers) _Toggle: action('inner')},
            child: Focus(focusNode: focus, child: const SizedBox()),
          ),
        ),
      ),
    );

    await pump(innerAnswers: true);
    focus.requestFocus();
    await tester.pump();
    expect(await _press(tester), isTrue);
    expect(heard, ['inner']);

    await pump(innerAnswers: false);
    expect(await _press(tester), isTrue);
    expect(heard, ['inner', 'outer']);
  });

  testWidgets('without the focus inside, the keys do nothing', (tester) async {
    var heard = 0;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => InputCommands(
          shortcuts: _keys,
          actions: {
            _Toggle: CallbackAction<_Toggle>(onInvoke: (_) => heard++),
          },
          child: const SizedBox(),
        ),
      ),
    );
    expect(await _press(tester), isFalse);
    expect(heard, 0);
  });

  testWidgets('scope commands answer while the scope itself holds the focus, '
      "after the scope's own handler, and go on answering as a focus scope "
      'with a handler of its own rebuilds', (tester) async {
    final scope = FocusScopeNode();
    addTearDown(scope.dispose);
    var heard = 0;
    var scopeHeard = 0;
    Future<void> pump() => tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => FocusScope(
          node: scope,
          onKeyEvent: (node, event) {
            scopeHeard++;
            return KeyEventResult.ignored;
          },
          child: ScopeCommands(
            shortcuts: _keys,
            actions: {
              _Toggle: CallbackAction<_Toggle>(onInvoke: (_) => heard++),
            },
            child: const SizedBox(),
          ),
        ),
      ),
    );

    await pump();
    scope.requestFocus();
    await tester.pump();
    expect(scope.hasPrimaryFocus, isTrue);
    expect(await _press(tester), isTrue);
    await pump();
    expect(await _press(tester), isTrue);
    expect(heard, 2);
    expect(scopeHeard, greaterThanOrEqualTo(2));
  });

  testWidgets('of two scope commands in one scope the one laid last answers '
      'first, and the other answers once it is gone', (tester) async {
    final scope = FocusScopeNode();
    addTearDown(scope.dispose);
    final heard = <String>[];
    Widget commands(String name) => ScopeCommands(
      key: ValueKey(name),
      shortcuts: _keys,
      actions: {
        _Toggle: CallbackAction<_Toggle>(
          onInvoke: (_) {
            heard.add(name);
            return null;
          },
        ),
      },
      child: const SizedBox(),
    );
    Future<void> pump(List<String> names) => tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => FocusScope(
          node: scope,
          child: Column(children: [for (final name in names) commands(name)]),
        ),
      ),
    );

    await pump(['first', 'second']);
    scope.requestFocus();
    await tester.pump();
    expect(await _press(tester), isTrue);
    await pump(['second']);
    expect(await _press(tester), isTrue);
    await pump([]);
    expect(await _press(tester), isFalse);
    expect(heard, ['second', 'second']);
    expect(scope.onKeyEvent, isNull);
  });

  testWidgets('over a text field a scope answers the keys the field has no use '
      'for', (tester) async {
    final field = FocusNode();
    final text = TextEditingController(text: 'one two');
    addTearDown(field.dispose);
    addTearDown(text.dispose);
    final heard = <LogicalKeyboardKey>[];
    final apple = switch (defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS => true,
      _ => false,
    };
    const letters = [
      LogicalKeyboardKey.keyK,
      LogicalKeyboardKey.keyA,
      LogicalKeyboardKey.keyZ,
      LogicalKeyboardKey.keyC,
    ];
    const plain = [
      LogicalKeyboardKey.f5,
      LogicalKeyboardKey.keyJ,
      LogicalKeyboardKey.backspace,
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.escape,
    ];
    Widget page({required bool answersInText}) => WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: ScopeCommands(
        answersInText: answersInText,
        shortcuts: {
          for (final key in letters)
            SingleActivator(key, meta: apple, control: !apple): _Key(key),
          for (final key in plain) SingleActivator(key): _Key(key),
        },
        actions: {
          _Key: CallbackAction<_Key>(
            onInvoke: (intent) {
              heard.add(intent.key);
              return null;
            },
          ),
        },
        child: EditableText(
          controller: text,
          focusNode: field,
          style: const TextStyle(),
          cursorColor: const Color(0xFF000000),
          backgroundCursorColor: const Color(0xFF000000),
        ),
      ),
    );
    Future<void> press() async {
      final command = apple
          ? LogicalKeyboardKey.metaLeft
          : LogicalKeyboardKey.controlLeft;
      await tester.sendKeyDownEvent(command);
      for (final key in letters) {
        await tester.sendKeyEvent(key);
      }
      await tester.sendKeyUpEvent(command);
      for (final key in plain) {
        await tester.sendKeyEvent(key);
      }
      await tester.pump();
    }

    await tester.pumpWidget(page(answersInText: true));
    field.requestFocus();
    await tester.pump();
    await press();
    expect(heard, [LogicalKeyboardKey.keyK, LogicalKeyboardKey.f5]);

    heard.clear();
    await tester.pumpWidget(page(answersInText: false));
    field.requestFocus();
    await tester.pump();
    await press();
    expect(heard, isEmpty);

    field.unfocus();
    await tester.pump();
    await press();
    expect(heard, [...letters, ...plain]);
  }, variant: TargetPlatformVariant.all());

  testWidgets('what lies around a text field and does not answer now takes no '
      'key from the scope', (tester) async {
    final heard = <String>[];
    final (text, field) = (TextEditingController(), FocusNode());
    addTearDown(text.dispose);
    addTearDown(field.dispose);
    const key = SingleActivator(LogicalKeyboardKey.keyK, control: true);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: ScopeCommands(
          shortcuts: const {key: _Key(LogicalKeyboardKey.keyK)},
          actions: {
            _Key: CallbackAction<_Key>(onInvoke: (_) => heard.add('page')),
          },
          child: InputCommands(
            shortcuts: const {key: _ListKey()},
            actions: {_ListKey: _Disabled()},
            child: EditableText(
              controller: text,
              focusNode: field,
              style: const TextStyle(),
              cursorColor: const Color(0xFF000000),
              backgroundCursorColor: const Color(0xFF000000),
            ),
          ),
        ),
      ),
    );
    field.requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(heard, ['page']);
  });
}

class const _Key(final LogicalKeyboardKey key) extends Intent;

class const _ListKey() extends Intent;

class _Disabled() extends Action<_ListKey> {
  @override
  bool isEnabled(_ListKey intent) => false;

  @override
  void invoke(_ListKey intent) {}
}
