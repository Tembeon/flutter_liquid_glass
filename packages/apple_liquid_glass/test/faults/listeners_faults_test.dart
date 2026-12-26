import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // What an app listens to, each with a change that tells its listeners.
  final value = MotionValue<double>(0);
  final source = MotionValue<double>(0);
  final selection = MotionSelection(() => source.value * 2);
  final notified = <String, (Listenable Function(), Future<void> Function())>{
    'a MotionValue': (() => value, () async => value.target = value.target + 1),
    'a MotionSelection': (
      () => selection,
      () async => source.target = source.target + 1,
    ),
  };

  for (final MapEntry(key: name, value: (listenable, change))
      in notified.entries) {
    testWidgets('a listener of $name that takes its neighbour away is the '
        'last to be told, as of a ChangeNotifier', (tester) async {
      final told = <String>[];
      late final VoidCallback neighbour;
      void first() {
        told.add('first');
        listenable().removeListener(neighbour);
      }

      neighbour = () => told.add('neighbour');
      void last() => told.add('last');
      listenable()
        ..addListener(first)
        ..addListener(neighbour)
        ..addListener(last);
      addTearDown(() {
        listenable()
          ..removeListener(first)
          ..removeListener(last);
      });
      await change();
      await tester.pumpMotionFrames(3);
      expect(told, contains('last'));
      expect(told, isNot(contains('neighbour')));
      await tester.settleMotion();
    });
  }

  testWidgets("a listener of a zone's states that throws or takes its "
      'neighbour away leaves the others and the touch', (tester) async {
    final zones = InputZonesController<int>();
    addTearDown(zones.dispose);
    final frames = ValueNotifier(0);
    addTearDown(frames.dispose);
    final told = <String>[];
    var taps = 0;
    final interactions = [PressInteraction(onTap: (_) => taps++)];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: InputZones<int>(
            controller: zones,
            frames: frames,
            frameOf: (_) => const InputZoneFrame(Rect.fromLTWH(0, 0, 100, 100)),
            zones: [InputZone(id: 0, interactions: interactions)],
            child: const SizedBox(width: 100, height: 100),
          ),
        ),
      ),
    );
    final states = zones.states(0);
    void neighbour() => told.add('neighbour');
    void failing() {
      told.add('failing');
      states.removeListener(neighbour);
      throw StateError('a listener');
    }

    void last() => told.add('last ${states.value.length}');
    states
      ..addListener(failing)
      ..addListener(neighbour)
      ..addListener(last);
    await tester.tapAt(tester.getCenter(find.byType(InputZones<int>)));
    expect(tester.takeException(), isNotNull);
    await tester.pumpMotionFrames(2);
    expect(told, ['failing', 'last 1', 'failing', 'last 0']);
    expect(taps, 1);
    await tester.tapAt(tester.getCenter(find.byType(InputZones<int>)));
    expect(tester.takeException(), isNotNull);
    expect(taps, 2);
  });
}
