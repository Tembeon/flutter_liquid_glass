import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart' show alertApp;

enum _Draft() {
  save,
  discard,
}

// The type the analyzer gives an answer, which it does without a type argument
// at the call.
Type _typeOf<T>(Future<T> answer) {
  unawaited(answer);
  return T;
}

// That a switch over the answers and null compiles is the test: it has no
// default.
String _handle(_Draft? answer) => switch (answer) {
  _Draft.save => 'save',
  _Draft.discard => 'discard',
  null => 'cancel',
};

void main() {
  late GlobalKey<NavigatorState> navigator;
  late List<String> log;

  Future<void> start(WidgetTester tester) async {
    GlassTestWindows.iPhone.apply(tester);
    navigator = GlobalKey<NavigatorState>();
    log = [];
    await tester.pumpWidget(alertApp(navigator));
  }

  void ask({
    List<GlassAlertAction<_Draft>>? actions,
    bool anchored = false,
    GlassAlertStyle? style,
  }) {
    final given =
        actions ??
        [
          GlassAlertAction(
            value: _Draft.save,
            onPressed: () => log.add('onSave'),
            child: const Text('Save'),
          ),
          const GlassAlertAction(
            value: _Draft.discard,
            destructive: true,
            child: Text('Discard'),
          ),
          GlassAlertCommand(
            onPressed: () => log.add('onHelp'),
            child: const Text('Help'),
          ),
          GlassAlertCancel(
            onPressed: () => log.add('onCancel'),
            child: const Text('Cancel'),
          ),
        ];
    final context = navigator.currentContext!;
    const title = Text('Save the draft?');
    unawaited(
      (anchored
              ? showGlassActionSheet(
                  context: context,
                  title: title,
                  anchor: const GlassAnchor.rect(
                    Rect.fromLTWH(100, 300, 100, 44),
                  ),
                  actions: given,
                )
              : showGlassAlert(
                  context: context,
                  title: title,
                  actions: given,
                  style: style,
                ))
          .then((answer) => log.add(_handle(answer))),
    );
  }

  testWidgets('an alert has the type of its values, whatever stands beside '
      'them', (tester) async {
    await start(tester);
    final context = navigator.currentContext!;
    const title = Text('Title');
    const cancel = GlassAlertCancel(child: Text('Cancel'));
    final command = GlassAlertCommand(
      onPressed: () {},
      child: const Text('Act'),
    );
    expect(
      [
        _typeOf(
          showGlassAlert(
            context: context,
            title: title,
            actions: const [
              cancel,
              GlassAlertAction(value: _Draft.save, child: Text('Save')),
            ],
          ),
        ),
        _typeOf(
          showGlassAlert(
            context: context,
            title: title,
            actions: [
              command,
              for (final name in ['One', 'Two'])
                GlassAlertAction(value: name, child: Text(name)),
              cancel,
            ],
          ),
        ),
        _typeOf(
          showGlassActionSheet(
            context: context,
            title: title,
            actions: [
              const .new(value: true, child: Text('Yes')),
              const .new(value: false, destructive: true, child: Text('No')),
              cancel,
            ],
          ),
        ),
        _typeOf(
          showGlassAlert(
            context: context,
            title: title,
            actions: const [GlassAlertAction(value: 1, child: Text('OK'))],
          ),
        ),
        _typeOf(
          glassAlertRoute(
            context: context,
            title: title,
            actions: const [
              GlassAlertAction(value: _Draft.save, child: Text('Save')),
              cancel,
            ],
          ).popped,
        ),
      ],
      [
        _typeOf(Future<_Draft?>.value()),
        _typeOf(Future<String?>.value()),
        _typeOf(Future<bool?>.value()),
        _typeOf(Future<int?>.value()),
        _typeOf(Future<_Draft?>.value()),
      ],
    );
    navigator.currentState!.popUntil((route) => route.isFirst);
    await tester.settleMotion();
  });

  testWidgets('the action chosen answers with its value, then runs its '
      'onPressed; the others run none', (tester) async {
    await start(tester);
    for (final (button, told) in [
      ('Save', ['save', 'onSave']),
      ('Discard', ['discard']),
      ('Help', ['cancel', 'onHelp']),
      ('Cancel', ['cancel', 'onCancel']),
    ]) {
      ask();
      await tester.settleMotion();
      await tester.tap(find.text(button));
      await tester.settleMotion();
      expect(log, told, reason: button);
      log.clear();
    }
  });

  testWidgets('every way out without a choice answers null and runs the cancel '
      "action's onPressed", (tester) async {
    await start(tester);
    for (final (anchored, close) in <(bool, Future<void> Function())>[
      (false, () => tester.sendKeyEvent(LogicalKeyboardKey.escape)),
      (false, () => navigator.currentState!.maybePop()),
      (false, () async => navigator.currentState!.pop()),
      (true, () => tester.tapAt(const Offset(20, 800))),
    ]) {
      ask(anchored: anchored);
      await tester.settleMotion();
      await close();
      await tester.settleMotion();
      expect(find.text('Save the draft?'), findsNothing);
      expect(log, ['cancel', 'onCancel']);
      log.clear();
    }
  });

  testWidgets('a Navigator.pop with a value answers with it and runs no '
      'onPressed', (tester) async {
    await start(tester);
    ask();
    await tester.settleMotion();
    navigator.currentState!.pop(_Draft.save);
    await tester.settleMotion();
    expect(log, ['save']);
  });

  testWidgets('the chosen action runs its onPressed though what enabled it is '
      'gone by then', (tester) async {
    await start(tester);
    final named = ValueNotifier(true);
    addTearDown(named.dispose);
    unawaited(
      showGlassAlert(
        context: navigator.currentContext!,
        title: const Text('New album'),
        actions: [
          GlassAlertAction(
            value: true,
            enabledListenable: named,
            onPressed: () => log.add('onCreate'),
            child: const Text('Create'),
          ),
        ],
      ).then((_) => named.value = false),
    );
    await tester.settleMotion();
    await tester.tap(find.text('Create'));
    await tester.settleMotion();
    expect(named.value, isFalse);
    expect(log, ['onCreate']);
  });

  testWidgets("a builder that chooses an action of another alert's type is "
      'told what the alert answers with', (tester) async {
    await start(tester);
    late GlassAlertDetails details;
    ask(
      style: GlassAlertStyle(
        builder: (context, given) {
          details = given;
          return given.title!;
        },
      ),
    );
    await tester.settleMotion();
    expect(
      () => details.onChosen(
        const GlassAlertAction(value: 'save', child: Text('Save')),
      ),
      throwsA(
        isAssertionError.having(
          (error) => '${error.message}',
          'message',
          contains('The alert answers with a _Draft'),
        ),
      ),
    );
    expect(log, isEmpty);
    navigator.currentState!.pop();
    await tester.settleMotion();
  });
}
