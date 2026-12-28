import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/duo_column.dart';
import 'support/painted_fills.dart';

const _glyphs = {
  'trash': Color(0xFFFF0000),
  'reply': Color(0xFF00FF00),
  'compose': Color(0xFF0000FF),
};
const _tab = Color(0xFFFF00FF);

GlassBarItem _icon(String name) => GlassBarItem(
  icon: SizedBox.square(
    dimension: 22,
    child: ColoredBox(color: _glyphs[name]!),
  ),
  semanticLabel: name,
  onPressed: () {},
);

Widget _page(
  String title, {
  required List<String> tools,
  bool hidesTabBar = false,
}) => GlassPageScaffold(
  hidesTabBar: hidesTabBar,
  navigationBar: GlassNavigationBar(title: Text(title)),
  toolbar: GlassToolbar(
    items: [
      for (final (i, name) in tools.indexed) ...[
        if (i > 0) const GlassBarSpacer.flexible(),
        _icon(name),
      ],
    ],
  ),
  child: const SizedBox.expand(),
);

typedef _Glass = ({Rect rect, double opacity});

final class _Column(final WidgetTester tester, final DuoPose pose) {
  Future<void> pump({
    TextDirection direction = TextDirection.ltr,
    bool reduceMotion = false,
    ValueListenable<bool>? hides,
  }) async {
    pose.window.apply(tester);
    await tester.pumpWidget(
      duoApp(
        GlassTestScope(
          traits: GlassTraitsOverrideData(
            reduceMotion: reduceMotion,
            prefersCrossFade: false,
          ),
          child: GlassTabScaffold(
            tabs: [
              for (final name in ['One', 'Two', 'Three'])
                GlassTab(
                  id: name,
                  icon: const SizedBox.square(
                    dimension: 24,
                    child: ColoredBox(color: _tab),
                  ),
                  label: Text(name),
                  builder: (_) => ValueListenableBuilder(
                    valueListenable: hides ?? ValueNotifier(false),
                    builder: (_, hidden, _) => _page(
                      '$name page',
                      tools: ['trash'],
                      hidesTabBar: hidden,
                    ),
                  ),
                ),
            ],
          ),
        ),
        pose,
        direction: direction,
      ),
    );
    await tester.settleMotion();
  }

  NavigatorState get navigator => Navigator.of(
    tester.element(find.text('One page', skipOffstage: false)),
  );

  void push(Widget page) =>
      navigator.push(GlassPageRoute<void>(builder: (_) => page)).ignore();

  // The first frame of a change, which has it at its start, and the one after.
  Future<void> begin() async {
    await tester.pump();
    await tester.pump(glassPumpStep);
  }

  // The glass of the toolbar's groups, from the top.
  List<_Glass> get toolbar => [
    for (final container in tester.probeGlassContainers())
      for (final body in container.bodies)
        if (body.isShown && body.scaledRect.top > 300)
          (rect: body.scaledRect, opacity: body.opacity),
  ]..sort((a, b) => a.rect.top.compareTo(b.rect.top));

  RenderBox get _root => tester.binding.renderViews.first.child!;

  // How the glyph of [name] is drawn, or null where it is not.
  PaintedFill? glyph(String name) => paintedFills(
    _root,
    _glyphs[name]!,
  ).where((fill) => fill.opacity > 0).firstOrNull;

  // The glass of the tabs, and how opaque their glyphs are drawn.
  Rect get tabs =>
      drawnGlassOf(tester).singleWhere((rect) => rect.height == 162);

  double get tabGlyphs => paintedFills(
    _root,
    _tab,
  ).fold(0, (most, fill) => fill.opacity > most ? fill.opacity : most);

  double get tabGlass => tester
      .widgetList<MotionTransition>(
        find.ancestor(
          of: find.byType(RawGlassSelector),
          matching: find.byType(MotionTransition),
        ),
      )
      .fold(1, (shown, fade) => shown * (fade.opacity?.value ?? 1));
}

const _detail = ['reply', 'compose'];

