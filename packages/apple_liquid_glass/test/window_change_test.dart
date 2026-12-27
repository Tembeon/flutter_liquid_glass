// Every presentation, bar and shell in a window that changes at random: a
// drag of its edge, a turn, a keyboard, a fold, another screen, text size and
// safe area, before it opens, on its way and at rest. Whatever the window went
// through, what stands in it at rest is what a fresh one shows there.
//
// A failure names its seed and lists the changes. To run more of them:
// --dart-define=WINDOW_SEEDS=40, from another seed with WINDOW_FROM.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _seeds = int.fromEnvironment('WINDOW_SEEDS', defaultValue: 1);
const _from = int.fromEnvironment('WINDOW_FROM');

const _icon = SizedBox.square(dimension: 20);
const _content = ValueKey('presented');
const _medium = [GlassSheetDetent.medium, GlassSheetDetent.large];

/// The window of a test's view, changed in place and applied.
class _Window(
  var Size size, {
  required var Size display,
  required var EdgeInsets padding,
  required var double ratio,
}) {
  double text = 1;
  double keyboard = 0;
  bool folded = false;

  bool get phone => display.shortestSide < 700;

  void apply(WidgetTester tester) {
    GlassTestWindow(
      'window',
      size: size,
      display: display,
      padding: padding,
      devicePixelRatio: ratio,
      displayFeatures: [
        if (folded)
          DisplayFeature(
            bounds: Rect.fromLTWH(size.width / 2 - 20, 0, 40, size.height),
            type: DisplayFeatureType.fold,
            state: DisplayFeatureState.postureHalfOpened,
          ),
      ],
    ).apply(tester);
    tester.setGlassKeyboardInset(keyboard);
    tester.platformDispatcher.textScaleFactorTestValue = text;
  }

  @override
  String toString() =>
      '$size, padding $padding, at $ratio, text $text, keyboard $keyboard'
      '${folded ? ', folded' : ''}';
}

/// What a scene's page and what it opens share.
class _Stage() {
  final navigator = GlobalKey<NavigatorState>();
  final anchor = GlobalKey();
  final sheet = GlassSheetController();
  final menu = GlassMenuController();
  final tabs = GlassTabController();
  final split = GlassSplitViewController();
  final search = GlassSearchController();
  final source = MotionSource();
  final swipe = GlassSwipeActionsController();

  BuildContext get context => navigator.currentContext!;

  void dispose() {
    sheet.dispose();
    tabs.dispose();
    split.dispose();
    search.dispose();
    swipe.dispose();
  }
}

class const _Scene(
  final String name,
  final Widget Function(_Stage stage) page, {
  // Opens what the scene shows, or takes its page where it is to rest.
  final void Function(_Stage stage)? open,
  // Whether what opens lays its content out under [_content].
  final bool keyed = false,
  // Whether what rests depends on the window alone: a menu closes with a
  // change of its room, and a search and an alert's field show where they
  // are as they take the focus.
  final bool compares = true,
});

GlassBarItem _button(String name) =>
    GlassBarItem(icon: _icon, semanticLabel: name, onPressed: () {});

GlassNavigationBar _bar(String title, {bool large = true, Widget? search}) =>
    GlassNavigationBar(
      title: Text(title),
      largeTitle: large ? Text('$title large') : null,
      searchField: search,
      leading: [_button('Filter')],
      trailing: [
        _button('Add'),
        GlassBarItem(label: Text('Edit $title'), onPressed: () {}),
      ],
    );

GlassToolbar _tools([List<GlassBarEntry>? items]) => GlassToolbar(
  items:
      items ??
      [
        _button('Reply'),
        const GlassBarSpacer(),
        GlassBarItem(label: const Text('Done'), onPressed: () {}),
      ],
);

Widget _rows() => GlassContentScroll(
  child: ListView.builder(
    itemCount: 40,
    itemBuilder: (_, i) => SizedBox(height: 44, child: Text('row $i')),
  ),
);

