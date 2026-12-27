import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';

import 'duo_column.dart';

part 'continuity_app_scenes.dart';
part 'continuity_hand_scenes.dart';
part 'continuity_touch_scenes.dart';

/// What a scene of the continuity walk shows and what its actions change.
class Stage() extends ChangeNotifier {
  final navigator = GlobalKey<NavigatorState>();
  final home = GlobalKey();
  final toaster = GlobalKey();
  final sheet = GlassSheetController();
  final menu = GlassMenuController();
  final tabs = GlassTabController();
  final search = GlassSearchController();
  final barSearch = GlassSearchController();
  final split = GlassSplitViewController();
  final field = TextEditingController();
  final notes = TextEditingController();
  final subject = TextEditingController(text: 'To the mill');
  final letter = TextEditingController(text: words);
  final focus = FocusNode();

  /// More than a field shows at once.
  static const words =
      'We leave at noon and go along the river, past the old mill, to where '
      'the road ends. Take a map, a lamp and enough to eat for two days, as '
      'there is no shop on the way and none of us knows the valley.';

  /// The texts of its fields.
  late final texts = [field, notes, subject, letter];

  /// How an iPhone Duo is held, or null on another phone.
  DuoPose? pose;

  /// The navigator of a scene that keeps a page list, and the list.
  final nested = GlobalKey<NavigatorState>();
  List<String> pages = const [];

  /// Whether an action sheet shows.
  bool asks = false;

  /// Whether a full screen stands over the page, whose controls nobody sees
  /// then to open anything from.
  bool covered = false;

  /// The sources of the pages that zoom out of one another, one on each page,
  /// the last on the page on top.
  late final List<MotionSource> nestedSources = [source];

  /// How many previews of a context menu were tapped open.
  int previews = 0;

  /// The rows deleted from a list.
  final Set<int> gone = {};

  /// The rows of a list whose order changes, and those chosen of them.
  List<int> order = [for (var i = 0; i < 9; i++) i];
  final picked = GlassListSelectionController<int>();
  final scroll = ScrollController();
  final source = MotionSource();
  final rows = [for (var i = 0; i < 30; i++) MotionSource()];
  late final mail = _Mail(this);
  GlassToastEntry? toast;
  int toasts = 0;

  /// The numbers and switches a scene reads by name.
  final Map<String, int> _values = {};

  int operator [](String name) => _values[name] ?? 0;
  bool on(String name) => this[name].isOdd;
  void turn(String name) {
    _values[name] = this[name] + 1;
    notifyListeners();
  }

  /// How often the app put new ones in place of the widgets that a finger opens
  /// and only a finger closes, a swiped row and a calendar's wheels.
  int renewed = 0;

  /// Whether the whole app is still.
  bool muted = false;
  bool reduced = false;
  bool rtl = false;

  void change(VoidCallback change) {
    change();
    notifyListeners();
  }

  BuildContext get context => navigator.currentContext!;

  void pop() {
    if (navigator.currentState!.canPop()) navigator.currentState!.pop();
  }

  void push(Widget Function() page, {MotionSource? source}) => unawaited(
    navigator.currentState!.push(
      GlassPageRoute<void>(
        source: source,
        builder: (_) => ListenableBuilder(
          listenable: this,
          builder: (_, _) => page(),
        ),
      ),
    ),
  );

  @override
  void dispose() {
    sheet.dispose();
    tabs.dispose();
    search.dispose();
    barSearch.dispose();
    split.dispose();
    for (final text in texts) {
      text.dispose();
    }
    focus.dispose();
    scroll.dispose();
    mail.chosen.dispose();
    picked.dispose();
    super.dispose();
  }
}

/// One screen the walk interrupts.
class const Scene(
  final String name,
  final Widget Function(Stage stage) page,

  /// What may happen to it, by name; a name that starts with `!` moves
  /// something at once in the frame that hears it, and only there: the app's
  /// own content laid out anew, a tab or a search page shown in place of
  /// another, a navigation bar back in place as its toolbar's search ends
  /// (`SearchMotionInternal.toolbarBarSpring`).
  final Map<String, void Function(Stage stage)> actions, {

  /// What else the walk does here, beside what it does to every scene.
  final List<Deed> deeds = const [],

  /// The windows [Deed.resize] and [Deed.edge] turn to.
  final List<Size> sizes = const [],

  /// The window it starts in, or null for a phone's.
  final Size? window,

  /// How an iPhone Duo is held, the first as it starts; empty on another phone.
  final List<DuoPose> poses = const [],

  /// Whether the keyboard comes for a field that has the focus, and goes with
  /// it.
  final bool types = false,

  /// What it runs on.
  final TargetPlatform platform = TargetPlatform.iOS,
});

/// What a walk does in the scenes that ask for it.
enum Deed() {
  /// A finger held on a text field for the loupe, then moved along it.
  hold,

  /// A finger that drags far over a row, a wheel or a page.
  swipe,

  /// A finger lifts a letter, takes it elsewhere, rests there at times, and
  /// lets go of it.
  carry,

  /// A finger comes down on what moves, pulls it and lets go of it on its way.
  grab,

  /// A mouse goes to a text, rests on it at times, and clicks it, at times with
  /// a key held or its other button.
  mouse,

  /// Keys that a list, a menu or a page answers.
  keys,

