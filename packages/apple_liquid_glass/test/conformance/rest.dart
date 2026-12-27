import 'dart:async';

import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

/// Nothing an entry shows asks for a frame or wakes the app by a timer while
/// nothing happens: at rest, with the focus on it and with its overlay up. A
/// caret blinks for as long as text has the focus, so text is not looked at
/// then.
Future<void> checkRests(WidgetTester tester, Entry entry) => _heard((
  wakes,
) async {
  final probe = await pumpEntry(tester, entry);
  await _expectRest(tester, wakes, 'at rest');
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  if (!_takesText) await _expectRest(tester, wakes, 'focused');
  if (!entry.presents) return;
  FocusManager.instance.primaryFocus?.unfocus();
  await present(tester, entry, probe);
  if (!_takesText) await _expectRest(tester, wakes, 'presented');
});

/// Nothing an entry shows asks for a frame or wakes the app by a timer while
/// no one can see it: with the app in the background, text with the focus
/// included, and under a page that covers it.
Future<void> checkRestsUnseen(WidgetTester tester, Entry entry) => _heard((
  wakes,
) async {
  await pumpEntry(tester, entry);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pumpMotionFrames(entryFrames);
  const leaving = [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ];
  leaving.forEach(tester.binding.handleAppLifecycleStateChanged);
  await _expectRest(tester, wakes, 'in the background');
  [
    ...leaving.reversed.skip(1),
    AppLifecycleState.resumed,
  ].forEach(tester.binding.handleAppLifecycleStateChanged);
  tester
      .state<NavigatorState>(find.byType(Navigator).first)
      .push(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => const ColoredBox(color: Color(0xFFFFFFFF)),
        ),
      )
      .ignore();
  await _expectRest(tester, wakes, 'under a page');
});

bool get _takesText =>
    FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<EditableText>() !=
    null;

const _step = Duration(milliseconds: 10);

Future<void> _expectRest(
  WidgetTester tester,
  Set<String> wakes,
  String when,
) async {
  Future<int> frames(Duration time) async {
    var frames = 0;
    for (var past = Duration.zero; past < time; past += _step) {
      await tester.binding.delayed(_step);
      if (!tester.binding.hasScheduledFrame) continue;
      await tester.pump();
      frames++;
    }
    return frames;
  }

  // What ends by itself, as a wait before a bubble goes, ends first.
  await frames(const Duration(seconds: 4));
  wakes.clear();
  final drawn = await frames(const Duration(seconds: 2));
  if (drawn > 0) throw TestFailure('it draws $drawn frames in 2 s $when');
  if (wakes.isNotEmpty) {
    throw TestFailure('a timer of ${wakes.first} wakes the app $when');
  }
}

/// Runs [body] with where the timers that ran were set. Flutter's own are left
/// out: its caret blinks on a timer in the background too.
Future<void> _heard(Future<void> Function(Set<String> wakes) body) {
  final wakes = <String>{};
  return runZoned(
    () => body(wakes),
    zoneSpecification: ZoneSpecification(
      createTimer: (self, parent, zone, duration, run) {
        final by = _setBy(StackTrace.current);
        return parent.createTimer(zone, duration, () {
          if (by != null) wakes.add(by);
          run();
        });
      },
      createPeriodicTimer: (self, parent, zone, period, run) {
        final by = _setBy(StackTrace.current);
        return parent.createPeriodicTimer(zone, period, (timer) {
          if (by != null) wakes.add(by);
          run(timer);
        });
      },
    ),
  );
}

final _library = RegExp(r'\((.+?\.dart)');

// The library that set the timer [stack] was taken in, or null for one of
// Flutter or of a test.
String? _setBy(StackTrace stack) {
  for (final line in '$stack'.split('\n').skip(1)) {
    final library = _library.firstMatch(line)?.group(1);
    if (library == null ||
        library.startsWith('dart:') ||
        library.endsWith('/conformance/rest.dart')) {
      continue;
    }
    return library.startsWith('package:flutter/') ||
            library.startsWith('package:flutter_test/') ||
            library.startsWith('package:fake_async/')
        ? null
        : library.split('/').last;
  }
  return null;
}
