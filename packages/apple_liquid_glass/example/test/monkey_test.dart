import 'dart:io';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/monkey/monkey.dart';

// Whole apps under random use: the gallery on each of its pages and two apps
// composed of tabs, a split view, pages, sheets over sheets, alerts, menus,
// swipe actions, searches, forms and toasts (support/monkey). A run is drawn
// from its seed, so it does the same every time; a run that breaks an
// invariant is shrunk to its shortest sequence, which the failure prints as
// a line to play again:
//
//   flutter test --enable-impeller --enable-flutter-gpu test/monkey_test.dart
//     --dart-define=MONKEY_REPLAY="0 iOS 1 tap:123 drag:456"
//
// Longer runs take MONKEY_FROM (the first seed), MONKEY_RUNS, MONKEY_STEPS
// (a run's steps), and MONKEY_OUT, a file that gets each new failure as it
// is found while the runs go on, shrunk unless MONKEY_SHRINK is false:
//
//   flutter test --enable-impeller --enable-flutter-gpu test/monkey_test.dart
//     --dart-define=MONKEY_OUT=/tmp/monkey.txt --dart-define=MONKEY_FROM=1000
//     --dart-define=MONKEY_RUNS=500 --dart-define=MONKEY_STEPS=120
const _from = int.fromEnvironment('MONKEY_FROM', defaultValue: 4);
const _runs = int.fromEnvironment('MONKEY_RUNS', defaultValue: 10);
const _steps = int.fromEnvironment('MONKEY_STEPS', defaultValue: 40);
const _replay = String.fromEnvironment('MONKEY_REPLAY');
const _out = String.fromEnvironment('MONKEY_OUT');
const _shrinks = bool.fromEnvironment('MONKEY_SHRINK', defaultValue: true);

// Runs that broke something no shorter test does, each shrunk to its
// shortest: what it holds, and the run.
const _shortest = [
  (
    'a page pushed as the finger on the tab bar leaves its tab does not take '
        'the focus from the tab shown',
    '0 iOS 1 tap:405108198 press:68750129 keyboard:1058477558',
  ),
];

void main() {
  setUp(MotionClock.debugReset);

  if (_replay != '') {
    testWidgets('the replay', (tester) async {
      final failure = await runMonkey(tester, MonkeyRun.parse(_replay));
      if (failure != null) fail('$failure');
    }, timeout: Timeout.none);
    return;
  }

  if (_out != '') {
    testWidgets('$_runs runs from seed $_from', (tester) async {
      final out = File(_out);
      final seen = <String, int>{};
      final watch = Stopwatch()..start();
      void tell(String text) =>
          out.writeAsStringSync('$text\n', mode: FileMode.append, flush: true);
      for (var seed = _from; seed < _from + _runs; seed++) {
        final run = MonkeyRun.of(seed, length: _steps);
        var failure = await runMonkey(tester, run);
        if (failure == null) continue;
        final count = seen.update(
          failure.signature,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
        tell('FAIL seed $seed app ${run.app}: ${failure.signature}\n  $run');
        if (count > 1 || !_shrinks) continue;
        final (shortest, found) = await shrinkMonkey(tester, run, failure);
        failure = found;
        tell('==== seed $seed\n$shortest\n$failure\n====');
      }
      tell(
        'DONE $_runs runs of $_steps steps from $_from in '
        '${watch.elapsed}: $seen',
      );
    }, timeout: Timeout.none);
    return;
  }

  for (final (holds, run) in _shortest) {
    testWidgets(holds, (tester) async {
      final failure = await runMonkey(tester, MonkeyRun.parse(run));
      if (failure != null) fail('$failure');
    });
  }

  for (var seed = _from; seed < _from + _runs; seed++) {
    final run = MonkeyRun.of(seed, length: _steps);
    testWidgets('seed $seed on app ${run.app}', (tester) async {
      final failure = await runMonkey(tester, run);
      if (failure == null) return;
      final (shortest, found) = await shrinkMonkey(tester, run, failure);
      fail('$found\nMONKEY_REPLAY="$shortest"');
    }, timeout: Timeout.none);
  }
}
