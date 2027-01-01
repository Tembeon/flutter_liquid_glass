import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _view = Key('view');
const _other = Key('other');

Widget _app(Widget home, {TextDirection direction = TextDirection.ltr}) =>
    WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, child) => Directionality(
        textDirection: direction,
        child: GlassTestScope(child: child!),
      ),
      home: home,
    );

GlassBarItem _custom(
  Key key,
  double width, {
  bool removesPadding = false,
}) => GlassBarItem.custom(
  key: ValueKey(key),
  removesPadding: removesPadding,
  child: SizedBox(
    key: key,
    width: width,
    height: 20,
    child: const ColoredBox(color: Color(0xFFFF0000)),
  ),
);

Widget _page({
  List<GlassBarEntry> trailing = const [],
  List<GlassBarEntry>? toolbar,
  GlassBarItem? titleItem,
  GlassTitleItemWidth titleItemWidth = const GlassTitleItemWidth.fill(),
}) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: const Text('Trip'),
    titleItem: titleItem,
    titleItemWidth: titleItemWidth,
    trailing: trailing,
  ),
  toolbar: toolbar == null ? null : GlassToolbar(items: toolbar),
  child: const ColoredBox(color: Color(0xFFFFFFFF)),
);

Rect _capsuleAt(WidgetTester tester, Finder finder) => [
  for (final probe in tester.probeGlassContainers())
    for (final body in probe.unions)
      if (body.frame.rect != null && body.isShown) body.scaledRect,
].singleWhere((rect) => rect.contains(tester.getCenter(finder)));

Matcher _near(double value) => moreOrLessEquals(value, epsilon: 0.01);

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('an item that removes its padding reaches the ends of its '
        'capsule, whose outer end stays (${direction.name})', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      Future<({Rect bar, Rect toolbar})> capsules({
        required bool removes,
      }) async {
        await tester.pumpWidget(
          _app(
            _page(
              trailing: [_custom(_view, 80, removesPadding: removes)],
              toolbar: [
                const GlassBarSpacer.flexible(),
                _custom(_other, 80, removesPadding: removes),
              ],
            ),
            direction: direction,
          ),
        );
        await tester.settleMotion();
        return (
          bar: _capsuleAt(tester, find.byKey(_view)),
          toolbar: _capsuleAt(tester, find.byKey(_other)),
        );
      }

      double outerEnd(Rect rect) =>
          direction == TextDirection.ltr ? rect.right : rect.left;

      final padded = await capsules(removes: false);
      expect(padded.bar.width, _near(88));
      expect(padded.toolbar.width, _near(90));
      final bare = await capsules(removes: true);
      expect(bare.bar.width, _near(80));
      expect(bare.toolbar.width, _near(80));
      expect(outerEnd(bare.bar), _near(outerEnd(padded.bar)));
      expect(outerEnd(bare.toolbar), _near(outerEnd(padded.toolbar)));
      for (final (view, capsule) in [
        (_view, bare.bar),
        (_other, bare.toolbar),
      ]) {
        final content = tester.getRect(find.byKey(view));
        expect(content.left, _near(capsule.left));
        expect(content.right, _near(capsule.right));
      }
    });

    testWidgets('it comes nearer to the item beside it, which keeps its own '
        'padding (${direction.name})', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(
          _page(
            trailing: [
              _custom(_view, 80, removesPadding: true),
              _custom(_other, 60),
            ],
          ),
          direction: direction,
        ),
      );
      await tester.settleMotion();
      final capsule = _capsuleAt(tester, find.byKey(_view));
      final first = tester.getRect(find.byKey(_view));
      final second = tester.getRect(find.byKey(_other));
      expect(capsule.width, _near(80 + 12 + 60 + 4));
      if (direction == TextDirection.ltr) {
        expect(first.left, _near(capsule.left));
        expect(second.left - first.right, _near(12));
      } else {
        expect(first.right, _near(capsule.right));
        expect(first.left - second.right, _near(12));
      }
    });
  }

  testWidgets('a capsule moves to its width as an item on screen gives its '
      'padding up or takes it back', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Future<void> show({required bool removes}) => tester.pumpWidget(
      _app(
        _page(
          trailing: [_custom(_view, 80, removesPadding: removes)],
          toolbar: const [],
        ),
      ),
    );
    double width() => _capsuleAt(tester, find.byKey(_view)).width;
    await show(removes: false);
    await tester.settleMotion();
    for (final (removes, rest) in [(true, 80.0), (false, 88.0)]) {
      var last = width();
      await show(removes: removes);
      for (var i = 0; i < 90; i++) {
        final now = width();
        expect((now - last).abs(), lessThan(2), reason: 'frame $i');
        last = now;
        await tester.pump(glassPumpStep);
      }
      expect(width(), _near(rest));
    }
  });

  testWidgets('a title item that removes its padding fills its capsule, as '
      'wide as the room or as its content', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    for (final (width, expected) in [
      (const GlassTitleItemWidth.fill(), 402.0 - 2 * 16),
      (const GlassTitleItemWidth.fill(max: 200), 200.0),
      (const GlassTitleItemWidth.fitted(), 150.0),
    ]) {
      await tester.pumpWidget(
        _app(
          _page(
            titleItem: _custom(_view, 150, removesPadding: true),
            titleItemWidth: width,
          ),
        ),
      );
      await tester.settleMotion();
      final capsule = _capsuleAt(tester, find.byKey(_view));
      expect(capsule.width, _near(expected), reason: '$width');
      expect(
        tester.getSize(find.byKey(_view)).width,
        _near(expected),
        reason: '$width',
      );
    }
  });

  testWidgets('three items fit without their padding where with it one goes '
      'into the overflow menu', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Future<int> shown({required bool removes}) async {
      await tester.pumpWidget(
        _app(
          _page(
            trailing: [
              for (final key in [_view, _other, const Key('third')])
                _custom(key, 115, removesPadding: removes),
            ],
          ),
        ),
      );
      await tester.settleMotion();
      return [
        for (final key in [_view, _other, const Key('third')])
          if (find.byKey(key).hitTestable().evaluate().isNotEmpty) key,
      ].length;
    }

    expect(await shown(removes: true), 3);
    expect(await shown(removes: false), lessThan(3));
  });
}
