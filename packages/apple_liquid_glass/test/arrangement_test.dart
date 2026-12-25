import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class const _Counter({required final String name, super.key})
    extends StatefulWidget {
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState() extends State<_Counter> {
  int taps = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => taps++),
    child: Text('${widget.name} $taps'),
  );
}

Widget _app(GlassSizeClass width, GlassArrangementLayout layout) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(1000, 400)),
        child: GlassEnvironmentOverride(
          horizontalSizeClass: width,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 1000,
              height: 300,
              child: GlassArrangement(
                layout: layout,
                primary: const _Counter(name: 'list', key: Key('list')),
                secondary: const _Counter(name: 'detail', key: Key('detail')),
              ),
            ),
          ),
        ),
      ),
    );

final _builds = <String, int>{};

class const _StateReader({required final String name, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    GlassArrangement.maybeStateOf(context);
    _builds.update(name, (count) => count + 1, ifAbsent: () => 1);
    return const SizedBox.expand();
  }
}

const _within = Size(1000, 700);

const _padding = EdgeInsets.fromLTRB(30, 24, 40, 20);

const _buttons = GlassWindowControls(left: 70, right: 50);

BuildContext _at(WidgetTester tester, String name) =>
    tester.element(find.byKey(ValueKey(name)));

Widget _window(
  GlassArrangementLayout layout, {
  GlassSizeClass width = GlassSizeClass.regular,
  TextDirection direction = TextDirection.ltr,
  GlassWindowControls controls = _buttons,
  GlassBarColumn column = GlassBarColumn.none,
  Widget primary = const SizedBox.expand(key: ValueKey('primary')),
  Widget secondary = const SizedBox.expand(key: ValueKey('secondary')),
}) => Directionality(
  textDirection: direction,
  child: MediaQuery(
    data: const MediaQueryData(
      size: _within,
      padding: _padding,
      viewPadding: _padding,
    ),
    child: GlassEnvironmentOverride(
      formFactor: GlassFormFactor.tablet,
      horizontalSizeClass: width,
      windowControls: controls,
      barColumn: column,
      child: GlassArrangement(
        layout: layout,
        primary: primary,
        secondary: secondary,
      ),
    ),
  ),
);

