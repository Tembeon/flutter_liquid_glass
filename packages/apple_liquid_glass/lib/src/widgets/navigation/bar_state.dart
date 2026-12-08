part of 'bar.dart';

// A change of the bar waiting for the layout it heads to.
final class _Change(
  // The page whose layout the bar heads to; null is an empty bar.
  final GlassPageBarLink? page,
  final double time,
  // Null snaps.
  final GlassBarTransitionSpec? spec, {
  // The bar starts empty: the page's groups appear in place.
  final bool fromEmpty = false,
}) {}

// What a page's bar has no room for (_Bar._overflows).
typedef _Overflow = ({
  List<Object> items,
  bool more,
  bool titleMenu,
  bool titleFolds,
  double? truncatedTitle,
});

// A button the bar builds: an item of a page or the back button.
final class _Button {
  _Button.item(this.item, this.kind) : back = null;
  _Button.back(_Back this.back) : item = null, kind = GlassBarButtonKind.back;

  final GlassBarItem? item;
  final _Back? back;
  final GlassBarButtonKind kind;
}

final class _Back({
  // The previous page title the page gives.
  required final String? title,
  // The page below's name.
  required final String? below,
  required final GlassBackButtonDisplayMode mode,
  required final VoidCallback onPressed,
}) {
  // What the button shows beside its chevron: only a previous page title
  // the page gives. On an iPhone UIKit 27.2 draws the chevron alone in
  // every mode whatever the page below is called; a short given title
  // showed beside it on iOS 27.0 (bars passport, back button).
  String? get shown => mode == GlassBackButtonDisplayMode.title ? title : null;

  // What assistive technology reads: in the title mode the page below's
  // name even when the chevron shows alone (a choice, not measured),
  // otherwise "Back".
  String labelIn(BuildContext context) => switch (mode) {
    GlassBackButtonDisplayMode.title => title ?? below ?? _back(context),
    _ => _back(context),
  };

  static String _back(BuildContext context) =>
      GlassLocalizations.of(context).backButtonLabel;
}

// The back button keeps one identity across pages: it stays when both
// pages have one.
const Object _backId = 'glass.back';

// A page's overflow button is its own: unlike the back button it never
// stays across a push.
const Object _moreId = 'glass.more';

Object _moreIdOf(GlassPageBarLink page) => (_moreId, page);

// One bar of a host: its motion, the changes waiting for their layouts,
// its glass and the buttons its view builds.
final class _Bar(final GlassBarHost host, final GlassBarKind kind) {
  late final GlassBarMotion motion = GlassBarMotion(
    spec: pushSpec,
    clock: host._clock,
  );

  // Only the navigation bar fades for a stacked search.
  ValueListenable<double>? get fade =>
      kind == GlassBarKind.navigation ? host._fade : null;

  late final MotionSelection<Object?> _steps = motion.select<Object?>(
    (_) => null,
    equals: (_, _) => false,
  );
  final List<_Change> changes = [];
  final List<ValueNotifier<GlassFrame>> container = [];
  final List<ValueNotifier<GlassFrame>> apart = [];
  final Map<Object, GlassBarItemFrame> itemFrames = {};
  final Map<Object, double> widths = {};
  final Map<String, double> _backTitleWidths = {};
  // The buttons the bar knows, by identity; a leaving one keeps its last.
  final Map<Object, _Button> buttons = {};
  // Whether each prominent capsule's button has an action, by the
  // capsule's layout identity.
  final Map<Object, bool> prominent = {};
  // The capsules of items that draw no glass of their own, by the
  // capsule's layout identity.
  final Set<Object> bare = {};
  Set<Object> built = const {};
  Set<Object> measuredIds = const {};
  double width = 0;
  bool rtl = false;
  Element? view;
  // The capsule of a prominent item, from the theme, and of one without an
  // action.
  Color? tint;
  Color? disabledTint;

  GlassBarItemStyle? itemStyleOf(BuildContext context) => switch (kind) {
    GlassBarKind.navigation => GlassTheme.styleOf<GlassNavigationBarStyle>(
      context,
    )?.itemStyle,
    GlassBarKind.toolbar => GlassTheme.styleOf<GlassToolbarStyle>(
      context,
    )?.itemStyle,
  };

  // The frames follow the motion while the bar's items are on screen.
  _RenderBarItems? get items => _items;
  _RenderBarItems? _items;
  set items(_RenderBarItems? items) {
    if (_items == null && items != null) _steps.addRenderListener(publish);
    if (_items != null && items == null) _steps.removeRenderListener(publish);
    _items = items;
  }

