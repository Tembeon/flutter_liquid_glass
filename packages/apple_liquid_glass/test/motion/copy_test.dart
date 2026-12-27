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

/// Zones of one, which holds [zone], in a host that holds [host].
class const _Zones({final FocusNode? zone, final FocusNode? host})
    extends StatefulWidget {
  @override
  State<_Zones> createState() => _ZonesState();
}

class _ZonesState() extends State<_Zones> {
  final _frames = ValueNotifier(0);

  @override
  void dispose() {
    _frames.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InputZones<int>(
    zones: [
      InputZone(
        id: 1,
        interactions: [PressInteraction()],
        focusNode: widget.zone,
      ),
    ],
    frames: _frames,
    frameOf: (_) => InputZoneFrame(Offset.zero & _own.size),
    focusNode: widget.host,
    child: _green,
  );
}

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

  testWidgets('one that stands in for what it copies says where it is, but not '
      'in a copy around it', (tester) async {
    final source = MotionSource();
    final child = MotionSourceBox(source: source, child: _green);
    Widget copy({required bool within}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Positioned.fromRect(rect: _own, child: child),
          Positioned.fromRect(
            rect: _drawn,
            child: MotionCopy(
              enabled: within,
              child: MotionCopy(standsIn: true, child: child),
            ),
          ),
        ],
      ),
    );
    await tester.pumpWidget(copy(within: false));
    expect(source.geometry?.rect, _drawn);
    await tester.pumpWidget(copy(within: true));
    expect(source.geometry?.rect, _own);
  });

  group('a focus node given to what is built twice', () {
    late FocusNode node;
    setUp(() => node = FocusNode(debugLabel: 'given'));
    tearDown(() => node.dispose());

    final controls = <String, Widget Function()>{
      'a region': () => InputRegion(
        interactions: [PressInteraction()],
        focusNode: node,
        child: _green,
      ),
      'a zone': () => _Zones(zone: node),
      'a host of zones': () => _Zones(host: node),
    };
    Key? holder() => node.parent == null
        ? null
        : node.context!.findAncestorWidgetOfExactType<Positioned>()!.key;

    for (final MapEntry(key: name, value: control) in controls.entries) {
      for (final standsIn in [false, true]) {
        final copied = standsIn ? 'a copy that stands in' : 'a copy';
        Widget twice({bool own = true, bool copy = true}) => Directionality(
          textDirection: TextDirection.ltr,
          child: FocusScope(
            child: Stack(
              children: [
                if (own)
                  Positioned.fromRect(
                    key: const ValueKey('own'),
                    rect: _own,
                    child: control(),
                  ),
                if (copy)
                  Positioned.fromRect(
                    key: const ValueKey('copy'),
                    rect: _drawn,
                    child: MotionCopy(standsIn: standsIn, child: control()),
                  ),
              ],
            ),
          ),
        );

        testWidgets('$name keeps it as $copied of it comes and goes', (
          tester,
        ) async {
          await tester.pumpWidget(twice(copy: false));
          node.requestFocus();
          await tester.pump();
          expect(node.hasFocus, isTrue);
          for (final copy in [true, false, true]) {
            await tester.pumpWidget(twice(copy: copy));
            await tester.pump();
            expect(node.hasFocus, isTrue);
            expect(holder(), const ValueKey('own'));
          }
        });

        testWidgets('$name has it back from $copied that was there alone', (
          tester,
        ) async {
          await tester.pumpWidget(twice(own: false));
          expect(holder(), const ValueKey('copy'));
          await tester.pumpWidget(twice());
          expect(holder(), const ValueKey('own'));
          await tester.pumpWidget(twice(copy: false));
          expect(holder(), const ValueKey('own'));
        });
      }
    }
  });
}
