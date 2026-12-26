import 'dart:math';

import 'package:apple_liquid_glass/motion/input.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a press in the reach of a body hits the nearest point the body '
      'holds, and one past it hits nothing', () {
    const reach = PressReach(minimumHit: Size(44, 44));
    final random = Random(7);
    for (var i = 0; i < 2000; i++) {
      final body =
          Offset(random.nextDouble() * 100, random.nextDouble() * 100) &
          Size(4 + random.nextDouble() * 60, 4 + random.nextDouble() * 60);
      final position =
          body.center +
          Offset(random.nextDouble() - 0.5, random.nextDouble() - 0.5) * 80;
      final reason = '$body $position';
      final hit = reach.hitPoint(body, position);
      if (!reach.hitRect(body).contains(position)) {
        expect(hit, isNull, reason: reason);
        continue;
      }
      expect(body.contains(hit!), isTrue, reason: reason);
      final away = Offset(
        max(0, max(body.left - position.dx, position.dx - body.right)),
        max(0, max(body.top - position.dy, position.dy - body.bottom)),
      );
      expect(
        (hit - position).distance,
        closeTo(away.distance, 2 * precisionErrorTolerance),
        reason: reason,
      );
    }
  });
}
