import 'dart:async';
import 'dart:math';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'conformance/harness.dart';
import 'conformance/registry.dart';
import 'motion/fixtures/frames.dart';
import 'support/device_time.dart';

/// The controls of the package that show where they stand in the page itself:
/// a menu or a picker over it is its own, and a text field's caret Flutter's.
final _controls = [
  for (final entry in registry)
    if (!entry.presents &&
        entry.kind != Kind.textInput &&
        !entry.id.startsWith('reference') &&
        !entry.id.startsWith('GlassSearchField') &&
        !entry.id.contains('atePicker'))
      entry,
];

/// What a run saw: the frames asked for out of sight, and the pixels of the
/// page once it is back in sight and at rest, with where a wheel stood in both.
typedef _Seen = ({
  int asked,
  Uint8List back,
  Uint8List rest,
  List<double> offsets,
});

final Finder _wheel = find.byWidgetPredicate((widget) => widget is Scrollable);

Future<Uint8List> _pixels(WidgetTester tester, GlobalKey key) async {
  final pixels = await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final bytes = await image.toByteData();
    image.dispose();
    return bytes!.buffer.asUint8List();
  });
  return pixels!;
}

Future<_Seen> _run(
  WidgetTester tester,
  Entry entry,
  int seed, {
  required bool hides,
  required bool ticks,
}) async {
  MotionClock.debugReset();
  // As on a device, the clock counts the time it sleeps out of sight.
  final now = pinDeviceTime(tester);
  final random = Random(seed);
  final key = GlobalKey();
  final control = SizedBox(
    width: entry.width,
    height: entry.height,
    child: entry.build(Probe(), enabled: true),
  );
  Widget app({required bool hidden}) => GlassTestApp(
    key: ValueKey((seed, hides)),
    home: Offstage(
      offstage: hidden,
      child: TickerMode(
        enabled: !hidden,
        child: RepaintBoundary(
          key: key,
          // The glow at the end of a list on Android is Flutter's: out of sight
          // it stays in the phase it was in, and fades once it is back.
          child: ScrollConfiguration(
            behavior: const ScrollBehavior().copyWith(overscroll: false),
            child: Center(child: control),
          ),
        ),
      ),
    ),
  );
  await tester.pumpWidget(app(hidden: false));
  await tester.pump(frame);
  final box = tester.getRect(find.byWidget(control));
  final finger = await tester.startGesture(
    seed.isEven
        ? box.center
        : box.topLeft +
              Offset(
                random.nextDouble() * box.width,
                random.nextDouble() * box.height,
              ),
  );
  final moves = random.nextInt(8);
  for (var i = 0; i < moves; i++) {
    await tester.pump(frame);
    await finger.moveBy(
      Offset(random.nextDouble() * 30 - 5, random.nextDouble() * 20 - 8),
      timeStamp: now(),
    );
  }
  await finger.up(timeStamp: now());
  await pumpFrames(tester, 1 + random.nextInt(4));
  await tester.pumpWidget(app(hidden: hides));
  // What a command published before, and the mute itself, take a frame.
  await pumpFrames(tester, 2);
  var asked = 0;
  final away = 1 + random.nextInt(20);
  for (var i = 0; i < away; i++) {
    if (tester.binding.hasScheduledFrame) asked++;
    await tester.pump(frame);
  }
  await tester.pumpWidget(app(hidden: false));
  // Flutter's tickers and a VisibleTickerMode go on a frame after they are
  // back in sight; a motion of the package in the frame that shows it.
  if (ticks) await pumpFrames(tester, 2);
  final offsets = <double>[];
  void look() {
    if (_wheel.evaluate().isEmpty) return;
    offsets.add(tester.state<ScrollableState>(_wheel.first).position.pixels);
  }

  look();
  final back = await _pixels(tester, key);
  await pumpFrames(tester, 150);
  look();
  final rest = await _pixels(tester, key);
  await tester.pumpWidget(const SizedBox());
  return (asked: asked, back: back, rest: rest, offsets: offsets);
}

void main() {
  for (final entry in _controls) {
    // A glide of Flutter's ends in the first frame within its tolerance of
    // where it heads, and out of sight there are none: a wheel may rest a few
    // hundredths of a point apart.
    final glides = entry.id.contains('Picker') || entry.id.contains('Wheel');
    final ticks = glides || entry.id == 'GlassActivityIndicator';
    testWidgets('${entry.id} hidden in the middle of its motion asks for no '
        'frame there, and comes back where it would be', (tester) async {
      for (var seed = 0; seed < 4; seed++) {
        final hidden = await _run(
          tester,
          entry,
          seed,
          hides: true,
          ticks: ticks,
        );
        final shown = await _run(
          tester,
          entry,
          seed,
          hides: false,
          ticks: ticks,
        );
        expect(hidden.asked, 0, reason: 'seed $seed');
        if (glides) {
          expect(hidden.offsets, hasLength(2));
          for (final (i, offset) in shown.offsets.indexed) {
            expect(hidden.offsets[i], closeTo(offset, MotionRest.length));
          }
          continue;
        }
        bool same(Uint8List a, Uint8List b) => listEquals(a, b);
        expect(same(hidden.back, shown.back), isTrue, reason: 'seed $seed');
        expect(same(hidden.rest, shown.rest), isTrue, reason: 'seed $seed');
      }
    });
  }

  for (final frames in const [2, 3, 4, 5]) {
    testWidgets(
      "a bar's glass stilled $frames frames after a push is read by a "
      'screen reader as it stands from then on',
      (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final navigator = GlobalKey<NavigatorState>();
        final still = ValueNotifier(false);
        addTearDown(still.dispose);
        Widget page(String name) => GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: Text(name),
            trailing: [GlassBarItem(label: Text('Do $name'), onPressed: () {})],
          ),
          child: const SizedBox.expand(),
        );
        await tester.pumpWidget(
          GlassTestApp(
            home: ValueListenableBuilder(
              valueListenable: still,
              builder: (_, still, child) =>
                  TickerMode(enabled: !still, child: child!),
              child: Navigator(
                key: navigator,
                onGenerateRoute: (_) =>
                    GlassPageRoute<void>(builder: (_) => page('home')),
              ),
            ),
          ),
        );
        await tester.settleMotion();
        unawaited(
          navigator.currentState!.push(
            GlassPageRoute<void>(builder: (_) => page('next')),
          ),
        );
        for (var i = 0; i < frames; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        still.value = true;
        // Flutter asserts that what is read was built for it.
        await tester.pump(glassPumpStep);
        still.value = false;
        await tester.settleMotion();
        expect(find.semantics.byLabel('Do next'), findsOne);
      },
    );
  }
}
