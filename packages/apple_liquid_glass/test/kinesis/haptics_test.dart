import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/kinesis/testing.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a haptic scope describes itself for the inspector', () {
    expect(
      const MotionHapticScope(enabled: false, child: SizedBox()).toStringDeep(),
      contains('haptics off'),
    );
  });

  testWidgets('selection haptics throttle at their minimum interval while '
      'impacts play freely', (tester) async {
    const interval = MotionHaptic.selectionMinimumInterval;
    final clock = ManualMotionClock();
    final played = <MotionHaptic>[];
    late BuildContext leafContext;

    await tester.pumpWidget(
      MotionClockScope(
        clock: clock,
        child: MotionHapticScope(
          enabled: true,
          player: _Spy(played),
          child: Builder(
            builder: (context) {
              leafContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    MotionHaptic.selection.play(leafContext);
    clock.advanceTo(interval / 2);
    MotionHaptic.selection.play(leafContext);
    clock.advanceTo(interval - 0.001);
    MotionHaptic.selection.play(leafContext);
    expect(played, [MotionHaptic.selection]);

    clock.advanceTo(interval + 0.001);
    MotionHaptic.selection.play(leafContext);
    expect(played, [MotionHaptic.selection, MotionHaptic.selection]);

    // Impacts and notifications are not throttled.
    MotionHaptic.softImpact.play(leafContext);
    MotionHaptic.rigidImpact.play(leafContext);
    MotionHaptic.success.play(leafContext);
    MotionHaptic.warning.play(leafContext);
    MotionHaptic.error.play(leafContext);
    expect(played.sublist(2), [
      MotionHaptic.softImpact,
      MotionHaptic.rigidImpact,
      MotionHaptic.success,
      MotionHaptic.warning,
      MotionHaptic.error,
    ]);
  });

  testWidgets('without a player, each haptic plays its own platform '
      'feedback, success, warning and error the notification ones', (
    tester,
  ) async {
    final calls = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final clock = ManualMotionClock();
    late BuildContext leafContext;
    await tester.pumpWidget(
      MotionClockScope(
        clock: clock,
        child: Builder(
          builder: (context) {
            leafContext = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    for (final haptic in MotionHaptic.values) {
      haptic.play(leafContext);
      clock.advanceTo(clock.now + 1);
    }
    await tester.pump();
    expect(calls, [
      for (final haptic in MotionHaptic.values)
        switch (haptic) {
          MotionHaptic.selection => 'HapticFeedbackType.selectionClick',
          MotionHaptic.lightImpact ||
          MotionHaptic.softImpact => 'HapticFeedbackType.lightImpact',
          MotionHaptic.mediumImpact => 'HapticFeedbackType.mediumImpact',
          MotionHaptic.heavyImpact ||
          MotionHaptic.rigidImpact => 'HapticFeedbackType.heavyImpact',
          MotionHaptic.success => 'HapticFeedbackType.successNotification',
          MotionHaptic.warning => 'HapticFeedbackType.warningNotification',
          MotionHaptic.error => 'HapticFeedbackType.errorNotification',
        },
    ]);
  });

  testWidgets('a disabled ancestor scope blocks a player below it', (
    tester,
  ) async {
    final clock = ManualMotionClock();
    final played = <MotionHaptic>[];
    late BuildContext leafContext;

    await tester.pumpWidget(
      MotionClockScope(
        clock: clock,
        child: MotionHapticScope(
          enabled: false,
          child: MotionHapticScope(
            enabled: true,
            player: _Spy(played),
            child: Builder(
              builder: (context) {
                leafContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      ),
    );

    MotionHaptic.lightImpact.play(leafContext);
    MotionHaptic.selection.play(leafContext);
    expect(played, isEmpty);
  });

  testWidgets(
    'selection haptics advance with frames while the binding clock sleeps, '
    'given by a scope or not',
    (
      tester,
    ) async {
      for (final scoped in [false, true]) {
        MotionClock.debugReset();
        final played = <MotionHaptic>[];
        late BuildContext leafContext;

        final scope = MotionHapticScope(
          enabled: true,
          player: _Spy(played),
          child: Builder(
            builder: (context) {
              leafContext = context;
              return const SizedBox.shrink();
            },
          ),
        );
        await tester.pumpWidget(
          scoped
              ? MotionClockScope(clock: MotionClock.instance, child: scope)
              : scope,
        );

        MotionHaptic.selection.play(leafContext);
        SchedulerBinding.instance.scheduleFrame();
        await tester.pump(const Duration(milliseconds: 20));
        MotionHaptic.selection.play(leafContext);
        expect(played, [MotionHaptic.selection]);

        SchedulerBinding.instance.scheduleFrame();
        await tester.pump(const Duration(milliseconds: 30));
        MotionHaptic.selection.play(leafContext);
        expect(
          played,
          [MotionHaptic.selection, MotionHaptic.selection],
          reason: 'scoped: $scoped',
        );
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets('a player hears the intensity of an impact and the haptics a '
      'control readies, and a finger landing on a region readies it', (
    tester,
  ) async {
    final spy = _Spy([]);
    late BuildContext leaf;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MotionHapticScope(
          enabled: true,
          player: spy,
          child: Center(
            child: InputRegion(
              interactions: [TapInteraction(onTap: (_) {})],
              child: Builder(
                builder: (context) {
                  leaf = context;
                  return const SizedBox.square(dimension: 40);
                },
              ),
            ),
          ),
        ),
      ),
    );
    MotionHaptic.lightImpact.play(leaf, intensity: 0.85);
    expect(spy.played, [MotionHaptic.lightImpact]);
    expect(spy.intensities, [0.85]);
    MotionHaptic.selection.prepare(leaf);
    expect(spy.prepared, [MotionHaptic.selection]);
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(InputRegion)),
    );
    expect(spy.touches, 1);
    await finger.up();
  });
}

final class _Spy(final List<MotionHaptic> played)
    implements MotionHapticPlayer {
  final List<double> intensities = [];
  final List<MotionHaptic> prepared = [];
  int touches = 0;

  @override
  void touchBegan() => touches++;

  @override
  void prepare(MotionHaptic haptic) => prepared.add(haptic);

  @override
  void play(MotionHaptic haptic, {double intensity = 1}) {
    played.add(haptic);
    intensities.add(intensity);
  }
}