  // A finger on a button lifts the button's whole capsule on the glass
  // button's motion (bars passport): the capsule's identity and where the
  // touched button's box sits in the capsule.
  Object? pressed;
  Offset _pressOrigin = Offset.zero;

  bool get _navigation => kind == GlassBarKind.navigation;

  // Whether the bar stood on a sliding page's layout at its last layout.
  bool _slid = false;

  /// What the overflow button is read as, in the view's language.
  String moreLabel = 'More';

  // What each page's bar has no room for: the items, by identity, in the
  // order of its overflow menu; for a navigation bar, whether the title's
  // menu heads that menu, its title having no room left, and the width a
  // title with a menu truncates to.
  final Map<GlassPageBarLink, _Overflow> _overflows = {};

  GlassBarCapsuleFrame? _capsuleOf(Object item) => motion.capsuleOf(item);

  // The capsules of keyed items alone in them, as participants of their
  // keys' identities; where the identity flies to a capsule, its glass in
  // the bar's coordinates; the capsules another participant took the
  // identity from; and where each capsule was drawn last.
  final Map<LocalKey, _CapsuleParticipant> _participants = {};
  final Map<Object, Rect> _flown = {};
  final Set<Object> _taken = {};
  final Map<Object, Rect> drawnCapsules = {};

  /// Whether the identity flies to one of the bar's capsules now.
  bool get capsuleFlies =>
      _participants.values.any((participant) => participant.membership.flies);

  /// Whether another participant took the identity of [item]'s capsule.
  bool capsuleTaken(Object item) =>
      _taken.isNotEmpty && _taken.contains(_capsuleOf(item)?.id);

  // In the resolve phase: the keyed capsules join, decide and draw where
  // their identity is presented.
  void _matchCapsules() {
    final items = this.items;
    final owner = items?.owner;
    final solo = <LocalKey, GlassBarCapsuleFrame>{};
    if (items != null && owner != null && items.hasSize) {
      final counts = <Object, int>{};
      for (final frame in motion.items) {
        final capsule = _capsuleOf(frame.id);
        if (capsule != null) counts[capsule.id] = (counts[capsule.id] ?? 0) + 1;
      }
      for (final frame in motion.items) {
        final key = _explicitKeyOf(frame.id);
        final capsule = _capsuleOf(frame.id);
        if (key == null || capsule == null || counts[capsule.id] != 1) continue;
        solo[key] = capsule;
      }
    }
    for (final key in [..._participants.keys]) {
      if (!solo.containsKey(key)) _participants.remove(key)!.membership.leave();
    }
    final flown = <Object, Rect>{};
    final taken = <Object>{};
    for (final MapEntry(:key, value: capsule) in solo.entries) {
      var participant = _participants[key];
      if (participant == null) {
        participant = _participants[key] = _CapsuleParticipant(
          this,
          key,
          capsule,
        );
        participant.membership = MatchMembership.join(owner!, participant);
      }
      participant
        ..capsule = capsule
        ..membership.decide();
      if (participant.membership.hidden) taken.add(capsule.id);
      final shown = participant.membership.presented;
      final inverse = Matrix4.tryInvert(items!.getTransformTo(null));
      if (shown != null && inverse != null) {
        flown[capsule.id] = MatrixUtils.transformRect(inverse, shown.rect);
      }
    }
    if (mapEquals(flown, _flown) && setEquals(taken, _taken)) return;
    if (!_navigation && !setEquals(taken, _taken)) _islandsCut();
    _flown
      ..clear()
      ..addAll(flown);
    _taken
      ..clear()
      ..addAll(taken);
    publish();
    items?.markNeedsPaint();
  }

  // The capsules a menu has taken over: those of the items whose zone's
  // source the open menu holds.
  Set<Object> _menuCapsules = const {};

  Set<Object> _menuCapsulesNow() {
    final zones = this.zones;
    if (zones == null) return const {};
    return {
      for (final frame in motion.items)
        if (zones.isSourceHidden(frame.id)) ?_capsuleOf(frame.id)?.id,
    };
  }

  // A menu took or let go of an item's zone: the capsule hides or shows
  // in the same frame.
  void _zonesChanged() {
    final held = _menuCapsulesNow();
    if (setEquals(held, _menuCapsules)) return;
    _menuCapsules = held;
    if (items != null) publish();
    if (!_navigation) _islandsCut();
  }

  /// Whether a menu has taken over the capsule [item] stands in.
  bool inMenuCapsule(Object item) =>
      _menuCapsules.isNotEmpty && _menuCapsules.contains(_capsuleOf(item)?.id);

