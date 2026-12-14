import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('pumpMotionFrames pumps the frames it is given and returns '
      'while the motion still moves', (tester) async {
    late StateSetter set;
    var on = false;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: GlassTestScope(
          child: Center(
            child: StatefulBuilder(
              builder: (context, setState) {
                set = setState;
                return GlassSwitch(value: on, onChanged: (_) {});
              },
            ),
          ),
        ),
      ),
    );
    set(() => on = true);
    final start = tester.binding.clock.now();
    await tester.pumpMotionFrames(3);
    expect(tester.binding.clock.now().difference(start), glassPumpStep * 3);
    expect(MotionClock.instance.isSettled, isFalse);
    expect(await tester.settleMotion(), greaterThan(1));
  });
}