Widget _page(String title) => GlassPageScaffold(
  navigationBar: _bar(title),
  toolbar: _tools(),
  child: _rows(),
);

Widget _host(_Stage stage, [Alignment at = Alignment.center]) =>
    GlassPageScaffold(
      child: Align(
        alignment: at,
        child: GlassZoomSource(
          source: stage.source,
          child: GlassButton(onPressed: () {}, child: const Text('Anchor')),
        ),
      ),
    );

void _showSheet(
  _Stage stage,
  List<GlassSheetDetent> detents, {
  GlassSheetSizing sizing = GlassSheetSizing.page,
  GlassSheetPlacement placement = GlassSheetPlacement.automatic,
  Size? formSize,
  MotionSource? source,
  Widget child = const GlassPageScaffold(child: Text('sheet body')),
}) => unawaited(
  showGlassSheet<void>(
    context: stage.context,
    controller: stage.sheet,
    detents: detents,
    sizing: sizing,
    placement: placement,
    source: source,
    style: formSize == null ? null : GlassSheetStyle(formSize: formSize),
    builder: (_) => KeyedSubtree(key: _content, child: child),
  ),
);

void _push(_Stage stage, Widget page, {MotionSource? source}) => unawaited(
  stage.navigator.currentState!.push(
    GlassPageRoute<void>(source: source, builder: (_) => page),
  ),
);

Widget _menuPage(_Stage stage, Alignment at) => GlassPageScaffold(
  child: Align(
    alignment: at,
    child: GlassMenuAnchor(
      controller: stage.menu,
      menuChildren: [
        for (var i = 0; i < 12; i++)
          GlassMenuItem(title: 'Item $i', onPressed: () {}),
      ],
      builder: (context, controller, _) =>
          GlassButton(onPressed: controller.open, child: const Text('Menu')),
    ),
  ),
);

Widget _split(_Stage stage) => GlassSplitView(
  controller: stage.split,
  primary: _page('Mail'),
  secondary: _page('Letter'),
);

Widget _tabs(_Stage stage, {bool searches = false}) => GlassTabScaffold(
  controller: stage.tabs,
  search: searches ? GlassTabBarSearch(controller: stage.search) : null,
  searchBuilder: searches ? (_) => const Text('results') : null,
  tabs: [
    for (final (index, name) in ['One', 'Two', 'Three'].indexed)
      GlassTab(
        id: name,
        icon: _icon,
        label: Text('Tab $name'),
        builder: (_) => _page(name),
        detailPlaceholderBuilder: index == 1
            ? (_) => const Text('nothing open')
            : null,
      ),
  ],
);

