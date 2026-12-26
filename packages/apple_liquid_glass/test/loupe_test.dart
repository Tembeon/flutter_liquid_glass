import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _still = AlwaysStoppedAnimation<double>(1);

/// Where [magnifier] shows [spot] of the view.
Offset _shown(GlassMagnifier magnifier, Offset spot) =>
    MatrixUtils.transformPoint(magnifier.lens.value, spot);

void main() {
  GlassMagnifier magnifier(WidgetTester tester) =>
      tester.widget(find.byType(GlassMagnifier));

  /// The middle of the loupe, in the view.
  Offset middle(WidgetTester tester) =>
      tester.getTopLeft(find.byType(GlassLoupe)) +
      magnifier(tester).frame.value.rect!.center;

  Widget chart({
    required ValueListenable<Offset> at,
    ValueListenable<double> open = _still,
    double lift = 75,
    VoidCallback? onBuilt,
  }) => GlassLoupe(
    at: at,
    open: open,
    zoom: 2,
    lift: lift,
    child: Builder(
      builder: (context) {
        onBuilt?.call();
        return const SizedBox(width: 300, height: 200);
      },
    ),
  );

  testWidgets('it stands above the spot, shows it in its middle and the points '
      'around it farther apart, without building the content', (tester) async {
    final at = MotionValue(const Offset(120, 150));
    var built = 0;
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: chart(at: at, onBuilt: () => built++),
        ),
      ),
    );
    await tester.pump();
    final corner = tester.getTopLeft(find.byType(GlassLoupe));
    for (final spot in const [Offset(120, 150), Offset(200, 60)]) {
      at.target = spot;
      await tester.pump();
      final glass = middle(tester);
      expect(glass, corner + spot - const Offset(0, 75));
      expect(_shown(magnifier(tester), corner + spot), glass);
      expect(
        _shown(magnifier(tester), corner + spot + const Offset(5, 3)),
        glass + const Offset(10, 6),
      );
    }
    expect(built, 1);
  });

  testWidgets('it hears plain listenables too', (tester) async {
    final at = ValueNotifier(const Offset(120, 150));
    final open = ValueNotifier<double>(0);
    addTearDown(at.dispose);
    addTearDown(open.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: chart(at: at, open: open),
        ),
      ),
    );
    expect(find.byType(GlassMagnifier), findsNothing);
    open.value = 1;
    await tester.pump();
    await tester.pump();
    final corner = tester.getTopLeft(find.byType(GlassLoupe));
    at.value = const Offset(60, 130);
    await tester.pump();
    expect(middle(tester), corner + const Offset(60, 55));
    open.value = 0;
    await tester.pump();
    await tester.pump();
    expect(find.byType(GlassMagnifier), findsNothing);
  });

  for (final direction in TextDirection.values) {
    testWidgets('in a list that scrolled, and scrolls while it is open, it '
        'shows the spot in that frame, ${direction.name}', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final at = MotionValue(const Offset(150, 160));
      final open = MotionValue<double>(0);
      await tester.pumpWidget(
        GlassTestApp(
          textDirection: direction,
          home: ListView(
            controller: scroll,
            children: [
              const SizedBox(height: 500),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: chart(at: at, open: open),
              ),
              const SizedBox(height: 1500),
            ],
          ),
        ),
      );
      scroll.jumpTo(250);
      await tester.pump();
      open.target = 1;
      await tester.pump();
      await tester.pump();
      for (final to in [250.0, 280.0, 310.0]) {
        scroll.jumpTo(to);
        await tester.pump();
        final spot = tester.getTopLeft(find.byType(GlassLoupe)) + at.value;
        expect(
          (_shown(magnifier(tester), spot) - middle(tester)).distance,
          closeTo(0, 1e-6),
          reason: 'at $to',
        );
        expect(middle(tester), spot - const Offset(0, 75));
      }
    });
  }

  testWidgets('it stays inside the window and still shows its spot', (
    tester,
  ) async {
    final at = MotionValue(const Offset(2, 10));
    await tester.pumpWidget(
      GlassTestApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: chart(at: at),
        ),
      ),
    );
    await tester.pump();
    final view = tester.view.physicalSize / tester.view.devicePixelRatio;
    final body = magnifier(tester).frame.value.rect!;
    expect((Offset.zero & view).intersect(body), body);
    expect(_shown(magnifier(tester), at.value), body.center);
  });

  testWidgets('it grows out of the spot, and fades in where it stands under '
      'Reduce Motion', (tester) async {
    for (final calm in [false, true]) {
      final open = MotionValue<double>(0.5);
      await tester.pumpWidget(
        GlassTestApp(
          key: UniqueKey(),
          traits: GlassTraitsOverrideData(reduceMotion: calm),
          home: Center(
            child: chart(at: MotionValue(const Offset(120, 150)), open: open),
          ),
        ),
      );
      await tester.pump();
      final frame = magnifier(tester).frame.value;
      expect(frame.opacity, 0.5);
      expect(frame.rect!.width, calm ? 115 : 57.5);
      expect(
        frame.rect!.center.dy,
        closeTo(150 - (calm ? 75 : 37.5), 1e-6),
      );
    }
  });

  testWidgets('a finger under it reaches the content, and it goes with the '
      'content under the finger', (tester) async {
    final at = MotionValue(const Offset(100, 100));
    final open = MotionValue<double>(0);
    final seen = <Offset>[];
    final interactions = <Interaction>[
      FollowInteraction.callbacks(
        onMoved: (t, position) {
          seen.add(position);
          at.target = position;
          withSpring(Spring.snappy, () => open.target = 1);
        },
        onLeft: (t) => withSpring(Spring.snappy, () => open.target = 0),
      ),
    ];
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: InputRegion(
            interactions: interactions,
            child: chart(at: at, open: open, lift: 0),
          ),
        ),
      ),
    );
    final corner = tester.getTopLeft(find.byType(GlassLoupe));
    final finger = await tester.startGesture(
      corner + const Offset(100, 100),
    );
    await tester.settleMotion();
    expect(find.byType(GlassMagnifier), findsOneWidget);
    final second = await tester.startGesture(corner + const Offset(105, 100));
    await second.up();
    await finger.moveBy(const Offset(40, 0));
    expect(seen.last, const Offset(140, 100));
    await finger.up();
    await tester.settleMotion();
    expect(find.byType(GlassMagnifier), findsNothing);

    final last = await tester.startGesture(corner + const Offset(100, 100));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpWidget(const SizedBox());
    await last.up();
    await tester.pump(const Duration(seconds: 1));
  });
}
