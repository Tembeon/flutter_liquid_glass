import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'presentations/support.dart' show backGesture;

GlassBarItem _item(String name) => GlassBarItem(
  label: Text(name),
  onPressed: () {},
);

Widget _app(
  double width, {
  required bool toolbar,
  required TextDirection direction,
  List<String> leading = const [],
  List<String> trailing = const [],
  GlassBarItem Function(String name) item = _item,
}) => Directionality(
  textDirection: direction,
  child: GlassTestScope(
    child: Align(
      alignment: Alignment.topRight,
      child: SizedBox(
        width: width,
        child: GlassPageScaffold(
          navigationBar: toolbar
              ? null
              : GlassNavigationBar(
                  leading: [for (final name in leading) item(name)],
                  trailing: [for (final name in trailing) item(name)],
                ),
          toolbar: toolbar
              ? GlassToolbar(
                  items: [
                    for (final name in leading) item(name),
                    const GlassBarSpacer.flexible(),
                    for (final name in trailing) item(name),
                  ],
                )
              : null,
          child: const SizedBox.expand(),
        ),
      ),
    ),
  ),
);

Iterable<Rect> _glass(WidgetTester tester) => [
  for (final container in tester.probeGlassContainers())
    for (final body in container.unions)
      if (body.isShown) body.rect,
];

