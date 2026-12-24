import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ValueNotifier<Alignment> place;
  late ValueNotifier<double> width;
  late GlobalKey box;
  late int taps;

  // One zone where a layout puts its box, as a control reads its parts from
  // its own render object.
  Future<void> pumpZone(WidgetTester tester, Alignment at) {
    place = ValueNotifier(at);
    width = ValueNotifier(200);
    addTearDown(place.dispose);
    addTearDown(width.dispose);
    box = GlobalKey();
    taps = 0;
    final host = GlobalKey();
    final zones = InputZones<String>(
      zones: [
        InputZone(
          id: 'a',
          interactions: [PressInteraction(onTap: (_) => taps++)],
        ),
      ],
      frameOf: (_) {
        final part = box.currentContext?.findRenderObject();
        if (part is! RenderBox || !part.hasSize) return null;
        return InputZoneFrame(
          part.localToGlobal(
                Offset.zero,
                ancestor: host.currentContext!.findRenderObject(),
              ) &
              part.size,
        );
      },
      frames: place,
      child: ValueListenableBuilder(
        key: host,
        valueListenable: place,
        builder: (context, at, child) => Align(alignment: at, child: child),
        child: SizedBox.square(key: box, dimension: 40),
      ),
    );
    return tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: ValueListenableBuilder(
            valueListenable: width,
            builder: (context, width, child) =>
                SizedBox(width: width, height: 44, child: child),
            child: zones,
          ),
        ),
      ),
    );
  }

  testWidgets('a part that moves in one frame takes its touch where the '
      "frame's layout put it", (tester) async {
    await pumpZone(tester, Alignment.centerLeft);

    place.value = Alignment.centerRight;
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byKey(box)));

    expect(taps, 1);
  });

  testWidgets('a part a resize moves takes its touch at its new place', (
    tester,
  ) async {
    await pumpZone(tester, Alignment.centerRight);
    await tester.tapAt(const Offset(20, 22));
    expect(taps, 0);

    width.value = 400;
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byKey(box)));

    expect(taps, 1);
  });

  testWidgets('a zone its first layout alone places takes the focus', (
    tester,
  ) async {
    await pumpZone(tester, Alignment.center);
    await tester.pump();
    final zone = tester.widget<Focus>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Focus && widget.focusNode?.debugLabel == 'InputZone a',
      ),
    );
    expect(zone.focusNode!.canRequestFocus, isTrue);
  });
}
