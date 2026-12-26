import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';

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

Presentation<void, M> named<M extends Presented>(Presentation<void, M> old) =>
    Presentation(
      motion: old.motion,
      builder: old.builder,
      semanticsLabel: old.semanticsLabel,
      onVeto: old.onVeto,
    );

const total = MotionText('12', semanticsLabel: 'twelve');

String? spoken(MotionText text) => text.semanticsLabel;

MotionDragLook dragLook(BuildContext context) => MotionDragScope.lookOf(context);
