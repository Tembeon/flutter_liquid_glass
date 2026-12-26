// Plain content under every shell and presentation, as a screen reader finds
// it: a text, a link and a button are nodes of their own, in their order,
// and the link's tap is on the link, not on the page.

import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const texts = ['Title', 'Body', 'Link', 'OK'];
  Widget content(BuildContext _) => Padding(
    padding: const EdgeInsets.only(top: 60),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Title'),
        const Text('Body'),
        GestureDetector(onTap: () {}, child: const Text('Link')),
        GlassButton(onPressed: () {}, child: const Text('OK')),
      ],
    ),
  );
  void Function(BuildContext) page(WidgetBuilder builder) =>
      (context) => unawaited(
        Navigator.of(context).push(GlassPageRoute<void>(builder: builder)),
      );
  GlassTab tab(String name) => GlassTab(
    id: name,
    icon: const SizedBox.square(dimension: 24),
    label: Text(name),
    builder: content,
  );
  final places = <String, void Function(BuildContext)>{
    'a sheet': (context) =>
        unawaited(showGlassSheet<void>(context: context, builder: content)),
    'a full screen cover': (context) => unawaited(
      showGlassFullScreen<void>(context: context, builder: content),
    ),
    for (final modal in [true, false])
      'a ${modal ? '' : 'non'}modal popover': (context) => unawaited(
        showGlassPopover<void>(
          context: context,
          anchor: GlassAnchor.context(context),
          adaptation: GlassPopoverAdaptation.none,
          modal: modal,
          builder: content,
        ),
      ),
    'a page': page(content),
    'a page scaffold': page(
      (context) => GlassPageScaffold(child: content(context)),
    ),
    for (final edge in [AxisDirection.up, AxisDirection.down])
      'a safe area bar, ${edge.name}': page(
        (context) => GlassSafeAreaBar(
          edge: edge,
          bar: const SizedBox(height: 20),
          child: content(context),
        ),
      ),
    'a keyboard bar': page(
      (context) => GlassKeyboardBar(
        bar: const SizedBox(height: 20),
        child: content(context),
      ),
    ),
    'a split view': page(
      (context) => GlassSplitView(
        primary: const SizedBox(),
        secondary: content(context),
      ),
    ),
    'a tab scaffold': page(
      (context) => GlassTabScaffold(tabs: [tab('One'), tab('Two')]),
    ),
    'a page view': page(
      (context) => GlassPageView(children: [content(context)]),
    ),
    'a keyboard dismiss region': page(
      (context) => GlassKeyboardDismissRegion(child: content(context)),
    ),
  };
  for (final MapEntry(key: name, value: show) in places.entries) {
    testWidgets('$name reads its content element by element', (tester) async {
      GlassTestWindows.iPadFull.apply(tester);
      final semantics = tester.ensureSemantics();
      late BuildContext context;
      await tester.pumpWidget(
        GlassTestApp(
          home: Align(
            alignment: Alignment.topCenter,
            child: Builder(
              builder: (at) {
                context = at;
                return const SizedBox.square(dimension: 50);
              },
            ),
          ),
        ),
      );
      show(context);
      await tester.settleMotion();
      final read = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ];
      expect(read.where((label) => label.contains('Title')), ['Title']);
      final first = read.indexOf('Title');
      expect(read.sublist(first, first + texts.length), texts);
      for (final text in texts) {
        final node = find.semantics.byLabel(text).evaluate().single;
        expect(
          node.getSemanticsData().hasAction(SemanticsAction.tap),
          text == 'Link' || text == 'OK',
          reason: text,
        );
        expect(node.rect.height, lessThan(60), reason: text);
      }
      semantics.dispose();
    });
  }
}
