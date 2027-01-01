// The capsules of a bar go their way on one spring, with Reduce Motion and
// without it: they run past their place by a fortieth of the way and come back.
// Reduce Motion leaves out what swells and what grows.
import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _reduced = GlassTraitsOverrideData(
  reduceMotion: true,
  prefersCrossFade: false,
);

GlassBarItem _item(String name, double width) => GlassBarItem.custom(
  key: ValueKey(name),
  child: SizedBox(width: width, height: 20),
);

enum _Change() {
  push,
  pop,
  replaced,
}

enum _Bar() {
  navigation,
  toolbar,
}

/// The capsules of [bar] that show, from left to right, in every frame as it
/// goes from [from] to [to].
Future<List<List<GlassContainerBody>>> _frames(
  WidgetTester tester,
  _Bar bar,
  _Change change, {
  required List<GlassBarEntry> from,
  required List<GlassBarEntry> to,
  required GlassTraitsOverrideData traits,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  final navigator = GlobalKey<NavigatorState>();
  final shown = ValueNotifier(from);
  addTearDown(shown.dispose);
  Widget page(List<GlassBarEntry> items) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      automaticallyImplyLeading: false,
      trailing: bar == .navigation ? items : const [],
    ),
    toolbar: bar == .toolbar ? GlassToolbar(items: items) : null,
    child: const SizedBox.expand(),
  );
  Route<void> over(List<GlassBarEntry> items) =>
      GlassPageRoute<void>(builder: (_) => page(items));
  await tester.pumpWidget(
    GlassTestApp(
      key: UniqueKey(),
      navigatorKey: navigator,
      traits: traits,
      home: ValueListenableBuilder(
        valueListenable: shown,
        builder: (context, items, _) => page(change == .pop ? to : items),
      ),
    ),
  );
  await tester.settleMotion();
  switch (change) {
    case .push:
      unawaited(navigator.currentState!.push(over(to)));
    case .pop:
      unawaited(navigator.currentState!.push(over(from)));
      await tester.pump();
      await tester.settleMotion();
      navigator.currentState!.pop();
    case .replaced:
      shown.value = to;
  }
  await tester.pump();
  final frames = <List<GlassContainerBody>>[];
  for (var i = 0; i < 60; i++) {
    await tester.pump(glassPumpStep);
    frames.add(
      [
        for (final probe in tester.probeGlassContainers())
          for (final body in probe.shownByContainer)
            if ((body.rect.center.dy > 400) == (bar == .toolbar)) body,
      ]..sort((a, b) => a.rect.left.compareTo(b.rect.left)),
    );
  }
  await tester.settleMotion();
  return frames;
}

void main() {
  final stays = _item('stays', 24);
  const apart = GlassBarSpacer();
  double width(List<GlassContainerBody> bodies) => bodies.first.rect.width;
  double left(List<GlassContainerBody> bodies) => bodies.first.rect.left;

  const onPages = [
    (_Bar.navigation, _Change.push),
    (_Bar.navigation, _Change.pop),
    (_Bar.toolbar, _Change.push),
  ];
  const everywhere = [...onPages, (_Bar.toolbar, _Change.replaced)];

  for (final (what, from, to, reads, grows, changes) in [
    (
      'a capsule whose item turns narrow',
      [_item('pair', 80)],
      [_item('pair', 20)],
      width,
      false,
      onPages,
    ),
    (
      'the neighbor of a capsule that turns narrow',
      [stays, apart, _item('pair', 80)],
      [stays, apart, _item('pair', 20)],
      left,
      false,
      onPages,
    ),
    (
      'a capsule that takes an item in',
      [stays],
      [stays, _item('comes', 24)],
      width,
      false,
      everywhere,
    ),
    (
      'a capsule that comes out of its neighbor',
      [stays],
      [stays, apart, _item('comes', 24)],
      left,
      true,
      everywhere,
    ),
    (
      'a capsule whose one item gives way to two others',
      [stays],
      [_item('one', 24), _item('two', 24)],
      width,
      false,
      everywhere,
    ),
    (
      'a capsule whose two items give way to one other',
      [_item('one', 24), _item('two', 24)],
      [stays],
      width,
      false,
      everywhere,
    ),
  ]) {
    for (final (bar, change) in changes) {
      testWidgets('$what runs past its place under Reduce Motion too, and '
          'nothing swells: ${bar.name}, ${change.name}', (tester) async {
        Future<List<List<GlassContainerBody>>> frames(
          GlassTraitsOverrideData traits,
        ) {
          List<GlassBarEntry> laid(List<GlassBarEntry> items) => [
            if (bar == .toolbar) const GlassBarSpacer.flexible(),
            ...items,
          ];
          return _frames(
            tester,
            bar,
            change,
            from: laid(from),
            to: laid(to),
            traits: traits,
          );
        }

        final bodies = await frames(_reduced);
        final way = bodies.map(reads).toList();
        final goes = way.last - way.first;
        expect(goes.abs(), greaterThan(15));
        expect(
          way.map((at) => (at - way.last) / goes).reduce(math.max),
          inInclusiveRange(0.02, 0.03),
        );
        expect(
          {for (final bodies in bodies) bodies.length},
          hasLength(1),
          reason: 'no body comes or goes on the way',
        );
        for (final body in bodies.expand((bodies) => bodies)) {
          expect((body.scaleX, body.scaleY), (1, 1));
        }
        // Without it a capsule that comes grows on the way.
        if (grows) return;
        final plain = await frames(const GlassTraitsOverrideData());
        for (final (i, at) in plain.map(reads).indexed) {
          expect(way[i], closeTo(at, 0.01), reason: 'frame $i');
        }
      });
    }
  }
}