  /// A finger taps something that answers a tap.
  tap,

  /// A finger holds what answers a hold, or a tap, and slides on from there.
  press,

  /// A finger drags a page back from its edge, or lets it go on the way.
  back,

  /// A finger pulls a page or a sheet out of its source.
  pull,

  /// The window gets another of [Scene.sizes], as an iPad app's does, or a Duo
  /// another of [Scene.poses].
  resize,

  /// A finger takes a row by its reorder control, up and down, and lets it go,
  /// at times after the app changed something under it.
  reorder,

  /// A finger taps a text up to three times, at times to hold on and drag.
  choose,

  /// A finger drags an end of what is selected.
  knob,

  /// A finger drags the divider between two columns.
  divide,

  /// The window goes to another of [Scene.sizes], at once or as a hand drags
  /// it by its edge.
  edge,
}

/// The app a scene stands in.
Widget continuityApp(
  Stage stage,
  Scene scene, {
  GlassKeyboardReader? keyboard,
}) => ListenableBuilder(
  listenable: stage,
  builder: (_, _) => GlassTestApp(
    navigatorKey: stage.navigator,
    keyboardReader: keyboard,
    textDirection: stage.rtl ? TextDirection.rtl : TextDirection.ltr,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(disableAnimations: stage.reduced),
      child: TickerMode(
        enabled: !stage.muted,
        child: switch (stage.pose) {
          (:final column, :final cluster, window: _, left: _, tops: _) =>
            GlassEnvironmentOverride(
              barColumn: column,
              occlusions: [cluster],
              child: child!,
            ),
          null => child!,
        },
      ),
    ),
    home: ListenableBuilder(
      key: stage.home,
      listenable: stage,
      builder: (_, _) => scene.page(stage),
    ),
  ),
);

Widget _icon(int i) => SizedBox.square(
  dimension: 20,
  child: ColoredBox(color: Color(0xFF102030 + i * 0x203010)),
);

GlassBarItem _item(String name, {VoidCallback? onPressed}) => GlassBarItem(
  key: ValueKey(name),
  icon: _icon(name.length),
  semanticLabel: name,
  onPressed: onPressed ?? () {},
);

GlassBarItem _words(String name, {bool prominent = false}) => prominent
    ? GlassBarItem.prominent(
        key: ValueKey(name),
        label: Text(name),
        onPressed: () {},
      )
    : GlassBarItem(key: ValueKey(name), label: Text(name), onPressed: () {});

List<GlassMenuEntry> _menu(Stage s) => [
  for (var i = 0; i < 4 + s['entries'] % 3; i++)
    GlassMenuItem(title: 'Entry $i', onPressed: () {}),
];

Widget _rows(
  Stage s, {
  ScrollController? scroll,
  int count = 30,
  ValueChanged<int>? onPressed,
}) => GlassContentScroll(
  child: ListView.builder(
    controller: scroll,
    itemCount: count,
    itemBuilder: (_, i) => GlassListRow(
      key: ValueKey('row $i'),
      title: Text('row $i'),
      onPressed: () => onPressed?.call(i),
    ),
  ),
);

GlassNavigationBar _bar(Stage s, String title, {Widget? search}) =>
    GlassNavigationBar(
      title: Text(title),
      largeTitle: s.on('small') ? null : Text('$title large'),
      subtitle: s.on('subtitle') ? const Text('A subtitle') : null,
      searchField: search,
      trailing: [
        if (s.on('extra')) _item('Extra'),
        if (s.on('swapped')) _words('Done', prominent: true) else _item('Add'),
        GlassBarItem(
          key: const ValueKey('More'),
          icon: _icon(3),
          semanticLabel: 'More',
          menuChildren: _menu(s),
        ),
      ],
    );

final Map<String, void Function(Stage)> _barActions = {
  'extra item': (s) => s.turn('extra'),
  'swapped item': (s) => s.turn('swapped'),
  '!small title': (s) => s.turn('small'),
  '!subtitle': (s) => s.turn('subtitle'),
};

void _showToast(Stage s) {
  final number = s.toasts++;
  s.toast = showGlassToast(
    context: s.toaster.currentContext!,
    toast: GlassToast(
      title: Text('Toast $number'),
      subtitle: number.isOdd ? const Text('with more to say') : null,
    ),
  );
}

void _scrollBy(Stage s, double by) {
  if (!s.scroll.hasClients) return;
  final position = s.scroll.position;
  if (!position.hasContentDimensions) return;
  unawaited(
    position.animateTo(
      (position.pixels + by).clamp(0, position.maxScrollExtent),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
    ),
  );
}

final Map<String, void Function(Stage)> _scrolls = {
  'scroll on': (s) => _scrollBy(s, 260),
  'scroll back': (s) => _scrollBy(s, -400),
};

List<Widget> _unitedIslands(Stage s) => [
  for (final (i, name) in ['a', 'b', 'c', 'd'].indexed)
    if (!s.on('no $name'))
      Padding(
        key: ValueKey(name),
        padding: const EdgeInsets.all(4),
        child: GlassIsland(
          id: name,
          union: switch (s['unions'] % 4) {
            1 when i < 2 => 'one',
            2 => 'one',
            3 => i < 2 ? 'one' : 'two',
            _ => null,
          },
          child: SizedBox(
            width: s.on('wide') && i == 1 ? 110 : 60,
            height: 48,
            child: Center(child: Text(name)),
          ),
        ),
      ),
];

