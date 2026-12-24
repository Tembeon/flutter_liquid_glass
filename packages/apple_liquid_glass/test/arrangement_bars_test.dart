import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A tablet's window, regular across, and the same one narrow.
const _wide = Size(1180, 820);
const _narrow = Size(402, 820);

const _stacks = GlassArrangementLayout.split(
  axes: {Axis.horizontal, Axis.vertical},
);

Widget _glyph(String name) =>
    SizedBox.square(key: ValueKey(name), dimension: 22, child: Text(name));

/// A page titled [title] with a button named after it at each end of its bar.
Widget _page(String title, {List<String> more = const [], VoidCallback? open}) {
  final name = title.toLowerCase();
  return GlassPageScaffold(
    key: ValueKey(title),
    navigationBar: GlassNavigationBar(
      title: Text(title),
      trailing: [
        for (final each in [name, ...more])
          GlassBarItem(
            key: ValueKey('item $each'),
            icon: _glyph(each),
            semanticLabel: each,
            onPressed: open ?? () {},
          ),
      ],
    ),
    toolbar: GlassToolbar(
      items: [
        GlassBarItem(
          key: ValueKey('item low $name'),
          icon: _glyph('low $name'),
          semanticLabel: 'low $name',
          onPressed: () {},
        ),
      ],
    ),
    child: const SizedBox.expand(),
  );
}

void _resize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  final navigator = GlobalKey<NavigatorState>();

  Future<void> show(
    WidgetTester tester,
    Widget secondary, {
    Size size = _wide,
    Widget? primary,
    GlassArrangementLayout layout = const GlassArrangementLayout.split(),
  }) async {
    _resize(tester, size);
    await tester.pumpWidget(
      GlassApp(
        navigatorKey: navigator,
        home: GlassArrangement(
          layout: layout,
          primary: primary ?? _page('Boxes'),
          secondary: secondary,
        ),
      ),
    );
  }

  double at(WidgetTester tester, String name) =>
      tester.getCenter(find.byKey(ValueKey(name))).dx;

  for (final layout in [const GlassArrangementLayout.split(), _stacks]) {
    testWidgets('each child side by side has a bar of its own over it, '
        '${layout == _stacks ? 'stacking' : 'collapsing'}', (tester) async {
      await show(tester, _page('Inbox'), layout: layout);
      await tester.settleMotion();
      for (final title in ['Boxes', 'Inbox']) {
        final page = tester.getRect(find.byKey(ValueKey(title)));
        final x = at(tester, title.toLowerCase());
        expect(x, inInclusiveRange(page.right - 60, page.right), reason: title);
        expect(
          tester.getCenter(find.text(title)).dx,
          moreOrLessEquals(page.center.dx, epsilon: 0.5),
        );
      }
      // A change in one bar leaves the other alone.
      final title = tester.getTopLeft(find.text('Boxes'));
      await show(
        tester,
        _page('Inbox', more: ['find', 'sort']),
        layout: layout,
      );
      for (var i = 0; i < 60; i++) {
        await tester.pump(glassPumpStep);
        expect(tester.getTopLeft(find.text('Boxes')), title);
      }
    });
  }

  testWidgets('the child alone over a compact window has the bar of its page, '
      'whose buttons it hands over to the page pushed on it', (tester) async {
    await show(tester, _page('Inbox'), size: _narrow);
    await tester.settleMotion();
    expect(find.byKey(const ValueKey('boxes')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('inbox')).hitTestable(),
      findsNothing,
    );
    final stands = tester.getCenter(find.byKey(const ValueKey('boxes')));
    navigator.currentState!.push<void>(
      GlassPageRoute(
        builder: (_) => GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Note'),
            trailing: [
              GlassBarItem(
                key: const ValueKey('item boxes'),
                icon: _glyph('boxes'),
                semanticLabel: 'boxes',
                onPressed: () {},
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    // The button both bars have stands still as the page slides.
    for (var i = 0; i < 40; i++) {
      await tester.pump(glassPumpStep);
      expect(
        tester.getCenter(find.byKey(const ValueKey('boxes')).last),
        within(distance: 0.5, from: stands),
      );
    }
    await tester.settleMotion();
  });

  testWidgets('a bar goes over from its page to its child and back in the '
      'frame the window turns, and nothing of it jumps after', (tester) async {
    final probe = GlassContinuityProbe(tester);
    await show(tester, _page('Inbox', more: ['find']));
    await tester.settleMotion();
    await probe.pump(3);
    final wide = {
      for (final name in ['boxes', 'inbox', 'find', 'low boxes', 'low inbox'])
        name: at(tester, name),
    };
    for (var turn = 0; turn < 2; turn++) {
      _resize(tester, _narrow);
      await probe.pump(1, cut: true);
      expect(at(tester, 'boxes'), inInclusiveRange(342, 402));
      expect(find.byKey(const ValueKey('boxes')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('inbox')).hitTestable(),
        findsNothing,
      );
      await probe.pump(20);
      _resize(tester, _wide);
      await probe.pump(1, cut: true);
      for (final MapEntry(key: name, value: x) in wide.entries) {
        expect(find.byKey(ValueKey(name)), findsOneWidget, reason: name);
        expect(at(tester, name), moreOrLessEquals(x), reason: name);
      }
      await probe.pump(20);
    }
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('an arrangement pushed as a page has its back button in the bar '
      'that leads, whatever the window does', (tester) async {
    await show(tester, _page('Inbox'));
    for (final (primary, holds) in [
      (_page('Boxes'), 'Boxes'),
      (const SizedBox.expand(key: ValueKey('Boxes')), 'Inbox'),
    ]) {
      _resize(tester, _wide);
      navigator.currentState!.push<void>(
        GlassPageRoute(
          builder: (_) => GlassArrangement(
            primary: primary,
            secondary: _page('Inbox'),
          ),
        ),
      );
      await tester.settleMotion();
      final page = tester.getRect(find.byKey(ValueKey(holds)).last);
      final back = tester.getCenter(find.backButton().hitTestable());
      expect(back.dx, inInclusiveRange(page.left, page.left + 70));
      if (holds == 'Boxes') {
        _resize(tester, _narrow);
        await tester.pump(glassPumpStep);
        expect(
          tester.getCenter(find.backButton().hitTestable()).dx,
          lessThan(70),
        );
        _resize(tester, _wide);
        await tester.pump(glassPumpStep);
      }
      await tester.tap(find.backButton().hitTestable());
      await tester.settleMotion();
      expect(navigator.currentState!.canPop(), isFalse);
    }
  });
}
