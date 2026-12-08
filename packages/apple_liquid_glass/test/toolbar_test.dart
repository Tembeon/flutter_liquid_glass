import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/surfaces/scroll_edge.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(
  Widget child, {
  double keyboard = 0,
  double systemNavigation = 0,
  GlassTestKeyboard? keyboardReader,
}) => MediaQuery(
  data: MediaQueryData(
    size: const Size(402, 874),
    devicePixelRatio: 3,
    padding: EdgeInsets.only(
      top: 62,
      bottom: systemNavigation > 0 ? systemNavigation : 34,
    ),
    viewPadding: EdgeInsets.only(
      top: 62,
      bottom: systemNavigation > 0 ? systemNavigation : 34,
    ),
    viewInsets: EdgeInsets.only(bottom: keyboard),
    systemGestureInsets: EdgeInsets.only(bottom: systemNavigation),
  ),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassScope(
      renderer: const FlatGlassRenderer(),
      keyboardReader: keyboardReader,
      child: child,
    ),
  ),
);

Widget _page({
  ScrollController? controller,
  GlassScrollEdgeEffects edgeEffects = const GlassScrollEdgeEffects(),
  bool toolbar = true,
  bool resize = true,
}) => GlassPageScaffold(
  resizeToAvoidBottomInset: resize,
  toolbar: !toolbar
      ? null
      : GlassToolbar(
          items: [
            GlassBarItem(
              label: const Text('Edit', key: Key('first')),
              onPressed: () {},
            ),
            const GlassBarSpacer.flexible(),
            GlassBarItem(
              label: const Text('Done', key: Key('last')),
              onPressed: () {},
            ),
          ],
        ),
  child: GlassContentScroll(
    edgeEffects: edgeEffects,
    child: ListView(
      controller: controller,
      children: [
        for (var i = 0; i < 40; i++)
          SizedBox(height: 50, child: Text('Row $i')),
      ],
    ),
  ),
);

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(402 * 3, 874 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('a toolbar with more items than fit folds the rest into a '
      'More button at its end, nothing overlapping', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          toolbar: GlassToolbar(
            items: [
              for (var i = 0; i < 9; i++)
                GlassBarItem(
                  label: Text('Item $i', key: Key('item $i')),
                  onPressed: () {},
                ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.bySemanticsLabel('More'), findsOneWidget);
    final more = tester.getRect(find.bySemanticsLabel('More'));
    expect(more.right, lessThanOrEqualTo(402 - 28 + 0.5));
    // The items in the menu are built to be measured but stand nowhere.
    final shown = [
      for (var i = 0; i < 9; i++)
        if (tester.getRect(find.byKey(Key('item $i'))) case final rect
            when rect.left >= 28 - 0.5)
          rect,
    ];
    expect(shown.length, inExclusiveRange(1, 9));
    for (final rect in shown) {
      expect(rect.right, lessThan(more.left));
    }
    for (var i = 1; i < shown.length; i++) {
      expect(shown[i].left, greaterThan(shown[i - 1].right));
    }
  });

  testWidgets('a fixed spacer leaves its width between two capsules on top '
      'of the gap', (tester) async {
    await _phone(tester);
    Future<double> gapWith(GlassBarEntry between) async {
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(
            toolbar: GlassToolbar(
              items: [
                GlassBarItem(
                  label: const Text('A', key: Key('a')),
                  onPressed: () {},
                ),
                between,
                GlassBarItem(
                  label: const Text('B', key: Key('b')),
                  onPressed: () {},
                ),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      return tester.getRect(find.byKey(const Key('b'))).left -
          tester.getRect(find.byKey(const Key('a'))).right;
    }

    final plain = await gapWith(const GlassBarSpacer());
    final fixed = await gapWith(const GlassBarSpacer.fixed(20));
    expect(fixed, moreOrLessEquals(plain + 20, epsilon: 0.01));
  });

  testWidgets('the items float 28 points from the sides and the bottom of '
      'the screen', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_app(_page()));
    await tester.pump();
    final first = tester.getRect(find.byKey(const Key('first')));
    final last = tester.getRect(find.byKey(const Key('last')));
    expect(first.left, 28 + 5 + 11);
    expect(last.right, 402 - 28 - 5 - 11);
    expect(first.center.dy, 874 - 28 - 24);
  });

  testWidgets("the items stand clear of Android's navigation buttons, "
      'where the system takes the touches first', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_app(_page(), systemNavigation: 48));
    await tester.pump();
    final first = tester.getRect(find.byKey(const Key('first')));
    expect(first.center.dy, 874 - 48 - 24);
  });

  testWidgets('in a box that ends above the system band, the items keep '
      'their 28 points', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).removeViewPadding(removeBottom: true),
            child: _page(),
          ),
        ),
        systemNavigation: 48,
      ),
    );
    await tester.pump();
    final first = tester.getRect(find.byKey(const Key('first')));
    expect(first.center.dy, 874 - 28 - 24);
  });

  testWidgets('with a keyboard up the items stay at the bottom under it, '
      "as UIKit's navigation controller toolbar does (toolbar passport, "
      'which height when)', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_app(_page(), keyboard: 336));
    await tester.pump();
    final first = tester.getRect(find.byKey(const Key('first')));
    expect(first.center.dy, 874 - 28 - 24);
  });

  testWidgets('as the platform announces the keyboard and while it moves, '
      'the items stay where they stand', (tester) async {
    await _phone(tester);
    final reader = GlassTestKeyboard();
    await tester.pumpWidget(_app(_page(), keyboardReader: reader));
    await tester.pump();
    double item() => tester.getRect(find.byKey(const Key('first'))).center.dy;
    expect(item(), 874 - 28 - 24);
    reader.announce(
      const GlassKeyboard(
        phase: GlassKeyboardPhase.showing,
        restHeight: 336,
        duration: Duration(milliseconds: 250),
      ),
    );
    await tester.pumpWidget(
      _app(_page(), keyboard: 40, keyboardReader: reader),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(item(), 874 - 28 - 24);
    }
    reader.announce(
      const GlassKeyboard(phase: GlassKeyboardPhase.shown, restHeight: 336),
    );
    await tester.pumpWidget(
      _app(_page(), keyboard: 336, keyboardReader: reader),
    );
    await tester.pump();
    expect(item(), 874 - 28 - 24);
  });

  testWidgets('with a keyboard the content ends at its top, the toolbar '
      'under the keyboard; a page that does not resize keeps the keyboard '
      'in its insets', (tester) async {
    await _phone(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    Future<EdgeInsets> lastRow({
      bool toolbar = true,
      bool resize = true,
    }) async {
      await tester.pumpWidget(
        _app(
          _page(controller: controller, toolbar: toolbar, resize: resize),
          keyboard: 336,
        ),
      );
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pump();
      expect(
        tester.getBottomLeft(find.text('Row 39')).dy,
        switch ((toolbar, resize)) {
          (_, true) => 874 - 336,
          (_, false) => 874 - (toolbar ? 76 : 34),
        },
      );
      return MediaQuery.viewInsetsOf(tester.element(find.text('Row 39')));
    }

    expect((await lastRow()).bottom, 0);
    expect((await lastRow(toolbar: false)).bottom, 0);
    expect((await lastRow(resize: false)).bottom, 336);
  });

  testWidgets('a toolbar reads its sizes at its window: in one compact in '
      'height its items are 44 tall, 24 above the bottom and 28 from the '
      'sides', (tester) async {
    late BuildContext at;
    Future<void> window(Size size) => tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(size: size, devicePixelRatio: 3),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: GlassScope(
            renderer: const FlatGlassRenderer(),
            child: Builder(
              builder: (context) {
                at = context;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    );
    await window(const Size(874, 402));
    expect(GlassToolbar.heightOf(at), 44);
    expect(GlassToolbar.bottomInsetOf(at), 24);
    expect(GlassToolbar.sideInsetOf(at), 28);
    await window(const Size(402, 874));
    expect(GlassToolbar.heightOf(at), 48);
    expect(GlassToolbar.bottomInsetOf(at), 28);
    expect(GlassToolbar.sideInsetOf(at), 28);
  });

  testWidgets('a window compact in height, a phone in landscape, has 44 '
      'point capsules 24 points above the bottom; the largest text changes '
      'neither height (toolbar passport, which height when)', (tester) async {
    Future<(double, double)> capsule({
      required bool landscape,
      double text = 1,
    }) async {
      final size = landscape ? const Size(874, 402) : const Size(402, 874);
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final padding = landscape
          ? const EdgeInsets.only(left: 62, right: 62, bottom: 21)
          : const EdgeInsets.only(top: 62, bottom: 34);
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: size,
            devicePixelRatio: 3,
            padding: padding,
            viewPadding: padding,
            textScaler: TextScaler.linear(text),
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: GlassScope(
              renderer: const FlatGlassRenderer(),
              child: _page(),
            ),
          ),
        ),
      );
      await tester.pump();
      final glass = [
        for (final surface in tester.widgetList<GlassSurface>(
          find.byType(GlassSurface),
        ))
          if (surface.frame?.value case final frame?
              when frame.rect != null &&
                  frame.rect != Rect.zero &&
                  frame.opacity > 0)
            frame.rect!,
      ];
      final first = tester.getRect(find.byKey(const Key('first')));
      return (glass.first.height, size.height - first.center.dy);
    }

    expect(await capsule(landscape: false), (48.0, 28.0 + 24));
    expect(await capsule(landscape: true), (44.0, 24.0 + 22));
    expect(await capsule(landscape: false, text: 53 / 17), (48.0, 28.0 + 24));
    expect(await capsule(landscape: true, text: 53 / 17), (44.0, 24.0 + 22));
  });

  testWidgets('the content scrolls clear of the toolbar, and no automatic '
      'edge effect lies under it', (tester) async {
    await _phone(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(_page(controller: controller)));
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    expect(tester.getBottomLeft(find.text('Row 39')).dy, 874 - 76);
    final edges = tester
        .widgetList<ScrollEdgeBand>(find.byType(ScrollEdgeBand))
        .map((edge) => edge.details.edge);
    expect(edges, isNot(contains(AxisDirection.down)));
  });

  testWidgets('an item that does not share the background stands alone with '
      'no glass and splits the capsule around it (UIKit '
      'hidesSharedBackground)', (tester) async {
    await _phone(tester);
    Widget page({required bool shares}) => _app(
      GlassPageScaffold(
        toolbar: GlassToolbar(
          items: [
            GlassBarItem(label: const Text('One'), onPressed: () {}),
            GlassBarItem(
              label: const Text('Two'),
              onPressed: () {},
              sharesBackground: shares,
            ),
            GlassBarItem(label: const Text('Three'), onPressed: () {}),
          ],
        ),
        child: const SizedBox.expand(),
      ),
    );
    List<Rect> capsules() => [
      for (final surface in tester.widgetList<GlassSurface>(
        find.byType(GlassSurface),
      ))
        if (surface.frame?.value case final frame?
            when frame.rect != null &&
                frame.rect != Rect.zero &&
                frame.opacity > 0)
          frame.rect!,
    ];
    // The capsules lie in the bar's box, which starts at the screen's left.
    int under(List<Rect> capsules, String label) {
      final x = tester.getCenter(find.text(label)).dx;
      return capsules.where((rect) => rect.left < x && x < rect.right).length;
    }

    await tester.pumpWidget(page(shares: true));
    await tester.pump();
    final shared = capsules();
    expect(shared, hasLength(1));
    await tester.pumpWidget(page(shares: false));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final split = capsules();
    expect(split, hasLength(2));
    expect(under(split, 'One'), 1);
    expect(under(split, 'Two'), 0);
    expect(under(split, 'Three'), 1);
  });

  testWidgets('a prominent capsule takes its tint back once its button '
      'gets an action', (tester) async {
    await _phone(tester);
    Widget page({VoidCallback? onDone}) => _app(
      GlassPageScaffold(
        toolbar: GlassToolbar(
          items: [
            const GlassBarSpacer.flexible(),
            GlassBarItem.prominent(
              label: const Text('Done'),
              onPressed: onDone,
            ),
          ],
        ),
        child: const SizedBox.expand(),
      ),
    );
    List<int?> tints() => [
      for (final surface in tester.widgetList<GlassSurface>(
        find.byType(GlassSurface),
      ))
        surface.frame?.value.tint?.toARGB32(),
    ];
    await tester.pumpWidget(page());
    await tester.pump();
    expect(tints(), contains(0xFFD1D1D6));
    await tester.pumpWidget(page(onDone: () {}));
    await tester.pump();
    expect(tints(), contains(0xFF0088FF));
    expect(tints(), isNot(contains(0xFFD1D1D6)));
  });

  testWidgets("a prominent button's own tint dims on its capsule as the "
      "theme's does", (tester) async {
    await _phone(tester);
    const red = Color(0xFFFF2D55);
    await tester.pumpWidget(
      _app(
        GlassTintAdjustment(
          mode: GlassTintAdjustmentMode.dimmed,
          child: GlassPageScaffold(
            toolbar: GlassToolbar(
              items: [
                const GlassBarSpacer.flexible(),
                GlassBarItem.prominent(
                  label: const Text('Done'),
                  tint: red,
                  onPressed: () {},
                ),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pump();
    final tints = [
      for (final surface in tester.widgetList<GlassSurface>(
        find.byType(GlassSurface),
      ))
        surface.frame?.value.tint?.toARGB32(),
    ];
    expect(tints, contains(GlassTintAdjustment.dim(red).toARGB32()));
    expect(tints, isNot(contains(red.toARGB32())));
  });

  testWidgets('a hard edge effect over the toolbar reaches 10 points past '
      'its glass and blurs as its height says', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(
      _app(
        _page(
          edgeEffects: const GlassScrollEdgeEffects(
            bottom: GlassScrollEdgeEffect.hard,
          ),
        ),
      ),
    );
    await tester.pump();
    final band = find.byWidgetPredicate(
      (widget) =>
          widget is ScrollEdgeBand && widget.details.edge == AxisDirection.down,
    );
    expect(band, findsOneWidget);
    final box = tester.getRect(
      find.descendant(of: band, matching: find.byType(SizedBox)).first,
    );
    expect(box.top, 874 - 86);
    expect(box.bottom, 874);
    expect(
      ScrollEdgeTuning.hardBlurOf(box.height),
      closeTo(2.3636, 1e-4),
    );
    expect(
      ScrollEdgeTuning.hardBlurOf(93),
      closeTo(2.4432, 1e-4),
    );
    expect(ScrollEdgeTuning.hardBlurOf(140), 2.5);
    expect(ScrollEdgeTuning.hardBlurOf(40), 2);
    expect(ScrollEdgeTuning.hardBlurOf(116 - 62), 2);
    expect(
      ScrollEdgeTuning.hardBlurOf(150 - 62),
      moreOrLessEquals(2.386, epsilon: 0.001),
    );
  });

  testWidgets('a hard edge effect over a custom bottom bar is as tall as '
      'the bar', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          toolbar: const PreferredSize(
            preferredSize: Size.fromHeight(60),
            child: SizedBox(height: 60),
          ),
          child: GlassContentScroll(
            edgeEffects: const GlassScrollEdgeEffects(
              bottom: GlassScrollEdgeEffect.hard,
            ),
            child: ListView(
              children: [
                for (var i = 0; i < 40; i++)
                  SizedBox(height: 50, child: Text('Row $i')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final band = find.byWidgetPredicate(
      (widget) =>
          widget is ScrollEdgeBand && widget.details.edge == AxisDirection.down,
    );
    final box = tester.getRect(
      find.descendant(of: band, matching: find.byType(SizedBox)).first,
    );
    expect(box.top, 874 - 34 - 60);
  });

  testWidgets("a toolbar style's glass tints every capsule, a prominent "
      'capsule keeps its own tint on it, and a new glass restyles them', (
    tester,
  ) async {
    await _phone(tester);
    Widget page(Color tint) => _app(
      GlassPageScaffold(
        toolbar: GlassToolbar(
          style: GlassToolbar.styleFrom(glass: Glass.regular(tint: tint)),
          items: [
            GlassBarItem(label: const Text('Edit'), onPressed: () {}),
            const GlassBarSpacer.flexible(),
            GlassBarItem(
              icon: const SizedBox.square(dimension: 22),
              semanticLabel: 'Share',
              onPressed: () {},
            ),
            GlassBarItem.prominent(label: const Text('Done'), onPressed: () {}),
          ],
        ),
        child: const SizedBox.expand(),
      ),
    );
    List<int?> tints() => [
      for (final surface in tester.widgetList<GlassSurface>(
        find.byType(GlassSurface),
      ))
        surface.frame?.value.tint?.toARGB32(),
    ];
    await tester.pumpWidget(page(const Color(0x3300FF00)));
    await tester.pump();
    expect(tints(), hasLength(3));
    expect(tints().where((tint) => tint == 0x3300FF00), hasLength(2));
    expect(tints().where((tint) => tint == 0xFF0088FF), hasLength(1));
    await tester.pumpWidget(page(const Color(0x33FF0000)));
    await tester.pump();
    expect(tints().where((tint) => tint == 0x33FF0000), hasLength(2));
  });

  testWidgets("a selected item's indicator and a badge stand where the "
      "toolbar's metrics put them", (tester) async {
    await _phone(tester);
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          toolbar: GlassToolbar(
            style: GlassToolbarStyle(
              metrics: GlassBarMetrics.toolbar.copyWith(
                selectedIndicatorOutset: 4,
                selectedIndicatorHeight: 30,
                badgeOffset: const Offset(5, 4),
              ),
            ),
            items: [
              GlassBarItem(
                icon: const SizedBox.square(dimension: 22),
                semanticLabel: 'Filter',
                selected: true,
                badge: const GlassBadge.count(3),
                onPressed: () {},
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();
    final indicator = find
        .byWidgetPredicate(
          (widget) => switch (widget) {
            DecoratedBox(
              decoration: ShapeDecoration(shape: StadiumBorder()),
            ) =>
              true,
            _ => false,
          },
        )
        .first;
    final glyph = tester.getRect(
      find.ancestor(of: indicator, matching: find.byType(Stack)).first,
    );
    final drawn = tester.getRect(indicator);
    expect(drawn.height, 30);
    expect(drawn.left, glyph.left - 4);
    expect(drawn.right, glyph.right + 4);
    final badge = tester.getCenter(find.byType(GlassBadge));
    expect(badge.dx, moreOrLessEquals(glyph.right + 5));
    expect(badge.dy, moreOrLessEquals(glyph.top - 4));
  });

  test("a bar style from plain values gives the items' disabled color "
      'to the disabled state, and a navigation bar its titles the '
      "items' color", () {
    const enabled = Color(0xFF112233);
    const disabled = Color(0xFF445566);
    final toolbar = GlassToolbar.styleFrom(
      foregroundColor: enabled,
      disabledForegroundColor: disabled,
    );
    final items = toolbar.itemStyle!.foregroundColor!;
    expect(items.resolve({}), enabled);
    expect(items.resolve({WidgetState.disabled}), disabled);
    final navigation = GlassNavigationBar.styleFrom(
      foregroundColor: enabled,
      disabledForegroundColor: disabled,
    );
    expect(navigation.foregroundColor, enabled);
    expect(navigation.itemStyle!.foregroundColor!.resolve({}), enabled);
    expect(
      navigation.itemStyle!.foregroundColor!.resolve({WidgetState.disabled}),
      disabled,
    );
  });

  test("a bar style's glass lerps its tint", () {
    const a = GlassToolbarStyle(glass: Glass.regular(tint: Color(0xFF000000)));
    const b = GlassToolbarStyle(glass: Glass.regular(tint: Color(0xFFFFFFFF)));
    final tint = a.lerp(b, 0.5).glass!.tint!;
    expect(tint.r, moreOrLessEquals(0.5, epsilon: 0.01));
    expect(a.lerp(b, 0.5).glass!.isClear, isFalse);
  });

  group('a search field in the toolbar', () {
    Widget search(
      GlassSearchController controller, {
      double keyboard = 0,
      FocusNode? focus,
      bool bar = false,
      GlassTestKeyboard? keyboardReader,
    }) => _app(
      GlassPageScaffold(
        navigationBar: bar
            ? const GlassNavigationBar(largeTitle: Text('Mail'))
            : null,
        toolbar: GlassToolbar(
          items: [
            GlassBarItem.custom(
              child: GlassButton(
                key: const Key('first'),
                onPressed: () {},
                child: const SizedBox.square(dimension: 24),
              ),
            ),
            GlassBarItem.search(
              controller: controller,
              field: GlassSearchField(
                key: const Key('field'),
                controller: controller,
                focusNode: focus,
              ),
            ),
            GlassBarItem.custom(
              child: GlassButton(
                key: const Key('last'),
                onPressed: () {},
                child: const SizedBox.square(dimension: 24),
              ),
            ),
          ],
        ),
        child: const SizedBox.expand(),
      ),
      keyboard: keyboard,
      keyboardReader: keyboardReader,
    );

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    Rect field(WidgetTester tester) =>
        tester.getRect(find.byKey(const Key('field')));

    testWidgets('fills the room between the items at rest', (tester) async {
      await _phone(tester);
      final controller = GlassSearchController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(search(controller));
      final first = tester.getRect(find.byKey(const Key('first')));
      final last = tester.getRect(find.byKey(const Key('last')));
      expect(first.left, 28);
      expect(first.height, 48);
      expect(last.right, 402 - 28);
      expect(
        field(tester),
        Rect.fromLTRB(
          first.right + 12,
          874 - 28 - 48,
          last.left - 12,
          874 - 28,
        ),
      );
    });

    testWidgets('focused, it widens and rises above the keyboard; the close '
        'button ends the search', (tester) async {
      await _phone(tester);
      final controller = GlassSearchController(text: 'glass');
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(search(controller, focus: focus));
      focus.requestFocus();
      await tester.pump();
      final rest = field(tester).left;
      await tester.pump(const Duration(milliseconds: 100));
      expect(field(tester).left, rest);
      await tester.pumpWidget(search(controller, focus: focus, keyboard: 336));
      await settle(tester);
      expect(
        field(tester),
        const Rect.fromLTRB(
          8,
          874 - 336 - 10 - 48,
          402 - 8 - 48 - 12,
          874 - 336 - 10,
        ),
      );
      final close = find.bySemanticsLabel('Close');
      expect(tester.getCenter(close).dx, closeTo(402 - 8 - 24, 0.5));
      await tester.tap(close);
      await tester.pumpWidget(search(controller, focus: focus));
      await tester.pump(const Duration(milliseconds: 100));
      expect(field(tester).bottom, lessThan(874 - 200));
      await settle(tester);
      expect(focus.hasFocus, isFalse);
      expect(controller.text, isEmpty);
      expect(field(tester).left, rest);
    });

    testWidgets('focused as the platform announces the keyboard, it rises '
        'on its own spring straight to 10 points above where the keyboard '
        'comes to rest, ahead of the view inset, and returns straight from '
        'there as the keyboard leaves', (tester) async {
      await _phone(tester);
      final reader = GlassTestKeyboard();
      final controller = GlassSearchController(text: 'glass');
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        search(controller, focus: focus, keyboardReader: reader),
      );
      final rest = field(tester);
      const focused = Rect.fromLTRB(
        8,
        874 - 336 - 10 - 48,
        402 - 8 - 48 - 12,
        874 - 336 - 10,
      );
      // One progress moves the whole frame: the field has come as far up
      // as across in every frame.
      void straight() {
        final now = field(tester);
        expect(
          (rest.bottom - now.bottom) / (rest.bottom - focused.bottom),
          moreOrLessEquals(
            (rest.left - now.left) / (rest.left - focused.left),
            epsilon: 1e-6,
          ),
        );
      }

      focus.requestFocus();
      await tester.pump();
      reader.announce(
        const GlassKeyboard(
          phase: GlassKeyboardPhase.showing,
          restHeight: 336,
          duration: Duration(milliseconds: 250),
        ),
      );
      await tester.pumpWidget(
        search(controller, focus: focus, keyboard: 40, keyboardReader: reader),
      );
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        straight();
      }
      await settle(tester);
      expect(field(tester), focused);

      await tester.tap(find.bySemanticsLabel('Close'));
      reader.announce(
        const GlassKeyboard(
          phase: GlassKeyboardPhase.hiding,
          duration: Duration(milliseconds: 250),
        ),
      );
      await tester.pumpWidget(
        search(controller, focus: focus, keyboardReader: reader),
      );
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        straight();
      }
      await settle(tester);
      expect(field(tester), rest);
    });

    testWidgets('focused, it has the navigation bar rise out of the way with '
        'the page; a cancel stands the bar back at once', (tester) async {
      await _phone(tester);
      final controller = GlassSearchController();
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(search(controller, focus: focus, bar: true));
      await tester.pump();
      double title() => tester.getRect(find.text('Mail').last).top;
      final rest = title();
      focus.requestFocus();
      await tester.pump();
      await tester.pumpWidget(
        search(controller, focus: focus, keyboard: 336, bar: true),
      );
      await settle(tester);
      expect(title(), lessThan(rest - 90));
      await tester.tap(find.bySemanticsLabel('Close'));
      await tester.pumpWidget(search(controller, focus: focus, bar: true));
      expect(title(), rest);
    });

    testWidgets('without a keyboard the search starts after 0.3 s anyway', (
      tester,
    ) async {
      await _phone(tester);
      final controller = GlassSearchController();
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(search(controller, focus: focus));
      focus.requestFocus();
      await tester.pump();
      await settle(tester);
      expect(field(tester).left, 8);
      expect(field(tester).bottom, 874 - 10);
    });

    testWidgets('its controller opens the search without the focus, and '
        'closing it ends the search and clears the query', (tester) async {
      await _phone(tester);
      final controller = GlassSearchController(text: 'glass');
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(search(controller, focus: focus));
      final rest = field(tester);
      expect(find.bySemanticsLabel('Close').hitTestable(), findsNothing);
      controller.openView();
      await tester.pump();
      await settle(tester);
      expect(focus.hasFocus, isFalse);
      expect(field(tester).left, 8);
      expect(field(tester).bottom, 874 - 10);
      expect(find.bySemanticsLabel('Close').hitTestable(), findsOneWidget);
      controller.closeView();
      await tester.pump();
      await settle(tester);
      expect(controller.isOpen, isFalse);
      expect(controller.text, isEmpty);
      expect(field(tester), rest);
      expect(find.bySemanticsLabel('Close').hitTestable(), findsNothing);
    });

    testWidgets('its controller hears a focus open the search and the close '
        'button end it', (tester) async {
      await _phone(tester);
      final controller = GlassSearchController();
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(search(controller, focus: focus));
      expect(controller.isOpen, isFalse);
      focus.requestFocus();
      await tester.pump();
      expect(controller.isOpen, isTrue);
      await settle(tester);
      await tester.tap(find.bySemanticsLabel('Close'));
      await tester.pump();
      expect(controller.isOpen, isFalse);
      expect(focus.hasFocus, isFalse);
      await settle(tester);
      expect(controller.isOpen, isFalse);
    });

    testWidgets('a controller open at mount opens the search', (tester) async {
      await _phone(tester);
      final controller = GlassSearchController()..openView();
      addTearDown(controller.dispose);
      await tester.pumpWidget(search(controller));
      await settle(tester);
      expect(controller.isOpen, isTrue);
      expect(field(tester).left, 8);
      expect(find.bySemanticsLabel('Close').hitTestable(), findsOneWidget);
    });

    testWidgets('a controller swapped in opens or closes the search as it '
        'stands', (tester) async {
      await _phone(tester);
      final closed = GlassSearchController();
      final open = GlassSearchController()..openView();
      addTearDown(closed.dispose);
      addTearDown(open.dispose);
      await tester.pumpWidget(search(closed));
      final rest = field(tester);
      await tester.pumpWidget(search(open));
      await settle(tester);
      expect(field(tester).left, 8);
      await tester.pumpWidget(search(closed));
      await settle(tester);
      expect(field(tester), rest);
      expect(open.isOpen, isTrue);
    });

    testWidgets('closing the controller ends a focused search: the field '
        'lets the focus go and the query clears', (tester) async {
      await _phone(tester);
      final controller = GlassSearchController(text: 'glass');
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(search(controller, focus: focus));
      final rest = field(tester);
      focus.requestFocus();
      await tester.pump();
      await tester.pumpWidget(search(controller, focus: focus, keyboard: 336));
      await settle(tester);
      controller.closeView();
      await tester.pumpWidget(search(controller, focus: focus));
      await settle(tester);
      expect(focus.hasFocus, isFalse);
      expect(controller.text, isEmpty);
      expect(field(tester), rest);
    });

    testWidgets('a search item asserts on a field of another controller, a '
        'second search item, a search field in a custom item and a search '
        'item in a navigation bar', (tester) async {
      await _phone(tester);
      final a = GlassSearchController();
      final b = GlassSearchController();
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      Future<void> asserts(GlassPageScaffold page) async {
        await tester.pumpWidget(_app(page));
        expect(tester.takeException(), isA<AssertionError>());
      }

      await asserts(
        GlassPageScaffold(
          toolbar: GlassToolbar(
            items: [
              GlassBarItem.search(
                controller: a,
                field: GlassSearchField(controller: b),
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      );
      await asserts(
        GlassPageScaffold(
          toolbar: GlassToolbar(
            items: [
              GlassBarItem.search(controller: a),
              GlassBarItem.search(controller: b),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      );
      await asserts(
        GlassPageScaffold(
          toolbar: GlassToolbar(
            items: [
              GlassBarItem.custom(child: GlassSearchField(controller: a)),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      );
      await asserts(
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Mail'),
            trailing: [GlassBarItem.search(controller: a)],
          ),
          child: const SizedBox.expand(),
        ),
      );
    });
  });

  testWidgets('a toolbar style on the theme colors the items by state and '
      'tints a prominent capsule', (tester) async {
    await _phone(tester);
    const style = GlassToolbarStyle(
      itemStyle: GlassBarItemStyle(
        foregroundColor: WidgetStateMapper({
          WidgetState.disabled: Color(0xFFAA0000),
          WidgetState.any: Color(0xFF00AA00),
        }),
        prominentColor: Color(0xFF0000AA),
      ),
    );
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(402, 874),
          devicePixelRatio: 3,
          padding: EdgeInsets.only(top: 62, bottom: 34),
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: GlassScope(
            renderer: const FlatGlassRenderer(),
            theme: const GlassThemeData(
              styles: [style],
            ),
            child: GlassPageScaffold(
              toolbar: GlassToolbar(
                items: [
                  GlassBarItem(label: const Text('Edit'), onPressed: () {}),
                  const GlassBarSpacer.flexible(),
                  const GlassBarItem(label: Text('Off')),
                  const GlassBarSpacer.flexible(),
                  GlassBarItem.prominent(
                    label: const Text('Go'),
                    onPressed: () {},
                  ),
                ],
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    Color? color(String text) =>
        DefaultTextStyle.of(tester.element(find.text(text))).style.color;
    expect(color('Edit'), const Color(0xFF00AA00));
    expect(color('Off'), const Color(0xFFAA0000));
    final tints = [
      for (final surface in tester.widgetList<GlassSurface>(
        find.byType(GlassSurface),
      ))
        surface.frame?.value.tint,
    ];
    expect(tints, contains(const Color(0xFF0000AA)));
  });

  testWidgets('a disabled item dims its label far more than its icon, and a '
      'disabled prominent capsule turns systemGray4 with the glyph of a '
      'disabled icon; Increase Contrast dims them less', (tester) async {
    await _phone(tester);
    for (final (dark, contrast) in [
      (false, false),
      (true, false),
      (false, true),
      (true, true),
    ]) {
      final iconColor = switch ((dark, contrast)) {
        (false, false) => const Color(0x55000000),
        (true, false) => const Color(0x3CFFFFFF),
        (false, true) => const Color(0x8A000000),
        (true, true) => const Color(0x7FFFFFFF),
      };
      final labelColor = switch ((dark, contrast)) {
        (false, false) => const Color(0x19000000),
        (true, false) => const Color(0x12FFFFFF),
        (false, true) => const Color(0x4D000000),
        (true, true) => const Color(0x31FFFFFF),
      };
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(402, 874),
            devicePixelRatio: 3,
            padding: const EdgeInsets.only(top: 62, bottom: 34),
            platformBrightness: dark ? Brightness.dark : Brightness.light,
            highContrast: contrast,
          ),
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: GlassScope(
              renderer: FlatGlassRenderer(),
              child: GlassPageScaffold(
                toolbar: GlassToolbar(
                  items: [
                    GlassBarItem(icon: SizedBox(key: Key('icon'))),
                    GlassBarSpacer.flexible(),
                    GlassBarItem(label: Text('Off')),
                    GlassBarSpacer.flexible(),
                    GlassBarItem.prominent(label: Text('Go')),
                  ],
                ),
                child: SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        IconTheme.of(tester.element(find.byKey(const Key('icon')))).color,
        isSameColorAs(iconColor),
      );
      Color? color(String text) =>
          DefaultTextStyle.of(tester.element(find.text(text))).style.color;
      expect(color('Off'), isSameColorAs(labelColor));
      expect(color('Go'), isSameColorAs(iconColor));
      final tints = [
        for (final surface in tester.widgetList<GlassSurface>(
          find.byType(GlassSurface),
        ))
          ?surface.frame?.value.tint?.toARGB32(),
      ];
      expect(
        tints,
        contains(switch ((dark, contrast)) {
          (false, false) => 0xFFD1D1D6,
          (true, false) => 0xFF3A3A3C,
          (false, true) => 0xFFBCBCC0,
          (true, true) => 0xFF444446,
        }),
      );
      expect(tints, isNot(contains(0xFF0088FF)));
    }
  });
}