final List<_Scene> _scenes = [
  for (final (name, detents) in const [
    ('medium', _medium),
    ('low', [GlassSheetDetent.height(200), ..._medium]),
    ('large', [GlassSheetDetent.large]),
  ])
    _Scene(
      'a $name sheet',
      _host,
      open: (stage) => _showSheet(stage, detents),
      keyed: true,
    ),
  for (final sizing in GlassSheetSizing.values)
    _Scene(
      'a fitted ${sizing.name} sheet',
      _host,
      open: (stage) => _showSheet(
        stage,
        const [GlassSheetDetent.fitted],
        sizing: sizing,
        child: const SizedBox(height: 180, child: Text('fitted')),
      ),
      keyed: true,
    ),
  for (final size in [null, const Size(700, 900)])
    for (final detents in const [
      [GlassSheetDetent.large],
      _medium,
    ])
      _Scene(
        'a form sheet of ${detents.length} detents, $size',
        _host,
        open: (stage) => _showSheet(
          stage,
          detents,
          sizing: GlassSheetSizing.form,
          placement: GlassSheetPlacement.trailing,
          formSize: size,
        ),
        keyed: true,
      ),
  _Scene(
    'a sheet zoomed out of a button',
    _host,
    open: (stage) =>
        _showSheet(stage, const [GlassSheetDetent.large], source: stage.source),
    keyed: true,
  ),
  _Scene(
    'a sheet over a sheet',
    _host,
    open: (stage) {
      _showSheet(stage, _medium);
      unawaited(
        showGlassSheet<void>(
          context: stage.context,
          builder: (_) => const Text('second sheet'),
        ),
      );
    },
  ),
  // Of two sides that hold it alike a popover keeps the one it stands on, so
  // where it rests is its window's alone only where it may stand on one.
  for (final (at, arrows) in [
    (Alignment.center, {GlassPopoverArrowDirection.down}),
    (Alignment.topLeft, {GlassPopoverArrowDirection.up}),
    (Alignment.bottomRight, {GlassPopoverArrowDirection.right}),
    (Alignment.center, GlassPopoverArrowDirection.any),
  ])
    _Scene(
      'a popover at $at${arrows.length == 1 ? '' : ' on any side'}',
      (stage) => _host(stage, at),
      open: (stage) => unawaited(
        showGlassPopover<void>(
          context: stage.context,
          anchor: GlassAnchor.source(stage.source),
          adaptation: GlassPopoverAdaptation.none,
          permittedArrowDirections: arrows,
          builder: (_) => const SizedBox(
            key: _content,
            width: 220,
            height: 260,
            child: Text('popover'),
          ),
        ),
      ),
      keyed: true,
      compares: arrows.length == 1,
    ),
  for (final at in const [Alignment.center, Alignment.bottomRight])
    _Scene(
      'a menu at $at',
      (stage) => _menuPage(stage, at),
      open: (stage) => stage.menu.open(),
      compares: false,
    ),
  for (final field in [false, true])
    _Scene(
      'an alert${field ? ' with a field' : ''}',
      _host,
      open: (stage) => unawaited(
        showGlassAlert(
          context: stage.context,
          title: const Text('Alert'),
          message: Text('A message of some length. ' * 6),
          textFields: [
            if (field) const GlassAlertTextField(placeholder: 'Name'),
          ],
          actions: const [
            GlassAlertAction(value: 'Yes', child: Text('Yes')),
            GlassAlertAction(value: 'No', child: Text('No')),
          ],
        ),
      ),
      compares: !field,
    ),
  _Scene(
    'an action sheet',
    _host,
    open: (stage) => unawaited(
      showGlassActionSheet(
        context: stage.context,
        anchor: GlassAnchor.source(stage.source),
        // A popover where the window has room for one: held to a side as those
        // above.
        permittedArrowDirections: const {GlassPopoverArrowDirection.down},
        actions: [
          for (var i = 0; i < 4; i++)
            GlassAlertAction(value: i, child: Text('Act $i')),
        ],
      ),
    ),
  ),
  _Scene(
    'a toast',
    (stage) => GlassToaster(
      child: SizedBox.expand(key: stage.anchor, child: _host(stage)),
    ),
    open: (stage) => showGlassToast(
      context: stage.anchor.currentContext!,
      duration: null,
      toast: const GlassToast(title: Text('A toast with words')),
    ),
  ),
  _Scene(
    'a full screen',
    _host,
    open: (stage) => unawaited(
      showGlassFullScreen<void>(
        context: stage.context,
        builder: (_) => _page('Full'),
      ),
    ),
  ),
  _Scene('a page', (_) => _page('Page')),
  _Scene(
    'a pushed page',
    (_) => _page('Page'),
    open: (stage) => _push(stage, _page('Pushed')),
  ),
  _Scene(
    'a page zoomed out of a card',
    // No text on the card: the page keeps a copy of it that it does not draw
    // at rest, laid out as it was when the page opened.
    (stage) => GlassPageScaffold(
      child: Center(
        child: GlassZoomSource(
          source: stage.source,
          child: const SizedBox(width: 120, height: 80),
        ),
      ),
    ),
    open: (stage) => _push(stage, _page('Photo'), source: stage.source),
  ),
  _Scene(
    'a search in the navigation bar',
    (stage) => GlassPageScaffold(
      navigationBar: _bar(
        'Page',
        search: GlassSearchField(controller: stage.search),
      ),
      child: _rows(),
    ),
    open: (stage) => stage.search.openView(),
    compares: false,
  ),
  _Scene(
    'a search in the toolbar',
    (stage) => GlassPageScaffold(
      navigationBar: _bar('Page', large: false),
      toolbar: _tools([
        _button('Sort'),
        GlassBarSearchItem(controller: stage.search),
      ]),
      child: _rows(),
    ),
    open: (stage) => stage.search.openView(),
  ),
  _Scene(
    'a search in the tab bar',
    (stage) => _tabs(stage, searches: true),
    open: (stage) => stage.search.openView(),
    compares: false,
  ),
  _Scene(
    'bars of an app',
    (_) => GlassPageScaffold(
      navigationBar: _bar('Chat'),
      child: GlassSafeAreaBar(
        edge: AxisDirection.up,
        bar: const SizedBox(height: 40, child: Text('top bar')),
        child: GlassKeyboardBar(
          bar: const SizedBox(height: 50, child: Text('keyboard bar')),
          child: _rows(),
        ),
      ),
    ),
  ),
  const _Scene('a split view', _split),
  _Scene(
    'a split view on its second column',
    _split,
    open: (stage) => stage.split.show(GlassSplitViewColumn.secondary),
  ),
  _Scene(
    'a split view with a wide column',
    _split,
    open: (stage) => stage.split.primaryWidth = 400,
  ),
  _Scene('tabs', _tabs, open: (stage) => stage.tabs.selectedTab = 'Three'),
  _Scene(
    'tabs with pages pushed',
    _tabs,
    open: (stage) {
      stage.tabs.selectedTab = 'Two';
      for (final name in ['First', 'Second']) {
        stage.tabs.push('Two', GlassPage(title: name, child: _page(name)));
      }
    },
  ),
  _Scene(
    'a sheet over tabs',
    _tabs,
    open: (stage) => _showSheet(stage, _medium),
    keyed: true,
  ),
  _Scene(
    'a page view, a list and pickers',
    (stage) => GlassPageScaffold(
      child: ListView(
        children: [
          const SizedBox(
            height: 120,
            child: GlassPageView(children: [Text('first'), Text('second')]),
          ),
          GlassListSection(
            header: const Text('Header'),
            footer: const Text('A footer over more than one line of the list'),
            children: [
              GlassListRow(title: const Text('Row'), onPressed: () {}),
              GlassSwipeActions(
                controller: stage.swipe,
                trailing: [GlassSwipeAction(title: 'Delete', onPressed: () {})],
                child: const GlassListRow(title: Text('Swiped')),
              ),
            ],
          ),
          GlassPicker(
            columns: [
              GlassPickerColumn(
                titles: [for (var i = 0; i < 20; i++) 'pick $i'],
                value: 7,
                onChanged: (_) {},
              ),
            ],
          ),
        ],
      ),
    ),
    open: (stage) => stage.swipe.open(),
    // An open row keeps the room its actions had as it opened.
  ),
];

