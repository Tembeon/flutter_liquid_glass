import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// What covers the leading side of a split view is the secondary column's until
// the primary one lies over it: its content goes with the primary's edge and
// jumps by none of it.
void main() {
  Widget page(String name) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: Text(name),
      largeTitle: Text(name),
      leading: [GlassBarItem(label: const Text('Edit'), onPressed: () {})],
      trailing: [GlassBarItem(label: const Text('Add'), onPressed: () {})],
    ),
    toolbar: GlassToolbar(
      items: [
        GlassBarItem(label: const Text('Move'), onPressed: () {}),
        GlassBarItem(label: const Text('Trash'), onPressed: () {}),
      ],
    ),
    child: ListView(
      padding: const EdgeInsets.only(top: 100),
      children: [
        GlassListSection(
          header: const Text('Today'),
          children: [
            for (var i = 0; i < 12; i++) GlassListRow(title: Text('$name $i')),
          ],
        ),
      ],
    ),
  );

  const rooms = {
    'a phone on its side': (
      window: GlassTestWindows.iPhoneProMaxLandscape,
      controls: GlassWindowControls.none,
      inset: 0.0,
    ),
    'window buttons': (
      window: GlassTestWindow('window', size: Size(1000, 700)),
      controls: GlassWindowControls(left: 78),
      inset: 0.0,
    ),
    'a rail over the view': (
      window: GlassTestWindow('rail', size: Size(1194, 834)),
      controls: GlassWindowControls.none,
      inset: 96.0,
    ),
  };

  for (final MapEntry(key: name, value: room) in rooms.entries) {
    for (final direction in TextDirection.values) {
      for (final reduced in [false, true]) {
        testWidgets('the sidebar comes and goes over $name, '
            '${direction.name}${reduced ? ', reduced' : ''}', (tester) async {
          room.window.apply(tester);
          final split = GlassSplitViewController();
          addTearDown(split.dispose);
          final left = room.controls.left;
          await tester.pumpWidget(
            GlassTestApp(
              textDirection: direction,
              home: MotionTraitsOverride(
                reduceMotion: reduced,
                child: GlassEnvironmentOverride(
                  windowControls: direction == TextDirection.ltr || left == null
                      ? room.controls
                      : GlassWindowControls(right: left),
                  child: GlassSplitView(
                    controller: split,
                    leadingInset: room.inset,
                    primary: page('Boxes'),
                    secondary: page('Letters'),
                  ),
                ),
              ),
            ),
          );
          await tester.settleMotion();
          final probe = GlassContinuityProbe(tester);
          await probe.pump(3);
          List<Rect> places() => [
            for (final text in ['Letters 3', 'Boxes 3', 'Move'])
              tester.getRect(find.text(text).last),
          ];
          final stood = places();
          split.hide(GlassSplitViewColumn.primary);
          await probe.pump(90);
          expect(probe.takeJumps(), isEmpty);
          split.show(GlassSplitViewColumn.primary);
          await probe.pump(90);
          expect(probe.takeJumps(), isEmpty);
          expect(places(), stood);
          // Turned round on its way.
          split.hide(GlassSplitViewColumn.primary);
          await probe.pump(8);
          split.show(GlassSplitViewColumn.primary);
          await probe.pump(90);
          expect(probe.takeJumps(), isEmpty);
        });
      }
    }
  }
}
