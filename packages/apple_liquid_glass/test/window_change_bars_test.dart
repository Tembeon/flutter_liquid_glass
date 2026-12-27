// The bars in a window that changes its size: what they have for the new one
// stands there in the frame it comes, as all else of the page does, and nothing
// moves after it.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

GlassBarItem _button(String name) => GlassBarItem(
  icon: const SizedBox.square(dimension: 20),
  semanticLabel: name,
  onPressed: () {},
);

Widget _page(String title) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: Text(title),
    leading: [_button('Filter $title')],
    trailing: [_button('Add $title')],
  ),
  toolbar: GlassToolbar(
    items: [_button('Reply $title'), const GlassBarSpacer(), _button('Done')],
  ),
  child: Text('$title body'),
);

/// A page of an app that has room for more in a wide window.
class const _Roomy() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 800;
    return GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: Text(wide ? 'A page in a wide window' : 'A page'),
        leading: [_button('Filter'), if (wide) _button('Sort')],
        trailing: [if (wide) _button('Share'), _button('Add')],
      ),
      toolbar: GlassToolbar(
        items: [
          _button('Reply'),
          const GlassBarSpacer(),
          if (wide) _button('Archive'),
          _button('Done'),
        ],
      ),
      child: const Text('body'),
    );
  }
}

final Map<String, Widget Function()> _scenes = {
  'a split view': () =>
      GlassSplitView(primary: _page('Mail'), secondary: _page('Letter')),
  'a tab with a list and a page beside it': () => GlassTabScaffold(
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
  ),
  'an app that has more in a wide window': () => const _Roomy(),
};

String _described(Rect rect) =>
    '${rect.left.toStringAsFixed(1)} ${rect.top.toStringAsFixed(1)} '
    '${rect.width.toStringAsFixed(1)} x ${rect.height.toStringAsFixed(1)}';

/// The glass the bars draw, by where it stands and how much of it shows.
List<String> _drawn(WidgetTester tester) => [
  for (final probe in tester.probeGlassContainers())
    for (final body in probe.bodies)
      if (body.isShown)
        '${_described(body.rect)} at ${body.opacity.toStringAsFixed(2)}',
]..sort();

void main() {
  const sizes = [1100.0, 900.0, 700.0, 600.0, 420.0];
  GlassTestWindow window(double width) => GlassTestWindow(
    'iPad window $width wide',
    size: Size(width, 800),
    padding: const EdgeInsets.only(top: 24, bottom: 20),
    display: const Size(1376, 1032),
    devicePixelRatio: 2,
  );

  for (final MapEntry(key: name, value: page) in _scenes.entries) {
    for (final from in sizes) {
      for (final to in sizes) {
        if (from == to) continue;
        testWidgets(
          'the bars of $name stand at once as the window goes from '
          '${from.toInt()} to ${to.toInt()}',
          (tester) async {
            window(from).apply(tester);
            await tester.pumpWidget(GlassTestApp(home: page()));
            await tester.settleMotion();
            window(to).apply(tester);
            await tester.pumpMotionFrames(1);
            final first = _drawn(tester);
            await tester.settleMotion();
            expect(first, _drawn(tester));
          },
          variant: TargetPlatformVariant.only(TargetPlatform.iOS),
        );
      }
    }
  }
}
