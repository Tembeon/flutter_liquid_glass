// An app's own toolbar that should look and move like GlassToolbar, written
// on the public island API only: items are islands, a capsule is a union of
// its items, a push swaps the item set. Friction ids (F1, F2, ...) are the
// ranked list in the bars-on-public-islands plan.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'scenario_support.dart';

/// A capsule of the toolbar: its name is its union, its items its islands.
typedef Capsule = (String name, List<String> items);

/// GlassToolbar's metrics as an app copies them: 48 tall items, capsules 12
/// apart, glass fused at 12.
const double _itemWidth = 44;
const double _height = 48;
const double _capsuleGap = 12;

class CustomToolbar extends StatefulWidget {
  const CustomToolbar({
    required this.capsules,
    this.slides = false,
    this.variant = GlassContainerVariant.standard,
    super.key,
  });

  final List<Capsule> capsules;

  /// Whether the items sit in a MotionLayout, so a change made inside
  /// withSpring slides them; in a plain Row they jump.
  final bool slides;

  /// The container's animation: GlassToolbar's is the toolbar's.
  final GlassContainerVariant variant;

  @override
  State<CustomToolbar> createState() => CustomToolbarState();
}

class CustomToolbarState extends State<CustomToolbar> {
  late List<Capsule> capsules = widget.capsules;

  void show(List<Capsule> next) => setState(() => capsules = next);

  @override
  Widget build(BuildContext context) {
    // A gap is a child of its own: a MotionLayout keeps each child's size
    // and centers it on its sliding rect, so padding that moves between
    // children would shift their content by half of it.
    final items = [
      for (final (index, (name, ids)) in capsules.indexed) ...[
        if (index > 0) SizedBox(key: ValueKey('gap-$name'), width: _capsuleGap),
        for (final id in ids)
          GlassIsland(
            key: ValueKey(id),
            id: id,
            union: name,
            child: SizedBox(
              key: ValueKey('content-$id'),
              width: _itemWidth,
              height: _height,
            ),
          ),
      ],
    ];
    return scenarioApp(
      GlassContainer(
        spacing: _capsuleGap,
        variant: widget.variant,
        child: widget.slides
            ? MotionLayout(
                layoutBuilder: (context, children) =>
                    Row(mainAxisSize: MainAxisSize.min, children: children),
                children: items,
              )
            : Row(mainAxisSize: MainAxisSize.min, children: items),
      ),
    );
  }
}

CustomToolbarState _toolbar(WidgetTester tester) =>
    tester.state<CustomToolbarState>(find.byType(CustomToolbar));

/// The capsule bodies left to right.
List<Rect> _capsules(WidgetTester tester) =>
    [for (final body in containerBodies(tester)) bodyRect(tester, body)]
      ..sort((a, b) => a.left.compareTo(b.left));

/// The trailing capsule's body as it draws now, and how much it swells.
(Rect, double) _trailing(WidgetTester tester) {
  final bodies = containerBodies(tester)
    ..sort((a, b) => a.rect!.left.compareTo(b.rect!.left));
  final last = bodies.last;
  return (bodyRect(tester, last), swellOf(last));
}