Future<void> _pose(WidgetTester tester) async {
  tester.view.physicalSize = _within;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('a regular window splits the two; a compact one shows the '
      'primary alone, the secondary keeping its state, untouchable and '
      'unread', (tester) async {
    tester.view.physicalSize = const Size(1000, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const split = GlassArrangementLayout.split();
    await tester.pumpWidget(_app(GlassSizeClass.regular, split));
    expect(
      tester.getRect(find.byKey(const Key('list'))),
      const Rect.fromLTWH(0, 0, 500, 300),
    );
    expect(
      tester.getRect(find.byKey(const Key('detail'))),
      const Rect.fromLTWH(500, 0, 500, 300),
    );
    await tester.tap(find.byKey(const Key('detail')));
    await tester.pump();
    expect(find.text('detail 1'), findsOneWidget);

    await tester.pumpWidget(_app(GlassSizeClass.compact, split));
    expect(
      tester.getRect(find.byKey(const Key('list'))),
      const Rect.fromLTWH(0, 0, 1000, 300),
    );
    await tester.tapAt(const Offset(750, 150));
    await tester.pump();
    expect(find.text('list 1'), findsOneWidget);
    expect(find.text('detail 1'), findsOneWidget);
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(find.semantics.byLabel('list 1'), findsOne);
    expect(find.semantics.byLabel('detail 1'), findsNothing);
    semantics.dispose();

    await tester.pumpWidget(_app(GlassSizeClass.regular, split));
    expect(find.text('detail 1'), findsOneWidget, reason: 'kept its state');
  });

  for (final axis in Axis.values) {
    testWidgets('a ${axis.name} split gives a child that asks for its own size '
        'that size, the secondary at the end too', (tester) async {
      await _pose(tester);
      final horizontal = axis == Axis.horizontal;
      const own = GlassDimensionRange(preferred: GlassDimension.intrinsic);
      const asks = GlassSplitProperties(width: own, height: own);
      Future<(Rect, Rect)> laidOut(GlassArrangementLayout layout) async {
        await tester.pumpWidget(
          _window(
            layout,
            width: horizontal ? GlassSizeClass.regular : GlassSizeClass.compact,
            primary: const SizedBox(
              key: ValueKey('primary'),
              width: 310,
              height: 220,
            ),
            secondary: const SizedBox(
              key: ValueKey('secondary'),
              width: 270,
              height: 130,
            ),
          ),
        );
        return (
          tester.getRect(find.byKey(const ValueKey('primary'))),
          tester.getRect(find.byKey(const ValueKey('secondary'))),
        );
      }

      final (lead, rest) = await laidOut(
        GlassArrangementLayout.split(axes: {axis}, primary: asks),
      );
      expect(
        lead.size,
        horizontal ? const Size(310, 700) : const Size(1000, 220),
      );
      expect(rest.bottomRight, _within.bottomRight(Offset.zero));
      expect(
        rest.topLeft,
        horizontal ? const Offset(310, 0) : const Offset(0, 220),
      );
      final (_, trail) = await laidOut(
        GlassArrangementLayout.split(axes: {axis}, secondary: asks),
      );
      expect(
        trail.size,
        horizontal ? const Size(270, 700) : const Size(1000, 130),
      );
      expect(trail.bottomRight, _within.bottomRight(Offset.zero));
    });
  }

  testWidgets('an overlay puts the primary over the secondary', (tester) async {
    tester.view.physicalSize = const Size(1000, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(GlassSizeClass.regular, const GlassArrangementLayout.overlay()),
    );
    await tester.tapAt(const Offset(500, 150));
    await tester.pump();
    expect(find.text('list 1'), findsOneWidget);
    expect(find.text('detail 0'), findsOneWidget);
  });

  testWidgets('a switch between split and overlay lands in the frame that '
      "takes it, as UIKit 27.2's does with no animation (arrangement "
      'passport, split and overlay animation)', (tester) async {
    tester.view.physicalSize = const Size(1000, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Rect at(String key) => tester.getRect(find.byKey(Key(key)));
    await tester.pumpWidget(
      _app(GlassSizeClass.regular, const GlassArrangementLayout.split()),
    );
    expect(at('detail'), const Rect.fromLTWH(500, 0, 500, 300));
    await tester.pumpWidget(
      _app(GlassSizeClass.regular, const GlassArrangementLayout.overlay()),
    );
    expect(at('list'), const Rect.fromLTWH(0, 0, 1000, 300));
    expect(at('detail'), const Rect.fromLTWH(0, 0, 1000, 300));
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(
      _app(GlassSizeClass.regular, const GlassArrangementLayout.split()),
    );
    expect(at('list'), const Rect.fromLTWH(0, 0, 500, 300));
    expect(at('detail'), const Rect.fromLTWH(500, 0, 500, 300));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  group('on the Duo half open', () {
    Widget app(
      GlassArrangementLayout layout, {
      TextDirection direction = TextDirection.ltr,
    }) => Directionality(
      textDirection: direction,
      child: Builder(
        builder: (context) => MediaQuery(
          data: MediaQueryData.fromView(View.of(context)),
          child: GlassTestScope(
            child: GlassArrangement(
              layout: layout,
              primary: const SizedBox.expand(key: Key('primary')),
              secondary: const SizedBox.expand(key: Key('secondary')),
            ),
          ),
        ),
      ),
    );

    Matcher spans(double left, double width) => isA<Rect>()
        .having((r) => r.left, 'left', moreOrLessEquals(left, epsilon: 0.01))
        .having((r) => r.width, 'width', moreOrLessEquals(width, epsilon: 0.01))
        .having((r) => r.height, 'height', 669);

    testWidgets('the halves stand beside the band, whatever widths they ask '
        'for, and meet once it opens flat', (tester) async {
      GlassTestWindows.duoInnerHalfOpen.apply(tester);
      Rect at(String key) => tester.getRect(find.byKey(Key(key)));
      for (final layout in const [
        GlassArrangementLayout.split(),
        GlassArrangementLayout.split(
          primary: GlassSplitProperties(
            width: GlassDimensionRange(
              preferred: GlassDimension.fractional(0.3),
            ),
          ),
        ),
      ]) {
        await tester.pumpWidget(app(layout));
        expect(at('primary'), spans(0, 455.67));
        expect(at('secondary'), spans(495.67, 455.33));
      }
      await tester.pumpWidget(
        app(
          const GlassArrangementLayout.split(),
          direction: TextDirection.rtl,
        ),
      );
      expect(at('primary'), spans(495.67, 455.33));
      expect(at('secondary'), spans(0, 455.67));
      GlassTestWindows.duoInner.apply(tester);
      await tester.pumpWidget(app(const GlassArrangementLayout.split()));
      expect(at('primary'), spans(0, 475.5));
      expect(at('secondary'), spans(475.5, 475.5));
    });

    testWidgets('an overlay lies over the band', (tester) async {
      GlassTestWindows.duoInnerHalfOpen.apply(tester);
      await tester.pumpWidget(app(const GlassArrangementLayout.overlay()));
      expect(tester.getRect(find.byKey(const Key('primary'))), spans(0, 951));
    });
  });

  group('each child is a pane of the box', () {
    testWidgets('a horizontal split gives the primary the leading side and '
        'the secondary the trailing one: the secondary reads no left window '
        'buttons, and a bar in it does not keep clear of them', (tester) async {
      await _pose(tester);
      await tester.pumpWidget(_window(const GlassArrangementLayout.split()));

      final primary = _at(tester, 'primary');
      expect(tester.getRect(find.byKey(const ValueKey('primary'))).width, 500);
      expect(MediaQuery.sizeOf(primary), _within);
      expect(
        MediaQuery.paddingOf(primary),
        const EdgeInsets.fromLTRB(30, 24, 0, 20),
      );
      expect(
        GlassEnvironment.of(primary).windowControls,
        const GlassWindowControls(left: 70),
      );
      expect(
        BarRoom.sidesOf(primary, inset: 16, top: 24, height: 44).left,
        70 + BarRoom.controlsGap,
      );

      final secondary = _at(tester, 'secondary');
      expect(MediaQuery.sizeOf(secondary), _within);
      expect(
        MediaQuery.paddingOf(secondary),
        const EdgeInsets.fromLTRB(0, 24, 40, 20),
      );
      expect(
        GlassEnvironment.of(secondary).windowControls,
        const GlassWindowControls(right: 50),
      );
      expect(
        BarRoom.sidesOf(secondary, inset: 16, top: 24, height: 44).left,
        16,
      );
    });

    for (final direction in TextDirection.values) {
      final ltr = direction == TextDirection.ltr;
      testWidgets(
        'the primary of a horizontal split away from the bar column reads '
        'none, the secondary beside it keeps it (${direction.name})',
        (tester) async {
          await _pose(tester);
          final column = GlassBarColumn(
            side: ltr ? GlassBarColumnSide.right : GlassBarColumnSide.left,
            reservedWidth: 84,
          );
          await tester.pumpWidget(
            _window(
              const GlassArrangementLayout.split(),
              direction: direction,
              column: column,
            ),
          );

          expect(
            tester.getRect(find.byKey(const ValueKey('primary'))).left,
            ltr ? 0 : 500,
          );
          final primary = _at(tester, 'primary');
          expect(GlassEnvironment.of(primary).barColumn, GlassBarColumn.none);
          expect(
            MediaQuery.paddingOf(primary),
            ltr
                ? const EdgeInsets.fromLTRB(30, 24, 0, 20)
                : const EdgeInsets.fromLTRB(0, 24, 40, 20),
          );
          final secondary = _at(tester, 'secondary');
          expect(GlassEnvironment.of(secondary).barColumn, column);
          expect(
            BarRoom.sidesOf(secondary, inset: 16),
            ltr ? (left: 16.0, right: 88.0) : (left: 88.0, right: 16.0),
          );
        },
      );
    }

    testWidgets('a vertical split gives the primary the top and the '
        'secondary the bottom, each both sides', (tester) async {
      await _pose(tester);
      await tester.pumpWidget(
        _window(
          const GlassArrangementLayout.split(axes: {Axis.vertical}),
          width: GlassSizeClass.compact,
        ),
      );

      expect(
        tester.getRect(find.byKey(const ValueKey('secondary'))),
        const Rect.fromLTWH(0, 350, 1000, 350),
      );
      final primary = _at(tester, 'primary');
      expect(
        MediaQuery.paddingOf(primary),
        const EdgeInsets.fromLTRB(30, 24, 40, 0),
      );
      expect(GlassEnvironment.of(primary).windowControls, _buttons);
      final secondary = _at(tester, 'secondary');
      expect(
        MediaQuery.paddingOf(secondary),
        const EdgeInsets.fromLTRB(30, 0, 40, 20),
      );
      expect(
        GlassEnvironment.of(secondary).windowControls,
        GlassWindowControls.none,
      );
    });

    testWidgets('a child alone and both children of an overlay reach every '
        'side', (tester) async {
      await _pose(tester);
      const column = GlassBarColumn(
        side: GlassBarColumnSide.right,
        reservedWidth: 84,
      );
      for (final (layout, width, shown) in [
        (
          const GlassArrangementLayout.split(),
          GlassSizeClass.compact,
          ['primary'],
        ),
        (
          const GlassArrangementLayout.split(
            secondary: GlassSplitProperties(layoutPriority: 1),
          ),
          GlassSizeClass.compact,
          ['secondary'],
        ),
        (
          const GlassArrangementLayout.split(axes: {Axis.vertical}),
          GlassSizeClass.regular,
          ['primary'],
        ),
        (
          const GlassArrangementLayout.overlay(),
          GlassSizeClass.regular,
          ['primary', 'secondary'],
        ),
      ]) {
        await tester.pumpWidget(_window(layout, width: width, column: column));
        for (final name in shown) {
          final child = _at(tester, name);
          final reason = '$name of $layout, $width';
          expect(
            tester.getRect(find.byKey(ValueKey(name))),
            Offset.zero & _within,
            reason: reason,
          );
          expect(MediaQuery.paddingOf(child), _padding, reason: reason);
          expect(
            GlassEnvironment.of(child).windowControls,
            _buttons,
            reason: reason,
          );
          expect(GlassEnvironment.of(child).barColumn, column, reason: reason);
        }
      }
    });

    testWidgets('a vertical split keeps its children when the window turns '
        'regular or the layout an overlay', (tester) async {
      await _pose(tester);
      const vertical = GlassArrangementLayout.split(axes: {Axis.vertical});
      Widget app(GlassArrangementLayout layout, GlassSizeClass width) =>
          _window(
            layout,
            width: width,
            primary: const _Counter(name: 'list', key: Key('list')),
            secondary: const _Counter(name: 'detail', key: Key('detail')),
          );
      await tester.pumpWidget(app(vertical, GlassSizeClass.compact));
      await tester.tap(find.byKey(const Key('list')));
      await tester.tap(find.byKey(const Key('detail')));
      await tester.pump();
      expect(find.text('list 1'), findsOneWidget);
      expect(find.text('detail 1'), findsOneWidget);

      await tester.pumpWidget(app(vertical, GlassSizeClass.regular));
      expect(find.text('list 1'), findsOneWidget);
      expect(find.text('detail 1'), findsOneWidget);

      await tester.pumpWidget(app(vertical, GlassSizeClass.compact));
      await tester.pumpWidget(
        app(const GlassArrangementLayout.overlay(), GlassSizeClass.compact),
      );
      expect(find.text('list 1'), findsOneWidget);
      expect(find.text('detail 1'), findsOneWidget);
    });
  });

  group('maybeStateOf', () {
    Object? stateOf(WidgetTester tester, String name) =>
        GlassArrangement.maybeStateOf(
          tester.element(find.byKey(ValueKey(name), skipOffstage: false)),
        );

    (GlassArrangementPlacement, {bool shown, bool onTop})? fieldsOf(
      WidgetTester tester,
      String name,
    ) => switch (GlassArrangement.maybeStateOf(
      tester.element(find.byKey(ValueKey(name), skipOffstage: false)),
    )) {
      final state? => (
        state.placement,
        shown: state.shown,
        onTop: state.onTop,
      ),
      null => null,
    };

    testWidgets("answers each child's placement, whether it shows and "
        'whether it is on top', (tester) async {
      await _pose(tester);
      const primary = GlassArrangementPlacement.primary;
      const secondary = GlassArrangementPlacement.secondary;
      for (final (layout, width, (primaryShown, primaryOnTop), secondaryShown)
          in [
            (
              const GlassArrangementLayout.split(),
              GlassSizeClass.regular,
              (true, false),
              true,
            ),
            (
              const GlassArrangementLayout.split(),
              GlassSizeClass.compact,
              (true, false),
              false,
            ),
            (
              const GlassArrangementLayout.split(
                secondary: GlassSplitProperties(layoutPriority: 1),
              ),
              GlassSizeClass.compact,
              (false, false),
              true,
            ),
            (
              const GlassArrangementLayout.split(axes: {Axis.vertical}),
              GlassSizeClass.compact,
              (true, false),
              true,
            ),
            (
              const GlassArrangementLayout.split(axes: {Axis.vertical}),
              GlassSizeClass.regular,
              (true, false),
              false,
            ),
            (
              const GlassArrangementLayout.overlay(),
              GlassSizeClass.compact,
              (true, true),
              true,
            ),
          ]) {
        await tester.pumpWidget(_window(layout, width: width));
        final reason = '$layout, $width';
        expect(
          fieldsOf(tester, 'primary'),
          (primary, shown: primaryShown, onTop: primaryOnTop),
          reason: reason,
        );
        expect(
          fieldsOf(tester, 'secondary'),
          (secondary, shown: secondaryShown, onTop: false),
          reason: reason,
        );
      }
    });

    testWidgets('is null outside an arrangement', (tester) async {
      await tester.pumpWidget(const SizedBox.expand(key: ValueKey('alone')));
      expect(stateOf(tester, 'alone'), isNull);
    });

    testWidgets('rebuilds a reader only when the state of its own child '
        'changes', (tester) async {
      await _pose(tester);
      _builds.clear();
      addTearDown(_builds.clear);
      Widget app(GlassArrangementLayout layout) => _window(
        layout,
        primary: const _StateReader(name: 'primary', key: ValueKey('primary')),
        secondary: const _StateReader(
          name: 'secondary',
          key: ValueKey('secondary'),
        ),
      );
      GlassArrangementLayout split(double fraction) =>
          GlassArrangementLayout.split(
            primary: GlassSplitProperties(
              width: GlassDimensionRange(
                preferred: GlassDimension.fractional(fraction),
              ),
            ),
          );
      await tester.pumpWidget(app(split(0.3)));
      expect(_builds, {'primary': 1, 'secondary': 1});

      await tester.pumpWidget(app(split(0.4)));
      expect(tester.getRect(find.byKey(const ValueKey('primary'))).width, 400);
      expect(_builds, {'primary': 1, 'secondary': 1});

      await tester.pumpWidget(app(const GlassArrangementLayout.overlay()));
      expect(_builds, {'primary': 2, 'secondary': 1});
    });

    testWidgets('describes itself', (tester) async {
      await _pose(tester);
      await tester.pumpWidget(
        _window(
          const GlassArrangementLayout.split(),
          width: GlassSizeClass.compact,
        ),
      );
      expect(
        '${stateOf(tester, 'secondary')}',
        endsWith('(placement: secondary, hidden)'),
      );
      await tester.pumpWidget(_window(const GlassArrangementLayout.overlay()));
      expect(
        '${stateOf(tester, 'primary')}',
        endsWith('(placement: primary, on top)'),
      );
    });
  });

  testWidgets('two pages with titled bars stand side by side in one route, and '
      'over each other, each title in the middle of its bar', (tester) async {
    tester.view.physicalSize = const Size(1180, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget page(String title) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: Text(title),
        subtitle: const Text('A subtitle that is wider than it'),
      ),
      child: SizedBox.expand(key: Key(title)),
    );
    for (final layout in const [
      GlassArrangementLayout.split(),
      GlassArrangementLayout.overlay(),
    ]) {
      await tester.pumpWidget(
        GlassApp(
          home: GlassArrangement(
            layout: layout,
            primary: page('Mailboxes'),
            secondary: page('Inbox'),
          ),
        ),
      );
      await tester.settleMotion();
      for (final title in ['Mailboxes', 'Inbox']) {
        expect(
          tester.getCenter(find.text(title)).dx,
          moreOrLessEquals(tester.getCenter(find.byKey(Key(title))).dx),
        );
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('what is carried goes to no child that does not show, by an '
      'action or by keys, and goes there once it does', (tester) async {
    final semantics = tester.ensureSemantics();
    addTearDown(tester.view.reset);
    tester.view
      ..physicalSize = const Size(402, 800)
      ..devicePixelRatio = 1;
    final log = <String>[];
    Widget place(String name) => MotionDropTarget<String>(
      label: name,
      onDrop: (_) => log.add(name),
      child: const SizedBox(width: 100, height: 60),
    );
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassArrangement(
          primary: Column(
            children: [
              const MotionDragSource<String>(
                item: 'card',
                child: SizedBox(width: 100, height: 60, child: Text('card')),
              ),
              place('Here'),
            ],
          ),
          secondary: place('Beside'),
        ),
      ),
    );
    await tester.settleMotion();
    List<String?> offered() => [
      for (final id
          in tester
                  .getSemantics(find.text('card'))
                  .getSemanticsData()
                  .customSemanticsActionIds ??
              const <int>[])
        CustomSemanticsAction.getAction(id)?.label,
    ];
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.settleMotion();
    }

    expect(offered(), ['Move to Here']);
    Focus.of(tester.element(find.text('card'))).requestFocus();
    await tester.pump();
    await press(LogicalKeyboardKey.space);
    await press(LogicalKeyboardKey.tab);
    await press(LogicalKeyboardKey.tab);
    await press(LogicalKeyboardKey.enter);
    expect(log, ['Here']);

    tester.view.physicalSize = const Size(1024, 800);
    await tester.settleMotion();
    expect(offered(), ['Move to Here', 'Move to Beside']);
    semantics.dispose();
  });
}
