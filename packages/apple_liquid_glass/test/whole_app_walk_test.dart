// A whole app under events in an order no one chose: tabs over a list, a
// stack and a split view, on a phone and a tablet; rows that come, go and take
// their open menu with them, a list put in place of another under a finger,
// the system's back in the frame of a push, back gestures given up, the
// keyboard, sheets, alerts, popovers and pages over it all, each walk once more
// with hot reloads in any of its frames. No frame throws, a reload moves
// nothing, and once the fingers are up and what was presented is closed the app
// rests, no navigator holds a gesture, and it reads as one built where it
// ended.
//
// A failure names its seed and lists the steps. To run more of them:
// --dart-define=APP_SEEDS=200, from another seed with APP_FROM.
import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'conformance/harness.dart' show globalRect, hotReload, semanticsNodes;
import 'presentations/support.dart' show backGesture;
import 'support/device_time.dart';

const _seeds = int.fromEnvironment('APP_SEEDS', defaultValue: 6);
const _from = int.fromEnvironment('APP_FROM');
const _steps = int.fromEnvironment('APP_STEPS', defaultValue: 40);

const _tabs = ['list', 'plain', 'split'];

/// What the app shows, which outlives its widgets.
class _App() extends ChangeNotifier {
  final navigator = GlobalKey<NavigatorState>();
  final keyboard = GlassTestKeyboard();
  final Map<int, GlassMenuController> menus = {};
  GlassTabController tabs = GlassTabController(initialTab: 'list');
  List<int> notes = [for (var i = 0; i < 6; i++) i];
  List<String> details = const [];
  GlassSplitViewMode mode = GlassSplitViewMode.stacked;
  bool footer = true;
  bool editing = false;

  /// The list's scroll view, another widget at each count.
  int lists = 0;

  void change(VoidCallback set) {
    set();
    notifyListeners();
  }

  void delete(int id) => withSpring(
    Spring.smooth,
    () => change(() => notes = [...notes]..remove(id)),
  );
}

Widget _notes(_App app, {ScrollController? controller}) => ListenableBuilder(
  listenable: app,
  builder: (context, _) => GlassListEditing(
    editing: app.editing,
    child: CustomScrollView(
      key: ValueKey(app.lists),
      controller: controller,
      slivers: [
        GlassSliverListSection(
          header: const Text('Notes'),
          footer: app.footer ? const Text('All of them') : null,
          ids: app.notes,
          itemCount: app.notes.length,
          onReorderItem: (from, to) => app.change(() {
            final notes = [...app.notes];
            notes.insert(to, notes.removeAt(from));
            app.notes = notes;
          }),
          itemBuilder: (context, i) => _note(app, app.notes[i], controller),
        ),
        const SliverToBoxAdapter(child: GlassTextField(placeholder: 'Write')),
      ],
    ),
  ),
);

// A row that holds a menu, or swipes, by its number; only the list of the page
// opens its menus from code, not the one a sheet shows of the same notes.
Widget _note(_App app, int id, ScrollController? controller) {
  final row = GlassListRow(
    title: Text('Note $id'),
    accessories: [
      if (id.isEven) GlassListAccessory.delete(onPressed: () => app.delete(id)),
    ],
    onPressed: () {},
  );
  return KeyedSubtree(
    key: ValueKey(id),
    child: id % 3 == 0
        ? GlassSwipeActions(
            trailing: [
              GlassSwipeAction(
                title: 'Delete',
                destructive: true,
                onPressed: () => app.delete(id),
              ),
            ],
            child: row,
          )
        : GlassContextMenu(
            controller: controller == null
                ? app.menus.putIfAbsent(id, GlassMenuController.new)
                : null,
            menuChildren: [
              GlassMenuItem(title: 'Copy $id', onPressed: () {}),
              GlassMenuItem(
                title: 'Delete $id',
                onPressed: () => app.delete(id),
              ),
            ],
            child: row,
          ),
  );
}

Widget _page(String name, {Widget? body}) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: Text('Title $name'),
    trailing: [
      GlassBarItem(
        label: const Text('More'),
        menuChildren: [GlassMenuItem(title: 'Of $name', onPressed: () {})],
      ),
    ],
  ),
  child: body ?? Center(child: Text('Body $name')),
);