void main() {
  for (final (pose, :tabs, :gone, :rest, :foot) in [
    (
      duoCover,
      tabs: const Offset(394, 492),
      gone: const Offset(418, 495),
      rest: const Offset(394, 432),
      foot: const Offset(394, 606),
    ),
    (
      duoInner,
      tabs: const Offset(879, 483),
      gone: const Offset(903, 486),
      rest: const Offset(879, 423),
      foot: const Offset(879, 597),
    ),
  ]) {
    final window = pose.window;
    Rect group(Offset at, [double up = 0]) =>
        (at - Offset(0, up)) & const Size.square(48);

    testWidgets('$window: on a push that hides the tabs their glass stands '
        'empty beside its place and goes there', (tester) async {
      final column = _Column(tester, pose);
      await column.pump();
      expect(column.tabs.topLeft, tabs);
      column.push(_page('Detail', tools: _detail, hidesTabBar: true));
      await column.begin();
      expect(column.tabs.topLeft, gone);
      expect(column.tabGlyphs, 0);
      expect(column.tabGlass, moreOrLessEquals(0.84, epsilon: 0.01));
      for (var i = 0; i < 6; i++) {
        await tester.pump(glassPumpStep);
        expect(column.tabs.topLeft, gone);
      }
      expect(column.tabGlass, 0);
    });

    testWidgets('$window: there the lowest group of the new toolbar settles in '
        'at the foot and the other one parts from it, the old one gone at '
        'once', (tester) async {
      final column = _Column(tester, pose);
      await column.pump();
      expect(column.toolbar.single.rect, group(rest));
      column.push(_page('Detail', tools: _detail, hidesTabBar: true));
      await tester.pump();
      expect(column.toolbar, isEmpty);
      expect(column.glyph('trash'), isNull);
      await tester.pump(glassPumpStep);
      final [upper, lower] = column.toolbar;
      expect(lower.rect.center, group(foot).center);
      expect(lower.rect.width, moreOrLessEquals(57.6, epsilon: 0.3));
      expect(upper.rect.center.dy, moreOrLessEquals(foot.dy + 24, epsilon: 2));
      var last = (upper: upper.rect.center.dy, width: lower.rect.width);
      for (var i = 0; i < 17; i++) {
        await tester.pump(glassPumpStep);
        final [upper, lower] = column.toolbar;
        expect(
          lower.rect.center,
          within(distance: 0.01, from: group(foot).center),
        );
        expect(lower.rect.width, lessThanOrEqualTo(last.width));
        expect(upper.rect.center.dy, lessThan(last.upper));
        expect(
          column.glyph('reply')!.whole.center,
          within(distance: 0.5, from: upper.rect.center),
        );
        last = (upper: upper.rect.center.dy, width: lower.rect.width);
      }
      expect(last.width, moreOrLessEquals(48, epsilon: 0.1));
      expect(last.upper, moreOrLessEquals(foot.dy - 60 + 24, epsilon: 2));
      await tester.settleMotion();
      expect(
        [for (final glass in column.toolbar) glass.rect],
        [group(foot, 60), group(foot)],
      );
    });

    testWidgets('$window: a pop has the tabs and the glass of the toolbar in '
        'place from its first frame, and only the glyph comes in', (
      tester,
    ) async {
      final column = _Column(tester, pose);
      await column.pump();
      column.push(_page('Detail', tools: _detail, hidesTabBar: true));
      await tester.settleMotion();
      column.navigator.pop();
      await tester.pump();
      for (var i = 0; i < 20; i++) {
        expect(column.tabs.topLeft, tabs);
        expect(column.tabGlyphs, 1);
        expect(column.tabGlass, 1);
        expect(column.toolbar, [(rect: group(rest), opacity: 1.0)]);
        expect(column.glyph('reply'), isNull);
        expect(column.glyph('compose'), isNull);
        final glyph = column.glyph('trash');
        switch (i) {
          case 0:
            expect(glyph, isNull);
          case 1:
            expect(glyph!.opacity, lessThan(0.1));
            expect(glyph.whole.width, moreOrLessEquals(22 * 1.2, epsilon: 0.2));
          case 16:
            expect(glyph!.opacity, greaterThan(0.95));
            expect(glyph.whole.width, moreOrLessEquals(22, epsilon: 0.2));
        }
        await tester.pump(glassPumpStep);
      }
    });
  }

  testWidgets('the tabs of a column on the left go to the left', (
    tester,
  ) async {
    final column = _Column(tester, duoCoverCameraLeft);
    await column.pump();
    final stood = column.tabs.topLeft;
    column.push(_page('Detail', tools: _detail, hidesTabBar: true));
    await column.begin();
    expect(column.tabs.topLeft, stood + const Offset(-24, 3));
  });

  testWidgets('a toolbar that stands where the other one did keeps its glass '
      'still, and its glyph comes from 1.2 of its size', (tester) async {
    final column = _Column(tester, duoCover);
    await column.pump();
    const group = Rect.fromLTWH(394, 432, 48, 48);
    for (final (turn, comes, goes) in <(VoidCallback, String, String)>[
      (
        () => column.push(_page('Detail', tools: ['reply'])),
        'reply',
        'trash',
      ),
      (column.navigator.pop, 'trash', 'reply'),
    ]) {
      turn();
      await tester.pump();
      var shown = 0.0;
      var size = 22 * 1.2 + 0.1;
      for (var i = 0; i < 16; i++) {
        await tester.pump(glassPumpStep);
        expect(column.toolbar, [(rect: group, opacity: 1.0)]);
        expect(column.glyph(goes), isNull);
        final glyph = column.glyph(comes)!;
        expect(glyph.whole.center, within(distance: 0.01, from: group.center));
        expect(glyph.opacity, greaterThan(shown));
        expect(glyph.whole.width, lessThan(size));
        (shown, size) = (glyph.opacity, glyph.whole.width);
      }
      expect(shown, greaterThan(0.95));
      await tester.settleMotion();
    }
  });

  testWidgets('a group more parts from the one that stays, and goes at once', (
    tester,
  ) async {
    final column = _Column(tester, duoCover);
    await column.pump();
    const stays = Rect.fromLTWH(394, 432, 48, 48);
    column.push(_page('Detail', tools: _detail));
    await column.begin();
    var last = 480.0;
    for (var i = 0; i < 16; i++) {
      final glass = column.toolbar;
      expect(glass, contains((rect: stays, opacity: 1.0)));
      final upper = glass.reduce(
        (a, b) => a.rect.center.dy <= b.rect.center.dy ? a : b,
      );
      expect(upper.rect.center.dy, lessThan(last));
      last = upper.rect.center.dy;
      await tester.pump(glassPumpStep);
    }
    await tester.settleMotion();
    expect(
      [for (final glass in column.toolbar) glass.rect],
      [stays.translate(0, -60), stays],
    );
    column.navigator.pop();
    await tester.pump();
    expect(column.toolbar, [(rect: stays, opacity: 1.0)]);
  });

  testWidgets('under Reduce Motion they go and come so too, with no swell', (
    tester,
  ) async {
    final column = _Column(tester, duoCover);
    await column.pump(reduceMotion: true);
    column.push(_page('Detail', tools: _detail, hidesTabBar: true));
    await column.begin();
    expect(column.tabs.topLeft, const Offset(418, 495));
    expect(column.tabGlyphs, 0);
    const foot = Rect.fromLTWH(394, 606, 48, 48);
    final [upper, lower] = column.toolbar;
    expect(lower.rect, foot);
    expect(upper.rect.size, foot.size);
    expect(upper.rect.top, moreOrLessEquals(606, epsilon: 2));
    expect(column.glyph('compose')!.whole.width, moreOrLessEquals(22));
    await tester.settleMotion();
    column.navigator.pop();
    await column.begin();
    expect(column.tabs.topLeft, const Offset(394, 492));
    expect(column.tabGlass, 1);
    expect(column.toolbar, [
      (rect: const Rect.fromLTWH(394, 432, 48, 48), opacity: 1.0),
    ]);
    expect(column.glyph('trash')!.whole.width, moreOrLessEquals(22));
  });

  testWidgets('a page that hides the tabs and shows them as it stands does so '
      'in one frame', (tester) async {
    final hides = ValueNotifier(false);
    addTearDown(hides.dispose);
    final column = _Column(tester, duoCover);
    await column.pump(hides: hides);
    for (final (hidden, top) in [(true, 606.0), (false, 432.0)]) {
      hides.value = hidden;
      await tester.pump();
      for (var frame = 0; frame < 12; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(column.tabGlass, hidden ? 0 : 1);
        expect(column.toolbar, [
          (rect: Rect.fromLTWH(394, top, 48, 48), opacity: 1.0),
        ]);
        expect(column.glyph('trash')!.opacity, 1);
      }
    }
  });
}
