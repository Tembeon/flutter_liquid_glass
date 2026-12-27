import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/motion/widgets/source.dart'
    show MotionSourceInternal;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A copy draws what stands elsewhere and says nothing of where it is.

const _own = Rect.fromLTWH(10, 20, 30, 40);
const _drawn = Rect.fromLTWH(100, 200, 300, 400);
const _green = ColoredBox(color: Color(0xFF00FF00));

final _boxes = find.byType(ColoredBox);

Widget _twice({
  required Widget child,
  bool own = true,
  bool copied = true,
  bool marked = true,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      if (own)
        Positioned.fromRect(
          key: const ValueKey('own'),
          rect: _own,
          child: child,
        ),
      if (copied)
        Positioned.fromRect(
          key: const ValueKey('copy'),
          rect: _drawn,
          child: marked ? MotionCopy(child: child) : child,
        ),
    ],
  ),
);

void main() {
  testWidgets('a source stands where its own box is, though a copy came later, '
      'and nowhere once that is left alone', (tester) async {
    final source = MotionSource();
    final child = MotionSourceBox(source: source, child: _green);
    await tester.pumpWidget(_twice(child: child, marked: false));
    expect(source.geometry?.rect, _drawn);
    await tester.pumpWidget(_twice(child: child));
    expect(source.geometry?.rect, _own);
    await tester.pumpWidget(_twice(child: child, own: false));
    expect(source.geometry, isNull);
    await tester.pumpWidget(_twice(child: child, copied: false));
    expect(source.geometry?.rect, _own);
  });

  testWidgets('a copy hides with its source while a presentation leases it', (
    tester,
  ) async {
    final source = MotionSource();
    await tester.pumpWidget(
      _twice(
        child: MotionSourceBox(source: source, child: _green),
      ),
    );
    final copy = tester.renderObject(find.byType(MotionSourceBox).last);
    expect(copy, paints..rect());
    final release = source.lease().release;
    expect(copy, paintsNothing);
    release();
    expect(copy, paints..rect());
  });

  testWidgets(
    'a zone of a host in a copy says nothing of where its source is',
    (
      tester,
    ) async {
      final frames = ValueNotifier(0);
      addTearDown(frames.dispose);
      for (final (marked, rect) in [(false, _drawn), (true, null)]) {
        final controller = InputZonesController<int>();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _twice(
            own: false,
            marked: marked,
            child: InputZones<int>(
              key: UniqueKey(),
              controller: controller,
              zones: const [InputZone(id: 1)],
              frames: frames,
              frameOf: (_) => InputZoneFrame(Offset.zero & _drawn.size),
              child: _green,
            ),
          ),
        );
        expect(controller.sourceOf(1).geometry?.rect, rect);
      }
    },
  );

  testWidgets('an identity stays with its own box, and flies from there', (
    tester,
  ) async {
    const child = Matched(id: 'cover', child: _green);
    await tester.pumpWidget(_twice(child: child));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getRect(_boxes.first), _own);
    expect(tester.getRect(_boxes.last), _drawn);
    for (final box in tester.renderObjectList(find.byType(Matched))) {
      expect(box, paints..rect());
    }

    const next = Rect.fromLTWH(400, 20, 30, 40);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Positioned.fromRect(
              key: const ValueKey('next'),
              rect: next,
              child: child,
            ),
          ],
        ),
      ),
    );
    expect(tester.getRect(_boxes), rectMoreOrLessEquals(_own, epsilon: 0.5));
    await tester.pump(const Duration(milliseconds: 100));
    final flown = tester.getRect(_boxes);
    expect(flown.left, inExclusiveRange(_own.left, next.left + 20));
    expect(flown.top, moreOrLessEquals(_own.top));
  });

  testWidgets('one that turns into the only build keeps what is in it and says '
      'where it is, but not in a copy around it', (tester) async {
    final source = MotionSource();
    final built = <Element>{};
    Future<void> show({required bool enabled, bool within = false}) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MotionCopy(
            enabled: within,
            child: MotionCopy(
              enabled: enabled,
              child: MotionSourceBox(source: source, child: _green),
            ),
          ),
        ),
      );
      built.add(tester.element(find.byType(MotionSourceBox)));
    }

    await show(enabled: true);
    expect(source.geometry, isNull);
    await show(enabled: false);
    expect(source.geometry, isNotNull);
    await show(enabled: false, within: true);
    expect(source.geometry, isNull);
    expect(built, hasLength(1));
  });
}
