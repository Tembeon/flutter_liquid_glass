import 'dart:ui' show Tristate;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_items.dart';
import 'support/duo_column.dart';

const _names = ['One', 'Two', 'Three', 'Four', 'Five'];

GlassTab _tab(String name, {WidgetBuilder? builder, Widget? badge}) => GlassTab(
  id: name,
  icon: SizedBox.square(key: Key('$name glyph'), dimension: 24),
  label: Text(name),
  badge: badge,
  builder: builder ?? (_) => _page('$name page'),
);

List<GlassTab> _tabs(int count) => [
  for (final name in _names.take(count)) _tab(name),
];

Widget _page(
  String title, {
  bool hidesTabBar = false,
  List<GlassBarEntry> leading = const [],
  List<GlassBarEntry> trailing = const [],
  List<GlassBarEntry>? toolbar,
  Widget body = const SizedBox.expand(),
}) => GlassPageScaffold(
  hidesTabBar: hidesTabBar,
  navigationBar: GlassNavigationBar(
    title: Text(title),
    leading: leading,
    trailing: trailing,
  ),
  toolbar: toolbar == null ? null : GlassToolbar(items: toolbar),
  child: body,
);

Future<void> _pump(
  WidgetTester tester,
  DuoPose pose,
  Widget home, {
  TextDirection direction = TextDirection.ltr,
}) async {
  pose.window.apply(tester);
  await tester.pumpWidget(duoApp(home, pose, direction: direction));
  await tester.settleMotion();
}

Offset _middleOf(WidgetTester tester, String key) =>
    tester.getCenter(find.byKey(Key(key)).first);

Rect _platterOf(WidgetTester tester) =>
    tester.getRect(find.byType(RawGlassSelector));