GlassPage<Object?> _pageOf(String name) =>
    GlassPage<Object?>(key: ValueKey(name), child: _page(name));

Widget _shell(_App app) => GlassTestApp(
  navigatorKey: app.navigator,
  keyboardReader: app.keyboard,
  // Flutter's glow starts a ticker twice where a finger still drags the list
  // of a page that is covered.
  builder: (context, child) => ScrollConfiguration(
    behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
    child: child!,
  ),
  home: GlassTabScaffold(
    controller: app.tabs,
    tabs: [
      for (final name in _tabs)
        GlassTab(
          id: name,
          icon: const SizedBox.square(dimension: 24),
          label: Text('Tab $name'),
          builder: (context) => switch (name) {
            'list' => _page(name, body: _notes(app)),
            'split' => ListenableBuilder(
              listenable: app,
              builder: (context, _) => GlassSplitView(
                mode: app.mode,
                primary: _page('primary'),
                secondary: const Center(child: Text('Nothing')),
                secondaryPages: [for (final d in app.details) _pageOf(d)],
                onDidRemoveSecondaryPage: (page) => app.change(
                  () => app.details = [
                    for (final detail in app.details)
                      if (ValueKey(detail) != page.key) detail,
                  ],
                ),
              ),
            ),
            _ => _page(name),
          },
        ),
    ],
  ),
);

// What a screen reader finds, at its place.
List<String> _screen(WidgetTester tester) => [
  for (final node in semanticsNodes(tester))
    if (node.getSemanticsData() case final data
        when data.label.isNotEmpty && !node.isInvisible)
      [
        data.label,
        if (data.hasAction(SemanticsAction.tap)) 'button',
        for (final side in [
          globalRect(tester, node).topLeft,
          globalRect(tester, node).bottomRight,
        ])
          '${side.dx.toStringAsFixed(1)} ${side.dy.toStringAsFixed(1)}',
      ].join(', '),
]..sort();

// Every text and where it is drawn in this frame: what assistive technology is
// told of a thing that moves may be a frame old.
List<(String, Rect)> _drawn(WidgetTester tester) => [
  for (final element in find.byType(RichText).evaluate())
    if (element.renderObject case final RenderBox box
        when box.attached && box.hasSize)
      (
        (element.widget as RichText).text.toPlainText(),
        MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        ),
      ),
];