void main() {
  testWidgets('a bar at rest whose width changes stands there at once and asks '
      'for no more frames', (tester) async {
    for (final toolbar in [false, true]) {
      Widget app(double width) => _app(
        width,
        toolbar: toolbar,
        direction: TextDirection.ltr,
        leading: ['Back'],
        trailing: ['Edit', 'Share'],
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app(700));
      await tester.settleMotion();
      for (final width in [690.0, 400.0, 790.0]) {
        await tester.pumpWidget(app(width));
        var frames = 0;
        while (tester.binding.hasScheduledFrame && frames < 60) {
          await tester.pump(const Duration(milliseconds: 16));
          frames++;
        }
        expect(
          frames,
          lessThanOrEqualTo(4),
          reason: '$width wide, toolbar $toolbar',
        );
      }
    }
  });

  for (final toolbar in [false, true]) {
    for (final direction in TextDirection.values) {
      testWidgets('an item that stays through a change of a '
          '${toolbar ? 'toolbar' : 'navigation bar'} that comes with a new '
          'width stands at its end of the bar at once, in its glass '
          '(${direction.name})', (tester) async {
        Future<void> change({
          required String stays,
          required List<String> leading,
          required List<String> trailing,
        }) async {
          Widget app(double width, {required bool changed}) => _app(
            width,
            toolbar: toolbar,
            direction: direction,
            leading: changed || stays == leading.firstOrNull ? leading : [],
            trailing: changed || stays == trailing.firstOrNull ? trailing : [],
          );
          for (final (from, to) in [(700.0, 460.0), (460.0, 700.0)]) {
            await tester.pumpWidget(const SizedBox());
            await tester.pumpWidget(app(from, changed: false));
            await tester.settleMotion();
            await tester.pumpWidget(app(to, changed: true));
            final at = tester.getCenter(find.text(stays));
            for (var frame = 0; frame < 30; frame++) {
              final content = tester.getCenter(find.text(stays));
              expect(
                content.dx,
                moreOrLessEquals(at.dx, epsilon: 0.5),
                reason: '$stays in frame $frame, $from to $to wide',
              );
              expect(
                _glass(tester).map((rect) => rect.center.dx),
                contains(moreOrLessEquals(content.dx, epsilon: 0.5)),
                reason: 'glass of $stays in frame $frame, $from to $to wide',
              );
              await tester.pump(const Duration(milliseconds: 16));
            }
            await tester.settleMotion();
            expect(
              tester.getCenter(find.text(stays)).dx,
              moreOrLessEquals(at.dx, epsilon: 0.5),
            );
          }
        }

        await change(stays: 'Edit', leading: ['Back'], trailing: ['Edit']);
        await change(stays: 'Back', leading: ['Back'], trailing: ['Edit']);
      });

      testWidgets('what a change of a '
          '${toolbar ? 'toolbar' : 'navigation bar'} takes out leaves at its '
          'end of the bar when the width changes meanwhile '
          '(${direction.name})', (tester) async {
        for (final gone in ['Back', 'Edit']) {
          for (final (from, to) in [(700.0, 460.0), (460.0, 700.0)]) {
            for (final (frames, anew) in [(0, true), (3, true), (3, false)]) {
              final kept = <String, GlassBarItem>{};
              Widget app(double width, {required bool changed}) => _app(
                width,
                toolbar: toolbar,
                direction: direction,
                leading: [if (!changed || gone != 'Back') 'Back'],
                trailing: [if (!changed || gone != 'Edit') 'Edit'],
                item: (name) => anew ? _item(name) : kept[name] ??= _item(name),
              );
              final atRight =
                  (gone == 'Edit') == (direction == TextDirection.ltr);
              double room() {
                final bar = tester.getRect(find.byType(GlassPageScaffold));
                return [
                  for (final rect in _glass(tester))
                    if (atRight)
                      bar.right - rect.center.dx
                    else
                      rect.center.dx - bar.left,
                ].reduce(math.min);
              }

              await tester.pumpWidget(const SizedBox());
              await tester.pumpWidget(app(from, changed: false));
              await tester.settleMotion();
              final before = room();
              if (frames > 0) {
                await tester.pumpWidget(app(from, changed: true));
                for (var frame = 0; frame < frames; frame++) {
                  await tester.pump(const Duration(milliseconds: 16));
                }
              }
              await tester.pumpWidget(app(to, changed: true));
              expect(
                room(),
                moreOrLessEquals(before, epsilon: 1),
                reason:
                    '$gone, gone for $frames frames, $from to $to wide, '
                    'its items ${anew ? 'built anew' : 'kept'}',
              );
            }
          }
        }
      });
    }
  }

  testWidgets('a bar in a window of another width class stands at the edges of '
      'its layout at once, a finger held on an item or not', (tester) async {
    for (final held in [null, 'Back', 'More']) {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        GlassTestApp(
          key: UniqueKey(),
          home: GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Page'),
              leading: [_item('Back')],
              trailing: [_item('More')],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.settleMotion();
      final finger = held == null
          ? null
          : await tester.startGesture(tester.getCenter(find.text(held)));
      await tester.pumpMotionFrames(12);
      double centerOf(String name) {
        final box = tester.renderObject<RenderBox>(find.text(name));
        return MatrixUtils.transformPoint(
          box.getTransformTo(null),
          box.size.center(Offset.zero),
        ).dx;
      }

      for (final window in [
        GlassTestWindows.iPadFull,
        GlassTestWindows.iPadWindowSmallest,
      ]) {
        window.apply(tester);
        await tester.pumpMotionFrames(1);
        final first = [centerOf('Back'), centerOf('More')];
        await tester.pumpMotionFrames(40);
        expect(
          first,
          [
            for (final name in ['Back', 'More'])
              moreOrLessEquals(centerOf(name), epsilon: 0.5),
          ],
          reason: 'held $held, $window',
        );
      }
      await finger?.up();
      await tester.settleMotion();
    }
  });

  for (final direction in TextDirection.values) {
    Widget searchBar(GlassSearchController controller) => GlassTestApp(
      textDirection: direction,
      home: GlassPageScaffold(
        toolbar: GlassToolbar(
          items: [
            _item('Archive'),
            _item('Flag'),
            GlassBarItem.search(controller: controller),
            _item('Trash'),
            _item('Add'),
          ],
        ),
        child: const SizedBox.expand(),
      ),
    );

    testWidgets('the narrowest search field of a toolbar has room for its '
        'clear button (${direction.name})', (tester) async {
      final controller = GlassSearchController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(searchBar(controller));
      controller.text = 'glass';
      const GlassTestWindow('narrow', size: Size(466, 600)).apply(tester);
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(GlassSearchField)).width, 75);
      expect(find.byType(GlassClearButton).hitTestable(), findsOneWidget);
    });

    testWidgets('a search field that opens as its toolbar gets narrower goes '
        'on from the width it has, its glass and its parts with it '
        '(${direction.name})', (tester) async {
      final controller = GlassSearchController();
      addTearDown(controller.dispose);
      Rect field() => tester.getRect(find.byType(GlassSearchField));
      await tester.pumpWidget(searchBar(controller));
      for (final text in ['', 'glass']) {
        controller.text = text;
        const GlassTestWindow('wide', size: Size(700, 600)).apply(tester);
        controller.closeView();
        await tester.settleMotion();
        controller.openView();
        final rest = field().width;
        for (var i = 0; i < 40 && field().width <= rest + 1; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        var width = field().width;
        expect(width, lessThan(326), reason: text);
        const GlassTestWindow('narrow', size: Size(402, 600)).apply(tester);
        await tester.pump();
        for (var i = 0; i < 30; i++) {
          final reason = '"$text", frame $i, ${field().width} points';
          expect(tester.takeException(), isNull, reason: reason);
          expect(field().width, greaterThan(width - 1), reason: reason);
          width = field().width;
          expect(
            [
              for (final glass in _glass(tester))
                if ((glass.width - width).abs() < 1 &&
                    (glass.center - field().center).distance < 1)
                  glass,
            ],
            isNotEmpty,
            reason: '$reason, in ${field()}: ${_glass(tester)}',
          );
          final glyph = tester.getRect(find.byType(GlassSearchIcon));
          expect(
            switch (direction) {
              TextDirection.ltr => glyph.left - field().left,
              TextDirection.rtl => field().right - glyph.right,
            },
            moreOrLessEquals(12, epsilon: 0.5),
            reason: reason,
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.settleMotion();
        expect(field().width, greaterThan(200));
      }
    });
  }

  // The bar of the page on its way back holds islands that have left and are
  // still built: the containers of the tests assert that they are recorded
  // where the window moves them.
  testWidgets('a page let go of twice keeps its bar in a window that changes', (
    tester,
  ) async {
    for (final frames in [2, 14, 40]) {
      GlassTestWindows.iPadWindowSmallest.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      Widget page(String name) => GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: Text(name),
          trailing: [_item('More $name')],
        ),
        child: const SizedBox.expand(),
      );
      await tester.pumpWidget(
        GlassTestApp(
          key: UniqueKey(),
          navigatorKey: navigator,
          home: GlassTabScaffold(
            tabs: [
              for (final name in ['One', 'Other'])
                GlassTab(
                  id: name,
                  icon: const SizedBox.square(dimension: 24),
                  label: Text('Tab $name'),
                  builder: (_) => page(name),
                ),
            ],
          ),
        ),
      );
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(builder: (_) => page('Two')),
        ),
      );
      await tester.pumpMotionFrames(2);
      navigator.currentState!.pop();
      await tester.pumpMotionFrames(frames);
      await backGesture(tester, 'startBackGesture', progress: 0.3);
      await tester.pumpMotionFrames(frames);
      GlassTestWindows.iPadFull.apply(tester);
      await tester.pumpMotionFrames(2);
      expect(tester.takeException(), isNull, reason: '$frames frames');
      await backGesture(tester, 'cancelBackGesture');
      await tester.settleMotion();
      expect(find.text('More One').hitTestable(), findsOneWidget);
    }
  });
}
