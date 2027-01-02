// Holds the whole library to motion: whatever happens to a screen, at any
// moment of any animation, nothing it draws jumps (`GlassContinuityProbe`).
//
// A failure names its scene, its seed, the frame and what was done before it.
// The suite walks the seeds that found a jump since fixed. To walk others, when
// hunting: --dart-define=CONTINUITY_SEEDS=40, from another seed with FROM, or
// those of CONTINUITY_LIST=9003,9018, in one scene with
// CONTINUITY_SCENE. Not every jump such a
// walk names is one to fix: a jump small beside what moves, or two changes in
// the frames of one another, takes a look at what was drawn:
// CONTINUITY_TRACE=240-250 prints that of those frames, and all that was done.
// The environment takes the same names, FROM as CONTINUITY_FROM, where nothing
// is compiled again. The tests of this folder share the walks among them: run
// them all.
//
// From seed 1000000 on, each step of a walk draws its own numbers, so that a
// failure can be cut down: with CONTINUITY_CUT set, a walk that found a jump
// is walked again and again with fewer steps, and prints those the jump needs.
// Set to a part of what a jump prints, it cuts down to that jump, or else to
// the first. CONTINUITY_ONLY=19,20 walks those steps alone.

import 'dart:io';
import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart' show MotionClock;
import 'package:apple_liquid_glass/raw.dart' show RawGlassReorderHandle;
import 'package:apple_liquid_glass/src/surfaces/press_dim.dart';
import 'package:apple_liquid_glass/widgets.dart'
    show
        GlassColumnDivider,
        GlassListRow,
        GlassMenuRow,
        GlassPopoverBackground,
        GlassSheetBackground,
        GlassSplitViewColumn,
        GlassZoomSource;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../conformance/harness.dart' show globalRect;
import '../support/continuity_scenes.dart';
import '../support/device_time.dart';
import '../support/duo_column.dart';
import '../support/screen_at_rest.dart';
import '../support/walk_from.dart';

String _set(String name, String defined) =>
    Platform.environment[name] ?? defined;

final int _seeds = int.parse(
  _set(
    'CONTINUITY_SEEDS',
    const String.fromEnvironment('CONTINUITY_SEEDS', defaultValue: '0'),
  ),
);
final int _from = int.parse(_set('CONTINUITY_FROM', '$walkFrom'));
final String _list = _set(
  'CONTINUITY_LIST',
  const String.fromEnvironment('CONTINUITY_LIST'),
);
final String _only = _set(
  'CONTINUITY_SCENE',
  const String.fromEnvironment('CONTINUITY_SCENE'),
);
final int _steps = int.parse(
  _set(
    'CONTINUITY_STEPS',
    const String.fromEnvironment('CONTINUITY_STEPS', defaultValue: '40'),
  ),
);
final String _out = _set(
  'CONTINUITY_OUT',
  const String.fromEnvironment('CONTINUITY_OUT'),
);
final String _cut = _set(
  'CONTINUITY_CUT',
  const String.fromEnvironment('CONTINUITY_CUT'),
);
final String _alone = _set(
  'CONTINUITY_ONLY',
  const String.fromEnvironment('CONTINUITY_ONLY'),
);
final _trace = [
  for (final frame in _set(
    'CONTINUITY_TRACE',
    const String.fromEnvironment('CONTINUITY_TRACE'),
  ).split('-'))
    ?int.tryParse(frame),
];

/// The seeds of each scene that jumped before the jumps they found were fixed,
/// and one of the scene that never did.
const _walked = {
  'letters dragged to tabs': [1, 51, 403, 82001],
  'letters dragged between lists': [1, 4, 120020],
  'letters chosen by mouse and keys': [2, 3, 91125],
  'submenus under a mouse': [1, 2],
  'an editor and its inspector': [1, 95013, 2612284001],
  'reactions in shapes of their own': [1],
  'a map under a sheet': [1, 300, 302, 2612281001],
  'a letter written in a bar': [1],
  'a photo caught by a finger': [
    1,
    82007,
    82050,
    82057,
    98001,
    120005,
    120010,
    150003,
    160047,
    210055,
  ],
  'tabs': [6, 2612291002],
  'bars': [9, 5024],
  'a menu': [3, 8],
  'a sheet': [13, 2612291002],
  'a popover': [0, 5000006, 2612292002],
  'a zoom from a row': [7],
  'controls': [0],
  'islands': [8, 13, 71009, 71013],
  'a column of islands': [0, 3, 8, 11],
  'a layout of islands': [6, 8, 10, 11, 16, 107, 113, 123, 71001, 71008, 71047],
  'a split view': [13],
  'a chat': [10, 95014, 110005],
  'a form': [0, 99002, 130018],
  'swipe rows': [1, 92126],
  'rows changed at once': [0, 92129, 130006],
  'a resized split view': [6, 120037, 1000023],
  'a page list': [1, 3, 7, 12, 1000121, 1000410],
  'cards and their menus': [1000013],
  'bars and their menus': [1000021, 1000044, 2612291002],
  'a form in a sheet': [1000002],
  'a form in a resized window': [1000057],
  'zooms out of zooms': [1000043, 5000008],
  'tabs with a player': [1000027],
  'tabs in a resized window': [1000000, 1000040],
  'a list put in order by hand': [1000001],
  'words chosen by hand': [1000001],
  'columns made wider by hand': [1000006],
  'bars in a column': [1000001, 2612294000, 2612294001],
  'tabs in a column': [1000507],
  'tabs in every window': [1000000],
  'list tabs in every window': [1000000],
};

/// The scenes of what ends its way as it set out where Reduce Motion is
/// switched in the middle of it (`SetOutTraits`), with nothing cut.
const _endAsTheyBegan = {
  'a menu',
  'submenus under a mouse',
  'a sheet',
  'a popover',
  'a map under a sheet',
};

// The first seed whose steps draw numbers of their own.
const _stepped = 1000000;