/// The islands of [scene] on its [stage] that turned in the middle of a change
/// which iOS does not turn back, as measured, so that something is cut in that
/// frame:
///
///  * one that leaves while it still holds the appearance it came in with
///    leaves from its full size and presence, all of it there in one frame
///    (`GlassIslandMotion.holdsAt`);
///  * one with no neighbour to grow out of or to shrink into, and each under
///    Reduce Motion, materializes, and starts over as it turns, from all of it
///    or from nothing (`GlassIslandMotion.momentumAt`).
class TurnedIslands(final Stage stage, final Scene scene) {
  /// Follows the islands from those the stage shows now.
  this {
    _shown = _shownNow();
  }

  // How long an island may hold, 0.249 s, and how long the scenes' islands
  // materialize, in frames.
  static const _hold = 16;
  static const _materialize = 60;

  final Map<String, int> _came = {};
  final Map<String, (int, bool)> _turned = {};
  final Set<(int, String)> _held = {};
  final Set<(int, String)> _refaded = {};
  final Set<int> _startedOver = {};
  int _alone = -_materialize;
  Set<String> _shown = const {};

  Set<String> _shownNow() => {
    for (final name in const ['a', 'b', 'c', 'd'])
      if (scene.actions.containsKey('no $name') && !stage.on('no $name')) name,
  };

  /// The stage changed in the build of [frame].
  void turned(int frame) {
    final now = _shownNow();
    final left = _shown.difference(now);
    final came = now.difference(_shown);
    if (left.isEmpty && came.isEmpty) return;
    if (frame - _alone < _materialize) _startedOver.add(frame);
    // None that stands before and after the change.
    if (now.intersection(_shown).isEmpty) _alone = frame;
    for (final name in left) {
      if (frame - (_came[name] ?? -_hold) < _hold) _held.add((frame, name));
    }
    for (final name in came) {
      _came[name] = frame;
    }
    for (final name in left.union(came)) {
      final (last, reduced) = _turned[name] ?? (-_materialize, false);
      if (frame - last < _materialize && (reduced || stage.reduced)) {
        _refaded.add((frame, name));
      }
      _turned[name] = (frame, stage.reduced);
    }
    _shown = now;
  }

  /// Whether [jump] is such an island cut.
  bool explains(GlassJump jump) =>
      _startedOver.contains(jump.frame) ||
      jump.value == 'appears' && _of(_held, jump) ||
      const {'appears', 'vanishes', 'opacity'}.contains(jump.value) &&
          _of(_refaded, jump);

  static bool _of(Set<(int, String)> turned, GlassJump jump) => turned.any(
    (turned) =>
        turned.$1 == jump.frame &&
        (jump.widget.startsWith('"${turned.$2}"') ||
            jump.widget.contains("[<'${turned.$2}'>]") ||
            // Its glass as it leaves with nothing to keep it built.
            jump.widget.contains('GlassSurface < _Bodies')),
  );
}

final Map<String, void Function(Stage)> _unitedChanges = {
  for (final name in const ['no a', 'no b', 'no c', 'no d', 'unions', 'wide'])
    name: (s) => withGlassContainerAnimation(() => s.turn(name)),
  'one for another': (s) => withGlassContainerAnimation(() {
    s
      ..turn('no a')
      ..turn('no d');
  }),
  'unions and another': (s) => withGlassContainerAnimation(() {
    s
      ..turn('unions')
      ..turn('no a');
  }),
};

