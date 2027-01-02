// A page that another takes the place of, in the page list or by the
// navigator's own calls: it looks as one that is pushed over, and is gone once
// the next has come in.
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_test/same_bytes.dart';
import 'package:material_ui/material_ui.dart' show MaterialPage;

import 'support/capturing_view.dart';

class const _Block(final String name) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: switch (name) {
      'a' => const Color(0xFF2060C0),
      'b' => const Color(0xFFE0B040),
      'plain' => const Color(0xFFE0B040),
      _ => const Color(0xFFD0D0D0),
    },
    child: Align(
      alignment: const Alignment(-0.4, 0),
      child: SizedBox(key: Key(name), width: 60, height: 40),
    ),
  );
}

enum _Look() {
  sliding,
  poses,
  reduceMotion,
  crossFade,
}

void main() {
  late ValueNotifier<List<String>> open;
  final screen = GlobalKey();

  Page<void> page(String name, _Look look) => name == 'plain'
      ? MaterialPage<void>(key: ValueKey(name), child: _Block(name))
      : GlassPage<void>(
          key: ValueKey(name),
          style: look == .poses
              ? const GlassPageStyle(
                  motion: GlassPresentationMotionStyle(
                    transition: ContentTransition.pose(
                      insert: MotionPose(offsetFraction: Offset(0, 1)),
                      remove: MotionPose(
                        offsetFraction: Offset(0, -0.2),
                        scale: 0.9,
                      ),
                    ),
                  ),
                )
              : null,
          child: _Block(name),
        );

  Future<void> show(
    WidgetTester tester,
    List<String> names, {
    _Look look = .sliding,
    TextDirection direction = .ltr,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    open = ValueNotifier(names);
    addTearDown(open.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: screen,
        child: GlassTestApp(
          key: UniqueKey(),
          textDirection: direction,
          traits: GlassTraitsOverrideData(
            reduceMotion: look == .reduceMotion || look == .crossFade,
            prefersCrossFade: look == .crossFade,
          ),
          home: ValueListenableBuilder(
            valueListenable: open,
            builder: (context, names, _) => Navigator(
              pages: [for (final name in names) page(name, look)],
              onDidRemovePage: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
  }

  // The screen in every frame as the pages turn from [from] into [to].
  Future<List<RgbaPixels>> frames(
    WidgetTester tester,
    List<String> from,
    List<String> to, {
    _Look look = .sliding,
    TextDirection direction = .ltr,
  }) async {
    await show(tester, from, look: look, direction: direction);
    open.value = to;
    final frames = <RgbaPixels>[];
    for (var i = 0; i < 45; i++) {
      await tester.pump(glassPumpStep);
      frames.add(
        await boundaryPixels(tester, find.byKey(screen), pixelRatio: 0.25),
      );
    }
    await tester.settleMotion();
    return frames;
  }

  for (final (name, from, to, pushed) in const [
    ('the only page', ['b'], ['next'], ['b', 'next']),
    ('the top of two', ['a', 'b'], ['a', 'next'], ['a', 'b', 'next']),
    ('both of two', ['a', 'b'], ['next'], ['a', 'b', 'next']),
    (
      'a page of another kind',
      ['a', 'plain'],
      ['a', 'next'],
      ['a', 'plain', 'next'],
    ),
  ]) {
    for (final look in _Look.values) {
      for (final direction in TextDirection.values) {
        testWidgets('a page in place of $name comes over it as one that is '
            'pushed, ${look.name}, ${direction.name}', (tester) async {
          final push = await frames(
            tester,
            from,
            pushed,
            look: look,
            direction: direction,
          );
          final replaced = await frames(
            tester,
            from,
            to,
            look: look,
            direction: direction,
          );
          for (final (i, frame) in replaced.indexed) {
            expect(frame.bytes, sameBytesAs(push[i].bytes), reason: 'frame $i');
          }
          expect(
            find.byKey(Key(from.last), skipOffstage: false),
            findsNothing,
          );
        });
      }
    }
  }

  testWidgets('a page that is pushed in place of another moves it aside', (
    tester,
  ) async {
    await show(tester, ['a', 'b']);
    final b = find.byKey(const Key('b'), skipOffstage: false);
    final navigator = Navigator.of(tester.element(b));
    final rest = tester.getTopLeft(b).dx;
    unawaited(
      navigator.pushReplacement(
        GlassPageRoute<void>(builder: (_) => const _Block('next')),
      ),
    );
    var last = rest;
    for (var i = 0; i < 20; i++) {
      await tester.pump(glassPumpStep);
      expect(tester.getTopLeft(b).dx, lessThanOrEqualTo(last));
      last = tester.getTopLeft(b).dx;
    }
    expect(last, closeTo(rest - 121, 2));
    await tester.settleMotion();
    expect(b, findsNothing);
  });

  for (final kind in ['b', 'plain']) {
    for (final gap in [0, 12]) {
      testWidgets('a page that is popped goes on its way out as another one is '
          'pushed $gap frames later: ${kind == 'b' ? 'glass' : 'another'} '
          'kind', (tester) async {
        Future<List<double>> way({required bool pushes}) async {
          await show(tester, ['a', kind]);
          final page = find.byKey(Key(kind), skipOffstage: false);
          final way = <double>[];
          Future<void> frames(int count) async {
            for (var i = 0; i < count && page.evaluate().isNotEmpty; i++) {
              await tester.pump(glassPumpStep);
              if (page.evaluate().isNotEmpty) {
                way.add(tester.getTopLeft(page).dx);
              }
            }
          }

          final navigator = Navigator.of(tester.element(page))..pop();
          await frames(gap);
          if (pushes) {
            unawaited(
              navigator.push(
                GlassPageRoute<void>(builder: (_) => const _Block('next')),
              ),
            );
          }
          await frames(60);
          await tester.settleMotion();
          return way;
        }

        final alone = await way(pushes: false);
        final under = await way(pushes: true);
        for (final (i, x) in under.indexed) {
          expect(x, closeTo(alone[i], 0.5), reason: 'frame $i');
        }
        expect(under.last, greaterThan(under.first));
      });
    }
  }

  testWidgets('the bar changes with it as on a push', (tester) async {
    Future<List<String>> bars(List<String> from, List<String> to) async {
      GlassTestWindows.iPhone.apply(tester);
      open = ValueNotifier(from);
      addTearDown(open.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          key: UniqueKey(),
          home: ValueListenableBuilder(
            valueListenable: open,
            builder: (context, names, _) => Navigator(
              pages: [
                for (final name in names)
                  GlassPage<void>(
                    key: ValueKey(name),
                    child: GlassPageScaffold(
                      navigationBar: GlassNavigationBar(
                        title: Text('Title $name'),
                        trailing: [
                          GlassBarItem(
                            label: Text('Edit $name'),
                            onPressed: () {},
                          ),
                        ],
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
              ],
              onDidRemovePage: (_) {},
            ),
          ),
        ),
      );
      await tester.settleMotion();
      open.value = to;
      final frames = <String>[];
      for (var i = 0; i < 45; i++) {
        await tester.pump(glassPumpStep);
        frames.add(
          [
            for (final text in ['Title b', 'Edit b', 'Title next', 'Edit next'])
              if (find.text(text).evaluate().isNotEmpty)
                '$text ${tester.getRect(find.text(text).first)}',
          ].join('\n'),
        );
      }
      await tester.settleMotion();
      return frames;
    }

    final push = await bars(['a', 'b'], ['a', 'b', 'next']);
    final replaced = await bars(['a', 'b'], ['a', 'next']);
    for (final (i, frame) in replaced.indexed) {
      expect(frame, push[i], reason: 'frame $i');
    }
  });
}