  /// Whether the menu of [item] shows.
  bool menuShows(Object item) => zones?.isSourceHidden(item) ?? false;

  /// What a menu of [item] grows out of, in [overlay]'s coordinates: the
  /// item's zone where the bar paints it, and the capsule around it.
  MenuSource? menuSource(Object item, RenderBox overlay) {
    final capsule = _capsuleOf(item);
    final zone = zoneRectOf(item);
    final global = zones?.sourceOf(item).geometry?.rect;
    if (capsule == null || zone == null || global == null || zone.isEmpty) {
      return null;
    }
    final sx = global.width / zone.width;
    final sy = global.height / zone.height;
    Rect place(Rect rect) => Rect.fromPoints(
      overlay.globalToLocal(
        global.topLeft +
            Offset((rect.left - zone.left) * sx, (rect.top - zone.top) * sy),
      ),
      overlay.globalToLocal(
        global.topLeft +
            Offset(
              (rect.right - zone.left) * sx,
              (rect.bottom - zone.top) * sy,
            ),
      ),
    );
    return MenuCapsuleSource(
      capsule: place(capsule.rect),
      item: place(zone),
      height: metrics.buttonHeight,
      alone: capsuleItems(item).length < 2,
    );
  }

  /// The box [item] takes input in: its slot across the capsule's height,
  /// where the motion paints it now, without its scale.
  Rect? zoneRectOf(Object item) {
    final frame = itemFrames[item];
    if (frame == null) return null;
    return Rect.fromCenter(
      center: frame.center,
      width: math.max(frame.size.width, widths[item] ?? 0),
      height: metrics.capsuleHeight,
    );
  }

  /// Where [item] lies for input and accessibility now: it takes none
  /// while it leaves, and fades with the item and the bar.
  InputZoneFrame? zoneFrameOf(Object item) {
    final frame = itemFrames[item];
    final rect = zoneRectOf(item);
    if (frame == null || rect == null) return null;
    return InputZoneFrame(
      rect,
      opacity: frame.presence * (fade?.value ?? 1),
      interactive: !frame.leaving,
      borderRadius: BorderRadius.circular(metrics.capsuleHeight / 2),
    );
  }

  /// The zones of the items: their states, focus and the source a menu
  /// grows out of and holds. The band that shows the bar owns it.
  InputZonesController<Object>? get zones => _zones;
  InputZonesController<Object>? _zones;
  set zones(InputZonesController<Object>? value) {
    if (identical(value, _zones)) return;
    _zones?.removeListener(_zonesChanged);
    _zones = value?..addListener(_zonesChanged);
  }

  /// Notifies when the items' frames move.
  final frames = _Frames();

  final Map<Object, _ItemInput> _inputs = {};

  /// The input of [item], kept across builds by its identity.
  _ItemInput inputOf(Object item) =>
      _inputs.putIfAbsent(item, () => _ItemInput(this, item));

  /// Grows the pools of capsule frames to [count] each.
  void grow(int count) {
    for (final pool in [container, apart]) {
      while (pool.length < count) {
        pool.add(ValueNotifier(const GlassFrame(rect: Rect.zero, opacity: 0)));
      }
    }
  }

  /// The band that owned [zones] goes: the bar's zones and capsule frames
  /// go with it.
  void letGo(InputZonesController<Object> zones) {
    if (!identical(this.zones, zones)) return;
    this.zones = null;
    for (final frame in [...container, ...apart]) {
      frame.dispose();
    }
    container.clear();
    apart.clear();
  }

  /// Forgets the input of items the bar no longer builds.
  void keepInputs(Iterable<Object> items) {
    final kept = items.toSet();
    _inputs.removeWhere((id, _) => !kept.contains(id));
  }

  /// The items of [item]'s capsule, [item] included, with their frames in it.
  List<(Object, Rect)> capsuleItems(Object item) {
    final capsule = _capsuleOf(item);
    if (capsule == null) return const [];
    return [
      for (final MapEntry(key: id, value: frame) in itemFrames.entries)
        if (_capsuleOf(id)?.id == capsule.id)
          (
            id,
            Rect.fromCenter(
              center: frame.center - capsule.rect.topLeft,
              width: frame.size.width,
              height: frame.size.height,
            ),
          ),
    ];
  }

  /// The size of [item]'s capsule.
  Size? capsuleSize(Object item) => _capsuleOf(item)?.rect.size;

