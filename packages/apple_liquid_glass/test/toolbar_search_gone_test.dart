// A toolbar that goes with its search open, on a page outside any glass route,
// whose bars share nothing: the page it lifted stands back down in the frame
// it goes in.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ValueNotifier<PreferredSizeWidget?> toolbar;
  late GlassSearchController controller;
  late ScrollController scroll;

  Future<void> show(WidgetTester tester, {required bool routed}) async {
    toolbar = ValueNotifier(null);
    addTearDown(toolbar.dispose);
    controller = GlassSearchController();
    addTearDown(controller.dispose);
    scroll = ScrollController();
    addTearDown(scroll.dispose);
    GlassTestWindows.iPhone.apply(tester);
    final page = ValueListenableBuilder(
      valueListenable: toolbar,
      builder: (context, toolbar, _) => GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          largeTitle: const Text('Notes'),
          trailing: [GlassBarItem(label: const Text('All'), onPressed: () {})],
        ),
        toolbar: toolbar,
        child: ListView(
          controller: scroll,
          children: [
            for (var i = 0; i < 40; i++)
              SizedBox(height: 50, child: Text('Row $i')),
          ],
        ),
      ),
    );
    await tester.pumpWidget(
      GlassTestApp(
        home: routed
            ? page
            : Navigator(
                onGenerateRoute: (_) =>
                    PageRouteBuilder<void>(pageBuilder: (_, _, _) => page),
              ),
      ),
    );
  }

  GlassToolbar searching({Key? key, String? beside}) => GlassToolbar(
    key: key,
    items: [
      GlassBarItem.search(controller: controller),
      if (beside != null) GlassBarItem(label: Text(beside), onPressed: () {}),
    ],
  );

  List<Rect> places(WidgetTester tester) => [
    for (final name in ['All', 'Row 8']) tester.getRect(find.text(name)),
  ];

  for (final routed in [false, true]) {
    final where = routed ? 'on a glass route' : 'outside any glass route';

    testWidgets('a page $where stands back down in the frame its toolbar goes '
        'with its search open', (tester) async {
      await show(tester, routed: routed);
      for (final (name, next) in <(String, PreferredSizeWidget?)>[
        ('no toolbar', null),
        ('a toolbar without the search', const GlassToolbar(items: [])),
        (
          'another toolbar without the search',
          const GlassToolbar(key: Key('other'), items: []),
        ),
      ]) {
        toolbar.value = searching();
        await tester.settleMotion();
        final rest = places(tester);
        for (final frames in [6, 100]) {
          controller.openView();
          await tester.pumpMotionFrames(frames);
          expect(
            places(tester).last.top,
            lessThan(rest.last.top - 1),
            reason: '$name, $frames',
          );
          toolbar.value = next;
          for (var i = 0; i < 20; i++) {
            await tester.pump(i == 0 ? Duration.zero : glassPumpStep);
            expect(tester.takeException(), isNull);
            expect(places(tester).last, rest.last, reason: '$name, frame $i');
          }
          await tester.settleMotion();
          expect(places(tester), rest, reason: name);
          expect(find.semantics.byLabel('All'), findsOne, reason: name);
          controller.closeView();
          toolbar.value = searching();
          await tester.settleMotion();
          expect(places(tester), rest, reason: '$name, given back');
        }
      }
      controller.openView();
      await tester.settleMotion();
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });

    testWidgets('a page $where stays up as the toolbar of its open search '
        'moves in the tree', (tester) async {
      await show(tester, routed: routed);
      final key = GlobalKey();
      PreferredSize at({required bool deeper}) {
        final toolbar = searching(key: key);
        return PreferredSize(
          preferredSize: toolbar.preferredSize,
          child: deeper ? Center(child: toolbar) : toolbar,
        );
      }

      toolbar.value = at(deeper: false);
      await tester.settleMotion();
      // In the middle of its way up it goes on up from where it is.
      final probe = GlassContinuityProbe(tester);
      controller.openView();
      for (var i = 0; i < 40; i++) {
        if (i == 6) toolbar.value = at(deeper: true);
        await probe.pump(1);
        expect(tester.takeException(), isNull);
      }
      expect(probe.takeJumps(), isEmpty);
      await tester.settleMotion();
      scroll.jumpTo(scroll.offset + 200);
      await tester.settleMotion();
      final open = places(tester);
      for (final deeper in [false, true]) {
        toolbar.value = at(deeper: deeper);
        for (var i = 0; i < 20; i++) {
          await tester.pump(i == 0 ? Duration.zero : glassPumpStep);
          expect(tester.takeException(), isNull);
          expect(places(tester), open, reason: 'frame $i');
        }
      }
      expect(controller.isOpen, isTrue);
    });

    testWidgets('a page $where stays up as another toolbar with an open search '
        'takes the place of its own', (tester) async {
      await show(tester, routed: routed);
      toolbar.value = searching(key: const Key('a'));
      await tester.settleMotion();
      controller.openView();
      await tester.settleMotion();
      scroll.jumpTo(scroll.offset + 200);
      await tester.settleMotion();
      final open = places(tester);
      toolbar.value = searching(key: const Key('b'), beside: 'Edit');
      for (var i = 0; i < 20; i++) {
        await tester.pump(i == 0 ? Duration.zero : glassPumpStep);
        expect(tester.takeException(), isNull);
        expect(places(tester), open, reason: 'frame $i');
      }
      expect(controller.isOpen, isTrue);
    });
  }
}
