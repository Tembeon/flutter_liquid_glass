import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/surfaces/press_dim.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// Film frames of the iOS 27.3 simulator under Reduce Transparency, where the
// fill stands still under the label: milliseconds from the touch and from the
// lift, and how much of the way from its floor to whole the label had left.
const _downOn = [
  (17, 0.68),
  (33, 0.35),
  (50, 0.23),
  (67, 0.13),
  (83, 0.06),
  (100, 0.03),
  (200, 0.0),
];
const _backOnButton = [
  (50, 1.0),
  (83, 0.94),
  (117, 0.73),
  (150, 0.52),
  (183, 0.30),
  (217, 0.18),
  (250, 0.09),
  (400, 0.05),
];
const _backInBar = [
  (50, 0.98),
  (83, 0.85),
  (117, 0.73),
  (150, 0.57),
  (183, 0.47),
  (250, 0.35),
  (317, 0.25),
  (400, 0.17),
];

void main() {
  double shown(WidgetTester tester, Key label) {
    final dim = tester.renderObject<RenderPressDim>(
      find
          .ancestor(of: find.byKey(label), matching: find.byType(PressDim))
          .first,
    );
    return dim.fadeOf(dim.child!);
  }

  Future<void> film(
    WidgetTester tester,
    Key label,
    double floor,
    List<(int, double)> back, {
    Finder? at,
  }) async {
    final finger = await tester.startGesture(
      tester.getCenter(at ?? find.byKey(label)),
    );
    await tester.pump();
    Future<void> follows(List<(int, double)> frames) async {
      var before = 0;
      for (final (ms, left) in frames) {
        await tester.pump(Duration(milliseconds: ms - before));
        before = ms;
        expect(
          (shown(tester, label) - floor) / (1 - floor),
          closeTo(identical(frames, _downOn) ? left : 1 - left, 0.11),
          reason: '$ms ms',
        );
      }
    }

    await follows(_downOn);
    await tester.pump(const Duration(seconds: 1));
    expect(shown(tester, label), closeTo(floor, 0.005));
    await finger.up();
    await tester.pump();
    await follows(back);
    await tester.settleMotion();
    expect(shown(tester, label), 1);
  }

  Widget app(Widget home, {bool reduceMotion = false}) => GlassTestApp(
    traits: GlassTraitsOverrideData(reduceMotion: reduceMotion),
    home: home,
  );

  const label = Key('label');
  const text = Text('Save', key: label);

  for (final reduceMotion in [false, true]) {
    final how = reduceMotion ? 'under Reduce Motion' : 'with motion';

    testWidgets("$how a glass button's label dims under a finger and comes "
        'back on the film of iOS', (tester) async {
      await tester.pumpWidget(
        app(
          Center(
            child: GlassButton(onPressed: () {}, child: text),
          ),
          reduceMotion: reduceMotion,
        ),
      );
      await film(tester, label, 0.67, _backOnButton);
    });

    testWidgets("$how a clear button's label dims further", (tester) async {
      await tester.pumpWidget(
        app(
          Center(
            child: GlassButton.clear(onPressed: () {}, child: text),
          ),
          reduceMotion: reduceMotion,
        ),
      );
      await film(tester, label, 0.57, _backOnButton);
    });

    testWidgets('$how the pressed item of a toolbar dims, and the one beside '
        'it in the capsule stays', (tester) async {
      const beside = Key('beside');
      await tester.pumpWidget(
        app(
          GlassPageScaffold(
            toolbar: GlassToolbar(
              items: [
                GlassBarButton(
                  icon: const GlassSearchIcon(key: label),
                  semanticLabel: 'Search',
                  onPressed: () {},
                ),
                GlassBarButton(
                  icon: const GlassCloseIcon(key: beside),
                  semanticLabel: 'Close',
                  onPressed: () {},
                ),
              ],
            ),
            child: const SizedBox.expand(),
          ),
          reduceMotion: reduceMotion,
        ),
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(label)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(shown(tester, label), closeTo(0.59, 0.005));
      expect(shown(tester, beside), 1);
      await finger.up();
      await tester.settleMotion();
      await film(tester, label, 0.59, _backInBar);
    });
  }

  testWidgets('the label of a prominent button, of a toggle that is on and of '
      'a prominent item stays as it is', (tester) async {
    const toggle = Key('toggle');
    const item = Key('item');
    await tester.pumpWidget(
      app(
        GlassPageScaffold(
          toolbar: GlassToolbar(
            items: [
              GlassBarButton.prominent(
                label: const Text('Done', key: item),
                onPressed: () {},
              ),
            ],
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GlassButton.prominent(onPressed: () {}, child: text),
                GlassButton(
                  isSelected: true,
                  onPressed: () {},
                  child: const Text('On', key: toggle),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    for (final key in const [label, toggle, item]) {
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(key)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(shown(tester, key), 1, reason: '$key');
      await finger.up();
      await tester.settleMotion();
    }
  });

  testWidgets('the label comes back as the finger slides off and dims again as '
      'it returns', (tester) async {
    await tester.pumpWidget(
      app(
        Center(
          child: GlassButton(onPressed: () {}, child: text),
        ),
      ),
    );
    final center = tester.getCenter(find.byKey(label));
    final finger = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 300));
    await finger.moveTo(center + const Offset(0, 250));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(shown(tester, label), closeTo(1, 0.005));
    await finger.moveTo(center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(shown(tester, label), closeTo(0.67, 0.005));
    await finger.cancel();
    await tester.settleMotion();
    expect(shown(tester, label), 1);
  });

  testWidgets('the label of a toggle comes back as it went, whatever the app '
      'turns it to', (tester) async {
    var on = false;
    await tester.pumpWidget(
      app(
        StatefulBuilder(
          builder: (context, setState) => Center(
            child: GlassButton(
              isSelected: on,
              onPressed: () => setState(() => on = !on),
              child: text,
            ),
          ),
        ),
      ),
    );
    Future<List<double>> tap() async {
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(label)),
      );
      await tester.pumpMotionFrames(40);
      final seen = [shown(tester, label)];
      await finger.up();
      for (var i = 0; i < 80; i++) {
        await tester.pump(glassPumpStep);
        seen.add(shown(tester, label));
      }
      await tester.settleMotion();
      return seen;
    }

    final turnedOn = await tap();
    expect(on, true);
    expect(turnedOn.first, closeTo(0.67, 0.005));
    expect(turnedOn.last, closeTo(1, 0.005));
    for (final (i, next) in turnedOn.skip(1).indexed) {
      expect(next - turnedOn[i], inInclusiveRange(-0.001, 0.05));
    }
    final turnedOff = await tap();
    expect(on, false);
    expect(turnedOff, everyElement(1));
    expect((await tap()).first, closeTo(0.67, 0.005));
  });

  testWidgets('a toggle keeps its label as it turns on and off', (
    tester,
  ) async {
    Widget toggle({required bool on}) => app(
      Center(
        child: GlassButton(
          isSelected: on,
          onPressed: () {},
          child: const _Kept(key: label),
        ),
      ),
    );
    await tester.pumpWidget(toggle(on: false));
    final state = tester.state(find.byKey(label));
    await tester.pumpWidget(toggle(on: true));
    expect(tester.state(find.byKey(label)), same(state));
  });
}

class const _Kept({super.key}) extends StatefulWidget {
  @override
  State<_Kept> createState() => _KeptState();
}

class _KeptState() extends State<_Kept> {
  @override
  Widget build(BuildContext context) => const Text('Mute');
}