  /// Lifts [item]'s capsule under a finger that touches the item's zone at
  /// [position], in the zone's coordinates, at time [t].
  void pressDown(Object item, double t, Offset position) {
    final zone = zoneRectOf(item);
    final capsule = _capsuleOf(item);
    if (zone == null || capsule == null) return;
    final lift = pressed == capsule.id ? motion.press : null;
    final press = lift ?? GlassPress(size: capsule.rect.size);
    press.size = capsule.rect.size;
    pressed = capsule.id;
    _pressOrigin = zone.topLeft - capsule.rect.topLeft;
    motion.pressDown(press, t, _pressOrigin + position);
  }

  void pressMove(double t, Offset position) =>
      motion.press?.pointerMove(t, _pressOrigin + position);

  void pressUp(double t, Offset position) =>
      motion.press?.pointerUp(t, _pressOrigin + position);

  void pressCancel(double t) => motion.press?.pointerCancel(t);

  /// How the pressed capsule moves [item] with it, in the bar's
  /// coordinates, or null when [item] is not in it: as the capsule's pressed
  /// body carries what lies on it.
  Matrix4? liftOf(Object item) {
    if (!_navigation) {
      final lift = _inputs[item]?.island.lift.value;
      final slice = islandSlices[item];
      if (lift == null || slice == null) return null;
      return Matrix4.translationValues(slice.left, slice.top, 0)
        ..multiply(lift)
        ..translateByDouble(-slice.left, -slice.top, 0, 1);
    }
    final press = motion.press;
    if (press == null || press.isAtRest) return null;
    final capsule = _capsuleOf(item);
    if (capsule == null || capsule.id != pressed) return null;
    final rect = capsule.rect;
    final body = GlassBody.of(
      press.pressing(GlassFrame(rect: rect)),
      rect.size,
    );
    return (body.toBox ?? Matrix4.identity())
      ..translateByDouble(-rect.left, -rect.top, 0, 1);
  }

  /// The bar's capsules and buttons, as the bar's view last measured them
  /// ([metricsAt]).
  late GlassBarMetrics metrics = _navigation
      ? GlassBarMetrics.navigation
      : GlassBarMetrics.toolbar;

  /// The bar's capsules and buttons in the window of [context]: the theme's
  /// ([GlassNavigationBar.metricsOf], [GlassToolbar.metricsOf]).
  GlassBarMetrics metricsAt(BuildContext context) => _navigation
      ? GlassNavigationBar.metricsOf(context)
      : GlassToolbar.metricsOf(context);

  /// The space between a navigation bar's box and its outer capsules, as
  /// the bar's view last measured it ([BarRoom.navigationInsetOf]).
  double navigationInset = 16;

  /// The space between the screen's sides and the outer capsules.
  double get sideInset =>
      _navigation ? navigationInset : GlassToolbar.sideInset;

  /// The tuning of a change on a push or a pop: a navigation bar's own
  /// timing; for a toolbar, the standard timing of an item replacement (an
  /// approximation: a toolbar's push is filmed on the simulator only).
  GlassBarTransitionSpec get pushSpec => _navigation
      ? GlassBarTransitionSpec.navigation
      : GlassBarTransitionSpec.standard;

  /// The tuning of a change as [page] comes or goes: every bar of a page
  /// that [crossFades] changes in place ([GlassBarTransitionSpec.crossFade]),
  /// a zooming page's navigation bar morphs with the card
  /// ([GlassBarTransitionSpec.zoom]), and a toolbar that a pop ([popping])
  /// brings back shows its items at once
  /// ([GlassBarTransitionSpec.toolbarPop]).
  GlassBarTransitionSpec specAs(
    GlassPageBarLink page, {
    required bool crossFades,
    bool popping = false,
  }) => crossFades
      ? GlassBarTransitionSpec.crossFade
      : _navigation && !page._slides
      ? GlassBarTransitionSpec.zoom
      : !_navigation && popping
      ? GlassBarTransitionSpec.toolbarPop
      : pushSpec;

  void enqueue(_Change change) {
    changes.add(change);
    rebuild();
  }

  // Whether the view builds again in its items' resolve phase.
  bool _rebuildInResolve = false;

  /// Builds the view again in this frame. While the framework builds or
  /// lays out (a page declares as it builds, maybe under the app's
  /// LayoutBuilder; the bar's own layout applies a change), marking the
  /// view would assert or wait for the next frame: the items' resolve phase
  /// marks it instead, and it builds and lays out again in the same frame.
  void rebuild() {
    final view = this.view;
    if (view == null || !view.mounted) return;
    final items = _items;
    if (items != null &&
        items.attached &&
        SchedulerBinding.instance.schedulerPhase ==
            SchedulerPhase.persistentCallbacks) {
      _rebuildInResolve = true;
      items.scheduleResolve();
      return;
    }
    view.markNeedsBuild();
  }