class _Walk(
  final WidgetTester tester,
  final int seed, {

  /// Whether the app is hot reloaded in some of the frames.
  final bool reloads = false,
}) {
  // Another for each step, so that a failure can be cut down step by step.
  late math.Random random = math.Random(seed);
  final app = _App();
  late final Duration Function() now = pinDeviceTime(tester);
  final log = <String>[];

  late final math.Random _stops = math.Random(seed);
  TestGesture? finger;
  Offset at = Offset.zero;
  bool backing = false;
  int named = 0;

  T one<T>(List<T> of) => of[random.nextInt(of.length)];

  String get why => log.join('\n');

  NavigatorState get root => app.navigator.currentState!;

  Size get window => tester.view.physicalSize / tester.view.devicePixelRatio;

  void size() => one(const [
    GlassTestWindows.iPhone,
    GlassTestWindows.iPhone,
    GlassTestWindows.iPadFull,
    GlassTestWindows.iPadWindowSmallest,
  ]).apply(tester);

  Future<void> frames(int count) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(glassPumpStep);
      final error = tester.takeException();
      if (error != null) fail('$error\n$why');
      if (reloads && _stops.nextInt(30) == 0) await reload();
    }
  }

  // A reload with no new code changes nothing: whichever frame of a drag, a
  // push or a menu it comes in, nothing jumps.
  Future<void> reload() async {
    await tester.pump();
    final before = _drawn(tester);
    await hotReload(tester);
    log.add('  hot reload');
    final error = tester.takeException();
    if (error != null) fail('$error\n$why');
    final after = _drawn(tester);
    expect(
      [for (final (text, _) in after) text],
      [for (final (text, _) in before) text],
      reason: why,
    );
    for (final (i, (text, rect)) in before.indexed) {
      expect(
        after[i].$2,
        rectMoreOrLessEquals(rect, epsilon: 0.01),
        reason: '$text\n$why',
      );
    }
  }

  void insert(int count) {
    final at = random.nextInt(app.notes.length + 1);
    final ids = [for (var i = 0; i < count; i++) 100 + named++];
    withSpring(
      Spring.smooth,
      () => app.change(() => app.notes = [...app.notes]..insertAll(at, ids)),
    );
  }

  void push() {
    final name = 'p${named++}';
    switch (random.nextInt(3)) {
      case 0:
        unawaited(
          root.push(GlassPageRoute<void>(builder: (_) => _page(name))),
        );
      case 1:
        app.tabs.push(app.tabs.selectedTab!, _pageOf(name));
      default:
        app.change(() => app.details = [...app.details, name]);
    }
  }

  void present() {
    final context = root.overlay!.context;
    final page = tester.element(
      find.byType(GlassTabScaffold, skipOffstage: false),
    );
    switch (random.nextInt(5)) {
      case 0:
        unawaited(
          showGlassAlert(
            context: page,
            title: const Text('Sure?'),
            actions: const [GlassAlertAction(value: 'OK', child: Text('OK'))],
          ),
        );
      case 1:
        unawaited(
          showGlassActionSheet(
            context: page,
            actions: const [
              GlassAlertAction(value: 'Do it', child: Text('Do it')),
            ],
          ),
        );
      case 2:
        unawaited(
          showGlassPopover<void>(
            context: page,
            anchor: GlassAnchor.context(context),
            builder: (_) => const SizedBox(width: 200, height: 90),
          ),
        );
      case 3:
        unawaited(
          showGlassFullScreen<void>(
            context: page,
            builder: (_) => _notes(app, controller: ScrollController()),
          ),
        );
      default:
        unawaited(
          showGlassSheet<void>(
            context: page,
            detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
            builder: (context) =>
                _notes(app, controller: GlassSheet.scrollControllerOf(context)),
          ),
        );
    }
  }

  void keyboard() {
    final height = one([0.0, 0.0, 120.0, 336.0]);
    app.keyboard.move(
      [GlassKeyboardReading(height: height)],
      keyboard: height == 0
          ? GlassKeyboard.hidden
          : GlassKeyboard(
              phase: GlassKeyboardPhase.shown,
              restHeight: height,
            ),
    );
    tester.setGlassKeyboardInset(height);
  }

  Future<void> touch() async {
    final held = finger;
    if (held == null) {
      at = Offset(
        random.nextInt(4) == 0 ? 1 : random.nextDouble() * window.width,
        random.nextDouble() * window.height,
      );
      finger = await tester.createGesture();
      await finger!.down(at, timeStamp: now());
    } else if (random.nextInt(4) != 0) {
      final by = one([
        const Offset(70, 0),
        const Offset(-70, 0),
        const Offset(0, 90),
        const Offset(0, -90),
      ]);
      for (var i = 0; i < 4; i++) {
        await held.moveBy(by / 4, timeStamp: now());
        await frames(1);
      }
    } else {
      finger = null;
      await (random.nextInt(4) == 0
          ? held.cancel(timeStamp: now())
          : held.up(timeStamp: now()));
    }
  }

  Future<void> back() async {
    if (!backing || random.nextInt(3) == 0) {
      await backGesture(
        tester,
        backing ? 'updateBackGestureProgress' : 'startBackGesture',
        progress: random.nextDouble(),
      );
      backing = true;
    } else {
      backing = false;
      await backGesture(
        tester,
        one(const ['commitBackGesture', 'cancelBackGesture']),
      );
    }
  }

  Future<void> act(int step) async {
    random = math.Random((seed << 8) + step);
    final act = one(const [
      'tab', 'push', 'push', 'push, then back', 'back', 'pop', 'gesture', //
      'gesture', 'touch', 'touch', 'touch', 'touch', 'menu', 'menu', //
      'menu, whose row goes', 'pick', 'close', 'insert', 'insert', //
      'delete', 'list', 'footer', 'present', 'present', 'keyboard', //
      'window', 'mode', 'root', 'edit', 'edit',
    ]);
    final menus = [
      for (final id in app.notes)
        if (app.menus[id] case final menu?) (id, menu),
    ];
    log.add(act);
    switch (act) {
      case 'tab':
        app.tabs.selectedTab = one(_tabs);
      case 'push':
        push();
      case 'push, then back':
        push();
        await tester.binding.handlePopRoute();
      case 'back':
        await tester.binding.handlePopRoute();
      case 'pop' when root.canPop():
        root.pop();
      case 'gesture':
        await back();
      case 'touch':
        await touch();
      case 'menu' when menus.isNotEmpty:
        one(menus).$2.open();
      case 'menu, whose row goes' when menus.isNotEmpty:
        final (id, menu) = one(menus);
        menu.open();
        await frames(one(const [0, 1, 4, 20]));
        app.delete(id);
      case 'pick':
        final item = find.textContaining(RegExp('^(Copy|Delete) ?'));
        if (item.hitTestable().evaluate().isNotEmpty) {
          await tester.tap(item.hitTestable().last);
        }
      case 'close':
        for (final (_, menu) in menus) {
          if (menu.isOpen) menu.close();
        }
      case 'insert':
        insert(1 + random.nextInt(5));
      case 'delete' when app.notes.isNotEmpty:
        app.delete(one(app.notes));
      case 'list':
        app.change(() => app.lists++);
      case 'footer':
        app.change(() => app.footer = !app.footer);
      case 'present':
        present();
      case 'keyboard':
        keyboard();
      case 'window':
        size();
      case 'mode':
        app.change(() => app.mode = one(GlassSplitViewMode.values));
      case 'edit':
        app.change(() => app.editing = !app.editing);
      case 'root':
        app.tabs.popToRoot(app.tabs.selectedTab!);
    }
    final count = one(const [0, 1, 2, 5, 14, 40]);
    log.add('  $count frames');
    await frames(count);
  }

  Future<void> rest() async {
    await finger?.up(timeStamp: now());
    if (backing) await backGesture(tester, 'cancelBackGesture');
    app.keyboard.move(
      const [GlassKeyboardReading(height: 0)],
      keyboard: GlassKeyboard.hidden,
    );
    tester.setGlassKeyboardInset(0);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.settleMotion();
    root.popUntil((route) => route.isFirst);
    for (final menu in app.menus.values) {
      if (menu.isOpen) menu.close();
    }
    await tester.settleMotion();
    // The finger that comes up on the bar's item opens its menu, which has no
    // controller here.
    final dismiss = find.semantics.byLabel('Dismiss menu');
    if (dismiss.evaluate().isNotEmpty) tester.semantics.tap(dismiss);
    await tester.settleMotion();
    // The list at its start, and no row open, as in an app built anew.
    app.change(() => app.lists++);
    await tester.settleMotion();
    expect(tester.takeException(), isNull, reason: why);
    expect(tester.binding.hasScheduledFrame, isFalse, reason: why);
    for (final navigator in tester.stateList<NavigatorState>(
      find.byType(Navigator, skipOffstage: false),
    )) {
      expect(navigator.userGestureInProgress, isFalse, reason: why);
    }
  }
}

void main() {
  for (final (seed, reloads) in [
    for (var seed = _from; seed < _from + _seeds; seed++)
      for (final reloads in [false, true]) (seed, reloads),
  ]) {
    testWidgets('whatever happens to an app, no frame throws, and it ends as '
        'one built where it ended ($seed${reloads ? ', hot reloaded' : ''})', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final walk = _Walk(tester, seed, reloads: reloads);
      final app = walk.app;
      walk.size();
      await tester.pumpWidget(_shell(app));
      await walk.frames(2);
      for (var step = 0; step < _steps; step++) {
        await walk.act(step);
      }
      await walk.rest();
      final walked = _screen(tester);

      final tabs = app.tabs;
      app.tabs = GlassTabController(initialTab: tabs.selectedTab);
      for (final tab in _tabs) {
        app.tabs.setPages(tab, [
          for (final page in tabs.pagesOf(tab))
            _pageOf((page.key! as ValueKey<String>).value),
        ]);
      }
      app.tabs
        ..sidebarShown = tabs.sidebarShown
        ..sidebarWidth = tabs.sidebarWidth;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_shell(app));
      await tester.settleMotion();
      expect(walked, _screen(tester), reason: walk.why);
      semantics.dispose();
    });
  }
}
