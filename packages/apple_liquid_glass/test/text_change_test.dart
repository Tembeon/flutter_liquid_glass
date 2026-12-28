// Glass as the app's text turns to read the other way, with another language,
// or takes another size, with a setting of the system: Flutter lays the whole
// page out anew in one frame, and the glass stands at its new place in it.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

GlassBarItem _button(String name) => GlassBarItem(
  icon: const SizedBox.square(dimension: 20),
  semanticLabel: name,
  onPressed: () {},
);

GlassBarItem _word(String name) =>
    GlassBarItem(label: Text(name), onPressed: () {});

Widget _page(String title) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: Text(title),
    leading: [_button('Filter $title')],
    trailing: [_word('Edit'), _button('Add $title')],
  ),
  toolbar: GlassToolbar(
    items: [_button('Reply $title'), const GlassBarSpacer(), _word('Done')],
  ),
  child: Text('$title body'),
);

Widget _islands({required bool column}) => GlassPageScaffold(
  child: GlassContainer(
    spacing: 12,
    child: Align(
      alignment: AlignmentDirectional.bottomEnd,
      child: Flex(
        direction: column ? Axis.vertical : Axis.horizontal,
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          for (final (id, union) in [('a', null), ('b', 'u'), ('c', 'u')])
            GlassIsland(
              id: id,
              union: union,
              child: SizedBox(height: 44, child: Text('is $id')),
            ),
        ],
      ),
    ),
  ),
);

Widget _tabs() => GlassTabScaffold(
  search: GlassTabBarSearch(controller: _search),
  searchBuilder: (_) => const SizedBox(),
  bottomAccessory: const SizedBox(height: 48, child: Text('Song')),
  tabs: [
    for (final name in ['Mail', 'Notes'])
      GlassTab(
        id: name,
        icon: const SizedBox.square(dimension: 20),
        label: Text(name),
        builder: (_) => _page(name),
        detailPlaceholderBuilder: (_) => _page('Nothing open'),
      ),
  ],
);

final GlassSearchController _search = GlassSearchController();

final Map<String, Widget Function()> _scenes = {
  'a page': () => _page('Mail'),
  'a split view': () =>
      GlassSplitView(primary: _page('Mail'), secondary: _page('Letter')),
  'tabs with a list and a page beside it': _tabs,
  'a row of islands': () => _islands(column: false),
  'a column of islands': () => _islands(column: true),
};

/// The text the app is set in.
typedef _Setting = ({TextDirection direction, double scale});

const _Setting _plain = (direction: TextDirection.ltr, scale: 1);

const Map<String, _Setting> _settings = {
  'turns to read from the right': (direction: TextDirection.rtl, scale: 1),
  'takes another size': (direction: TextDirection.ltr, scale: 1.35),
  'does both': (direction: TextDirection.rtl, scale: 1.35),
};

final ValueNotifier<_Setting> _setting = ValueNotifier(_plain);

Widget _app(Widget home, {TransitionBuilder? builder}) => GlassTestApp(
  builder: (context, child) => ValueListenableBuilder(
    valueListenable: _setting,
    builder: (context, setting, _) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(setting.scale),
      ),
      child: Directionality(
        textDirection: setting.direction,
        child: Builder(
          builder: (context) => builder?.call(context, child) ?? child!,
        ),
      ),
    ),
  ),
  home: home,
);

String _described(Rect rect) =>
    '${rect.left.toStringAsFixed(1)} ${rect.top.toStringAsFixed(1)} '
    '${rect.width.toStringAsFixed(1)} x ${rect.height.toStringAsFixed(1)}';

/// The glass on the screen, by where it stands and how much of it shows.
List<String> _drawn(WidgetTester tester) => [
  for (final probe in tester.probeGlassContainers())
    for (final body in probe.bodies)
      if (body.isShown)
        '${_described(body.rect)} at ${body.opacity.toStringAsFixed(2)}',
]..sort();

void main() {
  setUp(() => _setting.value = _plain);

  for (final MapEntry(key: name, value: scene) in _scenes.entries) {
    for (final window in [
      GlassTestWindows.iPhone,
      GlassTestWindows.iPadPro11,
    ]) {
      for (final MapEntry(key: turn, value: setting) in _settings.entries) {
        testWidgets(
          'the glass of $name on an ${window.name} stands at once as the text '
          '$turn and back',
          (tester) async {
            window.apply(tester);
            await tester.pumpWidget(_app(scene()));
            await tester.settleMotion();
            for (final to in [setting, _plain]) {
              final before = _drawn(tester);
              expect(before, isNotEmpty);
              _setting.value = to;
              await tester.pumpMotionFrames(1);
              final first = _drawn(tester);
              expect(first, isNot(before));
              await tester.settleMotion();
              expect(first, _drawn(tester));
            }
          },
          variant: TargetPlatformVariant.only(TargetPlatform.iOS),
        );
      }
    }
  }

  for (final MapEntry(key: turn, value: setting) in _settings.entries) {
    testWidgets('toasts stand at once as the text $turn', (tester) async {
      GlassTestWindows.iPadPro11.apply(tester);
      final page = GlobalKey();
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(child: SizedBox.expand(key: page)),
          builder: (context, child) => GlassToaster(
            alignment: AlignmentDirectional.bottomStart,
            child: child!,
          ),
        ),
      );
      const titles = ['Copied', 'Saved to Files'];
      for (final title in titles) {
        showGlassToast(
          context: page.currentContext!,
          duration: null,
          toast: GlassToast(title: Text(title)),
        );
      }
      await tester.settleMotion();
      List<Rect> drawn() => [
        for (final title in titles)
          tester.getRect(
            find.ancestor(
              of: find.text(title),
              matching: find.byType(GlassToast),
            ),
          ),
      ];
      _setting.value = setting;
      await tester.pumpMotionFrames(1);
      final first = drawn();
      await tester.settleMotion();
      for (final (i, rect) in drawn().indexed) {
        expect(first[i], rectMoreOrLessEquals(rect, epsilon: 0.01));
      }
    });
  }

  testWidgets('an island that an app moves as it turns its text slides', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(_app(_islands(column: false)));
    await tester.settleMotion();
    final before = _drawn(tester);
    withSpring(
      Spring.smooth,
      () => _setting.value = (direction: TextDirection.rtl, scale: 1),
    );
    await tester.pumpMotionFrames(1);
    final first = _drawn(tester);
    await tester.settleMotion();
    expect(_drawn(tester), isNot(before));
    expect(first, isNot(_drawn(tester)));
  });
}