  /// The items' resolve phase: withdrawals still waiting apply, the pages
  /// take their title rooms, and the view builds again if a change asked
  /// for it during the frame.
  void resolve() {
    host._drainWithdrawals();
    giveRooms();
    _matchCapsules();
    if (_islandsDirty) {
      _islandsDirty = false;
      islandsView?.markNeedsBuild();
    }
    if (!_rebuildInResolve) return;
    _rebuildInResolve = false;
    final view = this.view;
    if (view != null && view.mounted) view.markNeedsBuild();
  }

  // A page's sides and runs, made once while what they are made of holds:
  // its declarations, its route and the page below, whose title names the
  // back button. Several reads a frame (the roster, the buttons, the
  // layout) share them, and so do the frames between two declarations.
  final _madeOf = Expando<_Made>();

  /// The title rooms the latest layout computed, which the pages take in
  /// the frame's resolve phase ([giveRooms]).
  List<(GlassPageBarLink, GlassTitleRoom)> pendingRooms = const [];

  /// Gives the pages the title rooms the latest layout computed.
  void giveRooms() {
    final rooms = pendingRooms;
    pendingRooms = const [];
    for (final (page, room) in rooms) {
      if (host._pages.contains(page)) page.titleRoom.value = room;
    }
  }

  /// Takes the content widths the view measured in a bar [width] wide and
  /// applies the waiting changes, each at its own time.
  void measured(
    Map<Object, double> widths,
    double width, {
    required bool rtl,
    required double navigationInset,
    required GlassBarMetrics metrics,
  }) {
    final resized =
        width != this.width ||
        rtl != this.rtl ||
        navigationInset != this.navigationInset ||
        metrics != this.metrics;
    this.width = width;
    this.rtl = rtl;
    this.navigationInset = navigationInset;
    this.metrics = metrics;
    this.widths.addAll(widths);
    if (widths[_backId] case final backWidth?) {
      if (buttons[_backId]?.back?.shown case final shown?) {
        _backTitleWidths[shown] = backWidth;
      }
    }
    final pages = host._measured(this).toList();
    final rooms = <(GlassPageBarLink, GlassTitleRoom)>[];
    prominent.clear();
    bare.clear();
    var overflowChanged = false;
    for (final page in pages) {
      final runs = this.runs(page);
      final before = _overflows[page];
      final (:layout, overflow: after) = _layoutOf(page, runs);
      page._layouts[kind] = layout;
      if (after == null) {
        _overflows.remove(page);
      } else {
        _overflows[page] = after;
      }
      if (!listEquals(before?.items, after?.items) ||
          before?.titleFolds != after?.titleFolds) {
        overflowChanged = true;
      }
      // The layout lists trailing capsules from the edge in, so a capsule
      // is found by its buttons, not by its place in [runs].
      final tinted = {
        for (final run in runs)
          for (final capsule in run)
            if (capsule.first case (final id, final button)
                when button.item is GlassBarProminentButton)
              id: _actionOf(button).enabled,
      };
      final alone = {
        for (final run in runs)
          for (final capsule in run)
            if (capsule.first case (final id, final button)
                when !(button.item?.sharesBackground ?? true))
              id,
      };
      for (final capsule in layout) {
        for (final item in capsule.items) {
          if (tinted[item.id] case final enabled?) {
            prominent[capsule.id] = enabled;
          }
          if (alone.contains(item.id)) bare.add(capsule.id);
        }
      }
      if (_navigation) {
        final room = _titleRoomOf(_overflows[page], layout);
        if (page.titleRoom.value != room) rooms.add((page, room));
      }
    }
    _overflows.removeWhere((page, _) => !pages.contains(page));
    // The overflow buttons' menus list what the layout put in them.
    if (overflowChanged) rebuild();
    // The titles are laid out in their pages, which this layout must not
    // touch: they take their room in the frame's resolve phase, and lay
    // out again in this frame.
    pendingRooms = rooms;
    final pending = List.of(changes);
    changes.clear();
    final slide = _navigation ? host._slideRule : null;
    if (slide != null || _slid) {
      // A sliding bar stands on the layout of the page that has one, and
      // on the shown page's once it stops.
      _slid = slide != null;
      motion.setLayout(
        host._now,
        (slide?.shows ?? host._shown)?._layouts[kind] ?? const [],
        animated: false,
      );
      publish();
      return;
    }
    for (final change in pending) {
      final target =
          change.page?._layouts[kind] ?? const <GlassBarCapsuleLayout>[];
      if (change.fromEmpty) {
        motion.setLayout(change.time, const [], animated: false);
      }
      motion.setLayout(
        change.time,
        target,
        animated: change.spec != null,
        transition: change.spec,
      );
      if (!_navigation) {
        _islandsHeadTo(
          target,
          change.fromEmpty ? null : change.spec,
          change.time,
        );
      }
    }
    if (pending.isEmpty && resized) {
      final layout = host._shown?._layouts[kind] ?? const [];
      motion.setLayout(host._now, layout, animated: false);
      if (!_navigation) _islandsHeadTo(layout, null, host._now);
    }
    if (_navigation && host._swiped != null) host._drift();
    publish();
  }

