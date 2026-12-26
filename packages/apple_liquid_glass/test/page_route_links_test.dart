import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

GlassPage<void> _page(String title) => GlassPage(
  key: ValueKey(title),
  title: title,
  child: GlassPageScaffold(
    navigationBar: GlassNavigationBar(title: Text(title)),
    child: Text('body of $title'),
  ),
);

void main() {
  testWidgets('a link two pages deep that is left before its page has arrived '
      'shows where the next one leads', (tester) async {
    final pages = ValueNotifier([_page('Home')]);
    addTearDown(pages.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: pages,
          builder: (context, pages, _) =>
              Navigator(pages: pages, onDidRemovePage: (_) {}),
        ),
      ),
    );
    await tester.settleMotion();

    // The navigator installs the route of the page between once the top one
    // has arrived.
    pages.value = [_page('Home'), _page('Between'), _page('Top')];
    await tester.pumpMotionFrames(6);
    pages.value = [_page('Home')];
    await tester.settleMotion();

    expect(tester.takeException(), isNull);
    expect(find.text('body of Home').hitTestable(), findsOneWidget);
    expect(find.text('body of Top'), findsNothing);
  });
}
