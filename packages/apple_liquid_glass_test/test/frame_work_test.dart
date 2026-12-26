import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A box that fades in and out for as long as it is in the tree.
class const _Pulse() extends StatefulWidget {
  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState() extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: FadeTransition(
      opacity: _pulse,
      child: const ColoredBox(
        color: Color(0xFF0A84FF),
        child: SizedBox.square(dimension: 40),
      ),
    ),
  );
}

/// A slider over five buttons, whose whole page builds again as it moves.
class const _Page() extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState() extends State<_Page> {
  var _level = 0.2;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      GlassSlider(
        value: _level,
        onChanged: (level) => setState(() => _level = level),
      ),
      for (var i = 0; i < 5; i++)
        GlassButton(onPressed: () {}, child: Text('Button $i')),
    ],
  );
}

Future<TestFailure> _failure(Future<void> Function() check) async {
  try {
    await check();
  } on TestFailure catch (failure) {
    return failure;
  }
  fail('the check passed');
}

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('a page at rest passes, once its motion has run out', (
    tester,
  ) async {
    await tester.pumpWidget(const GlassTestApp(home: _Page()));
    await tester.tap(find.text('Button 1'));
    await tester.expectFramesRest();
    expect(debugOnRebuildDirtyWidget, isNull);
    expect(debugOnProfilePaint, isNull);
  });

  testWidgets('a screen at rest passes when it is watched for all of the '
      'time given', (tester) async {
    await tester.pumpWidget(const GlassTestApp(home: _Page()));
    await tester.expectFramesRest();
    await tester.expectFramesRest(watch: const Duration(seconds: 10));
  });

  testWidgets('an animation that never ends fails, and the failure names the '
      'layer it paints', (tester) async {
    await tester.pumpWidget(const GlassTestApp(home: Center(child: _Pulse())));
    final failure = await _failure(tester.expectFramesRest);
    expect(failure.message, contains('120 frames in the last 2.0 s'));
    expect(failure.message, contains('RepaintBoundary'));
    expect(failure.message, contains('_Pulse'));
    expect(debugOnProfilePaint, isNull);
  });

  testWidgets('an animation that shows nothing is told from one that does', (
    tester,
  ) async {
    final hidden = AnimationController(
      vsync: tester,
      duration: const Duration(seconds: 1),
    );
    addTearDown(hidden.dispose);
    await tester.pumpWidget(const GlassTestApp(home: SizedBox()));
    hidden.repeat().ignore();
    final failure = await _failure(tester.expectFramesRest);
    expect(failure.message, contains('built and painted nothing'));
    hidden.stop();
  });

  testWidgets('an activity indicator passes at the rate of its steps and '
      'fails at rest', (tester) async {
    await tester.pumpWidget(
      const GlassTestApp(home: Center(child: GlassActivityIndicator())),
    );
    await tester.expectFramesRest(framesPerSecond: 20);
    final failure = await _failure(tester.expectFramesRest);
    expect(failure.message, contains('GlassActivityIndicator'));
  });

  testWidgets('a focused field passes at the rate of its caret', (
    tester,
  ) async {
    await tester.pumpWidget(
      const GlassTestApp(home: Center(child: GlassTextField())),
    );
    await tester.tap(find.byType(GlassTextField));
    await tester.expectFramesRest(framesPerSecond: 9);
    await _failure(() => tester.expectFramesRest(framesPerSecond: 8));
  });

  testWidgets('a drag counts what it builds again and names where from', (
    tester,
  ) async {
    await tester.pumpWidget(const GlassTestApp(home: _Page()));
    await tester.settleMotion();
    final work = await tester.watchFrameWork(
      () => tester.setGlassSlider(find.byType(GlassSlider), 0.8),
    );
    expect(work.frames, greaterThan(10));
    expect(work.mostRebuilt, greaterThan(100), reason: '$work');
    expect(work.rebuiltFrom.keys, contains(startsWith('_Page')));
    expect(tester.widget<GlassSlider>(find.byType(GlassSlider)).value, 0.8);
  });

  testWidgets('an action that pumps no frame is told to, and counts once it '
      'does', (tester) async {
    var on = false;
    await tester.pumpWidget(
      GlassTestApp(
        home: StatefulBuilder(
          builder: (context, setState) => Center(
            child: GlassSwitch(
              value: on,
              onChanged: (value) => setState(() => on = value),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    Future<void> tap() => tester.tap(find.byType(GlassSwitch));
    final failure = await _failure(() => tester.watchFrameWork(tap));
    expect(failure.message, contains('await tester.settleMotion()'));
    final work = await tester.watchFrameWork(() async {
      await tap();
      await tester.settleMotion();
    });
    expect(work.frames, greaterThan(5));
  });
}