class _Walk(
  final WidgetTester tester,
  final Scene scene,
  final int seed, {

  /// The steps it takes, or null for all of them.
  final Set<int>? only,

  /// The frame after which it takes no more of them, nor comes to rest.
  final int? until,
}) {
  late math.Random random = math.Random(seed);
  final stage = Stage();
  final keyboard = GlassTestKeyboard();
  final List<(int, String)> log = [];
  final List<String> found = [];
  final List<int> steps = [];
  late final probe = GlassContinuityProbe(tester)
    // What a popover holds stands there at once under Reduce Motion
    // (`RawGlassPopover`).
    ..cuts = (jump) =>
        jump.frame < reducedUntil && jump.widget.startsWith('"body"') ||
        islands.explains(jump) ||
        jump.frame < switchedUntil && !_endAsTheyBegan.contains(scene.name) ||
        // A popover that its side squeezes stands back from its source as more
        // of it is missing: "A step of the source moves its edges by twice
        // the step at most" (`popover_motion.dart`).
        jump.frame < anchored &&
            jump.size < 15 &&
            jump.widget.contains('_PopoverLayout') ||
        // As its anchor moves, a popover "stands on another side, from one
        // frame to the next" (`RawGlassPopover`), as captured on iOS.
        _changedSides.contains(jump.frame) &&
            const {'top', 'bottom', 'left', 'right'}.contains(jump.value) &&
            jump.widget.contains(
              RegExp('_PopoverLayout|GlassAlertActionButton'),
            ) ||
        // A picker in a hand or on its way takes the app's value as it stops,
        // "jumping to it".
        jump.frame < wheeled &&
            jump.widget.contains('_FixedExtentScrollable') ||
        // The glass of a bar button that another takes the place of while it
        // materializes out: the same law.
        jump.frame < rebarred &&
            jump.value == 'vanishes' &&
            jump.widget.contains(
              RegExp('_Bodies < _IslandHost.*_BarIslands'),
            ) ||
        // The accessory of a bar that does not minimize comes and goes at once
        // (`GlassTabBar.bottomAccessory`).
        stage.on('minimizes') &&
            const {'appears', 'vanishes'}.contains(jump.value) &&
            jump.widget.contains('_Accessory') ||
        // A photo that its page has zoomed back into lies in the page below
        // again, whose edge cuts it where that recedes under the next page.
        pushed &&
            scene.name == 'a photo caught by a finger' &&
            jump.value == 'reveal' &&
            jump.widget.contains('GlassZoomSource') ||
        // The handles of a selection go with it at once, and come so under
        // Reduce Motion.
        (jump.value == 'vanishes' ||
                jump.value == 'appears' && jump.frame < reducedUntil) &&
            jump.widget.contains('_RenderHandlesWithText') ||
        // The clear button of a field goes with the focus at once, and gives
        // its room to the text.
        jump.frame < ringed &&
            scene.types &&
            const {'left', 'right'}.contains(jump.value) &&
            jump.widget.contains('_Editable <') ||
        // One whose line the list draws no more, as behind the keyboard, has
        // nothing to stand by.
        jump.value == 'opacity' &&
            (jump.from == 0 || jump.to == 0) &&
            jump.widget.contains('_RenderHandlesWithText') ||
        // They stand by whatever is selected.
        jump.frame < _chosen &&
            jump.widget.contains('_RenderHandlesWithText') ||
        // "The accessories hide and show at once" (`GlassListEditing`).
        jump.frame < _edited &&
            const {'appears', 'vanishes'}.contains(jump.value) &&
            jump.widget.contains('GlassListRowMark') ||
        // They take their room from the words of the row, which break into
        // other lines.
        jump.frame < _roomTurns &&
            const {'left', 'right'}.contains(jump.value) &&
            jump.widget.contains(RegExp('^"[^"]+" .*_LabelHeight')) ||
        // Items that find no more room in a bar go into its menu at once, as
        // they do in a new window, and so they come back out of it.
        _overflowed.contains(jump.frame) &&
            jump.widget.contains(
              RegExp('_Bar|_ItemSource|_MoreGlyph|_Bodies'),
            ) ||
        // A title is "truncated down to 75 points and then gone".
        _divides &&
            jump.frame < _dividedUntil &&
            jump.widget.contains('_CrampedTitleDrops') ||
        // The pill of the sidebar's row is gray while the list beside it shows,
        // and the accent once it does not.
        _divides &&
            jump.frame < _listShown &&
            jump.widget.contains('GlassTabSidebarRow') ||
        // "It ends at once with its place: where a page covers the portal"
        // (`PresentationPortal`): the menu of a page another comes in over.
        jump.frame < _pagesMoving &&
            (jump.value == 'vanishes' && jump.widget.contains(_inMenu) ||
                jump.value == 'appears' &&
                    jump.widget.contains('_CapsuleLook')) ||
        // "The open menu of a bar's capsule is gone at once"
        // (`MenuMotion.leaveWithPage`), its button back.
        jump.frame < _barMenuDropped &&
            jump.value == 'vanishes' &&
            jump.widget.contains(_inMenu) ||
        jump.frame < _menuDropped &&
            jump.value == 'appears' &&
            jump.widget.contains(
              RegExp('_ItemSource|_CutTitleMenu|GlassSourceContent'),
            ) ||
        // Beside a column of bars the row of the title "goes away with the
        // content, 58 points of it, fading on its way", and comes back so
        // (`GlassNavigationBar`): in one frame, where the scroll takes that.
        scene.poses.isNotEmpty &&
            (jump.frame < _scrolledUntil && jump.value == 'opacity' ||
                const {'appears', 'vanishes'}.contains(jump.value) &&
                    jump.size * 58 <= (_scrolledBy[jump.frame] ?? 0)) &&
            jump.widget.contains(
              RegExp('_BarItems|_BarIslands|GlassBarTitleNode'),
            ) ||
        // "The speed a push or pop without a finger starts at"
        // (`NavigationTuning.pushVelocity`) moves a menu over a bar along.
        jump.frame < _menuDropped &&
            const {'left', 'right'}.contains(jump.value) &&
            jump.size < 12 &&
            jump.widget.contains('GlassMenuRow') ||
        // It takes the page's title along as well, which the buttons beside it
        // may still move to its place in the bar.
        jump.frame < rebarred &&
            jump.frame < poppedUntil &&
            const {'left', 'right'}.contains(jump.value) &&
            jump.size < 25 &&
            jump.widget.contains('_CutTitleMenu') ||
        // A sheet that slid in under Reduce Motion left its button in place,
        // and zooms back into it once the setting is off.
        jump.frame < _zoomsBack &&
            jump.value == 'opacity' &&
            jump.from == 1 &&
            jump.widget.contains('GlassSourceContent') ||
        // A sheet out of its source "stands where it rests from its first
        // frame" under Reduce Motion (`SheetMotion`).
        jump.frame < _sheetStands && jump.value == 'appears' ||
        // A page on its way back heads to the size its source takes
        // (`SourceRide`), where the words of its look break into other lines.
        jump.frame < _resized &&
            const {'left', 'top', 'right', 'bottom'}.contains(jump.value) &&
            jump.widget.startsWith('"') &&
            jump.widget.contains('_LookPicture') ||
        // A page that goes with the one below it fades as the look of that
        // one's source comes in over both, and then its own source is there
        // again, under that look.
        jump.value == 'opacity' &&
            jump.to == 1 &&
            jump.widget.contains('GlassSourceScope < GlassZoomSource') &&
            _lookOver(1 - jump.from) ||
        // "The close kicks the menu shape away from the button"
        // (`MenuTuning.closeKickImpulse`), one on its way in as well.
        jump.frame < _letGo &&
            const {'top', 'bottom'}.contains(jump.value) &&
            jump.size < 8 &&
            jump.widget.contains('GlassMenuRow') ||
        // A list of pages that changes while they are on their way.
        jump.frame < mixedUntil &&
            const {'appears', 'vanishes', 'opacity'}.contains(jump.value) ||
        // Nor does it say what a page of another kind under them goes by: as
        // the one that was going ends, it stands by the next at once.
        jump.frame < mixedUntil &&
            const {'left', 'right'}.contains(jump.value) &&
            jump.widget.startsWith(RegExp('"(F|f)oreign')) ||
        // Cut to its room it is another text, in the middle under its title.
        jump.widget.startsWith(
              RegExp('"(A subtitle${_divides ? '|[^"]* large' : ''})"'),
            ) &&
            const {'left', 'right'}.contains(jump.value) ||
        // So is a large title or a row of a sidebar, a letter longer or shorter
        // where it ends, as a hand moves the edge of its column.
        jump.value == (stage.rtl ? 'left' : 'right') &&
            jump.size < 80 &&
            jump.widget.contains(
              RegExp('^"[^"]+" .*(_ScrollAway|GlassTabSidebarRow)'),
            ) ||
        // The selected row of a sidebar is quiet while a list stands beside it
        // (`GlassTabSidebar.quietSelection`), and takes its color with it.
        scene.name == 'list tabs in every window' &&
            jump.value == 'opacity' &&
            jump.widget.contains(
              RegExp('^fill .RenderDecoratedBox .*GlassTabSidebarRow'),
            ) ||
        // "Under a finger a row that is not selected dims what it holds to 0.4"
        // (`GlassTabSidebarRow`), at once, as a held one on iOS has it back.
        jump.value == 'opacity' &&
            _dims(jump) &&
            jump.widget.contains('GlassTabSidebarRow') ||
        // "One materializing out materializes in from its own start"
        // (`GlassIslandMotion.comeBack`).
        const {'vanishes', 'opacity'}.contains(jump.value) &&
            _back.entries.any(
              (back) =>
                  jump.frame < back.value &&
                  (jump.widget.contains("[<'${back.key}'>]") ||
                      jump.widget.contains('_Bodies < _IslandHost')),
            ) ||
        // "Turned to leave now, it leaves from its full size and presence"
        // (`GlassIslandMotion.holdsAt`, `GlassIslandMotion.momentumAt`).
        jump.frame < turned &&
            const {'appears', 'opacity', 'blur'}.contains(jump.value) &&
            jump.widget.contains(RegExp('_IslandHost|GlassIsland')) ||
        // "An inserted row comes down from one row up", "a deleted row stays
        // while the rows below slide over it" (`ListRowPlanner`): with none
        // over them they stand there at once.
        jump.frame < listed &&
            const {'appears', 'vanishes'}.contains(jump.value) &&
            jump.widget.contains(
              RegExp('GlassListRow|_SliverRow|_RowStack'),
            ) ||
        // What a shorter list draws up past the edge of the screen comes in by
        // all of its way in one long frame.
        jump.frame == long &&
            jump.frame < listed &&
            jump.value == 'appears' &&
            jump.widget.contains('_LiftedScroll') ||
        // "Past either edge, overscroll decays" (`ScrollDeceleration`), fastest
        // in the frame after the finger lifts: one that lands in it stops it.
        jump.frame < _caught &&
            const {'top', 'bottom'}.contains(jump.value) &&
            jump.size < 20 &&
            jump.widget.contains(
              RegExp('GlassListRow|_SliverRow|_RowStack'),
            ) ||
        // The buttons of a map fade by the place of the sheet they ride on, and
        // stop as a finger catches it.
        jump.value == 'opacity' && _fadesWithSheet(jump) ||
        // A focus ring shows with a key and goes with a finger or a mouse, goes
        // from one item of a bar to the next at once, as it does where a menu
        // that opens or closes or a button that is disabled moves the focus,
        // and the row that a key chooses is scrolled to at once.
        jump.frame < ringed &&
            (const {'appears', 'vanishes'}.contains(jump.value) ||
                jump.widget.startsWith('fill (_RenderBarItems')) &&
            jump.widget.contains(
              RegExp('^fill .(RenderGlassHighlight|_RenderBarItems)'),
            ) ||
        jump.frame < keyed &&
            jump.widget.contains(
              RegExp('^fill .RenderGlassHighlight|_SliverRow|GlassListRow'),
            ) ||
        // A calendar marks the day that is picked at once.
        const {'appears', 'vanishes'}.contains(jump.value) &&
            jump.widget.startsWith('fill (_RenderDayCell') ||
        // What a hand carries is lifted by a scale that Reduce Motion leaves
        // out: a switch of the setting takes it or gives it back.
        jump.frame == switched && jump.widget.contains('< _Mover <') ||
        jump.frame == _refaded &&
            const {'appears', 'vanishes', 'opacity'}.contains(jump.value) &&
            jump.widget.contains(RegExp('_BarIslands|_BarItem')) ||
        // A page pulled out of its source while the last one still lands there
        // comes beside it.
        jump.frame < overtaken &&
            const {'appears', 'vanishes', 'opacity'}.contains(jump.value) &&
            jump.widget.contains(RegExp('_ZoomBox|_CapsuleLook')) ||
        // A button is drawn over its page until its menu is gone: one that the
        // list took under a bar meanwhile, or that its sheet took along, shows
        // no more.
        jump.frame < _menuOut &&
            jump.value == 'vanishes' &&
            jump.widget.contains('GlassSourceContent') ||
        // A card low on the screen leaves for its menu in strides its fill is
        // not known by: the words on it say whether it goes on.
        scene.name == 'cards and their menus' &&
            jump.value == 'vanishes' &&
            jump.widget.startsWith('fill (_RenderColoredBox') &&
            jump.widget.contains('GlassZoomSource < _Unclaimed') ||
        // A submenu low in its menu opens in strides too, up to where its card
        // has room: the chevron of its row goes along with the title.
        scene.name == 'cards and their menus' &&
            jump.value == 'vanishes' &&
            jump.widget.contains('< CustomPaint < GlassMenuRow <') ||
        // "At once where no change does" (`GlassInlineTitle.shown`): a title
        // that a hand on the edge of its column leaves no room.
        const {
              'a resized split view',
              'list tabs in every window',
            }.contains(scene.name) &&
            const {'appears', 'vanishes'}.contains(jump.value) &&
            jump.widget.contains('_CrampedTitleDrops') ||
        // What a button shows fades into its menu in less than 100 ms, and so
        // do the rows of a menu that closes (`MenuTuning.contentCloseFadeEnd`)
        // and the look of a page that comes out of a capsule. A page lands on
        // its source in one, too.
        jump.frame >= long - 1 &&
            jump.frame <= long &&
            const {'appears', 'vanishes', 'opacity'}.contains(jump.value) &&
            jump.widget.contains(
              RegExp(
                'GlassSourceContent|_ItemSource|_CapsuleLook|_ZoomBox|'
                'GlassSourceScope < GlassZoomSource|'
                'GlassMenuRow < _MenuElement',
              ),
            ) ||
        // What a tab's badge says stands there with it.
        jump.widget.startsWith('"3" (RenderParagraph < RichText < _TabItem') ||
        // "A toolbar that a pop brings back shows its items at once"
        // (`BarTransition.toolbarPop`).
        // A page put in place of another by its list changes the bars at once,
        // "added or put in place of another" (`GlassBarHost.presented`), and so
        // does a column that Reduce Motion gives another width.
        jump.frame < poppedUntil &&
            (const {'appears', 'opacity'}.contains(jump.value) ||
                jump.value == 'vanishes' && scene.name != 'bars') &&
            (jump.widget.contains('_BarIslands') ||
                jump.widget.contains(RegExp('_BarItem|_ItemSource')) ||
                jump.widget.contains('GlassSearchField'));
  late final TurnedIslands islands;
  int reducedUntil = 0;
  int poppedUntil = 0;
  int mixedUntil = 0;
  int switchedUntil = 0;
  int _pagesMoving = 0;
  int _menuDropped = 0;
  int _barMenuDropped = 0;
  bool _barMenu = false;
  int _letGo = 0;
  int _caught = 0;
  int _resized = 0;
  int _zoomsBack = 0;
  int _sheets = 0;
  int _sheetStands = 0;
  final Map<Route<void>, bool> _slidIn = {};
  final Map<int, double> _mapShown = {};
  int _menuOut = 0;
  int _torn = -2;
  Route<void>? _page;
  bool pushed = false;
  bool _drawn = false;
  Object? top;
  List<String> _list = const [];

  // Until when an island that came back may start over.
  final Map<String, int> _back = {};
  Set<String> _shown = const {};
  int turned = 0;
  String _listRows = '';
  int listed = 0;
  int keyed = 0;
  int ringed = 0;
  bool movedUnseen = false;
  int _nested = 1;
  int rebarred = 0;
  int barred = -99;
  int anchored = 0;
  int movedAt = -9;
  int sheetAskedAt = -9;
  int wheeled = 0;
  int turnedAt = -9;
  int uncut = -1;
  int _edited = -1;
  int _roomTurns = -1;
  int _chosen = -1;
  int _listShown = -1;
  Object? _shows;
  Object? _beside;
  bool _editing = false;
  double _scrolled = 0;
  int _scrolledUntil = 0;
  final Map<int, double> _scrolledBy = {};
  bool _glided = false;
  int _dividedUntil = -1;
  int _inBars = 0;
  final Set<int> _overflowed = {};
  final Set<int> _changedSides = {};
  List<GlassPopoverArrowDirection> _popoverSides = const [];
  int _refaded = -1;
  int _itemsChanged = -100;
  String _items = '';
  int switched = -1;
  int long = -1;
  late String _open = stage.mail.open;
  FocusNode? _focused;
  String _stacked = '';
  int _deep = 0;
  (String?, bool)? front;
  int _previews = 0;
  int overtaken = -1;
  int _liftedUntil = -1;
  double _lifted = 0;
  late bool _pinned = stage.on('pinned');
  List<TextSelection> _selected = const [];
  late final Duration Function() now = pinDeviceTime(tester);
  Size size = GlassTestWindows.iPhone.size;
  double raised = 0;
  double text = 1;
  bool dark = false;
  bool cut = false;
  TestGesture? mouse;
  Offset at = Offset.zero;

  Future<void> start() async {
    islands = TurnedIslands(stage, scene);
    now();
    if (scene.poses case [final pose, ...]) {
      _hold(pose);
    } else if (scene.window case final window?) {
      size = window;
      _applyWindow();
    } else {
      GlassTestWindows.iPhone.apply(tester);
    }
    final router = GestureBinding.instance.pointerRouter;
    void heard(PointerEvent event) {
      if (event is PointerUpEvent) _letGo = probe.frame + 5;
      if (event is PointerDownEvent && probe.frame < _letGo) {
        _caught = probe.frame + 3;
      }
    }

    router.addGlobalRoute(heard);
    addTearDown(() => router.removeGlobalRoute(heard));
    addTearDown(stage.dispose);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(
      NotificationListener<ScrollUpdateNotification>(
        onNotification: (update) {
          final by = (update.scrollDelta ?? 0).abs();
          if (by > 5) _scrolledUntil = probe.frame + 3;
          final next = probe.frame + 1;
          _scrolledBy[next] = (_scrolledBy[next] ?? 0) + by;
          return false;
        },
        child: continuityApp(stage, scene, keyboard: keyboard),
      ),
    );
    await tester.settleMotion();
    probe.sample();
  }

  // [driven] is how far a finger went before it.
  Future<void> frame([
    Duration step = glassPumpStep,
    double driven = 0,
  ]) async {
    await tester.pump(step);
    final shown = {
      for (final id in const ['a', 'b', 'c', 'd'])
        if (!stage.on('no $id')) id,
    };
    for (final id in shown.difference(_shown)) {
      _back[id] = probe.frame + 4;
    }
    // While a match holds what comes, or it still materializes.
    if (_shown
        .difference(shown)
        .any(
          (id) => probe.frame < (_back[id] ?? 0) + 40,
        )) {
      turned = probe.frame + 4;
    }
    _shown = shown;
    if (FocusManager.instance.primaryFocus case final focused
        when focused != _focused) {
      _focused = focused;
      ringed = math.max(ringed, probe.frame + 3);
    }
    // Another folder shows its letters in place of those of the last.
    if (stage.mail.open != _open) {
      _open = stage.mail.open;
      cut = true;
    }
    // The items of a bar materialize under Reduce Motion, and start over as
    // they turn in the middle of it (`GlassIslandMotion.momentumAt`).
    if ('${stage['swapped']} ${stage['extra']}' case final items
        when items != _items) {
      if (stage.reduced && probe.frame - _itemsChanged < 60) {
        _refaded = probe.frame + 1;
      }
      _items = items;
      _itemsChanged = probe.frame;
    }
    // A row whose detail finds no more room beside its title has it below, as
    // text breaks into lines.
    if (_detailsBelow() case final stacked when stacked != _stacked) {
      _stacked = stacked;
      cut = true;
    }
    // The last page beside a list goes at once, by a tap on its tab as by the
    // app.
    final deep = stage.tabs.pagesOf(stage.tabs.selectedTab ?? 'Tab 0').length;
    if (deep == 0 &&
        _deep > 0 &&
        scene.name == 'list tabs in every window' &&
        find.text('Nothing').evaluate().isNotEmpty) {
      cut = true;
    }
    _deep = deep;
    if ('${stage.mail.letters} ${stage.gone} ${stage.order}' case final rows
        when rows != _listRows) {
      _listRows = rows;
      listed = probe.frame + 30;
    }
    // A tab or the search's page stands in place of another at once, and shows
    // as it was left for up to two frames more.
    final front = (stage.tabs.selectedTab, stage.search.isOpen);
    if (front != this.front && (scene.name.contains('tabs') || _divides)) {
      uncut = probe.frame + 4;
    }
    // The rows of an open menu take the room of the mark one of them gets at
    // once.
    if (stage.on('pinned') != _pinned) {
      _pinned = !_pinned;
      uncut = probe.frame + 4;
    }
    final selected = [for (final text in stage.texts) text.selection];
    if (!listEquals(selected, _selected)) {
      _selected = selected;
      _chosen = probe.frame + 3;
    }
    // A preview tapped open takes its menu and the dim around it away at once,
    // and the page leaves with a kick (`ZoomPageMotion.commits`).
    if (stage.previews != _previews) {
      _previews = stage.previews;
      uncut = probe.frame + 3;
    }
    if (scene.name.startsWith('a form in a') &&
        find.byType(GlassMenuRow, skipOffstage: false).evaluate().isNotEmpty) {
      _menuOut = probe.frame + 4;
    }
    // However the toolbar's search ends, the navigation bar is back in place at
    // once (`SearchMotionInternal.toolbarBarSpring`).
    if (scene.name == 'bars' && (this.front?.$2 ?? false) && !front.$2) {
      uncut = probe.frame + 4;
    }
    this.front = front;
    // A finger that draws a page back starts the pop before the page is gone.
    final navigator = stage.navigator.currentState;
    final pushed = navigator?.canPop() ?? false;
    final drawn = navigator?.userGestureInProgress ?? false;
    Route<void>? page;
    navigator?.popUntil((route) {
      page = route;
      return true;
    });
    final rows = find.byType(GlassMenuRow).evaluate();
    if (page != _page && rows.isNotEmpty) _menuDropped = probe.frame + 4;
    if (page != _page && _barMenu) _barMenuDropped = probe.frame + 4;
    _barMenu = rows.any(_isOfBarItem);
    if (_page case final gone? when !gone.isActive && !stage.reduced) {
      if (_slidIn[gone] ?? false) _zoomsBack = probe.frame + 4;
    }
    if (page case final page?) _slidIn[page] ??= stage.reduced;
    final sheets = find.byType(GlassSheetBackground).evaluate().length;
    if (sheets > _sheets && stage.reduced) _sheetStands = probe.frame + 2;
    _sheets = sheets;
    _page = page;
    Object? top = stage.pages;
    stage.nested.currentState?.popUntil((route) {
      top = (route, stage.pages);
      return true;
    });
    if (stage.tabs.selectedTab case final tab? when scene.name == 'tabs') {
      top = (top, tab, stage.tabs.pagesOf(tab).length);
    }
    if (this.pushed != pushed || drawn != _drawn || top != this.top) {
      poppedUntil = probe.frame + 4;
    }
    // Of a list that changes by more than its last page the navigator moves
    // that one alone (`DefaultTransitionDelegate`): the others stand or are
    // gone.
    final list = stage.pages;
    final (shorter, longer) = list.length < _list.length
        ? (list, _list)
        : (_list, list);
    if (!listEquals(list, _list) &&
        (longer.length != shorter.length + 1 ||
            !listEquals(longer.sublist(0, shorter.length), shorter))) {
      uncut = probe.frame + 3;
    }
    // One that changes again while its last page, or one the app pushed over
    // it, is on its way puts other pages under that one, or takes those there:
    // they come and go in one frame, some as it ends.
    final changed = !listEquals(list, _list);
    if (changed && probe.frame < _pagesMoving) {
      uncut = probe.frame + 3;
      mixedUntil = probe.frame + 60;
    }
    if (changed || this.top != null && top != this.top) {
      _pagesMoving = probe.frame + 60;
    }
    _list = list;
    if (stage.reduced && scene.name == 'a resized split view') {
      poppedUntil = probe.frame + 4;
    }
    this
      ..pushed = pushed
      .._drawn = drawn
      ..top = top;
    // What the app moves on under a page that covers it is where it would be
    // two frames after it is back, as every muted animation is: on each page of
    // those that zoom out of one another.
    final unseen = _movesUnseen;
    final nested = stage.nestedSources.length;
    if (movedUnseen && (!unseen || nested < _nested)) uncut = probe.frame + 4;
    movedUnseen = unseen;
    _nested = nested;
    if (stage.on('done') != _editing) {
      _editing = !_editing;
      _edited = probe.frame + 3;
      _roomTurns = probe.frame + 20;
    }
    if (_divides) {
      // "A page pushed from the root takes the place of the one beside it"
      // (`GlassTabScaffold`).
      final beside = stage.tabs.splitOf('Mail').mode == null
          ? null
          : stage.tabs.pagesOf('Mail').firstOrNull ?? 'none';
      if (beside != _beside) uncut = probe.frame + 3;
      _beside = beside;
    }
    if (probe.frame < uncut) cut = true;
    if (stage.reduced) reducedUntil = probe.frame + 60;
    final Object? error = tester.takeException();
    if (error != null && !_tearsSemantics(error)) {
      log.add((probe.frame, 'ERROR $error'.split('\n').first));
      found.add(
        'frame ${probe.frame}: throws: $error\n${_thrownIn(error)}\n'
        '${_told(probe.frame)}',
      );
    }
    // What a finger drew past its end turns back as it lifts.
    final let = probe.frame < _liftedUntil ? _lifted : 0.0;
    probe.sample(
      step: step,
      cut: cut,
      driven: math.max(_revealed(step), math.max(driven, let)),
    );
    cut = false;
    if (scene.name == 'a map under a sheet') {
      if (stage.sheet.rect.value case final sheet?) {
        _mapShown[probe.frame] = mapButtonsShown(size.height - sheet.top);
      }
    }
    final sides = [
      for (final GlassPopoverBackground(:details)
          in tester.widgetList<GlassPopoverBackground>(
            find.byType(GlassPopoverBackground, skipOffstage: false),
          ))
        details.shape.arrowDirection,
    ];
    if (probe.frame < anchored &&
        sides.length == _popoverSides.length &&
        !listEquals(sides, _popoverSides)) {
      _changedSides.add(probe.frame);
    }
    _popoverSides = sides;
    if (_divides) {
      final split = stage.tabs.splitOf('Mail');
      final shows = (
        stage.tabs.selectedTab,
        split.mode,
        split.isShowing(GlassSplitViewColumn.primary),
      );
      if (shows != _shows) {
        _shows = shows;
        _listShown = probe.frame + 4;
      }
      final items = probe.drawn.where(_inBar.hasMatch);
      if (items.length != _inBars && probe.frame < _dividedUntil) {
        _overflowed.add(probe.frame);
      }
      _inBars = items.length;
    }
    if (_trace case [final from, final to]
        when probe.frame >= from && probe.frame <= to) {
      debugPrint('---- ${probe.frame}\n${probe.drawn.join('\n')}');
    }
  }

  // How far the page went by itself, as to show the caret of a field, which
  // takes 100 ms, or one long frame.
  double _revealed(Duration step) {
    final position = stage.scroll.positions.singleOrNull;
    if (position == null || !position.hasPixels) return 0;
    final by = (position.pixels - _scrolled).abs();
    // ignore: invalid_use_of_protected_member, a jump ends it
    final glides = position.activity is DrivenScrollActivity;
    final ended = _glided && step >= const Duration(milliseconds: 100);
    _scrolled = position.pixels;
    _glided = glides;
    return glides || ended ? by : 0;
  }

  // Whether it goes from one frame to the next as [mapButtonsShown] does.
  bool _fadesWithSheet(GlassJump jump) {
    final (from, to) = (_mapShown[jump.frame - 1], _mapShown[jump.frame]);
    if (from == null || to == null) return false;
    const level = 1 / 255;
    return jump.from < from + level &&
        jump.to < to + level &&
        (jump.to * from - jump.from * to).abs() < level;
  }

  // Whether the look of a source is drawn over the page at [opacity] or more.
  bool _lookOver(double opacity) => probe.drawn.any(
    (draw) => switch (_look.firstMatch(draw)?[1]) {
      final drawn? => double.parse(drawn) >= opacity,
      null => false,
    },
  );

  static final _look = RegExp(r'_LookPicture.* opacity ([\d.]+)');

  // The folders of the mail whose number of letters stands under their name.
  String _detailsBelow() {
    if (scene.name != 'letters chosen by mouse and keys') return '';
    return [
      for (final folder in stage.mail.letters.keys)
        if (find.textContaining(RegExp('^$folder \\d+\$')) case final detail
            when detail.evaluate().isNotEmpty)
          for (final title in find.text(folder).evaluate())
            if (title.widget case final Text title)
              if (find.byWidget(title) case final name
                  when find
                      .ancestor(of: name, matching: find.byType(GlassListRow))
                      .evaluate()
                      .isNotEmpty)
                if (tester.getTopLeft(detail.first).dy >
                    tester.getBottomLeft(name.first).dy - 1)
                  folder,
    ].join(' ');
  }

  bool get _onForeign {
    var on = false;
    stage.nested.currentState?.popUntil((route) {
      on = route is PageRouteBuilder;
      return true;
    });
    return on;
  }

  static final _inBar = RegExp('_BarItem|_ItemSource|_MoreGlyph');

  // What gives a bar other buttons.
  static final _changesBar = RegExp(
    '^(push|pop|pages .*|no pages|extra item|swapped item|'
    'leading item|!?toolbar|count|'
    r'tool|!?search opens|!?search closes|secondary|primary|hide primary)$',
  );

  static const _asksForSheet = {
    'over',
    'show',
    'open medium',
    'open fitted',
    'open zoomed',
    'low',
    'half',
    'medium',
    'large',
  };

  bool get _movesUnseen {
    // The app's own animation of an anchor, half a second long.
    final covered = switch (stage.home.currentContext) {
      final home? => !TickerMode.valuesOf(home).enabled,
      null => false,
    };
    if (covered && (movedUnseen || probe.frame < anchored)) return true;
    if (!stage.scroll.hasClients) return false;
    final ScrollPosition(:isScrollingNotifier, :context) =
        stage.scroll.positions.first;
    return isScrollingNotifier.value &&
        !TickerMode.valuesOf(context.storageContext).enabled;
  }

  Future<void> frames(int count) async {
    for (var i = 0; i < count; i++) {
      await frame();
    }
  }

  String _told(int frame) => [
    for (final (at, what) in log)
      if (at <= frame && at > frame - 90) '    after $at: $what',
  ].join('\n');

  bool get _divides => scene.deeds.contains(Deed.divide);

  bool get _isMac => scene.platform == TargetPlatform.macOS;

  void collect() {
    for (final jump in probe.takeJumps()) {
      found.add('$jump\n${_told(jump.frame)}');
    }
  }

  Future<void> act() async {
    final pick = random.nextInt(22 + scene.deeds.length);
    if (pick >= 22) return _do(scene.deeds[pick - 22]);
    final (name, action) = switch (pick) {
      < 12 => () {
        final MapEntry(:key, :value) = scene.actions.entries.elementAt(
          random.nextInt(scene.actions.length),
        );
        return (key, () => value(stage));
      }(),
      12 || 13 || 14 || 15 => (_isMac ? 'mouse' : 'finger', null),
      16 => (
        'dark',
        () {
          dark = !dark;
          tester.platformDispatcher.platformBrightnessTestValue = dark
              ? Brightness.dark
              : Brightness.light;
        },
      ),
      17 => ('keyboard', null),
      18 => (
        'reduced',
        () => stage.change(() => stage.reduced = !stage.reduced),
      ),
      19 => ('100 ms', null),
      20 => ('muted', null),
      _ => ('window', null),
    };
    log.add((probe.frame, stage.reduced ? '$name (reduced)' : name));
    switch (name) {
      case 'finger':
        await _finger();
      // A Mac has no screen to touch.
      case 'mouse':
        await _mouse();
      case 'keyboard':
        await _moveKeyboard(raised > 0 ? 0 : 300);
      case '100 ms':
        long = probe.frame + 1;
        await frame(const Duration(milliseconds: 100));
      case 'muted':
        // A menu over what the app stills is gone at once, and what was on its
        // way there stands where it heads, within two frames.
        uncut = probe.frame + 3;
        stage.change(() => stage.muted = true);
        await frames(1 + random.nextInt(6));
        // What was muted shows as it was left for up to two frames, then where
        // it would be (`VisibleTickerMode`).
        stage.change(() => stage.muted = false);
        for (var i = 0; i < 3; i++) {
          cut = true;
          await frame();
        }
      case 'window':
        // What is placed over the window, as glass by its box and a menu by
        // its rows, follows in the frame after the one that lays it out.
        uncut = probe.frame + 3;
        _resized = probe.frame + 30;
        switch (random.nextInt(3)) {
          case 0 when scene.poses.isNotEmpty:
            _hold(scene.poses[random.nextInt(scene.poses.length)]);
            _dropKeyboard();
          case 0:
            size = size.flipped;
            GlassTestWindow(
              'w',
              size: size,
              padding: size.width > size.height
                  ? const EdgeInsets.only(left: 62, right: 62, bottom: 21)
                  : const EdgeInsets.only(top: 62, bottom: 34),
              devicePixelRatio: 3,
            ).apply(tester);
            _dropKeyboard();
          case 1:
            text = text == 1 ? 1.35 : 1;
            tester.platformDispatcher.textScaleFactorTestValue = text;
          case _:
            stage.change(() => stage.rtl = !stage.rtl);
        }
        await frame();
      case _:
        if (name == 'dark' || name.startsWith('!')) cut = true;
        if (name.startsWith('!')) {
          uncut = probe.frame + 4;
        }
        if (name == 'reduced') switched = probe.frame + 1;
        // The app is not on the screen as its user turns Reduce Motion on or
        // off: what was under way ends as it began, or at once.
        if (name == 'reduced') {
          switchedUntil = math.max(
            // A menu that opened before goes as it came, once it is told to.
            probe.frame +
                (scene.name == 'bars and their menus' ||
                        scene.name.startsWith('a form in a')
                    ? 60
                    : 30),
            _pagesMoving,
          );
        }
        if (_changesBar.hasMatch(name)) {
          if (probe.frame - barred < 40) rebarred = probe.frame + 4;
          barred = probe.frame;
        }
        // No hand takes a page back within a frame or two of asking for it.
        if (RegExp(
          r'^(push|open \d+|pop|pages .*|no pages|secondary|primary|'
          r'hide primary)$',
        ).hasMatch(name)) {
          if (probe.frame - turnedAt < 3) uncut = probe.frame + 4;
          turnedAt = probe.frame;
        }
        // What a glass page that goes back moves of a page of another kind
        // under it is Flutter's to place once one more comes over that: it
        // stands there at once (`ModalRoute.receivedTransition`).
        if (name == 'foreign' && probe.frame < _pagesMoving && _onForeign) {
          cut = true;
        }
        // No hand asks for a sheet and for another over it in the next frame,
        // one where the other was, nor for a detent and for another before the
        // sheet has set out.
        if (_asksForSheet.contains(name)) {
          if (probe.frame - sheetAskedAt < 3) uncut = probe.frame + 6;
          sheetAskedAt = probe.frame;
        }
        if (name == '!wider') _resized = probe.frame + 30;
        if (name == '!hour') wheeled = probe.frame + 120;
        if (name == 'anchor moves') {
          // Turned back before it was drawn on its way, the app's own animation
          // starts over from where its first frame would have it.
          if (probe.frame - movedAt < 2) cut = true;
          movedAt = probe.frame;
          anchored = probe.frame + 36;
        }
        // The app's own animation of the anchor starts over in the page that
        // comes.
        if (name == 'into' && probe.frame < anchored) uncut = probe.frame + 4;
        action!();
        islands.turned(probe.frame + 1);
    }
  }

  // Whether Flutter throws [error] by itself: before 3.52 it builds the
  // semantics from an ancestor it found in an earlier frame, which has no place
  // any more, where a node goes out of sight behind an alert
  // (flutter/flutter#192724). What it leaves half built it finds in the next
  // frame.
  bool _tearsSemantics(Object error) {
    final trace = '${error is Error ? error.stackTrace : null}';
    final tears =
        trace.startsWith(_staleAncestor) ||
        _torn == probe.frame - 1 &&
            trace.contains('_RenderObjectSemantics.debugCheckForBuilds ');
    if (tears) _torn = probe.frame;
    return tears;
  }

  void _applyWindow() => GlassTestWindow(
    'w',
    size: size,
    padding: const EdgeInsets.only(top: 24, bottom: 20),
    devicePixelRatio: 2,
  ).apply(tester);

  void _hold(DuoPose pose) {
    pose.window.apply(tester);
    stage.change(() => stage.pose = pose);
  }

  // The keyboard leaves with the window it stood in.
  void _dropKeyboard() {
    raised = 0;
    keyboard
      ..move([const GlassKeyboardReading(height: 0)])
      ..announce(GlassKeyboard.hidden);
    tester.setGlassKeyboardInset(0);
  }

  // As iOS moves it: announced first, then in each frame.
  Future<void> _moveKeyboard(double to) async {
    final heights = [
      for (var i = 1; i <= 16; i++)
        raised + (to - raised) * Curves.easeInOut.transform(i / 16),
    ];
    keyboard
      ..move([
        for (final height in heights)
          GlassKeyboardReading(height: height, moving: true),
        GlassKeyboardReading(height: to),
      ])
      ..announce(
        GlassKeyboard(
          phase: to > 0
              ? GlassKeyboardPhase.showing
              : GlassKeyboardPhase.hiding,
          restHeight: to,
          duration: glassKeyboardDuration,
        ),
      );
    for (final height in heights) {
      tester.setGlassKeyboardInset(height);
      await frame();
    }
    raised = to;
    keyboard.announce(
      to > 0
          ? GlassKeyboard(phase: GlassKeyboardPhase.shown, restHeight: to)
          : GlassKeyboard.hidden,
    );
  }

  Future<void> _do(Deed deed) async {
    log.add((probe.frame, deed.name));
    switch (deed) {
      case Deed.carry:
        await _carry();
      case Deed.mouse:
        await _mouse();
      case Deed.keys:
        await _keys();
      case Deed.grab:
        final by = random.nextInt(3) == 0
            ? Offset(random.nextDouble() * 40 - 10, 0)
            : Offset(
                random.nextDouble() * 8 - 4,
                random.nextDouble() * 30 - 6,
              );
        await _drag(_anywhere(), by, moves: 4 + random.nextInt(14));
      case Deed.hold:
        final fields = find.byType(EditableText).evaluate().toList();
        if (fields.isEmpty) return;
        final field = tester.getRect(
          find.byWidget(fields[random.nextInt(fields.length)].widget),
        );
        await _drag(
          field.topLeft +
              Offset(random.nextDouble() * field.width, field.height / 2),
          Offset(random.nextDouble() * 8 - 4, random.nextDouble() * 2 - 1),
          held: 40,
          moves: 10 + random.nextInt(20),
        );
      case Deed.swipe:
        await _drag(
          _anywhere(),
          random.nextInt(3) == 0
              ? Offset(0, random.nextDouble() * 24 - 12)
              : Offset(random.nextDouble() * 40 - 20, 0),
          moves: 6 + random.nextInt(16),
        );
      case Deed.tap:
        final target = _answering(SemanticsAction.tap);
        if (target == null) return;
        log.add((probe.frame, 'taps ${target.$1} at ${target.$2}'));
        final finger = await _touch(target.$2);
        ringed = probe.frame + 3;
        await frames(1 + random.nextInt(5));
        await finger.up(timeStamp: now());
      case Deed.press:
        await _press();
      case Deed.back:
        await _dragBack();
      case Deed.pull:
        final sources = find
            .byWidgetPredicate(
              (widget) =>
                  widget is GlassZoomSource && widget.pullToOpen != null,
            )
            .hitTestable()
            .evaluate();
        if (sources.isEmpty) return;
        if (probe.frame < poppedUntil + 40) overtaken = probe.frame + 60;
        await _drag(
          tester.getCenter(find.byWidget(sources.first.widget).first),
          Offset(random.nextDouble() * 6 - 3, -2 - random.nextDouble() * 28),
          moves: 4 + random.nextInt(22),
        );
      case Deed.resize:
        uncut = probe.frame + 3;
        if (scene.poses.isNotEmpty) {
          _hold(scene.poses[random.nextInt(scene.poses.length)]);
          log.add((probe.frame, '${stage.pose!.window}'));
        } else {
          size = scene.sizes[random.nextInt(scene.sizes.length)];
          log.add((probe.frame, '$size'));
          _applyWindow();
        }
        _dropKeyboard();
        await frame();
      case Deed.edge:
        final to = scene.sizes[random.nextInt(scene.sizes.length)];
        final steps = random.nextBool() ? 1 : 4 + random.nextInt(20);
        final from = size;
        log.add((probe.frame, 'to $to in $steps'));
        _dropKeyboard();
        for (var i = 1; i <= steps; i++) {
          size = Size.lerp(from, to, i / steps)!;
          size = Size(size.width.roundToDouble(), size.height.roundToDouble());
          uncut = probe.frame + 1;
          _applyWindow();
          await frame();
        }
      case Deed.reorder:
        await _reorder();
      case Deed.choose:
        await _choose();
      case Deed.knob:
        await _pullKnob();
      case Deed.divide:
        await _divide();
    }
  }

  Future<void> _reorder() async {
    final handles = find
        .byWidgetPredicate(
          (widget) => widget is RawGlassReorderHandle && widget.enabled,
        )
        .hitTestable()
        .evaluate()
        .toList();
    if (handles.isEmpty) return;
    final handle = handles[random.nextInt(handles.length)];
    at = tester.getCenter(find.byElementPredicate((it) => it == handle));
    log.add((probe.frame, 'takes the row at $at'));
    final finger = await _touch(at);
    ringed = probe.frame + 3;
    await frames(random.nextInt(20));
    for (var i = 0; i < 1 + random.nextInt(3); i++) {
      final window = tester.view.physicalSize / tester.view.devicePixelRatio;
      final to = Offset(
        at.dx,
        random.nextInt(4) == 0
            ? window.height * (random.nextBool() ? 0.97 : 0.04)
            : at.dy + random.nextDouble() * 400 - 200,
      );
      await _glide(finger, to, 6 + random.nextInt(30));
      log.add((probe.frame, 'rests at $at'));
      if (random.nextInt(5) == 0) {
        final MapEntry(:key, :value) = scene.actions.entries.elementAt(
          random.nextInt(scene.actions.length),
        );
        log.add((probe.frame, key));
        value(stage);
      }
      await frames(random.nextInt(3) == 0 ? 60 : random.nextInt(12));
    }
    await finger.up(timeStamp: now());
    log.add((probe.frame, 'lets go'));
  }

  // The fields a finger reaches.
  List<EditableTextState> _fields() => [
    for (final element in find.byType(EditableText).hitTestable().evaluate())
      (element as StatefulElement).state as EditableTextState,
  ];

  Future<void> _choose() async {
    final fields = _fields();
    if (fields.isEmpty) return;
    final field = fields[random.nextInt(fields.length)];
    final box = tester.getRect(find.byWidget(field.widget));
    at =
        box.topLeft +
        Offset(
          random.nextDouble() * box.width,
          (0.1 + 0.8 * random.nextDouble()) * box.height,
        );
    final taps = 1 + random.nextInt(3);
    log.add((probe.frame, 'taps $taps times at $at'));
    ringed = probe.frame + 60;
    for (var tap = 1; tap <= taps; tap++) {
      final finger = await _touch(at);
      await frames(1 + random.nextInt(4));
      if (tap == taps && random.nextInt(3) == 0) {
        final to = at + Offset(random.nextDouble() * 200 - 100, 0);
        await frames(random.nextInt(8));
        await _glide(finger, to, 8 + random.nextInt(20));
        log.add((probe.frame, 'drags to $at'));
      }
      await finger.up(timeStamp: now());
      await frames(1 + random.nextInt(6));
    }
  }

  Future<void> _pullKnob() async {
    final knobs = [
      for (final field in _fields())
        if (field.textEditingValue.selection case final selection
            when selection.isValid && !selection.isCollapsed)
          for (final end in field.renderEditable.getEndpointsForSelection(
            selection,
          ))
            field.renderEditable.localToGlobal(
              end.point -
                  Offset(0, field.renderEditable.preferredLineHeight / 2),
            ),
    ];
    if (knobs.isEmpty) return;
    at = knobs[random.nextInt(knobs.length)];
    log.add((probe.frame, 'takes the end of a selection at $at'));
    final finger = await _touch(at);
    await frames(random.nextInt(12));
    for (var i = 0; i < 1 + random.nextInt(3); i++) {
      final to =
          at +
          Offset(
            random.nextDouble() * 300 - 150,
            random.nextInt(3) == 0 ? random.nextDouble() * 120 - 60 : 0,
          );
      await _glide(finger, to, 6 + random.nextInt(24));
      log.add((probe.frame, 'rests at $at'));
      await frames(random.nextInt(30));
    }
    await finger.up(timeStamp: now());
    log.add((probe.frame, 'lets go'));
  }

  Future<void> _divide() async {
    final dividers = find.byType(GlassColumnDivider).hitTestable().evaluate();
    if (dividers.isEmpty) return;
    final divider = dividers.elementAt(random.nextInt(dividers.length));
    at = tester.getCenter(find.byElementPredicate((it) => it == divider));
    log.add((probe.frame, 'takes the divider at $at'));
    final finger = await _touch(at);
    _dividedUntil = probe.frame + 1000;
    ringed = probe.frame + 3;
    for (var i = 0; i < 1 + random.nextInt(3); i++) {
      final by = random.nextInt(3) == 0 ? 700 : 240;
      final to = at + Offset((random.nextDouble() - 0.5) * by, 0);
      await _glide(finger, to, 6 + random.nextInt(30));
      log.add((probe.frame, 'rests at $at'));
      await frames(random.nextInt(3) == 0 ? 40 : random.nextInt(8));
    }
    await finger.up(timeStamp: now());
    _dividedUntil = probe.frame + 40;
    log.add((probe.frame, 'lets go'));
  }

  // The text on the screen that a deed goes to: any, or one of [like].
  Finder? _text([Pattern? like]) {
    final window =
        Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
    final texts = [
      for (final element
          in (like == null ? find.byType(Text) : find.textContaining(like))
              .hitTestable()
              .evaluate())
        if (tester.getCenter(find.byWidget(element.widget).first) case final at
            when window.contains(at))
          find.byWidget(element.widget).first,
    ];
    return texts.isEmpty ? null : texts[random.nextInt(texts.length)];
  }

  // What on the screen answers [action]: what a reader calls it, and where a
  // finger goes to it. In their order on the screen, which no node says.
  (String, Offset)? _answering(SemanticsAction action) {
    final window =
        Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
    final targets =
        [
          for (final node in find.semantics.byAction(action).evaluate())
            if (globalRect(tester, node).intersect(window) case final shown
                when shown.width > 8 && shown.height > 8)
              (node.label.replaceAll('\n', ' '), shown.center),
        ]..sort((a, b) {
          final down = a.$2.dy.compareTo(b.$2.dy);
          if (down != 0) return down;
          final across = a.$2.dx.compareTo(b.$2.dx);
          return across != 0 ? across : a.$1.compareTo(b.$1);
        });
    return targets.isEmpty ? null : targets[random.nextInt(targets.length)];
  }

  // With the time stamp of the touch, as its moves and its end have theirs: a
  // press whose down is stamped zero ends before it began.
  Future<TestGesture> _touch(Offset at) async {
    final finger = await tester.createGesture();
    await finger.down(at, timeStamp: now());
    return finger;
  }

  Future<void> _press() async {
    final target =
        (random.nextInt(4) == 0
            ? null
            : _answering(SemanticsAction.longPress)) ??
        _answering(SemanticsAction.tap);
    if (target == null) return;
    at = target.$2;
    log.add((probe.frame, 'holds ${target.$1} at $at'));
    final finger = await _touch(at);
    ringed = probe.frame + 3;
    await frames(10 + random.nextInt(60));
    for (var i = random.nextInt(4); i > 0; i--) {
      final to = random.nextInt(4) == 0
          ? _anywhere()
          : _answering(SemanticsAction.tap)?.$2 ?? _anywhere();
      await _glide(finger, to, 6 + random.nextInt(20));
      log.add((probe.frame, 'rests at $at'));
      // One that stands for up to three frames still flings what it holds.
      final rest = random.nextInt(3) == 0 ? 50 : random.nextInt(10);
      await frames(rest < 4 ? 0 : rest);
    }
    await finger.up(timeStamp: now());
    log.add((probe.frame, 'lifts'));
  }

  Future<void> _dragBack() async {
    final window = tester.view.physicalSize / tester.view.devicePixelRatio;
    final from = Offset(
      stage.rtl ? window.width - 3 : 3,
      window.height * (0.2 + 0.6 * random.nextDouble()),
    );
    final by = Offset(
      4 + random.nextDouble() * 24,
      random.nextDouble() * 4 - 2,
    );
    await _drag(
      from,
      stage.rtl ? by.scale(-1, 1) : by,
      moves: 4 + random.nextInt(16),
    );
  }

  // In [count] frames to [to], each as far as the last but for the first ones.
  Future<void> _glide(TestGesture pointer, Offset to, int count) async {
    final step = (to - at) / count.toDouble();
    for (var i = 0; i < count; i++) {
      at += step;
      await pointer.moveTo(at, timeStamp: now());
      await frame(glassPumpStep, step.distance);
    }
  }

  Future<void> _carry() async {
    final letter = _text('letter');
    if (letter == null) return;
    at = tester.getCenter(letter);
    log.add((probe.frame, 'carries ${letter.evaluate().first.widget}'));
    final finger = await _touch(at);
    await frames(40);
    for (var i = 0; i < 1 + random.nextInt(3); i++) {
      final to = _text();
      if (to == null) break;
      await _glide(finger, tester.getCenter(to), 12 + random.nextInt(20));
      log.add((probe.frame, 'rests at $at'));
      await frames(random.nextInt(3) == 0 ? 70 : random.nextInt(12));
    }
    await finger.up(timeStamp: now());
    log.add((probe.frame, 'drops'));
  }

  Future<void> _mouse() async {
    var mouse = this.mouse;
    if (mouse == null) {
      mouse = this.mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: at);
      addTearDown(mouse.removePointer);
    }
    final to = _text();
    if (to == null) return;
    await _glide(mouse, tester.getCenter(to), 6 + random.nextInt(12));
    log.add((probe.frame, 'mouse at $at'));
    await frames(random.nextInt(2) == 0 ? 0 : random.nextInt(40));
    if (random.nextInt(3) == 0) return;
    final held = switch (random.nextInt(5)) {
      0 => LogicalKeyboardKey.metaLeft,
      1 => LogicalKeyboardKey.shiftLeft,
      _ => null,
    };
    if (held != null) await tester.sendKeyDownEvent(held);
    final buttons = random.nextInt(5) == 0 ? kSecondaryButton : kPrimaryButton;
    log.add((probe.frame, 'clicks $buttons ${held?.keyLabel}'));
    ringed = probe.frame + 3;
    // A hand gives each click a pointer of its own.
    final pointer = tester.nextPointer;
    await tester.sendEventToBinding(
      PointerDownEvent(
        timeStamp: now(),
        kind: PointerDeviceKind.mouse,
        device: 1,
        pointer: pointer,
        position: at,
        buttons: buttons,
      ),
    );
    await frames(3);
    await tester.sendEventToBinding(
      PointerUpEvent(
        timeStamp: now(),
        kind: PointerDeviceKind.mouse,
        device: 1,
        pointer: pointer,
        position: at,
      ),
    );
    if (held != null) await tester.sendKeyUpEvent(held);
  }

  Future<void> _keys() async {
    const keys = [
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.escape,
      LogicalKeyboardKey.tab,
    ];
    final held = switch (random.nextInt(4)) {
      0 => LogicalKeyboardKey.shiftLeft,
      _ => null,
    };
    if (held != null) await tester.sendKeyDownEvent(held);
    for (var i = 0; i < 1 + random.nextInt(4); i++) {
      final key = keys[random.nextInt(keys.length)];
      log.add((probe.frame, '${held?.keyLabel} ${key.keyLabel}'));
      await tester.sendKeyEvent(key);
      ringed = keyed = probe.frame + 3;
      await frames(1 + random.nextInt(8));
    }
    if (held != null) await tester.sendKeyUpEvent(held);
  }

  Offset _anywhere() {
    final window = tester.view.physicalSize / tester.view.devicePixelRatio;
    return Offset(
      window.width * (0.05 + 0.9 * random.nextDouble()),
      window.height * (0.05 + 0.9 * random.nextDouble()),
    );
  }

  Future<void> _drag(
    Offset from,
    Offset by, {
    required int moves,
    int held = 0,
  }) async {
    log.add((probe.frame, 'at $from by $by'));
    final gesture = await _touch(from);
    ringed = probe.frame + 3;
    await frames(held);
    for (var i = 0; i < moves; i++) {
      final step = by * math.min(1, i / 4);
      await gesture.moveBy(step, timeStamp: now());
      await frame(glassPumpStep, step.distance);
    }
    await gesture.up(timeStamp: now());
    // "An uninterrupted fast flick also boosts the spring's starting speed by
    // 4.25" (`NavigationPopMotion.settleVelocity`): a page flicked away.
    _lift(by.distance * (pushed && by.dx.abs() > by.dy.abs() ? 4.25 : 1));
  }

  void _lift(double last) {
    _lifted = last;
    _liftedUntil = probe.frame + 2;
  }

  Future<void> _finger() async {
    final window = tester.view.physicalSize / tester.view.devicePixelRatio;
    final from = Offset(
      window.width * (0.05 + 0.9 * random.nextDouble()),
      window.height * (0.05 + 0.93 * random.nextDouble()),
    );
    final gesture = await _touch(from);
    ringed = probe.frame + 3;
    final by = switch (random.nextInt(4)) {
      0 || 1 => Offset.zero,
      2 => Offset(random.nextDouble() * 24 - 12, 0),
      _ => Offset(0, random.nextDouble() * 24 - 12),
    };
    log.add((probe.frame, 'at $from by $by'));
    final count = 2 + random.nextInt(by == Offset.zero ? 5 : 16);
    for (var i = 0; i < count; i++) {
      final step = by * math.min(1, i / 4);
      await gesture.moveBy(step, timeStamp: now());
      await frame(glassPumpStep, step.distance);
    }
    await gesture.up(timeStamp: now());
    _lift(by.distance);
  }

  // The menu of a row, of a bar or of a pop-up button, which no controller of
  // the app closes, after a card open on it, while it has the focus. With none
  // open, Escape goes back a page on iOS.
  Future<void> _dismissMenus() async {
    for (var i = 0; i < 2; i++) {
      if (scene.platform != TargetPlatform.macOS &&
          find.semantics.byLabel('Dismiss menu').evaluate().isEmpty) {
        break;
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.settleMotion();
    }
  }

  // Closes what the walk opened, and brings the app's scroll views to their
  // start, as those of an app built there are.
  Future<void> _close({bool again = false}) async {
    final pages = stage.pages;
    if (!again) await _dismissMenus();
    FocusManager.instance.primaryFocus?.unfocus();
    if (stage.menu.isOpen) stage.menu.close();
    if (scene.window != null) stage.split.showsPrimary = null;
    if (_divides) {
      stage.tabs.popToRoot('Mail');
      stage.tabs.splitOf('Mail').showsPrimary = null;
    }
    stage.search.closeView();
    stage.barSearch.closeView();
    // The tab bar stands as a scroll or a tap left it.
    for (var i = 0; i < 2; i++) {
      stage.turn('minimizes');
      await tester.settleMotion();
    }
    // A page the app pushed may lie between those of its list, which no list
    // builds there.
    stage.change(() => stage.pages = const []);
    await tester.settleMotion();
    for (final key in [stage.navigator, stage.nested]) {
      key.currentState?.popUntil((route) => route.isFirst);
    }
    stage.change(() => stage.pages = pages);
    await tester.settleMotion();
    // One that a sheet covered.
    if (!again) await _dismissMenus();
    // A page that goes gives the focus back.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.settleMotion();
    for (final text in stage.texts) {
      text.selection = const TextSelection.collapsed(offset: -1);
    }
    // A list lays rows out again on the way, and corrects its offset by what
    // they have grown since: it is at its start once it has laid out them all.
    for (var i = 0; i < 20; i++) {
      final away = [
        for (final ScrollableState(:position, :widget)
            in tester.stateList<ScrollableState>(
              find.byType(Scrollable, skipOffstage: false),
            ))
          // A column that never showed is not laid out.
          if (widget.controller is! FixedExtentScrollController &&
              position.hasContentDimensions &&
              position.pixels != position.minScrollExtent)
            position,
      ];
      if (away.isEmpty) break;
      for (final position in away) {
        position.jumpTo(position.minScrollExtent);
      }
      await tester.settleMotion();
    }
    // A field asked to take the focus while a list had none of it takes it as
    // the list builds it, and with it a caret.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.settleMotion();
    for (final text in stage.texts) {
      text.selection = const TextSelection.collapsed(offset: -1);
    }
    await tester.settleMotion();
  }

  // At rest, once what the walk opened is closed, the screen is one built there
  // at once.
  Future<void> _compare() async {
    stage
      ..change(() {
        stage
          ..muted = false
          ..reduced = false
          ..renewed += 1;
      })
      ..toast?.dismiss();
    if (raised > 0) await _moveKeyboard(0);
    await _close();
    await tester.pump(const Duration(seconds: 10));
    await tester.settleMotion();
    final walked = await ScreenAtRest.of(tester);
    // Tab opens a search it comes to.
    await _close(again: true);
    await tester.pumpWidget(const SizedBox());
    await tester.settleMotion();
    await tester.pumpWidget(continuityApp(stage, scene, keyboard: keyboard));
    await tester.settleMotion();
    final built = await ScreenAtRest.of(tester);
    final error = tester.takeException();
    found.addAll([
      if (error != null) 'at rest: $error',
      for (final how in walked.differencesFrom(
        built,
        // In the sidebar or in the page.
        focusStartsAnywhere: scene.name == 'tabs in every window',
      ))
        // Tab goes round the column that had the focus last, the list or the
        // page beside it.
        if (scene.name != 'list tabs in every window' ||
            !how.contains('focuses'))
          'at rest: $how',
    ]);
  }

  Future<void> run() async {
    final semantics = tester.ensureSemantics();
    if (_trace.isNotEmpty) {
      addTearDown(
        () =>
            debugPrint([for (final (at, what) in log) '$at: $what'].join('\n')),
      );
    }
    await start();
    for (var step = 0; step < _steps; step++) {
      if (!(only?.contains(step) ?? true)) continue;
      if (until case final until? when probe.frame > until) break;
      if (seed >= _stepped) random = math.Random(seed * 100 + step);
      steps.add(step);
      await act();
      if (scene.types) {
        final field = FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<EditableText>();
        if ((field != null) != raised > 0) {
          log.add((probe.frame, field == null ? 'hides' : 'types'));
          await _moveKeyboard(field == null ? 0 : 300);
        }
      }
      await frames(1 + random.nextInt(24));
      if (random.nextInt(6) == 0) {
        log.add((probe.frame, 'rest'));
        await frames(60);
      }
    }
    await frames(until == null ? 90 : 4);
    collect();
    if (until == null) await _compare();
    await tester.pumpWidget(const SizedBox());
    await tester.settleMotion();
    await tester.pump(const Duration(seconds: 10));
    semantics.dispose();
  }
}

final _staleAncestor = RegExp(
  r'#0 +_RenderObjectSemantics\._buildSemanticsSubtree .*\n'
  r'#1 +_RenderObjectSemantics\.ensureSemanticsNode .*\n'
  r'#2 +PipelineOwner\.flushSemantics ',
);

// What a menu shows: its rows, and the title of an open submenu, which is drawn
// between the rows it flies from and the head of its card.
final _inMenu = RegExp('GlassMenuRow|_KeptReading|_MenuCardHeader');

bool _dims(GlassJump jump) =>
    (math.min(jump.from, jump.to) / math.max(jump.from, jump.to) -
            PressDim.rowOpacity)
        .abs() <
    0.01;

// What a line of [_Walk.found] names, whichever frame it was in.
String _named(String found) => switch (found.split('\n').first.split(': ')) {
  [_, final value, final widget, ...] => '$value: $widget',
  final parts => parts.join(': '),
}.replaceAll(RegExp(r'#[0-9a-f]{5}|\d+'), '#');

// Where in the library [error] came from.
String _thrownIn(Object error) => [
  if (error is Error)
    for (final line in '${error.stackTrace}'.split('\n'))
      if (line.contains('package:') && !line.contains('package:flutter'))
        '    $line',
].take(8).join('\n');

// The fewest steps of the walk of [seed] that still find what [_cut] names, or
// what it found first: half of them go, then a quarter, down to each alone.
Future<String> _cutDown(WidgetTester tester, Scene scene, _Walk whole) async {
  final first = whole.found.firstWhere(
    (found) => found.contains(_cut),
    orElse: () => whole.found.first,
  );
  final jump = _named(first);
  int? frameOf(_Walk walk) => switch (walk.found
      .firstWhere((found) => _named(found) == jump)
      .split(' ')) {
    ['frame', final frame, ...] => int.parse(frame.replaceAll(':', '')),
    _ => null,
  };
  Future<_Walk?> without(_Walk walk, Iterable<int> gone) async {
    MotionClock.debugReset();
    tester.platformDispatcher.clearAllTestValues();
    tester.view.reset();
    final less = _Walk(
      tester,
      scene,
      whole.seed,
      only: walk.steps.toSet().difference(gone.toSet()),
      until: frameOf(walk),
    );
    await less.run();
    return less.found.any((found) => _named(found) == jump) ? less : null;
  }

  var walk = await without(whole, const []) ?? whole;
  for (var many = walk.steps.length ~/ 2; many > 0; many ~/= 2) {
    for (var at = walk.steps.length - many; at > -many; at -= many) {
      final gone = walk.steps
          .skip(math.max(at, 0))
          .take(many + math.min(at, 0));
      if (gone.length == walk.steps.length) continue;
      walk = await without(walk, gone) ?? walk;
    }
  }
  // What only two steps undo together, such as a setting turned on and off.
  for (var i = 0; walk.steps.length < 12 && i < walk.steps.length; i++) {
    for (var j = i + 1; j < walk.steps.length; j++) {
      walk = await without(walk, [walk.steps[i], walk.steps[j]]) ?? walk;
    }
  }
  return [
    'steps ${walk.steps.join(',')} of $jump',
    for (final (at, what) in walk.log) '  $at: $what',
    ...walk.found.where((found) => _named(found) == jump),
  ].join('\n');
}

/// Walks every scene, each on the seeds that the settings above name or else on
/// those of [_walked]: of all of them, the walks whose turn is [part] of [of].
void testContinuityWalks(int part, {required int of}) {
  final walks = [
    for (final scene in continuityScenes)
      if (_only.isEmpty || scene.name == _only)
        for (final seed
            in _list.isNotEmpty
                ? [for (final seed in _list.split(',')) int.parse(seed)]
                : _seeds > 0
                ? [for (var i = 0; i < _seeds; i++) _from + i]
                : _walked[scene.name] ?? const <int>[])
          (scene, seed),
  ];
  for (var i = part; i < walks.length; i += of) {
    final (scene, seed) = walks[i];
    testWidgets('nothing jumps in ${scene.name} ($seed)', (tester) async {
      final walk = _Walk(
        tester,
        scene,
        seed,
        only: _alone.isEmpty ? null : _alone.split(',').map(int.parse).toSet(),
      );
      await walk.run();
      if (_out.isNotEmpty) {
        File(_out).writeAsStringSync(
          '==== ${scene.name} $seed\n${walk.found.join('\n')}\n',
          mode: FileMode.append,
        );
      }
      if (walk.found.isNotEmpty) {
        if (_cut.isNotEmpty && seed >= _stepped) {
          debugPrint(await _cutDown(tester, scene, walk));
        }
        fail('${walk.found.length} jumps:\n${walk.found.join('\n')}');
      }
    }, variant: TargetPlatformVariant.only(scene.platform));
  }
}

// Whether the menu [row] is in opens out of a button of a bar.
bool _isOfBarItem(Element row) {
  var found = false;
  row.visitAncestorElements((ancestor) {
    found = '${ancestor.widget.runtimeType}' == '_OpenMenuSemantics';
    return !found;
  });
  return found;
}