/// Where each text that shows in the window stands, the rows of a list and a
/// wheel left out: which of them are built is not the window's alone.
Map<String, List<Rect>> _shown(WidgetTester tester) {
  final root = tester.binding.renderViews.first;
  final ratio = tester.view.devicePixelRatio;
  final window = Offset.zero & (tester.view.physicalSize / ratio);
  final out = <String, List<Rect>>{};
  void walk(RenderObject object) {
    if (object case RenderParagraph(hasSize: true)) {
      final text = object.text.toPlainText();
      final drawn = MatrixUtils.transformRect(
        object.getTransformTo(root),
        Offset.zero & object.size,
      );
      final rect = Rect.fromLTRB(
        drawn.left / ratio,
        drawn.top / ratio,
        drawn.right / ratio,
        drawn.bottom / ratio,
      );
      if (!text.startsWith(RegExp('row |pick ')) && rect.overlaps(window)) {
        (out[text] ??= []).add(rect);
      }
    }
    void visit(RenderObject child) {
      if (object.paintsChild(child)) walk(child);
    }

    // An overlay lays out no page under an opaque one, and visits those it
    // lays out for semantics alone.
    if ('${object.runtimeType}' == '_RenderTheater') {
      object.visitChildrenForSemantics(visit);
    } else {
      object.visitChildren(visit);
    }
  }

  walk(root);
  for (final rects in out.values) {
    rects.sort((a, b) {
      final down = a.top.compareTo(b.top);
      return down != 0 ? down : a.left.compareTo(b.left);
    });
  }
  return out;
}