void main() {
  for (final (pose, tops) in [
    (duoCover, {3: 492.0, 4: 442.0}),
    (duoInner, {3: 483.0, 4: 433.0}),
  ]) {
    final window = pose.window;
    for (final MapEntry(key: count, value: top) in tops.entries) {
      testWidgets("$window: $count tabs stand at the column's foot, and the "
          'groups of the page above them', (tester) async {
        final app = GlassTabScaffold(
          tabs: [
            _tab(
              'One',
              builder: (_) => _page(
                'One page',
                leading: [barIcon('back')],
                trailing: [barIcon('add')],
                toolbar: [
                  barIcon('trash'),
                  const GlassBarSpacer.flexible(),
                  barIcon('compose'),
                ],
              ),
            ),
            ..._tabs(count).skip(1),
          ],
        );
        for (final direction in TextDirection.values) {
          await _pump(tester, pose, app, direction: direction);
          expect(
            drawnGlassOf(tester),
            containsAllInOrder([
              Rect.fromLTWH(pose.left, pose.tops.first, 48, 48),
              Rect.fromLTWH(pose.left, pose.tops.last, 48, 48),
              Rect.fromLTWH(pose.left, top - 120, 48, 48),
              Rect.fromLTWH(pose.left, top - 60, 48, 48),
              Rect.fromLTWH(pose.left, top, 48, count * 50 + 12),
            ]),
            reason: '$direction',
          );
          for (final (i, name) in _names.take(count).indexed) {
            expect(
              _middleOf(tester, '$name glyph').dx,
              pose.left + 24,
              reason: name,
            );
            expect(
              Rect.fromLTWH(
                pose.left + 2,
                top + 2 + 50 * i,
                44,
                58,
              ).contains(_middleOf(tester, '$name glyph')),
              isTrue,
              reason: name,
            );
          }
        }
      });
    }

    testWidgets('$window: the content fills the window beside the column, and '
        'ends where it does without tabs', (tester) async {
      late EdgeInsets padding;
      late GlassTabLayout? layout;
      await _pump(
        tester,
        pose,
        GlassTabScaffold(
          tabs: [
            _tab(
              'One',
              builder: (context) => _page(
                'One page',
                body: Builder(
                  builder: (context) {
                    padding = MediaQuery.paddingOf(context);
                    layout = GlassTabScaffold.maybeLayoutOf(context);
                    return const SizedBox.expand(key: Key('body'));
                  },
                ),
              ),
            ),
            _tab('Two'),
          ],
        ),
      );
      expect(padding, const EdgeInsets.fromLTRB(0, 82, 84, 34));
      expect(
        tester.getSize(find.byKey(const Key('body'))),
        window.size,
      );
      expect(layout?.placement, GlassTabPlacement.column);
      expect(find.byType(GlassTabBar), findsNothing);
    });
  }

  testWidgets('the tabs hide their titles and keep their names, each glyph in '
      'the middle of its button', (tester) async {
    final semantics = tester.ensureSemantics();
    final app = GlassTabScaffold(tabs: _tabs(3));
    for (final pose in [duoCover, duoInner]) {
      await _pump(tester, pose, app);
      final top = _platterOf(tester).topCenter;
      for (final (i, name) in _names.take(3).indexed) {
        final reason = '$name, ${pose.window}';
        expect(find.text(name), findsNothing, reason: reason);
        expect(find.semantics.byLabel(name), findsOne, reason: reason);
        expect(
          _middleOf(tester, '$name glyph'),
          top + Offset(0, 2 + 29 + 50.0 * i),
          reason: reason,
        );
      }
    }
    semantics.dispose();
  });

  testWidgets("a finger that rests on the cover's tabs opens them: a title "
      'comes in under each glyph, which makes room for it', (tester) async {
    final app = GlassTabScaffold(
      tabs: [
        _tab('One'),
        _tab('Two', badge: const GlassBadge.count(2, key: Key('2'))),
      ],
    );
    for (final direction in TextDirection.values) {
      await _pump(tester, duoCover, app, direction: direction);
      final platter = _platterOf(tester);
      final alone = _middleOf(tester, 'Two glyph');
      final gesture = await tester.startGesture(alone);
      await tester.pumpMotionFrames(13);
      expect(find.text('Two'), findsNothing);
      Offset badge() => _middleOf(tester, '2') - _middleOf(tester, 'Two glyph');
      var last = badge();
      for (var i = 0; i < 100; i++) {
        await tester.pumpMotionFrames(1);
        expect(badge(), within(distance: 2, from: last));
        last = badge();
      }
      final glyph = _middleOf(tester, 'Two glyph');
      final title = tester.getRect(find.text('Two').first);
      expect(title.top, greaterThan(glyph.dy + 10));
      expect(title.center.dx, moreOrLessEquals(platter.center.dx, epsilon: 1));
      expect(title.bottom, lessThan(platter.bottom));
      expect(find.text('One'), findsWidgets);
      final width = tester.getSize(find.byKey(const Key('2')).first).width;
      expect(last.dx.abs(), closeTo(12 - 5 + width / 2, 2));
      expect(_platterOf(tester), platter);
      await gesture.up();
      await tester.settleMotion();
      expect(find.text('Two'), findsNothing);
      expect(_middleOf(tester, 'Two glyph'), alone);
      expect(find.text('Two page'), findsOneWidget);
    }
  });

  testWidgets("a tab's badge ends 2 points past the glass, whatever it "
      "says, 2 below its button's top", (tester) async {
    for (final direction in TextDirection.values) {
      for (final (pose, count) in [
        (duoCover, 3),
        (duoCover, 1000),
        (duoInner, 3),
        (duoInner, 1000),
      ]) {
        await _pump(
          tester,
          pose,
          GlassTabScaffold(
            tabs: [
              _tab('One'),
              _tab('Two', badge: GlassBadge.count(count)),
            ],
          ),
          direction: direction,
        );
        final glass = _platterOf(tester);
        final badge = tester.getRect(find.byType(GlassBadge).first);
        final reason = '${pose.window}, $count, $direction';
        expect(
          direction == TextDirection.ltr
              ? badge.right - glass.right
              : glass.left - badge.left,
          moreOrLessEquals(2),
          reason: reason,
        );
        expect(badge.top, glass.top + 2 + 50 + 2, reason: reason);
      }
    }
  });

  testWidgets('a prominent tab stands in a circle of its own at the foot, the '
      'others over it and the groups over them, with no lens', (tester) async {
    for (final (pose, foot) in [(duoCover, 606.0), (duoInner, 597.0)]) {
      for (final direction in TextDirection.values) {
        await _pump(
          tester,
          pose,
          GlassTabScaffold(
            key: ValueKey((pose, direction)),
            tabs: [
              _tab(
                'One',
                builder: (_) => _page('One page', toolbar: [barIcon('trash')]),
              ),
              GlassTab(
                id: 'Two',
                icon: const SizedBox.square(
                  key: Key('Two glyph'),
                  dimension: 24,
                ),
                label: const Text('Two'),
                prominent: true,
                builder: (_) => _page('Two page'),
              ),
              _tab('Three'),
            ],
          ),
          direction: direction,
        );
        final others = Rect.fromLTWH(pose.left, foot - 12 - 112, 48, 112);
        expect(
          drawnGlassOf(tester),
          containsAllInOrder([
            Rect.fromLTWH(pose.left, others.top - 60, 48, 48),
            others,
            Rect.fromLTWH(pose.left, foot, 48, 48),
          ]),
        );
        expect(
          _middleOf(tester, 'Two glyph'),
          Offset(pose.left + 24, foot + 24),
        );
        expect(
          _middleOf(tester, 'Three glyph').dy,
          others.bottom - 2 - 29,
        );
        Color tint() => IconTheme.of(
          tester.element(find.byKey(const Key('Two glyph')).first),
        ).color!;
        final idle = tint();
        await tester.tapAt(_middleOf(tester, 'Two glyph'));
        await tester.settleMotion();
        expect(find.text('Two page'), findsOneWidget);
        expect(tint(), isNot(idle));
        expect(
          tester
              .widget<RawGlassSelector>(find.byType(RawGlassSelector))
              .selectedIndex,
          isNull,
        );
        await tester.tapAt(_middleOf(tester, 'Three glyph'));
        await tester.settleMotion();
        expect(find.text('Three page'), findsOneWidget);
        expect(tint(), idle);
      }
    }
  });

  testWidgets('a tap selects a tab, a second one pops its pages, and the '
      'groups are those of the tab shown', (tester) async {
    await _pump(
      tester,
      duoCover,
      GlassTabScaffold(
        tabs: [
          _tab(
            'One',
            builder: (_) => _page('One page', trailing: [barIcon('add')]),
          ),
          _tab(
            'Two',
            builder: (_) => _page('Two page', trailing: [barIcon('share')]),
          ),
          _tab('Three'),
        ],
      ),
    );
    final platter = _platterOf(tester);
    Offset button(int index) =>
        platter.topLeft + Offset(24, 2 + 29 + 50.0 * index);
    expect(find.byKey(const Key('add')), findsOneWidget);
    await tester.tapAt(button(1));
    await tester.settleMotion();
    expect(find.text('Two page'), findsOneWidget);
    expect(find.text('One page'), findsNothing);
    expect(_middleOf(tester, 'share'), const Offset(418, 174 + 24));
    expect(find.byKey(const Key('add')), findsNothing);

    Navigator.of(tester.element(find.text('Two page')))
        .push(
          GlassPageRoute<void>(
            builder: (_) => _page('Detail', trailing: [barIcon('star')]),
          ),
        )
        .ignore();
    await tester.settleMotion();
    expect(tester.getCenter(find.backButton()), const Offset(418, 174 + 24));
    expect(_middleOf(tester, 'star'), const Offset(418, 234 + 24));
    expect(_platterOf(tester), platter);
    await tester.tapAt(button(1));
    await tester.settleMotion();
    expect(find.text('Detail'), findsNothing);
    expect(find.text('Two page'), findsOneWidget);
    expect(_middleOf(tester, 'share'), const Offset(418, 174 + 24));
  });

  testWidgets('a page that hides the tab bar has its toolbar at the foot of '
      'the column, and the tabs go toward the edge', (tester) async {
    await _pump(
      tester,
      duoCover,
      GlassTabScaffold(
        tabs: [
          _tab(
            'One',
            builder: (_) => _page('One page', toolbar: [barIcon('trash')]),
          ),
          ..._tabs(3).skip(1),
        ],
      ),
    );
    expect(_middleOf(tester, 'trash').dy, 432 + 24);
    Navigator.of(tester.element(find.text('One page')))
        .push(
          GlassPageRoute<void>(
            builder: (_) => _page(
              'Detail',
              hidesTabBar: true,
              toolbar: [
                barIcon('reply'),
                const GlassBarSpacer.flexible(),
                barIcon('compose'),
              ],
            ),
          ),
        )
        .ignore();
    await tester.settleMotion();
    expect(_middleOf(tester, 'reply').dy, 546 + 24);
    expect(_middleOf(tester, 'compose').dy, 606 + 24);
    expect(_platterOf(tester).topLeft, const Offset(418, 492));
    await tester.tapAt(const Offset(440, 492 + 80));
    await tester.settleMotion();
    expect(find.text('Detail'), findsOneWidget);

    await tester.tapAt(tester.getCenter(find.backButton()));
    await tester.settleMotion();
    expect(_platterOf(tester).topLeft, const Offset(394, 492));
    expect(_middleOf(tester, 'trash').dy, 432 + 24);
  });

  testWidgets('under Reduce Motion the tabs a page hides fade where they '
      'stand', (tester) async {
    await _pump(
      tester,
      duoCover,
      GlassTestScope(
        traits: const GlassTraitsOverrideData(reduceMotion: true),
        child: GlassTabScaffold(
          tabs: [
            _tab(
              'One',
              builder: (_) => _page('One page', hidesTabBar: true),
            ),
            ..._tabs(3).skip(1),
          ],
        ),
      ),
    );
    expect(_platterOf(tester).topLeft, const Offset(394, 492));
    await tester.tapAt(const Offset(394 + 24, 492 + 80));
    await tester.settleMotion();
    expect(find.text('One page'), findsOneWidget);
  });

  testWidgets('the tabs of the column never minimize', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await _pump(
      tester,
      duoCover,
      GlassTabScaffold(
        minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
        tabs: [
          _tab(
            'One',
            builder: (_) => _page(
              'One page',
              trailing: [barIcon('add')],
              body: ListView(
                controller: scroll,
                children: const [SizedBox(height: 4000)],
              ),
            ),
          ),
          ..._tabs(3).skip(1),
        ],
      ),
    );
    final before = _platterOf(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.settleMotion();
    expect(scroll.offset, greaterThan(500));
    expect(_platterOf(tester), before);
    expect(_middleOf(tester, 'add').dy, 174 + 24);
  });

  testWidgets('the search is one more tab, whose page has the field', (
    tester,
  ) async {
    final controller = GlassSearchController();
    addTearDown(controller.dispose);
    await _pump(
      tester,
      duoCover,
      GlassTabScaffold(
        tabs: _tabs(3),
        search: GlassTabBarSearch(controller: controller),
        searchBuilder: (_) => _page('Results'),
      ),
    );
    final platter = _platterOf(tester);
    expect(platter, const Rect.fromLTWH(394, 442, 48, 212));
    expect(find.byType(GlassSearchField), findsNothing);
    await tester.tapAt(platter.bottomCenter - const Offset(0, 31));
    await tester.settleMotion();
    expect(controller.isOpen, isTrue);
    expect(find.text('Results'), findsOneWidget);
    expect(find.byType(GlassSearchField), findsOneWidget);
    expect(_platterOf(tester), platter);
    await tester.tapAt(platter.topCenter + const Offset(0, 31));
    await tester.settleMotion();
    expect(controller.isOpen, isFalse);
    expect(find.text('One page'), findsOneWidget);
  });

  testWidgets("an action's circle stands at the foot, where a prominent tab's "
      'does, under the tabs', (tester) async {
    var pressed = 0;
    await _pump(
      tester,
      duoCover,
      GlassTabScaffold(
        tabs: [
          _tab(
            'One',
            builder: (_) => _page('One page', toolbar: [barIcon('trash')]),
          ),
          ..._tabs(3).skip(1),
        ],
        action: GlassTabBarAction(
          icon: const SizedBox.square(key: Key('action'), dimension: 24),
          semanticLabel: 'Write',
          onPressed: () => pressed++,
        ),
      ),
    );
    expect(
      drawnGlassOf(tester),
      containsAllInOrder(const [
        Rect.fromLTWH(394, 372, 48, 48),
        Rect.fromLTWH(394, 432, 48, 162),
        Rect.fromLTWH(394, 606, 48, 48),
      ]),
    );
    expect(_middleOf(tester, 'trash'), const Offset(418, 372 + 24));
    await tester.tapAt(_middleOf(tester, 'action'));
    await tester.settleMotion();
    expect(pressed, 1);
  });

  testWidgets('a bottom accessory is as wide as its content, in the middle of '
      'its room beside the column, and fills it with what stretches', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      for (final (pose, room) in [
        (duoCover, const Rect.fromLTRB(50, 606, 340, 654)),
        (duoInner, const Rect.fromLTRB(50, 597, 825, 645)),
        (duoCoverCameraLeft, const Rect.fromLTRB(126, 394, 628, 442)),
      ]) {
        for (final width in [61.0, double.infinity]) {
          await _pump(
            tester,
            pose,
            GlassTabScaffold(
              bottomAccessory: SizedBox(key: const Key('player'), width: width),
              tabs: _tabs(2),
            ),
            direction: direction,
          );
          expect(
            tester.getRect(
              find
                  .ancestor(
                    of: find.byKey(const Key('player')),
                    matching: find.byType(GlassSurface),
                  )
                  .first,
            ),
            width.isFinite
                ? Rect.fromCenter(center: room.center, width: 93, height: 48)
                : room,
            reason: '${pose.window}, $width, $direction',
          );
        }
      }
    }
  });

  testWidgets('a bottom accessory lies beside the column, under what a '
      'toolbar keeps in its row', (tester) async {
    late EdgeInsets padding;
    await _pump(
      tester,
      duoCover,
      GlassTabScaffold(
        bottomAccessory: const SizedBox.expand(key: Key('player')),
        tabs: [
          _tab(
            'One',
            builder: (_) => _page(
              'One page',
              toolbar: [
                GlassBarItem(label: const Text('Select'), onPressed: () {}),
              ],
              body: Builder(
                builder: (context) {
                  padding = MediaQuery.paddingOf(context);
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
          _tab('Two'),
        ],
      ),
    );
    final glass = tester.getRect(
      find
          .ancestor(
            of: find.byKey(const Key('player')),
            matching: find.byType(GlassSurface),
          )
          .first,
    );
    expect(glass, const Rect.fromLTRB(50, 606, 340, 654));
    expect(tester.getCenter(find.text('Select')).dy, 606 - 12 - 24);
    expect(padding.bottom, 58 + 60);
  });

  testWidgets('a row stands at the foot its own page has it, over an accessory '
      'or, in a page that hides the tabs, over the window', (tester) async {
    final labels = ValueNotifier('Select');
    addTearDown(labels.dispose);
    late EdgeInsets padding;
    final body = Builder(
      builder: (context) {
        padding = MediaQuery.paddingOf(context);
        return const SizedBox.expand();
      },
    );
    await _pump(
      tester,
      duoCover,
      GlassTabScaffold(
        bottomAccessory: const SizedBox.expand(key: Key('player')),
        tabs: [
          _tab(
            'One',
            builder: (_) => ValueListenableBuilder(
              valueListenable: labels,
              builder: (_, label, _) => _page(
                'One page',
                toolbar: [GlassBarItem(label: Text(label), onPressed: () {})],
                body: body,
              ),
            ),
          ),
          _tab('Two'),
        ],
      ),
    );
    double middle(String text) => tester.getCenter(find.text(text)).dy;
    const over = 606.0 - 12 - 24;
    expect(middle('Select'), over);
    expect(padding.bottom, 58 + 60);

    final navigator = Navigator.of(tester.element(find.text('One page')));
    navigator
        .push(
          GlassPageRoute<void>(
            builder: (_) => _page(
              'Detail',
              hidesTabBar: true,
              toolbar: [
                GlassBarItem(label: const Text('Reply'), onPressed: () {}),
              ],
              body: body,
            ),
          ),
        )
        .ignore();
    await tester.settleMotion();
    final foot = duoCover.window.size.height - 24 - 24;
    expect(middle('Reply'), foot);
    expect(padding.bottom, 58);

    labels.value = 'Choose';
    await tester.settleMotion();
    expect(middle('Reply'), foot);

    navigator.pop();
    await tester.settleMotion();
    expect(middle('Choose'), over);
  });

  testWidgets('a reader comes to the page, then to the column from its top: '
      "the navigation bar's items, the toolbar's and the tabs", (tester) async {
    final semantics = tester.ensureSemantics();
    for (final direction in TextDirection.values) {
      await _pump(
        tester,
        duoCover,
        GlassTabScaffold(
          tabs: [
            _tab(
              'One',
              builder: (_) => _page(
                'One page',
                trailing: [barIcon('add'), barIcon('share')],
                toolbar: [barIcon('trash'), barIcon('compose')],
                body: const Center(child: Text('content')),
              ),
            ),
            ..._tabs(3).skip(1),
          ],
        ),
        direction: direction,
      );
      expect(
        [
          for (final node in tester.semantics.simulatedAccessibilityTraversal())
            if (node.label.isNotEmpty) node.label,
        ],
        [
          'One page',
          'content',
          'add',
          'share',
          'trash',
          'compose',
          'One',
          'Two',
          'Three',
        ],
        reason: '$direction',
      );
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('One'))
            .getSemanticsData()
            .flagsCollection
            .isSelected,
        Tristate.isTrue,
      );
    }
    semantics.dispose();
  });

  testWidgets('the keyboard covers the foot of the column and moves nothing '
      'in it', (tester) async {
    await _pump(
      tester,
      duoCover,
      GlassTabScaffold(
        tabs: [
          _tab(
            'One',
            builder: (_) => _page(
              'One page',
              trailing: [barIcon('add')],
              toolbar: [barIcon('trash')],
            ),
          ),
          ..._tabs(3).skip(1),
        ],
      ),
    );
    final glass = drawnGlassOf(tester);
    tester.view.viewInsets = FakeViewPadding(
      bottom: 304 * tester.view.devicePixelRatio,
    );
    await tester.pump();
    await tester.settleMotion();
    expect(drawnGlassOf(tester), glass);
  });

  testWidgets('a window that loses the column has its tabs at the bottom, '
      'whatever the policy asks, and its pages as they were', (tester) async {
    var built = 0;
    for (final layout in [
      const GlassTabLayoutPolicy.automatic(),
      const GlassTabLayoutPolicy.desktop(),
      GlassTabLayoutPolicy.custom((_, _) => const GlassTabLayout.column()),
    ]) {
      final app = GlassTabScaffold(
        key: ValueKey(layout),
        layout: layout,
        tabs: [
          _tab(
            'One',
            builder: (_) => _page(
              'One page',
              body: _Counted(onInit: () => built++),
            ),
          ),
          ..._tabs(3).skip(1),
        ],
      );
      built = 0;
      await _pump(tester, duoCover, app);
      expect(_platterOf(tester), const Rect.fromLTWH(394, 492, 48, 162));
      await _pump(tester, duoCoverWithoutRoom, app);
      expect(find.byType(GlassTabBar), findsOneWidget);
      expect(_platterOf(tester).bottom, 678 - 21);
      expect(_platterOf(tester).height, 62);
      await _pump(tester, duoCover, app);
      expect(_platterOf(tester), const Rect.fromLTWH(394, 492, 48, 162));
      expect(built, 1);
    }
  });

  testWidgets('tabs an app puts at the bottom beside the column keep the '
      "page's bars in their rows, clear of it", (tester) async {
    await _pump(
      tester,
      duoCover,
      GlassTabScaffold(
        layout: GlassTabLayoutPolicy.custom(
          (_, _) => const GlassTabLayout.bottom(),
        ),
        tabs: [
          _tab(
            'One',
            builder: (_) => _page('One page', trailing: [barIcon('add')]),
          ),
          ..._tabs(3).skip(1),
        ],
      ),
    );
    expect(find.byType(GlassTabBar), findsOneWidget);
    expect(_platterOf(tester).right, lessThanOrEqualTo(382));
    expect(_middleOf(tester, 'add').dy, 48);
    expect(_middleOf(tester, 'add').dx, lessThan(382));
  });
}

class const _Counted({required final VoidCallback onInit})
    extends StatefulWidget {
  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState() extends State<_Counted> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
