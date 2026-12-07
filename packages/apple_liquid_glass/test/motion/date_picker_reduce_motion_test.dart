import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/kinesis/testing.dart';
import 'package:apple_liquid_glass/src/motions/date_picker_motion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an overlay opened without Reduce Motion still reads open once the '
      'setting turns on, and the close fades it from where it stands', () {
    final m = DatePickerMotion(clock: ManualMotionClock())..open(0);
    m.advance(1.5);
    expect(m.progress, closeTo(1, 1e-3));

    m.traits = const MotionTraits(reduceMotion: true);
    expect(m.progress, closeTo(1, 1e-3));
    expect(m.isOpen, isTrue);

    m.close(1.5);
    const start = 1.5 + DatePickerTuning.closeDelay;
    m.advance(start + 0.05);
    expect(m.progress, inExclusiveRange(0.5, 1));
    expect(m.scale, 1);
    m.advance(start + DatePickerTuning.reducedMotionDuration + 0.05);
    expect(m.progress, closeTo(0, 1e-3));
    expect(m.isClosed, isTrue);
  });
}