  /// Runs the changes of the bar's islands on the bar's transitions, and
  /// nothing else of the frame on them.
  final islands = GlassContainerController();

  /// The builder of the bar's islands, which the bar marks once it has
  /// measured and moved them.
  Element? islandsView;

  // Whether the islands build again in the items' resolve phase.
  bool _islandsDirty = false;

  // The tints the islands last took: a change of the theme's colors cuts
  // them, as it did the bar's capsules.
  (Color, Color)? _islandTints;

  /// The prominent and disabled tints of the islands at [context].
  (Color, Color) islandTintsAt(BuildContext context) {
    final tints = (tintAt(context), disabledTintAt(context));
    if (_islandTints != null && _islandTints != tints) islands.cut();
    _islandTints = tints;
    return tints;
  }

  /// The tint of a prominent item at [context].
  Color tintAt(BuildContext context) =>
      GlassTheme.tintOf(context, color: itemStyleOf(context)?.prominentColor);

  /// The tint of a disabled prominent item at [context].
  static Color disabledTintAt(BuildContext context) =>
      GlassDynamicColor.resolve(GlassColors.systemGray4, context);

  // Builds the islands again in this frame, as [rebuild] builds the view:
  // in the items' resolve phase while the framework builds or lays out.
  void _rebuildIslands() {
    final items = _items;
    if (items != null &&
        items.attached &&
        SchedulerBinding.instance.schedulerPhase ==
            SchedulerPhase.persistentCallbacks) {
      _islandsDirty = true;
      items.scheduleResolve();
      return;
    }
    islandsView?.markNeedsBuild();
  }

  /// The capsules the bar's islands stand at.
  List<GlassBarCapsuleLayout> islandLayout = const [];

  /// Each item's slice of its capsule in [islandLayout], where its island
  /// stands, in the bar's coordinates.
  Map<Object, Rect> islandSlices = const {};

  /// The islands' generation: a change in place gives the bar new islands,
  /// so every island goes and every one comes, the ones of items both
  /// layouts have included, and no glass moves between them.
  int islandsEpoch = 0;

  // The islands head to [layout] on the change [spec] times from [time],
  // or at once with none. A change that moves no island cuts what it does
  // change, a capsule's tint as its button turns on or off, as the bar's
  // capsules did. One that no item survives starts when a group that comes
  // or goes in place does, the others when a capsule's frame moves (bars
  // passport, "Spec - per-segment transitions").
  void _islandsHeadTo(
    List<GlassBarCapsuleLayout> layout,
    GlassBarTransitionSpec? spec,
    double time,
  ) {
    final slices = {
      for (final capsule in layout)
        for (final (item, slice) in _slicesOf(capsule)) item: slice,
    };
    final moves =
        !mapEquals(slices, islandSlices) ||
        !listEquals(
          [for (final capsule in layout) capsule.id],
          [for (final capsule in islandLayout) capsule.id],
        );
    final survives = islandSlices.keys.any(slices.containsKey);
    islandLayout = layout;
    islandSlices = slices;
    if (spec == null || !moves && !spec.inPlace) {
      _islandsCut();
      return;
    }
    if (spec.inPlace) islandsEpoch++;
    islands.animate(
      change: GlassContainerChange(
        matches: !spec.inPlace,
        cutsUnmatchedInserts: spec.appearsAtOnce,
        delay: math.max(
          0,
          time + (survives ? spec.frameDelay : spec.segmentDelay) - host._now,
        ),
      ),
      animation: spec.inPlace ? spec.frameAnimation : null,
    );
    _rebuildIslands();
  }

  void _islandsCut() {
    islands.cut();
    _rebuildIslands();
  }

