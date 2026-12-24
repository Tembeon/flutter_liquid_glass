// Where the navigation bar stands while something has it out of its place: a
// search over it, or a page that has no bar. Whatever changes on the way, it
// goes on from where it is drawn.
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

GlassBarItem _icon(String name) => GlassBarItem(
  key: ValueKey(name),
  icon: SizedBox.square(key: ValueKey('icon $name'), dimension: 20),
  semanticLabel: name,
  onPressed: () {},
);

Widget _page(
  String name, {
  bool bar = true,
  Key? key,
  GlassSearchController? search,
}) => GlassPageScaffold(
  navigationBar: bar
      ? GlassNavigationBar(
          key: key,
          title: Text(name),
          trailing: [_icon(name)],
        )
      : null,
  toolbar: search == null
      ? null
      : GlassToolbar(items: [GlassBarSearchItem(controller: search)]),
  child: const SizedBox.expand(),
);

// The opacity [name]'s item is drawn at, its bar's included.
double _shown(WidgetTester tester, String name) {
  var opacity = 1.0;
  tester.element(find.byKey(ValueKey('icon $name'))).visitAncestorElements((
    ancestor,
  ) {
    if (ancestor.widget case MotionTransition(opacity: final fade?)) {
      opacity *= fade.value;
    }
    return true;
  });
  return opacity;
}

void main() {
  late GlobalKey<NavigatorState> navigator;
  late GlassSearchController search;
  setUp(() {
    navigator = GlobalKey();
    search = GlassSearchController();
  });
  tearDown(() => search.dispose());

  Future<void> show(WidgetTester tester, Widget home) => tester.pumpWidget(
    GlassTestApp(navigatorKey: navigator, home: home),
  );

  testWidgets('its items fade in from where a search let go of on its way had '
      'them', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await show(tester, _page('Mail', search: search));
    await tester.settleMotion();
    search.openView();
    await tester.pumpMotionFrames(6);
    final before = _shown(tester, 'Mail');
    expect(before, inExclusiveRange(0.05, 0.95));
    search.closeView();
    for (var i = 0; i < 30; i++) {
      await tester.pump(glassPumpStep);
      expect(_shown(tester, 'Mail'), greaterThanOrEqualTo(before - 0.02));
    }
    await tester.settleMotion();
    expect(_shown(tester, 'Mail'), 1);
  });
}
