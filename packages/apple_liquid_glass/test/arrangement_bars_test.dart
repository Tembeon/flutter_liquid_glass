import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar_supplements.dart';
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

  testWidgets('the back button goes to the bar that leads now as the first '
      'child gives its bar up, and back as it has one again', (tester) async {
    await show(tester, _page('Inbox'));
    late StateSetter change;
    var barred = true;
    navigator.currentState!.push<void>(
      GlassPageRoute(
        builder: (_) => GlassArrangement(
          primary: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return barred ? _page('Notes') : const SizedBox.expand();
            },
          ),
          secondary: _page('Photo'),
        ),
      ),
    );
    await tester.settleMotion();
    final photo = tester.getRect(find.byKey(const ValueKey('Photo')));
    double back() {
      expect(find.backButton().hitTestable(), findsOneWidget);
      return tester.getCenter(find.backButton().hitTestable()).dx;
    }

    expect(back(), lessThan(70));
    change(() => barred = false);
    await tester.settleMotion();
    expect(back(), inInclusiveRange(photo.left, photo.left + 70));
    change(() => barred = true);
    await tester.settleMotion();
    expect(back(), lessThan(70));
    await tester.tap(find.backButton().hitTestable());
    await tester.settleMotion();
    expect(navigator.currentState!.canPop(), isFalse);
  });

  testWidgets('a split view keeps its sidebar button over children that stand '
      'one over the other in the sidebar', (tester) async {
    _resize(tester, _wide);
    final sidebar = GlassSplitViewController();
    addTearDown(sidebar.dispose);
    Finder button() =>
        find.bySemanticsLabel(RegExp('sidebar', caseSensitive: false));
    Future<Offset> place(Widget primary) async {
      await tester.pumpWidget(
        GlassApp(
          home: GlassSplitView(
            controller: sidebar,
            primary: primary,
            secondary: _page('Mail'),
          ),
        ),
      );
      await tester.settleMotion();
      expect(button(), findsOneWidget);
      return tester.getCenter(button());
    }

    final semantics = tester.ensureSemantics();
    final plain = await place(_page('Boxes'));
    final stacked = await place(
      GlassArrangement(
        layout: _stacks,
        primary: _page('Boxes'),
        secondary: _page('Tags'),
      ),
    );
    expect(at(tester, 'tags'), lessThan(plain.dx + 30), reason: 'below');
    expect(stacked, plain);
    // The first child has no bar: the button is in that of the second.
    final below = await place(
      GlassArrangement(
        layout: _stacks,
        primary: const SizedBox.expand(),
        secondary: _page('Tags'),
      ),
    );
    expect(below.dx, plain.dx);
    expect(below.dy, greaterThan(plain.dy + 300));
    await tester.tapAt(below);
    await tester.settleMotion();
    expect(
      tester.getRect(find.byKey(const ValueKey('Mail'))).left,
      lessThan(1),
    );
    semantics.dispose();
  });

  testWidgets("what a container gives the ends of a page's bar stands at the "
      'ends of the row of bars, once each', (tester) async {
    GlassBarItem item(String name) => GlassBarItem(
      key: ValueKey('item $name'),
      icon: _glyph(name),
      semanticLabel: name,
      onPressed: () {},
    );
    var left = 0;
    Widget around({Widget? primary}) => GlassBarSupplement(
      back: GlassBarGift(GlassWayBack(() => left++, from: null)),
      trailing: GlassBarGift(item('out')),
      beforeBack: null,
      places: const [],
      child: GlassArrangement(
        primary: primary ?? _page('Boxes'),
        secondary: _page('Inbox'),
      ),
    );
    _resize(tester, _wide);
    await tester.pumpWidget(GlassApp(navigatorKey: navigator, home: around()));
    await tester.settleMotion();
    final inbox = tester.getRect(find.byKey(const ValueKey('Inbox')));
    void once(String name) =>
        expect(find.byKey(ValueKey(name)).hitTestable(), findsOneWidget);
    Rect back() => tester.getRect(find.backButton().hitTestable());
    once('out');
    expect(back().left, lessThan(70));
    expect(at(tester, 'out'), greaterThan(inbox.right - 70));
    expect(at(tester, 'boxes'), inInclusiveRange(70, inbox.left));

    // Alone over a compact window the one bar has both.
    _resize(tester, _narrow);
    await tester.settleMotion();
    once('out');
    expect(back().left, lessThan(70));
    expect(at(tester, 'out'), greaterThan(_narrow.width - 120));
    await tester.tapAt(back().center);
    await tester.settleMotion();
    expect(left, 1);

    // On a page of its own the back button is the page's, and what the
    // container gives stays with the page below.
    _resize(tester, _wide);
    await tester.settleMotion();
    navigator.currentState!.push<void>(
      GlassPageRoute(
        builder: (_) => around(primary: _page('Notes')),
      ),
    );
    await tester.settleMotion();
    expect(find.byKey(const ValueKey('out')).hitTestable(), findsNothing);
    await tester.tapAt(back().center);
    await tester.settleMotion();
    expect(left, 1);
    once('out');
  });
}