  // A page's capsules and what its overflow menu holds, from the bar's
  // measures; it writes nothing.
  ({List<GlassBarCapsuleLayout> layout, _Overflow? overflow}) _layoutOf(
    GlassPageBarLink page,
    List<List<List<(Object, _Button)>>> runs,
  ) {
    final gaps = _made(page).gaps;
    List<GlassBarCapsuleSpec> specs(List<List<(Object, _Button)>> run) => [
      for (final capsule in run)
        GlassBarCapsuleSpec(spaceBefore: gaps[capsule.first.$1] ?? 0, [
          for (final (id, button) in capsule)
            GlassBarButtonSpec(
              id,
              button.kind == GlassBarButtonKind.back
                  ? _backLabelWidth(widths[id] ?? 0, button.back!)
                  : widths[id] ?? 0,
              button.kind,
            ),
        ]),
    ];
    if (runs.isEmpty) return (layout: const [], overflow: null);
    var leading = specs(runs.first);
    var trailing = runs.length > 1
        ? specs(runs.last)
        : const <GlassBarCapsuleSpec>[];
    var center = [for (var i = 1; i < runs.length - 1; i++) specs(runs[i])];
    _Overflow? overflowed;
    final more = _moreIdOf(page);
    final moreSpec = GlassBarButtonSpec(
      more,
      widths[more] ?? 0,
      GlassBarButtonKind.icon,
    );
    List<int> priorities(List<List<(Object, _Button)>> run) => [
      for (final capsule in run)
        for (final (_, button) in capsule)
          (button.item?.visibilityPriority ?? GlassBarItemPriority.normal)
              .value,
    ];
    // The buttons that stand in a capsule of their own.
    Set<Object> apart(Iterable<List<(Object, _Button)>> capsules) => {
      for (final capsule in capsules)
        for (final (id, button) in capsule)
          if (button.item case final item?
              when item is GlassBarProminentButton || !item.sharesBackground)
            id,
    };
    if (!_navigation) {
      final overflow = overflowGlassToolbar(
        leading: leading,
        center: center,
        trailing: trailing,
        priorities: [
          priorities(runs.first),
          for (var i = 1; i < runs.length - 1; i++) priorities(runs[i]),
          if (runs.length > 1) priorities(runs.last) else const <int>[],
        ],
        more: moreSpec,
        width: width,
        leadingInset: sideInset,
        trailingInset: sideInset,
        metrics: metrics,
        apart: apart(runs.expand((run) => run)),
      );
      if (overflow.more) {
        leading = overflow.leading;
        center = overflow.center;
        trailing = overflow.trailing;
        overflowed = (
          items: overflow.overflowed,
          more: true,
          titleMenu: false,
          titleFolds: false,
          truncatedTitle: null,
        );
      }
    }
    if (_sides(page) case final sides? when _mayOverflow(page)) {
      final declaration = page._declaration!;
      final titleMenu = declaration.titleMenu != null;
      // A plain title's own width moves no item: only that the row has one
      // counts.
      final natural = !declaration.titled
          ? 0.0
          : titleMenu
          ? page.titleBox?.getMaxIntrinsicWidth(double.infinity) ?? 0
          : glassBarTitleMinWidth;
      final overflow = overflowGlassNavigationBar(
        fixed: specs(sides.fixed),
        leading: specs(sides.leading),
        trailing: trailing,
        leadingPriorities: priorities(sides.leading),
        trailingPriorities: priorities(sides.trailing),
        more: moreSpec,
        width: width,
        leadingInset: sideInset,
        trailingInset: sideInset,
        metrics: metrics,
        title: natural,
        titleKind: titleMenu ? GlassBarTitleKind.menu : GlassBarTitleKind.text,
        regularWidth: declaration.regularWidth,
        apart: apart(sides.trailing),
      );
      leading = overflow.leading;
      trailing = overflow.trailing;
      overflowed = (
        items: overflow.overflowed,
        more: overflow.more,
        titleMenu: titleMenu,
        titleFolds: titleMenu && natural > 0 && overflow.title <= 0,
        truncatedTitle: titleMenu && overflow.title < natural
            ? overflow.title
            : null,
      );
    }
    return (
      layout: layoutGlassBar(
        leading: leading,
        trailing: trailing,
        center: center,
        width: width,
        top: 0,
        leadingInset: sideInset,
        trailingInset: sideInset,
        metrics: metrics,
        rtl: rtl,
      ),
      overflow: overflowed,
    );
  }

  double _backLabelWidth(double built, _Back back) {
    final shown = back.shown;
    if (shown == null) return 0;
    final width = _backTitleWidths[shown] ?? built;
    return math.max(
      0,
      width -
          metrics.backChevronInset -
          metrics.backChevronWidth -
          metrics.backChevronGap -
          metrics.backTrailingPadding,
    );
  }

