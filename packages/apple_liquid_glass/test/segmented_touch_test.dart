import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device_time.dart';
import 'support/list_host.dart';

/// A gesture that waits for a pointer, and whether it got it.
final class _Next() extends GestureArenaMember {
  bool? won;

  @override
  void acceptGesture(int pointer) => won = true;

  @override
  void rejectGesture(int pointer) => won = false;
}

Widget _host({required bool scrolls}) {
  final control = GlassSegmentedControl<int>(
    value: 0,
    onChanged: (_) {},
    segments: [
      for (var i = 0; i < 4; i++) GlassSegment(value: i, label: Text('$i')),
    ],
  );
  return listHost(
    scrolls ? ListView(children: [control]) : Center(child: control),
  );
}

void main() {
  var pointer = 77;
  for (final scrolls in [true, false]) {
    for (final end in ['lifted', 'cancelled']) {
      testWidgets('a touch on a segment, held a while and $end, '
          '${scrolls ? 'in a scroll view, ' : ''}leaves its pointer to the '
          'next gesture', (tester) async {
        await tester.pumpWidget(_host(scrolls: scrolls));
        final arena = GestureBinding.instance.gestureArena;
        for (final held in [0, 16, 100, 700]) {
          pointer++;
          final finger = await tester.startGesture(
            tester.getCenter(find.text('2')),
            pointer: pointer,
          );
          await tester.pump(Duration(milliseconds: held));
          await (end == 'lifted' ? finger.up() : finger.cancel());
          await tester.pump();

          final next = _Next();
          final entry = arena.add(pointer, next);
          arena.close(pointer);
          await tester.pump();
          expect(next.won, isTrue, reason: 'held $held ms');
          entry.resolve(GestureDisposition.rejected);
        }
      });
    }
  }

  testWidgets('a segment pressed again right after a tap holds its lens up '
      'under the finger', (tester) async {
    final now = pinDeviceTime(tester);
    var value = 0;
    late GlassSelectorDetails details;
    await tester.pumpWidget(
      listHost(
        StatefulBuilder(
          builder: (context, setState) => Center(
            child: GlassSegmentedControl<int>(
              value: value,
              onChanged: (to) => setState(() => value = to),
              style: GlassSegmentedControlStyle(
                builder: (context, given) {
                  details = given;
                  return given.items(
                    lens: GlassSelectorLens(details: given),
                  );
                },
              ),
              segments: [
                for (var i = 0; i < 4; i++)
                  GlassSegment(value: i, label: Text('$i')),
              ],
            ),
          ),
        ),
      ),
    );
    final at = tester.getCenter(find.text('2').first);
    final tap = await tester.createGesture();
    await tap.down(at, timeStamp: now());
    await tester.pump(glassPumpStep * 3);
    await tap.up(timeStamp: now());
    await tester.pump(glassPumpStep * 6);
    expect(value, 2);

    final hold = await tester.createGesture();
    await hold.down(at, timeStamp: now());
    await tester.pump(const Duration(milliseconds: 200));
    for (var frame = 0; frame < 40; frame++) {
      await tester.pump(glassPumpStep);
      expect(details.lens.value.lift, greaterThan(0.9), reason: '$frame');
    }
    await hold.up(timeStamp: now());
    await tester.settleMotion();
    expect(details.lens.value.lift, lessThan(GlassFrame.restingLift));
    expect(value, 2);
  });

  for (final springs in [true, false]) {
    testWidgets('the lens goes to the value the app sets without a leap, '
        '${springs ? 'in a spring, ' : ''}however long a finger has rested on '
        'another segment in a scroll view', (tester) async {
      final now = pinDeviceTime(tester);
      for (final held in [20, 60, 100, 126, 144, 153, 162]) {
        var value = 2;
        late StateSetter set;
        GlassSelectorDetails? details;
        await tester.pumpWidget(
          listHost(
            StatefulBuilder(
              key: UniqueKey(),
              builder: (context, setState) {
                set = setState;
                return ListView(
                  children: [
                    GlassSegmentedControl<int>(
                      value: value,
                      onChanged: (_) {},
                      style: GlassSegmentedControlStyle(
                        builder: (context, given) {
                          details = given;
                          return given.items();
                        },
                      ),
                      segments: [
                        for (var i = 0; i < 4; i++)
                          GlassSegment(value: i, label: Text('$i')),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        );
        await tester.settleMotion();
        double lens() => details!.lens.value.rect!.center.dx;
        final segment = tester.getSize(find.byType(ListView)).width / 4;

        final finger = await tester.createGesture();
        await finger.down(
          tester.getCenter(find.text('3')),
          timeStamp: now(),
        );
        for (var t = 0; t < held; t += 9) {
          await tester.pump(const Duration(milliseconds: 9));
        }
        void change() => set(() => value = 0);
        springs ? withSpring(Spring.smooth, change) : change();
        var last = lens();
        for (var i = 0; i < 40; i++) {
          await tester.pump(glassPumpStep);
          expect(
            (lens() - last).abs(),
            lessThan(segment / 4),
            reason: 'held $held ms, frame $i',
          );
          last = lens();
        }
        await finger.up(timeStamp: now());
        await tester.settleMotion();
      }
    });
  }
}