void main() {
  setUp(MotionClock.debugReset);

  const start = <Capsule>[
    ('leading', ['back']),
    ('trailing', ['share', 'plus']),
  ];

  testWidgets('a capsule is a union of its items: one body over them, no '
      'glass of their own', (tester) async {
    await tester.pumpWidget(const CustomToolbar(capsules: start));
    await tester.pump();
    final capsules = _capsules(tester);
    expect(capsules, hasLength(2));
    expect(
      capsules.last,
      contentOf(tester, 'share').expandToInclude(
        contentOf(tester, 'plus'),
      ),
    );
    expect(islandFrame(tester, 'share'), isNull);
  });

  testWidgets('an item added to a capsule: the capsule grows to take it in '
      'and swells on the default container animation; the new item shows its '
      'content in place at once', (tester) async {
    await tester.pumpWidget(const CustomToolbar(capsules: start));
    await tester.pump();
    final before = _capsules(tester).last;
    _toolbar(tester).show([
      ('leading', ['back']),
      ('trailing', ['share', 'plus', 'edit']),
    ]);
    await tester.pump();
    expect(_trailing(tester).$1.width, moreOrLessEquals(before.width));
    // F4: GlassToolbar's B20 grows an item that joins from the old capsule's
    // center at 0.2, blurred; a union member's content just appears.
    expect(showsContent('edit'), isTrue);
    expect(
      contentOf(tester, 'edit').left,
      moreOrLessEquals(before.right),
    );
    var swell = 1.0;
    for (var i = 0; i < 40; i++) {
      await tester.pump(scenarioFrame);
      final (_, s) = _trailing(tester);
      if (s > swell) swell = s;
    }
    expect(swell, greaterThan(1.01));
    await tester.pumpAndSettle();
    expect(_trailing(tester).$1.width, moreOrLessEquals(3 * _itemWidth));
  });

  testWidgets('an item removed from a capsule: the capsule shrinks to its '
      'new bounds and swells; the item content goes at once', (tester) async {
    await tester.pumpWidget(const CustomToolbar(capsules: start));
    await tester.pump();
    _toolbar(tester).show([
      ('leading', ['back']),
      ('trailing', ['share']),
    ]);
    await tester.pump();
    expect(showsContent('plus'), isFalse);
    expect(_trailing(tester).$1.width, moreOrLessEquals(2 * _itemWidth));
    var swell = 1.0;
    for (var i = 0; i < 40; i++) {
      await tester.pump(scenarioFrame);
      final (_, s) = _trailing(tester);
      if (s > swell) swell = s;
    }
    expect(swell, greaterThan(1.01));
    await tester.pumpAndSettle();
    expect(_trailing(tester).$1.width, moreOrLessEquals(_itemWidth));
  });

  testWidgets('an item regrouped into the other capsule: both bodies move to '
      'their new bounds on the container animation, and the item content, '
      'which layout moved, slides there from where it stood', (tester) async {
    await tester.pumpWidget(
      const CustomToolbar(
        capsules: [
          ('leading', ['back', 'share']),
          ('trailing', ['plus']),
        ],
      ),
    );
    await tester.pump();
    final shareBefore = contentOf(tester, 'share');
    _toolbar(tester).show([
      ('leading', ['back']),
      ('trailing', ['share', 'plus']),
    ]);
    await tester.pump();
    expect(contentOf(tester, 'share').left, moreOrLessEquals(shareBefore.left));
    final first = _capsules(tester);
    expect(first.first.width, moreOrLessEquals(2 * _itemWidth));
    await pumpFrames(tester, 4);
    expect(
      contentOf(tester, 'share').left,
      inExclusiveRange(shareBefore.left, shareBefore.left + _capsuleGap),
    );
    await tester.pumpAndSettle();
    expect(
      contentOf(tester, 'share').left,
      moreOrLessEquals(shareBefore.left + _capsuleGap),
    );
    final settled = _capsules(tester);
    expect(settled.first.width, moreOrLessEquals(_itemWidth));
    expect(settled.last.width, moreOrLessEquals(2 * _itemWidth));
  });

  testWidgets('in a MotionLayout inside withGlassContainerAnimation that '
      'names the toolbar variant the regrouped content slides with the '
      'bodies, and both capsules swell', (tester) async {
    await tester.pumpWidget(
      const CustomToolbar(
        slides: true,
        variant: GlassContainerVariant.toolbar,
        capsules: [
          ('leading', ['back', 'share']),
          ('trailing', ['plus']),
        ],
      ),
    );
    await tester.pump();
    final shareBefore = contentOf(tester, 'share');
    withGlassContainerAnimation(
      () => _toolbar(tester).show([
        ('leading', ['back']),
        ('trailing', ['share', 'plus']),
      ]),
      change: const GlassContainerChange(
        variant: GlassContainerVariant.toolbar,
      ),
    );
    await tester.pump();
    expect(
      contentOf(tester, 'share').left,
      moreOrLessEquals(shareBefore.left, epsilon: 0.5),
    );
    final swells = <double>[1, 1];
    for (var i = 0; i < 40; i++) {
      await tester.pump(scenarioFrame);
      final bodies = containerBodies(tester)
        ..sort((a, b) => a.rect!.left.compareTo(b.rect!.left));
      for (final (index, body) in bodies.indexed) {
        if (swellOf(body) > swells[index]) swells[index] = swellOf(body);
      }
    }
    expect(swells, everyElement(greaterThan(1.01)));
    expect(
      contentOf(tester, 'share').left,
      moreOrLessEquals(shareBefore.left + _capsuleGap, epsilon: 0.5),
    );
  });

  testWidgets('inside withGlassContainerAnimation a capsule an item joins '
      'swells, as it does for an insert; the container spring spelled out in '
      'withSpring is an app spring, with no swell', (tester) async {
    for (final containers in [true, false]) {
      MotionClock.debugReset();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(const CustomToolbar(capsules: start));
      await tester.pump();
      void add() => _toolbar(tester).show([
        ('leading', ['back']),
        ('trailing', ['share', 'plus', 'edit']),
      ]);
      if (containers) {
        withGlassContainerAnimation(add);
      } else {
        withSpring(
          const Spring.response(
            0.5,
            dampingRatio: 0.7,
            reduced: Spring.response(0.5),
          ),
          add,
        );
      }
      await tester.pump();
      var swell = 1.0;
      for (var i = 0; i < 40; i++) {
        await tester.pump(scenarioFrame);
        final (_, s) = _trailing(tester);
        if (s > swell) swell = s;
      }
      expect(swell, containers ? greaterThan(1.01) : 1);
    }
  });

  testWidgets('in a MotionLayout an item removed inside withSpring leaves '
      'its capsule at once: the layout keeps it built while it goes, drawing '
      'nothing of its own, and the capsule moves to its new bounds', (
    tester,
  ) async {
    await tester.pumpWidget(const CustomToolbar(slides: true, capsules: start));
    await tester.pump();
    final before = _capsules(tester).last;
    final snapshots = GlassIsland.debugSnapshots;
    withSpring(Spring.smooth, () {
      _toolbar(tester).show([
        ('leading', ['back']),
        ('trailing', ['share']),
      ]);
    });
    await tester.pump();
    await pumpFrames(tester, 5);
    expect(showsContent('plus'), isTrue);
    expect(paintsContent(tester, 'plus'), isFalse);
    expect(paintsContent(tester, 'share'), isTrue);
    final moving = _capsules(tester).last;
    expect(moving.width, lessThan(before.width - 4));
    expect(moving.width, greaterThan(_itemWidth));
    expect(containerBodies(tester), hasLength(2));
    await tester.pumpAndSettle();
    expect(showsContent('plus'), isFalse);
    expect(_capsules(tester).last.width, moreOrLessEquals(_itemWidth));
    expect(GlassIsland.debugSnapshots, snapshots);
  });

  testWidgets('a push swaps the trailing items: the back capsule stays, the '
      "trailing capsule's body morphs to the new set, the old items' content "
      'cuts and the new content appears at once (F4)', (tester) async {
    await tester.pumpWidget(const CustomToolbar(capsules: start));
    await tester.pump();
    final back = contentOf(tester, 'back');
    final before = _capsules(tester).last;
    _toolbar(tester).show([
      ('leading', ['back']),
      ('trailing', ['edit']),
    ]);
    await tester.pump();
    expect(contentOf(tester, 'back'), back);
    expect(showsContent('share'), isFalse);
    expect(showsContent('edit'), isTrue);
    final bodies = containerBodies(tester);
    expect(bodies, hasLength(2), reason: 'no leaving glass of its own');
    expect(_trailing(tester).$1, before);
    await tester.pumpAndSettle();
    expect(_trailing(tester).$1.width, moreOrLessEquals(_itemWidth));
  });

  testWidgets('a new capsule of two items appears whole: no growth out of '
      'the capsule beside it, no materialize, no swell (F4)', (tester) async {
    await tester.pumpWidget(
      const CustomToolbar(
        capsules: [
          ('leading', ['back']),
        ],
      ),
    );
    await tester.pump();
    _toolbar(tester).show(start);
    await tester.pump();
    await tester.pump(scenarioFrame);
    final (body, swell) = _trailing(tester);
    expect(
      body,
      contentOf(tester, 'share').expandToInclude(contentOf(tester, 'plus')),
    );
    expect(swell, 1);
    expect(containerBodies(tester).every((body) => body.opacity == 1), isTrue);
  });

  testWidgets('pressing an interactive item of a capsule lifts nothing: the '
      "item draws no glass of its own and the capsule's body does not follow "
      'the finger (F8)', (tester) async {
    await tester.pumpWidget(
      scenarioApp(
        GlassContainer(
          spacing: _capsuleGap,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final id in ['share', 'plus'])
                GlassIsland(
                  key: ValueKey(id),
                  id: id,
                  union: 'trailing',
                  interactive: true,
                  child: SizedBox(
                    key: ValueKey('content-$id'),
                    width: _itemWidth,
                    height: _height,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    final before = _capsules(tester).single;
    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('share'))),
    );
    await pumpFrames(tester, 12);
    expect(islandFrame(tester, 'share'), isNull);
    final (pressed, swell) = _trailing(tester);
    expect(pressed, before);
    expect(swell, 1);
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'native: on a push the old items leave drawn, shrinking into their '
    'survivor, while the new ones grow',
    (tester) async {
      await tester.pumpWidget(const CustomToolbar(capsules: start));
      await tester.pump();
      _toolbar(tester).show([
        ('leading', ['back']),
        ('trailing', ['edit']),
      ]);
      await tester.pump();
      await pumpFrames(tester, 2);
      expect(containerBodies(tester).length, greaterThan(2));
    },
    skip: true, // F4: a union member leaves no glass and no content.
  );

  testWidgets(
    'native: an item that joins a capsule grows out of it from 0.2',
    (tester) async {
      await tester.pumpWidget(const CustomToolbar(capsules: start));
      await tester.pump();
      _toolbar(tester).show([
        ('leading', ['back']),
        ('trailing', ['share', 'plus', 'edit']),
      ]);
      await tester.pump();
      expect(contentOf(tester, 'edit').width, lessThan(_itemWidth / 2));
    },
    skip: true, // F4: a union member's content has no entry of its own.
  );
}
