import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/matched_identity.dart'
    show debugMatchedIdentities;
import 'package:apple_liquid_glass/src/kinesis/widgets/source.dart'
    show MotionSourceInternal;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _first = Rect.fromLTWH(10, 20, 30, 40);
const _second = Rect.fromLTWH(100, 200, 50, 60);

Widget _boxes(
  MotionSource source, {
  required bool first,
  required bool second,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      if (first)
        Positioned.fromRect(
          key: const ValueKey('first'),
          rect: _first,
          child: MotionSourceBox(
            source: source,
            child: const ColoredBox(color: Color(0xFF00FF00)),
          ),
        ),
      if (second)
        Positioned.fromRect(
          key: const ValueKey('second'),
          rect: _second,
          child: MotionSourceBox(
            source: source,
            child: const ColoredBox(color: Color(0xFF0000FF)),
          ),
        ),
    ],
  ),
);

void main() {
  testWidgets('of two boxes showing one source the later answers where it '
      'is, and the other once the later leaves', (tester) async {
    final source = MotionSource();
    await tester.pumpWidget(_boxes(source, first: true, second: true));
    expect(source.geometry?.rect, _second);
    await tester.pumpWidget(_boxes(source, first: true, second: false));
    expect(source.geometry?.rect, _first);
    await tester.pumpWidget(_boxes(source, first: false, second: false));
    expect(source.geometry, isNull);
  });

  testWidgets('a hold taken before any box shows the source hides the box '
      'that comes later, and the source leaves nothing behind', (
    tester,
  ) async {
    final source = MotionSource();
    final release = source.lease();
    expect(source.isHidden, isTrue);
    await tester.pumpWidget(_boxes(source, first: true, second: false));
    final box = find.byType(MotionSourceBox);
    final owner = tester.renderObject(box).owner!;
    expect(tester.renderObject(box), paintsNothing);
    expect(source.geometry?.rect, _first);
    release();
    release();
    expect(source.isHidden, isFalse);
    await tester.pump();
    expect(tester.renderObject(box), isNot(paintsNothing));
    await tester.pumpWidget(_boxes(source, first: false, second: false));
    await tester.pump();
    expect(debugMatchedIdentities(owner), 0);
  });
}