/// Every scene of the walk.
final List<Scene> continuityScenes = [
  ..._appScenes,
  ..._touchScenes,
  ..._handScenes,
  Scene(
    'tabs',
    (s) => GlassToaster(
      child: SizedBox.expand(
        key: s.toaster,
        child: GlassTabScaffold(
          controller: s.tabs,
          minimizeBehavior: s.on('minimizes')
              ? GlassTabBarMinimizeBehavior.never
              : GlassTabBarMinimizeBehavior.onScrollDown,
          search: s.on('no search')
              ? null
              : GlassTabBarSearch(controller: s.search),
          searchBuilder: s.on('no search')
              ? null
              : (_) => const Center(child: Text('results')),
          bottomAccessory: s.on('accessory')
              ? SizedBox(
                  key: const ValueKey('accessory'),
                  height: 48,
                  // It fits beside the minimized bar in one line.
                  child: Center(child: Text('Song ${s['song']}')),
                )
              : null,
          tabs: [
            for (var i = 0; i < 3 + s['tabs'] % 3; i++)
              GlassTab(
                id: 'Tab $i',
                icon: _icon(i),
                label: Text('Tab $i'),
                badge: s.on('badge') && i == 1 ? const Text('3') : null,
                builder: (_) => GlassPageScaffold(
                  navigationBar: _bar(s, 'Page $i'),
                  child: _rows(s, scroll: i == 0 ? s.scroll : null),
                ),
              ),
          ],
        ),
      ),
    ),
    {
      for (var i = 0; i < 3; i++)
        '!tab $i': (s) => s.tabs.selectedTab = 'Tab $i',
      'accessory': (s) => s.turn('accessory'),
      'song': (s) => s.turn('song'),
      'badge': (s) => s.turn('badge'),
      'another tab': (s) => withSpring(Spring.snappy, () => s.turn('tabs')),
      'minimizes': (s) => s.turn('minimizes'),
      '!search opens': (s) {
        if (!s.on('no search')) s.search.openView();
      },
      '!search closes': (s) => s.search.closeView(),
      '!search': (s) => s.turn('no search'),
      'toast': _showToast,
      'toast goes': (s) => s.toast?.dismiss(),
      ..._scrolls,
      ..._barActions,
      'push': (s) {
        final tab = s.tabs.selectedTab ?? 'Tab 0';
        final depth = s.tabs.pagesOf(tab).length;
        if (depth > 2) return;
        s.tabs.push(
          tab,
          GlassPage(
            title: 'Deep $depth',
            child: GlassPageScaffold(
              hidesTabBar: depth.isOdd,
              navigationBar: GlassNavigationBar(
                title: Text('Deep $depth'),
                trailing: [_words('Edit'), _item('Add')],
              ),
              toolbar: depth.isOdd
                  ? GlassToolbar(items: [_item('Reply'), _words('Send')])
                  : null,
              child: Center(child: Text('deep $depth')),
            ),
          ),
        );
      },
      'pop': (s) {
        final tab = s.tabs.selectedTab ?? 'Tab 0';
        if (s.tabs.pagesOf(tab).isNotEmpty) s.tabs.pop(tab);
      },
    },
  ),
  Scene(
    'bars',
    (s) => GlassPageScaffold(
      navigationBar: _bar(
        s,
        'Mail',
        search: s.on('search')
            ? GlassSearchField(controller: s.barSearch)
            : null,
      ),
      toolbar: s.on('no toolbar')
          ? null
          : GlassToolbar(
              items: [
                _item('Archive'),
                if (s.on('count')) _words('Count ${s['number']}'),
                const GlassBarSpacer(),
                if (s.on('tool')) _words('Mark all'),
                GlassBarSearchItem(
                  key: const ValueKey('search item'),
                  controller: s.search,
                ),
                if (!s.on('tool')) _item('Compose'),
              ],
            ),
      child: _rows(s, scroll: s.scroll),
    ),
    {
      ..._barActions,
      ..._scrolls,
      '!field': (s) => s.turn('search'),
      'field opens': (s) {
        if (s.on('search')) s.barSearch.openView();
      },
      'field closes': (s) => s.barSearch.closeView(),
      '!toolbar': (s) => s.turn('no toolbar'),
      'count': (s) => s.turn('count'),
      'number': (s) => s.turn('number'),
      'tool': (s) => s.turn('tool'),
      'search opens': (s) {
        if (!s.navigator.currentState!.canPop()) s.search.openView();
      },
      '!search closes': (s) => s.search.closeView(),
      'push': (s) => s.push(
        () => GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Letter'),
            trailing: [
              if (s.on('swapped')) _words('Edit'),
              _item('Add'),
              if (s.on('extra')) _item('Share'),
            ],
          ),
          toolbar: GlassToolbar(
            items: [
              _item('Reply'),
              const GlassBarSpacer(),
              _item('Compose'),
            ],
          ),
          child: const Center(child: Text('Dear reader')),
        ),
      ),
      'pop': (s) => s.pop(),
    },
  ),
  Scene(
    'a menu',
    (s) => GlassPageScaffold(
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 500),
        alignment: s.on('moved')
            ? const Alignment(0.6, 0.5)
            : const Alignment(-0.5, -0.4),
        child: GlassContainer(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GlassMenuAnchor(
                controller: s.menu,
                menuChildren: [
                  ..._menu(s),
                  GlassSubmenu(
                    title: 'More of it',
                    children: [
                      for (var i = 0; i < 3; i++)
                        GlassMenuItem(title: 'Deeper $i', onPressed: () {}),
                    ],
                  ),
                ],
                builder: (_, menu, _) => GlassButton(
                  onPressed: () => menu.isOpen ? menu.close() : menu.open(),
                  child: Text(s.on('label') ? 'Longer' : 'Menu'),
                ),
              ),
              const SizedBox(width: 8),
              GlassButton(onPressed: () {}, child: const Text('Beside')),
            ],
          ),
        ),
      ),
    ),
    {
      'open': (s) => s.menu.open(),
      'close': (s) => s.menu.close(),
      '!entries': (s) => s.turn('entries'),
      '!label': (s) => s.turn('label'),
      'anchor moves': (s) => s.turn('moved'),
      'toggle': (s) => s.menu.isOpen ? s.menu.close() : s.menu.open(),
    },
  ),
  Scene(
    'a sheet',
    (s) => GlassPageScaffold(
      navigationBar: _bar(s, 'Under'),
      child: Center(
        child: GlassZoomSource(
          source: s.source,
          child: GlassButton(onPressed: () {}, child: const Text('Anchor')),
        ),
      ),
    ),
    {
      for (final (name, detents, zooms) in [
        ('medium', _medium, false),
        ('fitted', const [GlassSheetDetent.fitted], false),
        ('zoomed', _medium, true),
      ])
        'open $name': (s) {
          if (s.sheet.isAttached) return;
          unawaited(
            showGlassSheet<void>(
              context: s.context,
              controller: s.sheet,
              detents: detents,
              source: zooms ? s.source : null,
              builder: (_) => ListenableBuilder(
                listenable: s,
                builder: (_, _) => _sheetBody(s, name == 'fitted'),
              ),
            ),
          );
        },
      'pop': (s) => s.pop(),
      'large': (s) => _detent(s, GlassSheetDetent.large),
      'medium': (s) => _detent(s, GlassSheetDetent.medium),
      '!taller': (s) {
        s.turn('taller');
        if (s.sheet.isAttached) s.sheet.invalidateDetents();
      },
      'over': (s) => unawaited(
        showGlassSheet<void>(
          context: s.context,
          detents: _medium,
          builder: (_) => const Center(child: Text('second sheet')),
        ),
      ),
      'alert': _alert,
      'detents': (s) {
        if (!s.sheet.isAttached || s.sheet.detents.length < 2) return;
        s.sheet.setDetents(
          s.sheet.detents.length == 2
              ? const [GlassSheetDetent.height(240), ..._medium]
              : _medium,
        );
      },
    },
  ),
  Scene(
    'a popover',
    (s) => GlassPageScaffold(
      toolbar: GlassToolbar(items: [_item('Tool'), _words('Words')]),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 500),
        alignment: const [
          Alignment.center,
          Alignment(-0.8, -0.6),
          Alignment(0.7, 0.6),
        ][s['moved'] % 3],
        child: GlassZoomSource(
          source: s.source,
          child: GlassButton(onPressed: () {}, child: const Text('Anchor')),
        ),
      ),
    ),
    {
      'open': (s) {
        if (s.covered) return;
        unawaited(
          showGlassPopover<void>(
            context: s.context,
            anchor: GlassAnchor.source(s.source),
            adaptation: GlassPopoverAdaptation.none,
            builder: (_) => ListenableBuilder(
              listenable: s,
              builder: (_, _) => SizedBox(
                width: s.on('wide') ? 300 : 200,
                height: s.on('tall') ? 260 : 140,
                child: const Center(child: Text('body')),
              ),
            ),
          ),
        );
      },
      'pop': (s) => s.pop(),
      'anchor moves': (s) => s.turn('moved'),
      'wider': (s) => s.turn('wide'),
      'taller': (s) => s.turn('tall'),
      'alert': _alert,
      'action sheet': (s) {
        // The same one over itself is no motion to follow.
        if (s.asks || s.covered) return;
        s.asks = true;
        unawaited(
          showGlassActionSheet(
            context: s.context,
            anchor: GlassAnchor.source(s.source),
            actions: const [
              GlassAlertAction(value: 'keep', child: Text('Keep')),
              GlassAlertAction(value: 'drop', child: Text('Drop')),
            ],
          ).whenComplete(() => s.asks = false),
        );
      },
      'full screen': (s) {
        if (s.navigator.currentState!.canPop()) return;
        s.covered = true;
        unawaited(
          showGlassFullScreen<void>(
            context: s.context,
            source: s.source,
            builder: (_) => const GlassPageScaffold(
              navigationBar: GlassNavigationBar(title: Text('Full')),
              child: Center(child: Text('full body')),
            ),
          ).whenComplete(() => s.covered = false),
        );
      },
    },
  ),
  Scene(
    'a zoom from a row',
    (s) => GlassPageScaffold(
      navigationBar: _bar(s, 'Photos'),
      child: ListView.builder(
        controller: s.scroll,
        itemCount: 30,
        itemBuilder: (_, i) => Padding(
          padding: const EdgeInsets.all(8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: GlassZoomSource(
              source: s.rows[i],
              child: SizedBox(
                width: s.on('wide') ? 240 : 160,
                height: 90,
                child: ColoredBox(
                  color: Color(0xFF204060 + i * 0x050301),
                  child: Text('photo $i'),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
    {
      ..._scrolls,
      ..._barActions,
      '!wider': (s) => s.turn('wide'),
      for (final row in const [1, 3])
        'zoom $row': (s) {
          if (s.navigator.currentState!.canPop()) return;
          s.push(
            source: s.rows[row],
            () => GlassPageScaffold(
              navigationBar: GlassNavigationBar(
                title: Text('Photo $row'),
                trailing: [_item('Share')],
              ),
              child: ColoredBox(
                color: const Color(0xFF604020),
                child: Center(child: Text('zoomed $row')),
              ),
            ),
          );
        },
      'pop': (s) => s.pop(),
    },
  ),
  Scene(
    'controls',
    (s) => GlassPageScaffold(
      child: ListView(
        controller: s.scroll,
        padding: const EdgeInsets.all(20),
        children: [
          GlassSegmentedControl<int>(
            segments: [
              for (var i = 0; i < 3 + s['segments'] % 3; i++)
                GlassSegment(
                  value: i,
                  label: Text(s.on('longer') && i == 1 ? 'Longer one' : 'S $i'),
                ),
            ],
            value: s['segment'] % 3,
            onChanged: (i) => s.change(() => s._values['segment'] = i),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: GlassSwitch(
              value: s.on('switch'),
              onChanged: (_) => s.turn('switch'),
            ),
          ),
          const SizedBox(height: 12),
          GlassSlider(
            value: (s['slider'] % 11) / 10,
            animated: true,
            onChanged: (v) =>
                s.change(() => s._values['slider'] = (v * 10).round()),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: GlassStepper(
              value: s['step'] % 10,
              max: 10,
              onChanged: (_) => s.turn('step'),
            ),
          ),
          const SizedBox(height: 12),
          GlassPageControl(
            count: 5 + (s.on('pages') ? 12 : 0),
            page: s['page'] % 5,
            onChanged: (i) => s.change(() => s._values['page'] = i),
          ),
          const SizedBox(height: 12),
          GlassProgressView(value: (s['progress'] % 5) / 4),
          const SizedBox(height: 12),
          GlassTextField(
            controller: s.field,
            focusNode: s.focus,
            labelText: s.on('label') ? 'Label' : null,
            placeholder: 'Placeholder',
            errorText: s.on('error') ? 'An error' : null,
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: GlassButton(
              loading: s.on('loading'),
              isSelected: s.on('selected'),
              onPressed: s.on('disabled') ? null : () => s.turn('pressed'),
              child: Text(s.on('longer') ? 'A longer button' : 'Button'),
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: GlassPopUpButton<int>(
              value: s['pop up'] % 3,
              onChanged: (i) => s.change(() => s._values['pop up'] = i),
              menuChildren: [
                for (var i = 0; i < 3; i++)
                  GlassPopUpItem<int>(value: i, title: 'Choice $i'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GlassDatePicker(
            key: ValueKey(s.renewed),
            value: DateTime(2026, 5, 4 + s['day'] % 20),
            onChanged: (_) {},
          ),
          const SizedBox(height: 600),
        ],
      ),
    ),
    {
      ..._scrolls,
      for (final name in const [
        'segment', 'switch', 'slider', 'page', 'progress', //
      ])
        name: (s) => s.turn(name),
      // Other content, which the app's own layout lays out at once.
      for (final name in const [
        'segments', 'longer', 'step', 'pages', 'label', 'error', //
        'loading', 'selected', 'disabled', 'pop up', 'day',
      ])
        '!$name': (s) => s.turn(name),
      'focus': (s) =>
          s.focus.hasFocus ? s.focus.unfocus() : s.focus.requestFocus(),
      'text': (s) => s.field.text = s.field.text.isEmpty ? 'words' : '',
    },
  ),
  Scene(
    'islands',
    (s) => GlassPageScaffold(
      child: Center(
        child: GlassContainer(
          spacing: 16,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, name) in ['a', 'b', 'c'].indexed)
                if (!s.on('no $name')) ...[
                  if (i > 0) const SizedBox(width: 8),
                  GlassIsland(
                    key: ValueKey(name),
                    id: name,
                    union: s.on('union') && i < 2 ? 'both' : null,
                    interactive: true,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: s.on('wide') && i == 1 ? 110 : 60,
                      height: 48,
                      child: Center(child: Text(name)),
                    ),
                  ),
                ],
            ],
          ),
        ),
      ),
    ),
    {
      for (final name in const ['no a', 'no b', 'no c', 'union', 'wide'])
        name: (s) => s.turn(name),
    },
  ),
  // The container grows around its islands, which stand at its lower edge.
  Scene(
    'a column of islands',
    (s) => GlassPageScaffold(
      child: OverflowBox(
        alignment: const Alignment(0.8, 0.8),
        minHeight: 0,
        maxHeight: 400,
        child: GlassContainer(
          spacing: 16,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: _unitedIslands(s),
          ),
        ),
      ),
    ),
    _unitedChanges,
  ),
  // The layout keeps an island built while it leaves.
  Scene(
    'a layout of islands',
    (s) => GlassPageScaffold(
      child: Center(
        child: GlassContainer(
          spacing: 16,
          child: MotionLayout(
            layoutBuilder: (_, children) =>
                Row(mainAxisSize: MainAxisSize.min, children: children),
            children: _unitedIslands(s),
          ),
        ),
      ),
    ),
    _unitedChanges,
  ),
  Scene(
    'a split view',
    (s) => GlassSplitView(
      controller: s.split,
      primary: GlassPageScaffold(
        navigationBar: _bar(s, 'Boxes'),
        child: _rows(s, scroll: s.scroll),
      ),
      secondary: GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: const Text('Letter'),
          trailing: [_words('Edit')],
        ),
        toolbar: GlassToolbar(items: [_item('Reply'), _words('Send')]),
        child: const Center(child: Text('Dear reader')),
      ),
    ),
    {
      ..._barActions,
      ..._scrolls,
      'secondary': (s) => s.split.show(GlassSplitViewColumn.secondary),
      'primary': (s) => s.split.show(GlassSplitViewColumn.primary),
      'hide primary': (s) => s.split.hide(GlassSplitViewColumn.primary),
      'wider': (s) => s.split.primaryWidth = 420,
      'narrower': (s) => s.split.primaryWidth = 300,
    },
  ),
  Scene(
    'a chat',
    (s) => GlassPageScaffold(
      navigationBar: _bar(s, 'Chat'),
      child: GlassKeyboardBar(
        bar: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GlassTextField(
            controller: s.field,
            focusNode: s.focus,
            placeholder: 'Message',
            maxLines: 4,
            minLines: 1,
          ),
        ),
        child: _rows(s, scroll: s.scroll),
      ),
    ),
    {
      ..._barActions,
      ..._scrolls,
      'focus': (s) =>
          s.focus.hasFocus ? s.focus.unfocus() : s.focus.requestFocus(),
      '!text': (s) => s.field.text = switch (s.field.text) {
        '' => 'words',
        'words' => 'words\nover\nlines',
        _ => '',
      },
      'alert': _alert,
    },
  ),
  Scene(
    'a form',
    (s) => GlassPageScaffold(
      navigationBar: const GlassNavigationBar(title: Text('Form')),
      child: ListView(
        controller: s.scroll,
        padding: const EdgeInsets.fromLTRB(20, 120, 20, 400),
        children: [
          GlassTextField(
            controller: s.field,
            focusNode: s.focus,
            placeholder: 'Name',
          ),
          const SizedBox(height: 12),
          GlassTextField(
            controller: s.notes,
            placeholder: 'Notes',
            minLines: 3,
            maxLines: 5,
          ),
          const SizedBox(height: 12),
          GlassPicker(
            columns: [
              GlassPickerColumn(
                titles: [for (var i = 0; i < 12; i++) 'Hour $i'],
                value: s['hour'] % 12,
                onChanged: (i) => s.change(() => s._values['hour'] = i),
              ),
              GlassPickerColumn(
                titles: [for (var i = 0; i < 6; i++) 'Minute $i'],
                value: s['minute'] % 6,
                onChanged: (i) => s.change(() => s._values['minute'] = i),
              ),
            ],
          ),
        ],
      ),
    ),
    {
      ..._scrolls,
      // "jumping to it": a picker turns to no value on its own
      // (`RawGlassWheel.animatesValue`).
      '!hour': (s) => s.turn('hour'),
      'focus': (s) =>
          s.focus.hasFocus ? s.focus.unfocus() : s.focus.requestFocus(),
      '!text': (s) =>
          s.field.text = s.field.text.isEmpty ? 'some words to choose' : '',
      '!notes': (s) => s.notes.text = s.notes.text.isEmpty
          ? 'one line\nanother line\nand a third'
          : '',
      'select': (s) => s.field.selection = TextSelection(
        baseOffset: 0,
        extentOffset: s.field.text.length ~/ 2,
      ),
    },
    deeds: const [Deed.hold, Deed.hold, Deed.swipe, Deed.swipe],
  ),
  Scene(
    'swipe rows',
    (s) => GlassPageScaffold(
      navigationBar: const GlassNavigationBar(title: Text('Mail')),
      child: GlassListEditing<int>(
        editing: s.on('editing'),
        child: ListView(
          key: ValueKey(s.renewed),
          padding: const EdgeInsets.only(top: 120),
          children: [
            GlassListSection(
              ids: [
                for (var i = 0; i < 9; i++)
                  if (!s.gone.contains(i)) i,
              ],
              children: [
                for (var i = 0; i < 9; i++)
                  if (!s.gone.contains(i))
                    GlassSwipeActions(
                      key: ValueKey(i),
                      leading: [
                        GlassSwipeAction(title: 'Pin', onPressed: () {}),
                      ],
                      trailing: [
                        GlassSwipeAction(
                          title: 'Delete',
                          destructive: true,
                          onPressed: () => _sprung(s, () => s.gone.add(i)),
                        ),
                        GlassSwipeAction(title: 'Flag', onPressed: () {}),
                      ],
                      child: GlassListRow(
                        title: Text('Message $i'),
                        subtitle: Text('from $i'),
                        onPressed: () {},
                      ),
                    ),
              ],
            ),
          ],
        ),
      ),
    ),
    {
      'delete': (s) => _sprung(s, () => s.gone.add(2 + s.gone.length % 7)),
      'undo': (s) => _sprung(s, s.gone.clear),
      'editing': (s) => s.turn('editing'),
    },
    deeds: const [Deed.swipe, Deed.swipe, Deed.swipe, Deed.swipe],
  ),
  Scene(
    'rows changed at once',
    (s) => GlassPageScaffold(
      navigationBar: const GlassNavigationBar(title: Text('Tasks')),
      child: GlassListEditing<int>(
        editing: s.on('editing'),
        selection: s.picked,
        child: ListView(
          key: ValueKey(s.renewed),
          controller: s.scroll,
          padding: const EdgeInsets.only(top: 120),
          children: [
            GlassListSection(
              header: const Text('Today'),
              footer: const Text('That is all'),
              ids: s.order,
              onReorderItem: (from, to) => s.change(
                () => s.order = [...s.order]
                  ..removeAt(from)
                  ..insert(to, s.order[from]),
              ),
              children: [
                for (final i in s.order)
                  GlassListRow(
                    key: ValueKey(i),
                    id: i,
                    title: Text('Task $i'),
                    subtitle: i.isEven ? Text('about $i') : null,
                    onPressed: () {},
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
    {
      'editing': (s) => s.turn('editing'),
      'pick': (s) => s.picked.value = s.picked.value.length > 3
          ? const {}
          : {
              ...s.picked.value,
              s.order[s.picked.value.length % s.order.length],
            },
      'delete picked': (s) => _sprung(s, () {
        s
          ..order = [
            for (final i in s.order)
              if (!s.picked.value.contains(i)) i,
          ]
          ..picked.clear();
        if (s.order.isEmpty) s.order = [0];
      }),
      'delete last': (s) => _sprung(s, () {
        if (s.order.length > 1) s.order = [...s.order]..removeLast();
      }),
      'undo': (s) => _sprung(
        s,
        () => s.order = [
          for (var i = 0; i < 9; i++)
            if (!s.order.contains(i)) i,
          ...s.order,
        ],
      ),
      'first to last': (s) => _sprung(
        s,
        () => s.order = [...s.order.skip(1), s.order.first],
      ),
      'sorted': (s) => _sprung(s, () => s.order = [...s.order]..sort()),
      // Rows go, come and change places in one change.
      'all at once': (s) => _sprung(s, () {
        final gone = s.order.take(2).toSet();
        s.order = [
          for (var i = 8; i >= 0; i--)
            if (!s.order.contains(i)) i,
          for (final i in s.order.reversed)
            if (!gone.contains(i)) i,
        ];
      }),
    },
    deeds: const [Deed.grab, Deed.grab],
  ),
  Scene(
    'a resized split view',
    (s) => continuityScenes
        .firstWhere((scene) => scene.name == 'a split view')
        .page(s),
    {
      ..._barActions,
      ..._scrolls,
      'secondary': (s) => s.split.show(GlassSplitViewColumn.secondary),
      'primary': (s) => s.split.show(GlassSplitViewColumn.primary),
      'hide primary': (s) => s.split.hide(GlassSplitViewColumn.primary),
    },
    deeds: const [Deed.resize, Deed.resize, Deed.resize, Deed.swipe],
    sizes: const [
      Size(1194, 834),
      Size(834, 1194),
      Size(678, 834),
      Size(507, 834),
      Size(375, 834),
    ],
  ),
  Scene(
    'a page list',
    (s) => Navigator(
      key: s.nested,
      pages: [
        GlassPage(
          key: const ValueKey('home'),
          child: ListenableBuilder(
            listenable: s,
            builder: (_, _) => GlassPageScaffold(
              navigationBar: _bar(s, 'Home'),
              toolbar: GlassToolbar(items: [_item('Home tool')]),
              child: _rows(s, scroll: s.scroll),
            ),
          ),
        ),
        for (final name in s.pages)
          GlassPage(
            key: ValueKey(name),
            child: GlassPageScaffold(
              navigationBar: GlassNavigationBar(
                title: Text(name),
                trailing: [_words('Do $name'), _item('Add')],
              ),
              toolbar: name == 'b'
                  ? null
                  : GlassToolbar(
                      items: [_item('Tool'), _words('Tool $name')],
                    ),
              child: Center(child: Text('page $name')),
            ),
          ),
      ],
      onDidRemovePage: (page) {
        if (page.key
            case ValueKey<String>(
              :final value,
            )
            when s.pages.contains(value)) {
          s.change(() => s.pages = [...s.pages]..remove(value));
        }
      },
    ),
    {
      ..._barActions,
      'pages a': (s) => s.change(() => s.pages = ['a']),
      'pages a b': (s) => s.change(() => s.pages = ['a', 'b']),
      'pages b': (s) => s.change(() => s.pages = ['b']),
      'pages b c': (s) => s.change(() => s.pages = ['b', 'c']),
      'no pages': (s) => s.change(() => s.pages = []),
      'pop': (s) {
        if (s.nested.currentState!.canPop()) s.nested.currentState!.pop();
      },
      'foreign': (s) => unawaited(
        s.nested.currentState!.push(
          PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => const GlassPageScaffold(
              navigationBar: GlassNavigationBar(title: Text('Foreign')),
              child: ColoredBox(
                color: Color(0xFFDDEEFF),
                child: Center(child: Text('foreign page')),
              ),
            ),
            transitionsBuilder: (_, animation, _, child) =>
                FadeTransition(opacity: animation, child: child),
          ),
        ),
      ),
    },
    deeds: const [Deed.swipe],
  ),
];

const _medium = [GlassSheetDetent.medium, GlassSheetDetent.large];

void _detent(Stage s, GlassSheetDetent detent) {
  if (s.sheet.isAttached && s.sheet.detents.contains(detent)) {
    s.sheet.animateTo(detent);
  }
}

/// A change of a list's rows, which animate in a [withSpring].
void _sprung(Stage s, VoidCallback change) =>
    withSpring(Spring.smooth, () => s.change(change));

void _alert(Stage s) => unawaited(
  showGlassAlert(
    context: s.context,
    title: const Text('Alert'),
    message: const Text('A message that says a little more.'),
    actions: const [
      GlassAlertAction(value: true, child: Text('Yes')),
      GlassAlertAction(value: false, child: Text('No')),
    ],
  ),
);

Widget _sheetBody(Stage s, bool fitted) => fitted
    ? SizedBox(
        height: s.on('taller') ? 320 : 180,
        child: const Center(child: Text('fitted body')),
      )
    : GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: const Text('Sheet'),
          trailing: [_words('Save', prominent: true)],
        ),
        child: GlassKeyboardBar(
          bar: SizedBox(
            height: s.on('taller') ? 90 : 50,
            child: GlassTextField(
              controller: s.field,
              placeholder: 'Footer',
            ),
          ),
          child: _rows(s, count: 20),
        ),
      );