  /// The space between an inline title and the capsules beside it
  /// (`titleControlPadding`).
  static const double _titleControlPadding = 12;

  // The room of a page's title in [layout]: none once the bar has
  // overflowed for a plain title, or a title with a menu has none left;
  // a title with a menu truncated keeps only its width of it.
  GlassTitleRoom _titleRoomOf(
    _Overflow? overflow,
    List<GlassBarCapsuleLayout> layout,
  ) {
    if (overflow != null &&
        (overflow.titleFolds || (overflow.more && !overflow.titleMenu))) {
      return (start: sideInset, end: sideInset);
    }
    final room = _roomOf(layout);
    final title = overflow?.truncatedTitle;
    if (title == null || room.end - room.start <= title) return room;
    return rtl
        ? (start: room.end - title, end: room.end)
        : (start: room.start, end: room.start + title);
  }

  GlassTitleRoom _roomOf(List<GlassBarCapsuleLayout> layout) {
    const padding = _titleControlPadding;
    var start = sideInset;
    var end = width - sideInset;
    for (final capsule in layout) {
      final leading = capsule.segment == GlassBarSegment.leading;
      if (leading != rtl) {
        start = math.max(start, capsule.rect.right + padding);
      } else {
        end = math.min(end, capsule.rect.left - padding);
      }
    }
    return (start: start, end: end);
  }

  void publish() {
    _menuCapsules = _menuCapsulesNow();
    final fade = this.fade?.value ?? 1;
    final press = motion.press;
    if (press == null) pressed = null;
    final joined = <GlassBarCapsuleFrame>[];
    final apartFrames = <GlassBarCapsuleFrame>[];
    for (final capsule in motion.capsules) {
      (capsule.apart ? apartFrames : joined).add(capsule);
    }
    void write(
      List<ValueNotifier<GlassFrame>> pool,
      List<GlassBarCapsuleFrame> frames,
    ) {
      for (var i = 0; i < pool.length; i++) {
        if (i >= frames.length) {
          pool[i].value = const GlassFrame(rect: Rect.zero, opacity: 0);
          continue;
        }
        final frame = frames[i];
        final placed = GlassFrame(rect: frame.rect);
        final lifted = frame.id == pressed
            ? press?.pressing(placed) ?? placed
            : placed;
        final flown = _flown[frame.id];
        final rect = flown ?? lifted.rect!;
        drawnCapsules[frame.id] = rect;
        pool[i].value = GlassFrame(
          rect: rect,
          restingSize: frame.rect.size,
          scaleX: lifted.scaleX,
          scaleY: lifted.scaleY,
          glow: lifted.glow,
          opacity:
              _menuCapsules.contains(frame.id) ||
                  bare.contains(frame.id) ||
                  _taken.contains(frame.id)
              ? 0
              : flown != null
              ? fade
              : frame.opacity * fade,
          tint: switch (prominent[frame.id]) {
            true => tint,
            false => disabledTint,
            null => null,
          },
        );
      }
    }

    drawnCapsules.clear();
    write(container, joined);
    write(apart, apartFrames);
    itemFrames.clear();
    for (final frame in motion.items) {
      itemFrames[frame.id] = frame;
    }
    items?.moved();
    frames.notify();
    final ids = {for (final f in motion.items) f.id};
    // A new item joins the roster; one that has left drops from it.
    if (joined.length > container.length ||
        apartFrames.length > apart.length ||
        !built.containsAll(ids) ||
        built.difference(ids).difference(measuredIds).isNotEmpty) {
      rebuild();
    }
  }
}

/// Tells the bar's zones that its items moved.
final class _Frames() implements Listenable {
  final List<VoidCallback> _listeners = [];

  @override
  void addListener(VoidCallback listener) => _listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  void notify() {
    for (final listener in List.of(_listeners)) {
      listener();
    }
  }
}

// A navigation bar's sides: the leading capsules that always stay, the
// page's own leading capsules and the trailing ones.
typedef _Sides = ({
  List<List<(Object, _Button)>> fixed,
  List<List<(Object, _Button)>> leading,
  List<List<(Object, _Button)>> trailing,
});

// A page's sides and runs with what they were made from.
final class _Made(
  final List<Object?> from,
  final _Sides? sides,
  final List<List<List<(Object, _Button)>>> runs,
  // The room fixed spacers leave before capsules, by their first button.
  final Map<Object, double> gaps,
);