_Window _deviceOf(math.Random random) => switch (random.nextInt(4)) {
  0 => _Window(
    const Size(402, 874),
    display: const Size(402, 874),
    padding: const EdgeInsets.only(top: 62, bottom: 34),
    ratio: 3,
  ),
  1 => _Window(
    const Size(951, 669),
    display: const Size(951, 669),
    padding: const EdgeInsets.only(top: 82, bottom: 34),
    ratio: 3,
  ),
  2 => _Window(
    const Size(1032, 1376),
    display: const Size(1032, 1376),
    padding: const EdgeInsets.only(top: 24, bottom: 20),
    ratio: 2,
  ),
  _ => _Window(
    const Size(1200, 800),
    display: const Size(2560, 1440),
    padding: EdgeInsets.zero,
    ratio: 1,
  ),
};

Future<void> _run(WidgetTester tester, _Scene scene, int seed) async {
  final random = math.Random(seed);
  final window = _deviceOf(random)..apply(tester);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final log = ['$window'];
  String told() => '${scene.name}, seed $seed:\n${log.join('\n')}';

  Future<void> frames(int count) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(glassPumpStep);
      expect(tester.takeException(), isNull, reason: told());
    }
  }

  Future<_Stage> show() async {
    final stage = _Stage();
    addTearDown(stage.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        key: UniqueKey(),
        navigatorKey: stage.navigator,
        home: scene.page(stage),
      ),
    );
    return stage;
  }

  // Moves the window through [count] frames, as a drag or the system does.
  Future<void> move(int count, void Function(double share) to) async {
    for (var i = 1; i <= count; i++) {
      to(i / count);
      window.apply(tester);
      await frames(1);
    }
    log.add('in $count frames: $window');
  }

  final stage = await show();
  await frames(random.nextInt(30));
  final changes = 4 + random.nextInt(5);
  final opensAt = random.nextInt(changes);
  for (var i = 0; i < changes; i++) {
    if (i == opensAt) {
      scene.open?.call(stage);
      log.add('open');
      await frames(random.nextInt(40));
    }
    switch (random.nextInt(8)) {
      case 0 || 1 || 2 when !window.phone:
        final from = window.size;
        final to = Size(
          280 + random.nextDouble() * (random.nextInt(5) == 0 ? 2280 : 1000),
          300 + random.nextDouble() * 1100,
        );
        await move(
          1 + random.nextInt(24),
          (share) => window.size = Size.lerp(from, to, share)!,
        );
      case 0 || 1 || 2:
        window
          ..size = window.size.flipped
          ..display = window.display.flipped
          ..keyboard = 0
          ..padding = window.size.width > window.size.height
              ? const EdgeInsets.only(left: 62, right: 62, bottom: 21)
              : const EdgeInsets.only(top: 62, bottom: 34);
        await move(1, (_) {});
      case 3:
        final from = window.keyboard;
        final to = from > 0 ? 0.0 : 291.0;
        if (to < window.size.height - 100) {
          await move(
            12,
            (share) => window.keyboard = from + (to - from) * share,
          );
        }
      case 4:
        window.folded = !window.folded;
        await move(1, (_) {});
      case 5:
        window.ratio = const [1.0, 1.25, 2.0, 3.0][random.nextInt(4)];
        await move(1, (_) {});
      case 6:
        window.text = const [0.8, 1.0, 1.35, 3.1][random.nextInt(4)];
        await move(1, (_) {});
      case _:
        window.padding = const [
          EdgeInsets.only(top: 24, bottom: 20),
          EdgeInsets.only(right: 84, bottom: 34),
          EdgeInsets.only(left: 60),
          EdgeInsets.zero,
        ][random.nextInt(4)];
        await move(1, (_) {});
    }
    await frames(random.nextInt(20));
  }
  await tester.settleMotion();
  expect(tester.takeException(), isNull, reason: told());

  if (scene.keyed) {
    final content = tester.getRect(find.byKey(_content));
    final room = (Offset.zero & window.size).inflate(0.5);
    expect(
      room.expandToInclude(content),
      room,
      reason: 'the content stands in the window, ${told()}',
    );
  }
  if (!scene.compares) return;
  final changed = _shown(tester);
  await tester.pumpWidget(const SizedBox());
  await tester.settleMotion();
  final fresh = await show();
  await tester.settleMotion();
  scene.open?.call(fresh);
  await tester.settleMotion();
  _expectShown(changed, _shown(tester), told());
}

