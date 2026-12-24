import 'package:apple_liquid_glass/motion.dart';

bool leaves(MatchParticipant participant) => participant.leavesWithRoute;

bool boxLeaves(MatchedParticipant participant) => participant.leavesWithRoute;

void open(MotionValue<double> card, void Function(bool finished) ended) {
  withSpring(Spring.snappy, () => card.target = 1, completion: ended);
  withAnimation(
    const TimingCurve.easeOut(),
    () => card.target = 0,
    completion: (finished) => ended(finished),
  );
}
