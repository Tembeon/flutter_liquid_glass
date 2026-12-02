import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);
const _size = Size(120, 44);

/// Draws flat glass and keeps the frames of every surface it builds.
final class _Recording extends GlassRenderer {
  const _Recording(this.seen);

  final List<ValueListenable<GlassFrame>> seen;

  @override
  Widget buildSurface(BuildContext context, GlassSurfaceDetails details) {
    seen.add(details.frame);
    return const FlatGlassRenderer().buildSurface(context, details);
  }
}

Widget _app(
  GlassRenderer renderer,
  Widget child, {
  bool reduceMotion = false,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MotionTraitsOverride(
    traits: MotionTraits(reduceMotion: reduceMotion),
    child: GlassScope(
      renderer: renderer,
      child: Center(child: child),
    ),
  ),
);

Future<void> _frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(_frame);
  }
}

GlassFrame _islandFrame(WidgetTester tester) => tester
    .widget<GlassSurface>(
      find.descendant(
        of: find.byType(GlassIsland),
        matching: find.byType(GlassSurface),
      ),
    )
    .frame!
    .value;

void main() {
  late List<ValueListenable<GlassFrame>> seen;
  late GlassRenderer renderer;

  setUp(() {
    seen = [];
    renderer = _Recording(seen);
  });

  GlassFrame drawn() => seen.last.value;

  group('GlassSurface.interactive', () {
    testWidgets('lifts and glows under a touch and settles back after it', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          renderer,
          const GlassSurface.interactive(
            child: SizedBox(width: 120, height: 44),
          ),
        ),
      );
      expect(drawn(), const GlassFrame());
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(GlassSurface)),
      );
      await _frames(tester, 20);
      final lifted = drawn();
      expect(lifted.scaleX, greaterThan(1));
      expect(lifted.scaleY, greaterThan(1));
      expect(lifted.glow, isNotNull);
      await gesture.up();
      await tester.pumpAndSettle(_frame);
      expect(drawn(), const GlassFrame());
    });

    testWidgets('a still surface stays still under the same touch', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          renderer,
          const GlassSurface(child: SizedBox(width: 120, height: 44)),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(GlassSurface)),
      );
      await _frames(tester, 20);
      expect(drawn(), const GlassFrame());
      await gesture.up();
    });

    testWidgets('leans toward a finger that drags off its edge', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          renderer,
          const GlassSurface.interactive(
            child: SizedBox(width: 120, height: 44),
          ),
        ),
      );
      final center = tester.getCenter(find.byType(GlassSurface));
      final gesture = await tester.startGesture(center);
      await _frames(tester, 5);
      for (var i = 1; i <= 10; i++) {
        await gesture.moveTo(center + Offset(15.0 * i, 0));
        await tester.pump(_frame);
      }
      await _frames(tester, 30);
      final rect = drawn().rect!;
      expect(rect.size, _size);
      expect(rect.center.dx, greaterThan(_size.width / 2));
      expect(rect.center.dy, moreOrLessEquals(_size.height / 2));
      expect(drawn().scaleX, greaterThan(drawn().scaleY));
      await gesture.up();
      await tester.pumpAndSettle(_frame);
      expect(drawn(), const GlassFrame());
    });

    testWidgets('a button in it takes its tap while the surface lifts', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          renderer,
          GlassSurface.interactive(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
              child: const SizedBox(width: 120, height: 44),
            ),
          ),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(GlassSurface)),
      );
      await _frames(tester, 20);
      expect(drawn().scaleX, greaterThan(1));
      await gesture.up();
      await tester.pump();
      expect(taps, 1);
      await tester.pumpAndSettle(_frame);
      expect(drawn(), const GlassFrame());
    });

    testWidgets('under Reduce Motion it glows and never lifts', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          renderer,
          const GlassSurface.interactive(
            child: SizedBox(width: 120, height: 44),
          ),
          reduceMotion: true,
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(GlassSurface)),
      );
      await _frames(tester, 20);
      final frame = drawn();
      expect(frame.scaleX, 1);
      expect(frame.scaleY, 1);
      expect(frame.rect, isNull);
      expect(frame.glow, isNotNull);
      await gesture.up();
      await tester.pumpAndSettle(_frame);
    });

    testWidgets('a scroll that takes the touch lets it settle while the '
        'finger stays down', (tester) async {
      await tester.pumpWidget(
        _app(
          renderer,
          SizedBox(
            width: 200,
            height: 300,
            child: ListView(
              children: const [
                GlassSurface.interactive(
                  child: SizedBox(width: 120, height: 44),
                ),
                SizedBox(height: 1000),
              ],
            ),
          ),
        ),
      );
      final start = tester.getCenter(find.byType(GlassSurface));
      final gesture = await tester.startGesture(start);
      await _frames(tester, 10);
      expect(drawn().scaleX, greaterThan(1));
      for (var i = 1; i <= 8; i++) {
        await gesture.moveTo(start - Offset(0, 6.0 * i));
        await tester.pump(_frame);
      }
      await _frames(tester, 90);
      expect(drawn(), const GlassFrame());
      await gesture.up();
      await tester.pumpAndSettle(_frame);
    });
  });

  group('GlassIsland', () {
    for (final interactive in [true, false]) {
      testWidgets(
        interactive
            ? 'an interactive island lifts and glows under a touch'
            : 'a plain island stays still under a touch',
        (tester) async {
          await tester.pumpWidget(
            _app(
              const FlatGlassRenderer(),
              GlassContainer(
                child: GlassIsland(
                  interactive: interactive,
                  child: const SizedBox(width: 120, height: 44),
                ),
              ),
            ),
          );
          expect(_islandFrame(tester), const GlassFrame());
          final gesture = await tester.startGesture(
            tester.getCenter(find.byType(GlassIsland)),
          );
          await _frames(tester, 20);
          final frame = _islandFrame(tester);
          expect(frame.scaleX > 1, interactive);
          expect(frame.glow != null, interactive);
          await gesture.up();
          await tester.pumpAndSettle(_frame);
          expect(_islandFrame(tester), const GlassFrame());
        },
      );
    }
  });
}