void _expectShown(
  Map<String, List<Rect>> shown,
  Map<String, List<Rect>> expected,
  String reason,
) {
  expect(shown.keys.toSet(), expected.keys.toSet(), reason: reason);
  for (final MapEntry(key: text, value: rects) in expected.entries) {
    expect(shown[text], hasLength(rects.length), reason: '$text, $reason');
    for (final (index, rect) in rects.indexed) {
      expect(
        shown[text]![index],
        rectMoreOrLessEquals(rect, epsilon: 0.6),
        reason: '$text, $reason',
      );
    }
  }
}

/// Drags the edge of an iPad's window through every layout it has across and
/// back, a step a frame.
Future<void> _drag(WidgetTester tester, _Scene scene) async {
  const wide = Size(1100, 900);
  const narrow = Size(420, 760);
  const steps = 8;
  final window = _Window(
    wide,
    display: const Size(1376, 1032),
    padding: const EdgeInsets.only(top: 24, bottom: 20),
    ratio: 2,
  )..apply(tester);
  final stage = _Stage();
  addTearDown(stage.dispose);
  await tester.pumpWidget(
    GlassTestApp(navigatorKey: stage.navigator, home: scene.page(stage)),
  );
  await tester.settleMotion();
  scene.open?.call(stage);
  await tester.settleMotion();

  Map<String, List<Rect>> shown() => {
    ..._shown(tester),
    if (scene.keyed) 'the content': [tester.getRect(find.byKey(_content))],
  };

  Future<void> resize(int step) async {
    window
      ..size = Size.lerp(wide, narrow, step / steps)!
      ..apply(tester);
    await tester.pump(glassPumpStep);
  }

  final narrowing = [shown()];
  for (var step = 1; step <= steps; step++) {
    await resize(step);
    narrowing.add(shown());
  }
  await tester.settleMotion();
  final widening = [shown()];
  for (var step = steps - 1; step >= 0; step--) {
    await resize(step);
    widening.insert(0, shown());
  }
  for (var step = 0; step <= steps; step++) {
    await resize(step);
    await tester.settleMotion();
    final rested = shown();
    _expectShown(narrowing[step], rested, 'narrowed to ${window.size}');
    _expectShown(widening[step], rested, 'widened to ${window.size}');
  }
}

void main() {
  for (final (index, scene) in _scenes.indexed) {
    testWidgets(
      '${scene.name} rests where a fresh window has it, whatever its window '
      'went through',
      (tester) async {
        for (var seed = _from; seed < _from + _seeds; seed++) {
          await _run(tester, scene, seed * _scenes.length + index);
        }
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
    if (!scene.compares) continue;
    testWidgets(
      '${scene.name} stands in every frame of a window a hand resizes as in '
      'one that rests',
      (tester) => _drag(tester, scene),
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }

  testWidgets('a row lifted by its context menu is drawn from one frame alone '
      'as the window changes', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final menu = GlassMenuController();
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          child: ListView(
            children: [
              GlassListSection(
                children: [
                  GlassContextMenu(
                    controller: menu,
                    menuChildren: [
                      GlassMenuItem(title: 'Copy', onPressed: () {}),
                    ],
                    child: const GlassListRow(title: Text('Note')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    menu.open();
    await tester.settleMotion();
    // The copy lifted over the page, as wide as it is drawn.
    double width() {
      final box = tester.renderObject<RenderBox>(find.text('Note').last);
      return MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      ).width;
    }

    expect(find.text('Note'), findsNWidgets(2));
    GlassTestWindows.iPadWindowSmallest.apply(tester);
    await tester.pumpMotionFrames(1);
    final first = width();
    await tester.pumpMotionFrames(1);
    expect(first, moreOrLessEquals(width(), epsilon: 1));
    await tester.settleMotion();
  });

  testWidgets('a row lifted by its context menu keeps its label in proportion '
      'on its way back into a window of another width', (tester) async {
    for (final (from, to) in [
      (GlassTestWindows.iPadFull, GlassTestWindows.iPadWindowSmallest),
      (GlassTestWindows.iPadWindowSmallest, GlassTestWindows.iPadFull),
    ]) {
      from.apply(tester);
      final menu = GlassMenuController();
      await tester.pumpWidget(
        GlassTestApp(
          key: UniqueKey(),
          home: GlassPageScaffold(
            child: ListView(
              children: [
                GlassListSection(
                  children: [
                    GlassContextMenu(
                      controller: menu,
                      menuChildren: [
                        GlassMenuItem(title: 'Copy', onPressed: () {}),
                      ],
                      child: const GlassListRow(title: Text('Note')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      menu.open();
      await tester.settleMotion();
      to.apply(tester);
      for (var i = 0; i < 60; i++) {
        await tester.pumpMotionFrames(1);
        final box = tester.renderObject<RenderBox>(find.text('Note').last);
        final drawn = box.getTransformTo(null).storage;
        final (across, down) = (drawn[0], drawn[5]);
        expect(
          across / down,
          moreOrLessEquals(1, epsilon: 0.001),
          reason: 'frame $i: $across by $down',
        );
        expect(across, inInclusiveRange(0.9, 1.2), reason: 'frame $i');
      }
      await tester.settleMotion();
      expect(find.text('Note'), findsOneWidget);
    }
  });

  for (final reduced in [false, true]) {
    testWidgets(
      'a held card with a preview of its own lands at the size it has '
      'in a window that turned as its menu closed, Reduce Motion $reduced',
      (
        tester,
      ) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: reduced);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        for (final (from, to) in [
          (GlassTestWindows.iPhone, GlassTestWindows.iPhoneLandscape),
          (GlassTestWindows.iPhoneLandscape, GlassTestWindows.iPhone),
        ]) {
          for (final frames in [0, 3, 6, 9, 12]) {
            from.apply(tester);
            final menu = GlassMenuController();
            await tester.pumpWidget(
              GlassTestApp(
                key: UniqueKey(),
                home: GlassPageScaffold(
                  child: Align(
                    alignment: const Alignment(0, -0.4),
                    child: FractionallySizedBox(
                      widthFactor: 0.5,
                      child: GlassContextMenu(
                        controller: menu,
                        previewBuilder: (_) => const SizedBox(
                          width: 300,
                          height: 200,
                          child: ColoredBox(color: Color(0xFF305070)),
                        ),
                        menuChildren: [
                          GlassMenuItem(title: 'Copy', onPressed: () {}),
                        ],
                        child: const SizedBox(
                          height: 110,
                          child: ColoredBox(
                            color: Color(0xFF507030),
                            child: Center(child: Text('Card')),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            menu.open();
            await tester.settleMotion();
            menu.close();
            final probe = GlassContinuityProbe(tester);
            await probe.pump(frames);
            to.apply(tester);
            await probe.pump(1, cut: true);
            await probe.pump(60);
            expect(
              probe.takeJumps(),
              isEmpty,
              reason: '$frames frames after the close, into ${to.size}',
            );
            expect(find.text('Card'), findsOneWidget);
          }
        }
      },
    );
  }
}
