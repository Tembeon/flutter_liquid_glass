part of 'bar.dart';

// What takes the bar from where it stands to where it stands next
// ([_Bar._go]).
sealed class _Step() {}

// The bar is [by] wider, and its items stand [inwards] further in from its
// sides: its capsules stand in [layout] at once, those that leave where their
// end of the bar takes them, and a change in the same frame starts from there.
final class _Widened(
  final double by,
  final double inwards,
  final List<GlassBarCapsuleLayout> layout,
) extends _Step {}

// The capsules of the shown layout go [by] at once, on their way.
final class _Carried(final Offset by) extends _Step {}

// A change of the bar waiting for the layout it heads to.
final class _Change(
  // The page whose layout the bar heads to; null is an empty bar.
  final GlassPageBarLink? page,
  final double time,
  // Null snaps.
  final BarTransition? spec, {
  // The bar starts empty: the page's groups appear in place.
  final bool fromEmpty = false,
  // The page's search turned: what comes in place comes from where it
  // would stand in the configuration the search leaves.
  final bool searchTurn = false,
}) extends _Step {
  // The same change, to [page].
  _Change to(GlassPageBarLink? page) => _Change(
    page,
    time,
    spec,
    fromEmpty: fromEmpty,
    searchTurn: searchTurn,
  );
}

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
  _Button.item(
    this.page,
    this.item,
    this.kind, {
    this.fills = false,
    this.fitted = false,
    this.look,
  }) : back = null;
  _Button.back(this.page, _Back this.back)
    : item = null,
      kind = GlassBarButtonKind.back,
      look = null,
      fills = false,
      fitted = false;

  // The page that gives it.
  final GlassPageBarLink page;
  final GlassBarItem? item;
  final _Back? back;
  final GlassBarButtonKind kind;

  // Whether its capsule takes the room the bar leaves it: a title item or a
  // search field.
  final bool fills;

  // Whether a title item takes of that room what its content needs.
  final bool fitted;

  // Whether it is laid out in every frame as wide as its capsule has it: while
  // that changes, what stands at an end of it stays at that end, and what
  // stands in the middle stays in the middle.
  bool get follows => fills && !fitted;

  // What draws it, or null for the look of its bar: a toolbar's item in a
  // column keeps the toolbar's.
  final GlassBarLook? look;

  // Whether it gives up its padding, as its item asks.
  bool get unpadded => item?.removesPadding ?? false;

  // What the app says of it in its hint, or null for nothing.
  String? get tooltip => switch (item) {
    GlassBarButton(:final tooltip) => tooltip,
    null => back?.tooltip,
    _ => null,
  };

  // Whether it is a toolbar's search field.
  bool get field => kind == GlassBarButtonKind.field;
}

final class _Back({
  // The previous page title the page gives.
  required final String? title,
  // The page below's name.
  required final String? below,
  required final GlassBackButtonDisplayMode mode,
  required final String? tooltip,
  // Whether a title has room beside the chevron, as it has none in a column.
  required final bool roomForTitle,
  required final VoidCallback onPressed,
}) {
  // What the button shows beside its chevron: only a previous page title
  // the page gives. On an iPhone UIKit 27.2 draws the chevron alone in
  // every mode whatever the page below is called; a short given title
  // showed beside it on iOS 27.0 (bars passport, back button).
  String? get shown =>
      roomForTitle && mode == GlassBackButtonDisplayMode.title ? title : null;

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

// A page's search close button.
const Object _closeId = 'glass.close';

Object _closeIdOf(GlassPageBarLink page) => (_closeId, page);

// The capsules of a toolbar's search field and of its close button keep one
// identity across the search's configurations and across pages: they pair
// by it, never by where they stand.
const Object _fieldCapsuleId = 'glass.search';
const Object _closeCapsuleId = 'glass.search.close';

// What makes a back button as wide as it is.
typedef _BackLook = ({
  String? title,
  String? font,
  GlassTextTheme? texts,
  TextStyle? style,
  bool bold,
  bool built,
});

// One bar of a host: its motion, the changes waiting for their layouts,
// its glass and the buttons its view builds.
final class _Bar(final GlassBarHost host, final GlassBarKind kind) {
  late final BarItemMotion motion = BarItemMotion(
    spec: pushSpec,
    clock: host._clock,
  );

  // Only the navigation bar fades for a stacked search.
  ValueListenable<double>? get fade =>
      kind == GlassBarKind.navigation ? host._stand.opacity : null;

  late final MotionSelection<Object?> _steps = motion.select<Object?>(
    (_) => null,
    equals: (_, _) => false,
  );
  final List<_Change> changes = [];
  final Map<Object, BarItemFrame> itemFrames = {};
  final Map<Object, double> widths = {};

  // The size of each filling item's content: its rect in the layout of the
  // page that declares it, which it keeps while it leaves.
  final Map<Object, Size> _fillSizes = {};

  /// The size [item], which fills its capsule, lays its content out at: where
  /// it is drawn now if it [_Button.follows] that, else where its capsule
  /// settles.
  Size fillSizeOf(Object item) {
    final button = buttons[item];
    if (button?.follows ?? false) {
      if (itemFrames[item] case final frame?) return sizeOf(frame);
    }
    if (_fillSizes[item] case final rest?) return rest;
    return button?.field ?? false
        ? Size(metrics.titleItemMinWidth, metrics.capsuleHeight)
        : Size(_leastTitleWidthOf(button), metrics.buttonHeight);
  }

  // The room each fitted title item was last measured in, which its content
  // keeps while it leaves.
  final Map<Object, double> _fitRooms = {};

  /// What the bar lays the content of [item], which fills its capsule, out in.
  BoxConstraints contentRoomOf(Object item) => switch (_fitRooms[item]) {
    final room? when buttons[item]?.fitted ?? false => BoxConstraints(
      minHeight: metrics.buttonHeight,
      maxHeight: metrics.buttonHeight,
      maxWidth: room,
    ),
    _ => BoxConstraints.tight(fillSizeOf(item)),
  };

  /// The size the item of [frame] is laid out at.
  Size sizeOf(BarItemFrame frame) => switch (buttons[frame.id]) {
    _Button(field: true) => frame.drawn,
    final _Button button when button.follows => Size(
      math.max(
        frame.drawn.width,
        math.min(frame.size.width, _leastTitleWidthOf(button)),
      ),
      frame.drawn.height,
    ),
    _ => frame.size,
  };

  // The fitted title items whose content takes all the room there is, as one
  // that expands does.
  final Set<Object> _expanded = {};

  // The least room the content of [button], a title item, has.
  double _leastTitleWidthOf(_Button? button) =>
      _titleContentIn(metrics.titleItemMinWidth, button, metrics);

  // The room for the content of [button], a title item, in a capsule [width]
  // wide.
  static double _titleContentIn(
    double width,
    _Button? button,
    GlassBarMetrics metrics,
  ) => button?.unpadded ?? false
      ? width
      : math.max(0, width - 2 * metrics.capsulePadding);

  /// How much wider the search field [item] comes to rest in the layout than it
  /// is drawn now.
  double growthOf(Object item) => switch (_fillSizes[item]) {
    final rest? => rest.width - fillSizeOf(item).width,
    null => 0,
  };

  final Map<_BackLook, double> _backWidths = {};

  // A back button is as wide as its page's bar draws it: by its title, and by
  // what the app builds of it.
  static _BackLook _backIn(GlassBarLook? look, String? title) => (
    title: title,
    font: look?.theme?.fontFamily,
    texts: look?.theme?.textTheme,
    style: look?.itemStyle?.textStyle,
    bold: look?.traits.boldText ?? false,
    built: look?.itemStyle?.builder != null,
  );

  // The buttons the bar knows, by identity; a leaving one keeps its last.
  final Map<Object, _Button> buttons = {};

  /// The covered pages whose contents the view keeps ([_Contents]).
  Set<GlassPageBarLink> coveredPages = const {};

  Set<Object> built = const {};
  Set<Object> measuredIds = const {};

  // Those of each page the bar measures, the one it shows first.
  List<Set<Object>> _pageIds = const [];

  /// The items of the page that has [item], the one the bar shows before the
  /// others; null for an item on its way out, which no page it measures has.
  Set<Object>? pageItemsOf(Object item) =>
      _pageIds.where((ids) => ids.contains(item)).firstOrNull;

  // The items that take input: those of the pages it measures but one whose
  // bar only slides out of the way.
  Set<Object> reachableIds = const {};
  double width = 0;
  bool rtl = false;
  Element? view;

  GlassBarLook? _lookOf(GlassPageBarLink? page) => switch (kind) {
    GlassBarKind.navigation => page?._declaration?.look,
    GlassBarKind.toolbar => page?._toolbarLook,
    GlassBarKind.column => page?._column?.look,
  };

  // What draws the item [id]: its own look, else the bar's.
  GlassBarLook? _lookIn(Object id) => buttons[id]?.look ?? look;

  // The look the bar wore at its last layout.
  GlassBarLook? _worn;

  /// What the bar draws its items with: the look of the page its last
  /// change heads to, else of the page it shows, else the one it wore last.
  /// The items take a page's look as its change starts; the glass of their
  /// capsules changes on the change's spring.
  GlassBarLook? get look {
    for (final change in changes.reversed) {
      if (_lookOf(change.page) case final look?) return look;
    }
    final slide = _navigation ? host._stand.rule : null;
    return _lookOf(slide?.shows ?? host._shown) ?? _worn;
  }

  /// The tint of the capsule of [id] when it is prominent: its own, adjusted
  /// as `GlassTheme.tintOf` adjusts the theme's, else its look's.
  Color? prominentTintOf(BuildContext context, Object id) =>
      switch (buttons[id]?.item) {
        GlassBarButton(:final tint?) => GlassTheme.tintOf(context, color: tint),
        _ => _lookIn(id)?.tint,
      };

  // The frames follow the motion while the bar's items are on screen.
  _RenderBarItems? get items => _items;
  _RenderBarItems? _items;
  set items(_RenderBarItems? items) {
    if (_items == null && items != null) _steps.addRenderListener(publish);
    if (_items != null && items == null) _steps.removeRenderListener(publish);
    _items = items;
  }

  bool get _navigation => kind == GlassBarKind.navigation;

  // Whether its groups stand under one another, down iPhone Duo's column.
  bool get _column => kind == GlassBarKind.column;

  // The search [page]'s toolbar has in this bar.
  _PageSearch? _searchOf(GlassPageBarLink page) =>
      kind == GlassBarKind.toolbar ? page._search : null;

  // Whether the bar stood on a sliding page's layout at its last layout.
  bool _slid = false;

  /// What the overflow button is read as, in the view's language.
  String moreLabel = 'More';

  /// What a search's close button is read as, in the view's language, where
  /// its page gives no label of its own.
  String closeLabel = 'Close';

  // What each page's bar has no room for: the items, by identity, in the
  // order of its overflow menu; for a navigation bar, whether the title's
  // menu heads that menu, its title having no room left, and the width a
  // title with a menu truncates to.
  final Map<GlassPageBarLink, _Overflow> _overflows = {};

  // The capsule [item] stands in, or stood in as it left it for good under a
  // menu that still closes into it.
  BarCapsuleFrame? _capsuleOf(Object item) {
    if (motion.capsuleOf(item) case final capsule?) return capsule;
    final left = _leftOf[item]?.capsule;
    return left == null
        ? null
        : motion.capsules
              .where((each) => each.id == left && !each.leaving)
              .firstOrNull;
  }

  // The capsule a look of [item]'s is of: the one a zoom still draws as the
  // item fades out of it, or else the one the item stands in.
  BarCapsuleFrame? _lookCapsuleOf(Object item) =>
      _inputs[item]?.zoomsFrom ?? _capsuleOf(item);

  // The items of the capsules a presentation holds, which it draws: the view
  // builds again to give it one that joined them.
  Set<Object> _heldAlong = const {};

  // The capsule each item a menu holds stands in, or stood in as it left it for
  // good, and where in it.
  final Map<Object, ({Object capsule, Alignment at})> _leftOf = {};

  // The items a presentation has taken over, whose capsules hide: those
  // whose zone's source an open menu holds, or whose zoom source a page or
  // sheet zoomed out of the item holds.
  Set<Object> _heldItems = const {};

  Set<Object> _heldItemsNow() {
    final zones = this.zones;
    if (zones == null) return const {};
    final standing = {for (final frame in motion.items) frame.id};
    return {
      for (final item in standing)
        if (zones.isSourceHidden(item) || _zoomHolds(item)) item,
      for (final item in _heldItems.difference(standing))
        if (zones.isSourceHidden(item) && _capsuleOf(item) != null) item,
    };
  }

  bool _zoomHolds(Object item) => _inputs[item]?.zoomHeld ?? false;

  // A presentation took or let go of an item's zone or zoom source: the
  // capsule hides or shows in the same frame, and leaves at once if a
  // change of layout takes it out in that frame. The view builds again to
  // say whether the item's menu is open.
  void _heldChanged() {
    final held = _heldItemsNow();
    if (setEquals(held, _heldItems)) return;
    _heldItems = held;
    _endHandOver();
    _leaveAtOnce();
    if (items != null) publish();
    _islandsCut();
    rebuild();
  }

  // A menu took hold of a capsule, or let go of one: nothing changes hands any
  // longer.
  void _endHandOver() {
    motion.endHandOver();
    _glassKept.clear();
  }

  // The glass a presentation draws leaves at once, and with it that of [gone].
  void _leaveAtOnce({List<GlassBarCapsuleLayout> gone = const []}) {
    islands.leavesAtOnce = {
      for (final capsule in islandLayout)
        if (_isHeld(capsule))
          for (final item in capsule.items)
            islandIdentityOf(capsule, item.id).$1,
      for (final capsule in gone)
        for (final item in capsule.items) _ownIdentityOf(capsule, item.id),
    };
  }

  // The key of [item] where it stands alone in its capsule of the islands'
  // layout: its island takes the key's identity in the host's namespace. An
  // item with no glass ([hasGlass]) has no island, so nothing takes its key.
  LocalKey? _loneKeyOf(Object item) {
    if (host._shown?._coveredByForeign ?? false) return null;
    final key = _explicitKeyOf(item);
    if (key == null) return null;
    final place = _placeOf(item);
    if (place == null || place.items.length != 1) return null;
    return hasGlass(item) ? key : null;
  }

  // The capsule of the islands' layout [item] stands in, null for an item
  // on its way out of the bar.
  GlassBarCapsuleLayout? _placeOf(Object item) {
    for (final capsule in islandLayout) {
      if (capsule.items.any((each) => each.id == item)) return capsule;
    }
    return null;
  }

  /// The identity [item]'s island in [capsule] morphs by, and its namespace:
  /// a keyed item alone in its capsule takes its key's in the host's
  /// namespace, so glass of a page under the same id flies into it and out
  /// of it; any other takes one of the bar's own, new with each
  /// [epochOf], in its container's, as does every item under a page that is
  /// not a glass page: the page that comes over that takes the keys.
  (Object, MotionNamespace?) islandIdentityOf(
    GlassBarCapsuleLayout capsule,
    Object item,
  ) => switch (_loneKeyOf(item)) {
    final key? => (_keyIdentityOf(key), host.namespace),
    null => (_ownIdentityOf(capsule, item), null),
  };

  static Object _keyIdentityOf(LocalKey key) => switch (key) {
    ValueKey<Object?>(:final value?) => value,
    _ => key,
  };

  Object _ownIdentityOf(GlassBarCapsuleLayout capsule, Object item) =>
      (epochOf(item), capsule.segment, item);

  /// Whether [item]'s identity draws elsewhere: glass of a page holds the
  /// key of an item alone in its capsule, whose island draws none, and its
  /// glyph hides with it.
  bool identityElsewhere(Object item) =>
      _loneKeyOf(item) != null && (_inputs[item]?.island.isElsewhere ?? true);

  /// Whether a presentation has taken over the capsule [item] stands in: a
  /// menu of one of its items, or a page or sheet zoomed out of one, which
  /// draws the capsule itself while it holds it.
  bool inHeldCapsule(Object item) {
    if (_heldItems.isEmpty) return false;
    if (_placeOf(item) case final place?) return _isHeld(place);
    // An item on its way out goes with the capsule it leaves.
    final capsule = _capsuleOf(item)?.id;
    return capsule != null &&
        _heldItems.any((held) => _capsuleOf(held)?.id == capsule);
  }

  // The unions a presentation draws in the bar's place, with the items of each.
  Map<_CapsuleUnion, Set<Object>> _heldUnions = const {};

  /// Has the islands draw nothing of those of [unions], each with its items,
  /// that a presentation has taken over ([inHeldCapsule]), nor of one it took
  /// over that a change has emptied since: the presentation draws on for that
  /// one too, so its glass goes nowhere.
  void hideHeldUnions(Map<_CapsuleUnion, Set<Object>> unions) {
    _heldUnions = {
      for (final MapEntry(key: union, value: items) in _heldUnions.entries)
        if (!unions.containsKey(union) && items.any(_heldItems.contains))
          union: items,
      for (final MapEntry(key: union, value: items) in unions.entries)
        if (items.any(inHeldCapsule)) union: items,
    };
    islands.hiddenUnions = {..._heldUnions.keys};
  }

  /// How much of [item] the bar draws itself: none while a presentation holds
  /// its capsule, and a part of it while it goes over to a menu whose capsule
  /// it came into, or comes back from one.
  double shareOf(Object item) =>
      motion.handedOf(item) ??
      (inHeldCapsule(item) || _goesWithZoom(item) ? 0 : 1);

  // Whether what still zooms back into an item from the page before draws
  // [item], as it does the capsule both fade out of ([_ItemInput.zoomsFrom]).
  bool _goesWithZoom(Object item) => _inputs.values.any(
    (input) => switch (input.zoomsFrom) {
      final from? when motion.fadesOut(input.id) =>
        item == input.id || motion.capsuleOf(item)?.id == from.id,
      _ => false,
    },
  );

  /// Whether [item] paints though a zoom that holds it draws it: the bar may
  /// have built it for that, and only what has painted dissolves into what the
  /// next page shows.
  bool paintsUnseen(Object item) => _zoomHolds(item) && dissolves(item);

  // A change at [time] took items into the capsule a menu holds, or out of it.
  void _handOver(double time) {
    if (!_heldItems.any(menuShows)) return;
    for (final item in itemFrames.keys) {
      final held = inHeldCapsule(item);
      if (held != _heldAlong.contains(item)) {
        motion.handOver(time, item, toBar: !held);
      }
    }
  }

  // How present the glass of each item's menu was in its capsule as the bar
  // last changed under the menu.
  final Map<Object, double> _glassKept = {};

  void _keepGlass() {
    for (final item in _heldItems.where(menuShows)) {
      _glassKept[item] = menuGlassPresence(item);
    }
  }

  /// How present the glass is that the menu of [item] draws of its capsule: it
  /// comes in with a capsule on its way in, and one already there stays as the
  /// item goes to another capsule under the menu.
  double menuGlassPresence(Object item) => switch (_capsuleOf(item)) {
    null => 0,
    BarCapsuleFrame(leaving: true, apart: true, :final opacity) => opacity,
    BarCapsuleFrame(leaving: true) => itemFrames[item]?.presence ?? 0,
    BarCapsuleFrame(:final opacity) => math.max(
      opacity,
      _glassKept[item] ?? 0,
    ),
  };

  /// The items the look of [item]'s capsule draws, with their centers in it:
  /// those of the capsule ([capsuleItems]), and in a menu's those that go over
  /// to the bar.
  List<(Object, Offset)> lookItems(Object item) {
    final items = capsuleItems(item);
    final capsule = _lookCapsuleOf(item);
    if (capsule == null || !menuShows(item)) return items;
    final origin = capsule.rect.topLeft + Offset(0, rowTop);
    return [
      ...items,
      for (final id in motion.handed)
        if (itemFrames[id] case final frame?
            when !items.any((each) => each.$1 == id))
          (id, frame.center - origin),
    ];
  }

  // Whether a presentation draws [capsule] in the bar's place: one that holds
  // an item in it, or a menu of an item that has left it since, as one whose
  // row puts the bar in another mode. The menu closes into the capsule that
  // stays.
  bool _isHeld(GlassBarCapsuleLayout capsule) =>
      capsule.items.any((each) => _heldItems.contains(each.id)) ||
      _heldItems.any(
        (held) =>
            (zones?.isSourceHidden(held) ?? false) &&
            _placeOf(held) == null &&
            _capsuleOf(held)?.id == capsule.id,
      );

  /// Whether what [item] shows on one page dissolves into what it shows on the
  /// next: a title item, as wide as its capsule, and every item where the bar
  /// cross-fades with its page. The next look of any other stands whole at
  /// once.
  bool dissolves(Object item) =>
      (buttons[item]?.fills ?? false) ||
      (changes.lastOrNull?.spec ?? motion.spec).inPlace;

  // Whether [item] is a button on its way from what it showed to what its page
  // has it show now ([redraw]).
  bool _redraws(Object item) => !dissolves(item) && motion.turnOf(item) != null;

  /// How far what the item of [frame] shows stands from the middle of its box:
  /// while a change stretches the box, it stands against the leading edge of
  /// it, as wide as it is laid out.
  ///
  /// A title item's stands where it comes to rest, as far as the box reaches:
  /// it stays where the capsule keeps the edge it is at, or its middle. One
  /// that takes all the room there is stands in the middle of the box, since
  /// what it shows may be anywhere in it. NEAR: ours, a `titleView` of iOS's
  /// that changes its width is not captured.
  ///
  /// A button that dissolves into what it shows now on its page stands there
  /// too, over what it showed ([redraw]).
  Offset _aside(BarItemFrame frame) {
    final BarItemFrame(:id, :center, :size, :drawn, :scale) = frame;
    if (_redraws(id)) return Offset.zero;
    if (buttons[id]?.fills ?? false) {
      if (_expanded.contains(id)) return Offset.zero;
      final spare = (drawn.width - sizeOf(frame).width).abs() / 2 * scale;
      final rest = motion.restOf(id) ?? center;
      return Offset((rest - center).dx.clamp(-spare, spare), 0);
    }
    return Offset(
          (rtl ? drawn.width - size.width : size.width - drawn.width) / 2,
          (size.height - drawn.height) / 2,
        ) *
        scale;
  }

  /// Whether [item]'s capsule stands on glass of the bar's.
  bool hasGlass(Object item) => buttons[item]?.item?.sharesBackground ?? true;

  /// The glass of [item]'s capsule: the bar's, tinted under a prominent item,
  /// which stands alone in it.
  Glass glassOf(BuildContext context, Object item) {
    final look = _lookIn(item);
    final glass = look?.glass ?? const Glass.regular();
    return switch (buttons[item]) {
      final button? && _Button(item: GlassBarButton(prominent: true)) =>
        glass.withTint(
          _actionOf(button).enabled
              ? prominentTintOf(context, item)
              : look?.disabledTint,
        ),
      _ => glass,
    };
  }

  /// The metrics of the page [item] is of, whose glass its capsule is of too.
  GlassBarMetrics metricsOf(Object item) => _lookIn(item)?.metrics ?? metrics;

  // The corner radius of [item]'s capsule, [size] large in the bar, drawn over
  // [rect].
  double _cornerRadiusIn(Rect rect, Object item, Size size) => size.isEmpty
      ? rect.shortestSide / 2
      : metricsOf(item).cornerRadiusOf(size) *
            rect.shortestSide /
            size.shortestSide;

  /// What draws the body of [item]'s capsule in the place of its glass, or
  /// null for the glass.
  _CapsuleBody? bodyOf(BuildContext context, Object item) {
    final look = _lookIn(item);
    return switch (look?.capsuleBuilder) {
      final builder? => _CapsuleBody(
        builder,
        look: look!,
        glass: glassOf(context, item),
        isProminent: switch (buttons[item]?.item) {
          GlassBarButton(:final prominent) => prominent,
          _ => false,
        },
        isSearchField: buttons[item]?.item is GlassBarSearchItem,
      ),
      null => null,
    };
  }

  /// Whether the menu of [item] shows.
  bool menuShows(Object item) => zones?.isSourceHidden(item) ?? false;

  /// Where in the capsule of [item] the middle of the look lies that the
  /// item's menu draws of it, which has [source] of the capsule. The menu keeps
  /// the capsule it took, and carries it along with the item, until it closes
  /// into the one that is there by then: an item that changed capsules under
  /// the menu, or whose capsule took or lost another, stays where it stands in
  /// the look.
  Offset menuLookMiddle(
    Object item,
    BarCapsuleFrame capsule,
    MenuSource source,
  ) {
    final frame = itemFrames[item];
    final zone = zoneRectOf(item);
    if (frame == null || zone == null || source.body.isEmpty) {
      return capsule.rect.size.center(Offset.zero);
    }
    // The zone is as thick as every other, however long its item is by now.
    final scale = _column
        ? zone.width / source.body.width
        : zone.height / source.body.height;
    return frame.center -
        capsule.rect.topLeft -
        (source.body.center - source.shape.center) * scale;
  }

  /// What a menu of [item] grows out of, in [overlay]'s coordinates: the
  /// item's zone where the bar paints it, and the capsule around it.
  MenuSource? menuSource(Object item, RenderBox overlay) {
    final capsule = _capsuleOf(item);
    final zone = zoneRectOf(item);
    if (capsule == null || zone == null) return null;
    // An item on its way out may show too little to say where it is.
    final global =
        _globalOf(item) ??
        capsuleItems(item)
            .map((each) => _globalOf(each.$1))
            .nonNulls
            .firstOrNull;
    if (global == null) return null;
    Rect place(Rect rect) {
      final placed = global(rect);
      return Rect.fromPoints(
        overlay.globalToLocal(placed.topLeft),
        overlay.globalToLocal(placed.bottomRight),
      );
    }

    final shape = place(capsule.rect.shift(Offset(0, rowTop)));
    return MenuCapsuleSource(
      capsule: shape,
      item: place(zone),
      laidOutSize: capsule.laidOutSize,
      height: metrics.buttonHeight,
      radius: metricsOf(item).capsuleCornerRadius == null
          ? null
          : _cornerRadiusIn(shape, item, capsule.rect.size),
      alone:
          capsuleItems(item)
              .where(
                (each) =>
                    capsule.leaving || !(itemFrames[each.$1]?.leaving ?? true),
              )
              .length <
          2,
      axis: _column ? Axis.vertical : Axis.horizontal,
    );
  }

  /// Where [item]'s capsule is drawn now, in global coordinates: what a page
  /// or sheet zoomed out of the item grows out of and lands in
  /// ([GlassBarButton.zoomSource]), of which [opacity] shows; null while the
  /// bar paints no zone of the item.
  SourceGeometry? capsuleGeometryOf(Object item, {required double opacity}) {
    final capsule = _lookCapsuleOf(item);
    final global = _globalOf(item);
    if (capsule == null || global == null) return null;
    final rect = global(capsule.rect.shift(Offset(0, rowTop)));
    return SourceGeometry(
      rect: rect,
      borderRadius: BorderRadius.circular(
        _cornerRadiusIn(rect, item, capsule.rect.size),
      ),
      laidOutSize: capsule.rect.size,
      opacity: opacity,
    );
  }

  // Places a rect of the bar's in global coordinates, as the bar paints
  // [item]'s zone now; null while it paints none.
  Rect Function(Rect)? _globalOf(Object item) {
    final zone = zoneRectOf(item);
    final global = zones?.sourceOf(item).geometry?.rect;
    if (zone == null || global == null || zone.isEmpty) return null;
    final sx = global.width / zone.width;
    final sy = global.height / zone.height;
    return (rect) => Rect.fromLTRB(
      global.left + (rect.left - zone.left) * sx,
      global.top + (rect.top - zone.top) * sy,
      global.left + (rect.right - zone.left) * sx,
      global.top + (rect.bottom - zone.top) * sy,
    );
  }

  /// The box [item] takes input in: its slot across the capsule's height, or
  /// across its width in a column, where the motion paints it now, without its
  /// scale; one that [_Button.follows] its capsule as wide as it is laid out.
  Rect? zoneRectOf(Object item) {
    final frame = itemFrames[item];
    if (frame == null) return null;
    final across = metrics.capsuleHeight;
    if (_column) {
      return Rect.fromCenter(
        center: frame.center,
        width: across,
        height: frame.size.height,
      );
    }
    return Rect.fromCenter(
      center: frame.center,
      width: (buttons[item]?.follows ?? false)
          ? sizeOf(frame).width
          : math.max(frame.size.width, widths[item] ?? 0),
      height: across,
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
      borderRadius: BorderRadius.circular(
        metricsOf(item).cornerRadiusOf(Size.square(metrics.capsuleHeight)),
      ),
    );
  }

  /// The zones of the items: their states, focus and the source a menu
  /// grows out of and holds. The band that shows the bar owns it.
  InputZonesController<Object>? get zones => _zones;
  InputZonesController<Object>? _zones;
  set zones(InputZonesController<Object>? value) {
    if (identical(value, _zones)) return;
    _zones?.removeListener(_heldChanged);
    _zones = value?..addListener(_heldChanged);
  }

  /// Notifies when the items' frames move.
  final frames = _Frames();

  final Map<Object, _ItemInput> _inputs = {};

  /// The input of [item], kept across builds by its identity.
  _ItemInput inputOf(Object item) =>
      _inputs.putIfAbsent(item, () => _ItemInput(item, clock: motion.clock));

  /// The page of the bar's items gives the bar to another, and their menus go
  /// with it: one that stands open at once, its capsule back in the bar before
  /// the bar goes to the other page, and one that a touch is about to open does
  /// not. One that still opens goes back into its capsule, and one on its way
  /// out, as one whose row has just opened the other page, goes on into it,
  /// whatever the item opens on that page.
  ///
  /// iOS 27.3 leaves a menu open until the end of a pop to a page whose bar has
  /// no button there, and then fades it. Here it goes as any other.
  void dropMenus() {
    var dropped = false;
    for (final input in _inputs.values) {
      if (input.menu.isArming) {
        input.menuPlace++;
        dropped = true;
      } else {
        input.menu.leaveWithPage();
      }
    }
    if (dropped) rebuild();
  }

  /// The band that owned [zones] goes, or shows another bar unless it
  /// [leaves]: the bar's zones go with it.
  void letGo(
    InputZonesController<Object> zones,
    LargeContentStage<Object> largeContent, {
    bool leaves = true,
  }) {
    if (identical(this.zones, zones)) this.zones = null;
    // A column the window has again stands as the page then has it.
    if (_column) width = 0;
    for (final input in _inputs.values) {
      if (identical(input._zones, zones)) input.detach(leaves: leaves);
      input.leaveLargeContent(largeContent);
    }
  }

  /// Forgets the input of items the bar no longer builds.
  void keepInputs(Iterable<Object> items) {
    final kept = items.toSet();
    _inputs.removeWhere((id, input) {
      if (kept.contains(id)) return false;
      input.detach();
      return true;
    });
  }

  /// The items of [item]'s capsule, [item] included, with their centers in it,
  /// those on their way out of it too.
  List<(Object, Offset)> capsuleItems(Object item) {
    final capsule = _lookCapsuleOf(item);
    if (capsule == null) return const [];
    final origin = capsule.rect.topLeft + Offset(0, rowTop);
    return [
      for (final MapEntry(key: id, value: frame) in itemFrames.entries)
        if (id == item || _capsuleOf(id)?.id == capsule.id)
          (id, frame.center - origin),
    ];
  }

  /// The size of [item]'s capsule.
  Size? capsuleSize(Object item) => _lookCapsuleOf(item)?.rect.size;

  /// How the pressed capsule moves [item] with it, in the bar's
  /// coordinates, or null when [item] is not in it: as the capsule's pressed
  /// body carries what lies on it. An item the latest change took from that
  /// body goes home from where it was drawn.
  Matrix4? liftOf(Object item) => _liftIn(item, islandSlices);

  // [liftOf] an item whose capsule was cut into [slices].
  Matrix4? _liftIn(Object item, Map<Object, Rect> slices) {
    final left = motion.lostLift.left;
    final lift = left == 0 ? null : _lifts[item];
    if (lift != null && _liftsAt != null) return lift;
    final glass = _glassLiftIn(item, slices);
    if (lift == null) return glass;
    return lift.scaledByDouble(left, left, left, left)
      ..add(glass ?? Matrix4.identity());
  }

  Matrix4? _glassLiftIn(Object item, Map<Object, Rect> slices) {
    final lift = _inputs[item]?.island.lift.value;
    final slice = slices[item]?.shift(Offset(0, rowTop));
    if (lift == null || slice == null) return null;
    return Matrix4.translationValues(slice.left, slice.top, 0)
      ..multiply(lift)
      ..translateByDouble(-slice.left, -slice.top, 0, 1);
  }

  // How a press lifted each item as the latest change came, in the frame at
  // [_liftsAt], whose islands hear of it once they are laid out, and from the
  // next frame on, with that null, how much of it the glass took from
  // the item: a capsule that comes apart hands its press on to one of its
  // parts, or to none.
  Map<Object, Matrix4> _lifts = const {};
  double? _liftsAt;

  // The items stood in [slices] before the change at [time]. One that is not
  // [animated] puts what it moves in its place at once, lift and all.
  void _keepLifts(
    double time,
    Map<Object, Rect> slices, {
    required bool animated,
  }) {
    final lifts = {
      for (final item in itemFrames.keys)
        if (animated || slices[item] == islandSlices[item])
          if (_liftIn(item, slices) case final lift?) item: lift,
    };
    _lifts = lifts;
    if (lifts.isEmpty) return;
    _liftsAt = host._now;
    final still = Matrix4.identity();
    motion.lostLift.lose(
      time,
      slices.values.firstOrNull?.size,
      reach: _reachOf({
        for (final MapEntry(key: item, value: lift) in lifts.entries)
          item: lift - still,
      }),
    );
  }

  void _loseLifts() {
    if (_liftsAt == null || host._now <= _liftsAt!) return;
    _liftsAt = null;
    _lifts = {
      for (final MapEntry(key: item, value: lift) in _lifts.entries)
        item: lift - (_glassLiftIn(item, islandSlices) ?? Matrix4.identity()),
    };
    // The press is still on what lifts them all.
    if (_reachOf(_lifts) >= MotionRest.length) return;
    _lifts = const {};
    motion.lostLift.keep(host._now);
  }

  // How far, in pixels, [lifts] move what they lift, added to where it stands.
  double _reachOf(Map<Object, Matrix4> lifts) {
    var most = 0.0;
    for (final MapEntry(key: item, value: lift) in lifts.entries) {
      final frame = itemFrames[item];
      if (frame == null) continue;
      final Matrix4(:storage) = lift;
      final half = frame.drawn.center(Offset.zero);
      for (final Offset(:dx, :dy) in [
        frame.center - half,
        frame.center + half,
      ]) {
        final x = storage[0] * dx + storage[12];
        final y = storage[5] * dy + storage[13];
        most = math.max(most, math.max(x.abs(), y.abs()));
      }
    }
    return most;
  }

  /// The bar's capsules and buttons: those of its [look], or iOS's before
  /// a page declared one.
  GlassBarMetrics get metrics =>
      look?.metrics ??
      (_navigation ? GlassBarMetrics.navigation : GlassBarMetrics.toolbar);

  // Whether the shown page's look changed what its capsules are.
  bool _restyled = false;

  /// Lays the shown page's capsules out again at once, at the metrics and
  /// in the glass of its new look, as the bar does for a new width.
  void restyle() {
    _restyled = true;
    rebuild();
  }

  // Whether the shown page's items show something else since the bar was last
  // measured, and when that last moved the capsules of a bar at rest, or again
  // at once after it had.
  bool _redrawn = false;
  double _redrawnAt = double.negativeInfinity;

  /// Whether the capsules set off in this frame for what their items show now.
  bool redraws = false;

  /// Has the capsules go to the widths that what the shown page's items show
  /// now gives them, as they go for items that come and go.
  ///
  /// Measured on the iOS 27.3 simulator: an item of a toolbar that shows
  /// something else goes to its new width on the spring of the bar's items, its
  /// neighbours with it, with Reduce Motion and without it, and nothing swells.
  void redraw() {
    _redrawn = true;
    rebuild();
  }

  // How the capsules go where a layout moved them with no change waiting and no
  // new width of the bar: what [redrawn] items show sends them off as a change
  // of the items does. A width the app itself moves, which comes again before
  // that has set off, they take as it is, as they do one of content that is
  // laid out anew on its own; during a change all go on its own springs.
  BarTransition? _moveOf({required bool redrawn}) {
    if (redrawn && _redrewJustNow) return null;
    if (!motion.isSettled) return motion.spec;
    return redrawn ? BarTransition.standard : null;
  }

  bool get _redrewJustNow =>
      host._now - _redrawnAt <= BarTransition.standard.frameDelay;

  /// The window the bar's view stands in: in the frame of a step the bar stands
  /// at once in what its page declares for the new one.
  final WindowStep window = WindowStep();

  /// The space between the bar's box and its outer capsules, as the bar's
  /// view last measured it ([_BarItems.sideInset]).
  double sideInset = 0;

  /// The space between a toolbar's capsules and the bottom of the screen,
  /// as the bar's view last measured it.
  double bottomInset = 0;

  /// How far the bar's box reaches above its row: from a toolbar search's
  /// turn to the focus until its field is back, to the top of the screen
  /// ([reach]), so the field is hit wherever the keyboard has it. The box
  /// keeps its size meanwhile: the glass container in it carries its islands
  /// as the field rides on the keyboard, which it would not across a resize.
  double raise = 0;

  /// The height of the screen, as the bar's view last read it.
  double reach = 0;

  /// How far the bar's box reaches below its row meanwhile: to the bottom
  /// of the screen, where a field focused without a keyboard stands.
  double sink = 0;

  /// Where the bar's row stands in its box: [raise] below its top.
  double get rowTop => raise;

  /// The tuning of a change on a push or a pop: a navigation bar's own
  /// timing, whose items a column has too; for a toolbar, the standard timing
  /// of an item replacement (an approximation: a toolbar's push is filmed on
  /// the simulator only).
  BarTransition get pushSpec => switch (kind) {
    GlassBarKind.navigation => BarTransition.navigation,
    GlassBarKind.column => BarTransition.navigation.replacingToolbar(),
    GlassBarKind.toolbar => BarTransition.standard,
  };

  /// The tuning of a change as [page] comes or goes: every bar of a page
  /// that [crossFades] changes in place ([BarTransition.crossFade]),
  /// a zooming page's navigation bar morphs with the card
  /// ([BarTransition.zoom]), a toolbar that a pop ([popping])
  /// brings back shows its items at once
  /// ([BarTransition.toolbarPop]), and the toolbar's groups of a column give
  /// way to the other page's ([BarTransition.replacingToolbar]).
  BarTransition specAs(
    GlassPageBarLink page, {
    required bool crossFades,
    bool popping = false,
  }) => crossFades
      ? BarTransition.crossFade
      : switch (kind) {
          GlassBarKind.toolbar => popping ? BarTransition.toolbarPop : pushSpec,
          GlassBarKind.navigation =>
            page._slides ? pushSpec : BarTransition.zoom,
          GlassBarKind.column =>
            (page._slides ? BarTransition.navigation : BarTransition.zoom)
                .replacingToolbar(atOnce: popping),
        };

  /// Whether any of its capsules, leaving ones included, is drawn in its box
  /// and is not all but gone.
  bool get inSight => shows(0.1);

  /// Whether any of its capsules, leaving ones included, is drawn in its box
  /// with more than [least] of its opacity.
  bool shows(double least) {
    final stand = _navigation ? host._stand : null;
    if (stand?.opacity.value == 0) return false;
    final aside = (stand?.shift.value.slide ?? 0) * (rtl ? -width : width);
    return motion.capsules.any(
      (capsule) =>
          capsule.opacity > least &&
          capsule.rect.right + aside > 0 &&
          capsule.rect.left + aside < width,
    );
  }

  void enqueue(_Change change) {
    // A column that no window shows lays none of them out.
    if (_column && !(view?.mounted ?? false)) changes.clear();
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

  /// What builds the bar in a frame's layout, or null while no view shows it.
  _RenderBarBuild? build;

  // Whether the view builds again in this frame's layout.
  bool _rebuildInLayout = false;

  /// Builds the view in this frame's layout where [rebuild] left it to the
  /// items' resolve phase, once what builds in [page] has changed the bar.
  ///
  /// So the items' content is laid out once a frame, which
  /// `OverlayPortal.overlayChildLayoutBuilder` asserts of its overlay child.
  void buildInLayoutAfter(RenderObject page) {
    final build = this.build;
    if (!_rebuildInResolve || build == null) return;
    _rebuildInResolve = false;
    _rebuildInLayout = true;
    build.buildAfter(page);
  }

  /// Builds the view again as the bar is laid out, where [buildInLayoutAfter]
  /// asked.
  void buildInLayout() {
    if (!_rebuildInLayout) return;
    _rebuildInLayout = false;
    _markView();
  }

  void _markView() {
    if (view case final view? when view.mounted) view.markNeedsBuild();
  }

  // What a page's bar put off to the coming resolve phase.
  List<VoidCallback> _inResolve = const [];

  /// Runs [callback] in the items' resolve phase of this frame, or at once
  /// where the bar draws none: what a build switches there draws in the frame
  /// that builds it, where a motion told in the build draws in the next.
  void runInResolve(VoidCallback callback) {
    final items = _items;
    if (items == null || !items.attached) return callback();
    _inResolve = [..._inResolve, callback];
    items.scheduleResolve();
  }

  /// The items' resolve phase: withdrawals still waiting apply, the pages
  /// take their title rooms, and the view builds again if a change asked
  /// for it during the frame.
  void resolve() {
    host._drainWithdrawals(by: this);
    final resolved = _inResolve;
    _inResolve = const [];
    for (final callback in resolved) {
      callback();
    }
    giveRooms();
    if (_islandsDirty) {
      _islandsDirty = false;
      islandsView?.markNeedsBuild();
    }
    if (!_rebuildInResolve) return;
    _rebuildInResolve = false;
    _markView();
  }

  // A page's sides and runs, made once while what they are made of holds:
  // its declarations, its route and the page below, whose title names the
  // back button. Several reads a frame (the roster, the buttons, the
  // layout) share them, and so do the frames between two declarations.
  final _madeOf = Expando<_Made>();

  /// The title rooms the latest layout computed, each with the change that
  /// moves the title there or none, which the pages take in the frame's
  /// resolve phase ([giveRooms]).
  List<(GlassPageBarLink, GlassTitleRoom, _TitleMove?)> pendingRooms = const [];

  /// Gives the pages the title rooms the latest layout computed.
  void giveRooms() {
    for (final page in host._pages) {
      page.inlineTitle._go();
    }
    final rooms = pendingRooms;
    pendingRooms = const [];
    for (final (page, room, move) in rooms) {
      if (!host._pages.contains(page)) continue;
      page.inlineTitle._give(room, move);
    }
  }

  /// Takes the content widths the view measured in a bar [width] wide and
  /// applies the waiting changes, each at its own time. The content of a fitted
  /// title item is measured by [fit] in the room the others leave it. The bar
  /// [shows] where it is in sight and was in the frame it was measured last.
  void measured(
    Map<Object, double> widths,
    double width, {
    required double Function(Object item, double room) fit,
    required bool rtl,
    required double sideInset,
    required bool shows,
    double bottomInset = 0,
  }) {
    _takeBack();
    final sized =
        width != this.width ||
        rtl != this.rtl ||
        sideInset != this.sideInset ||
        bottomInset != this.bottomInset;
    final resized = sized || _restyled || window.taken;
    // A bar that had no width, as that of a child its arrangement hid, showed
    // nothing: whatever changed meanwhile or with it stands as it shows.
    final hidden = this.width == 0;
    // A column has no ends its groups would go with: it stands anew.
    final turned = hidden || _column || rtl != this.rtl;
    final wider = turned ? 0.0 : width - this.width;
    final inwards = turned ? 0.0 : sideInset - this.sideInset;
    // A width that moves by itself, as that of a split view's column, folds and
    // lets out items as a change of theirs does; a step of the window at once,
    // as all the width did out of sight. NEAR, ours: iOS's own way of it is not
    // measured.
    final glides =
        width != this.width && !turned && !_restyled && !window.taken && shows;
    this.width = width;
    this.rtl = rtl;
    this.sideInset = sideInset;
    this.bottomInset = bottomInset;
    _restyled = false;
    final redrawn = _redrawn;
    _redrawn = false;
    redraws = false;
    final moves = _moveOf(redrawn: redrawn);
    this.widths.addAll(widths);
    if (widths[_backId] case final backWidth?) {
      final shown = buttons[_backId]?.back?.shown;
      if (shown != null || look?.itemStyle?.builder != null) {
        _backWidths[_backIn(look, shown)] = backWidth;
      }
    }
    final stood = host._shown?._layouts[kind];
    final pages = host._measured(this).toList();
    final rooms = <(GlassPageBarLink, GlassTitleRoom, _TitleMove?)>[];
    // The pages may have one item: the content is that of the first of them
    // ([roster]), and stands as wide as its capsule does there.
    final filled = <Object>{};
    var overflowChanged = false;
    for (final page in pages) {
      final runs = this.runs(page);
      final before = _overflows[page];
      final (:layout, overflow: after) = _layoutOf(
        page,
        runs,
        fit: (item, room) {
          final width = this.widths[item] = fit(item, room);
          width < room ? _expanded.remove(item) : _expanded.add(item);
          return width;
        },
      );
      final was = page._layouts[kind];
      page._layouts[kind] = layout;
      for (final capsule in layout) {
        for (final item in capsule.items) {
          if ((buttons[item.id]?.fills ?? false) && filled.add(item.id)) {
            _fillSizes[item.id] = item.rect.size;
          }
        }
      }
      if (after == null) {
        _overflows.remove(page);
      } else {
        _overflows[page] = after;
        // The motion draws the button from this layout on, also where the
        // bar goes on to another page in it and no build declares it again.
        if (after.more) {
          buttons.putIfAbsent(_moreIdOf(page), () => _moreButton(page));
        }
      }
      if (!listEquals(before?.items, after?.items) ||
          before?.titleFolds != after?.titleFolds) {
        overflowChanged = true;
      }
      if (_navigation) {
        final room = _titleRoomOf(page, layout);
        final comes = page._comes;
        page._comes = false;
        if (page.inlineTitle.room.value != room) {
          final change = changes
              .where((change) => identical(change.page, page))
              .lastOrNull;
          final glided = glides && change == null;
          final spec = comes || resized && !glides
              ? null
              : identical(page, host._swiped?._below)
              ? BarTransition.standard
              : change?.spec ??
                    moves ??
                    (glided ? BarTransition.standard : null);
          final follows = glided && _hasIds(was, layout);
          rooms.add((
            page,
            room,
            spec == null ? null : (on: spec, follows: follows),
          ));
        }
      }
    }
    _overflows.removeWhere((page, _) => !pages.contains(page));
    if (resized) {
      // A page the bar measures no more has its layout anew once a finger drags
      // the page over it away, and none leans toward the one of another width.
      for (final page in host._pages) {
        if (!pages.contains(page)) page._layouts.remove(kind);
      }
    }
    // The overflow buttons' menus list what the layout put in them.
    if (overflowChanged) rebuild();
    // The titles are laid out in their pages, which this layout must not
    // touch: they take their room in the frame's resolve phase, and lay
    // out again in this frame.
    pendingRooms = rooms;
    _worn = look;
    final waiting = _pending();
    final layout = _layoutFor(host._shown);
    // A width or a look moves nothing by itself but what it folds or lets out:
    // a change under way goes on in every frame of a split view's column on its
    // way.
    final refits =
        waiting.isEmpty &&
        resized &&
        !turned &&
        (glides || !motion.isSettled) &&
        _hasIds(islandLayout, layout);
    if (wider != 0 || inwards != 0 || refits) {
      _go(
        _Widened(
          wider,
          inwards,
          refits
              ? layout
              : [
                  for (final capsule in islandLayout)
                    _withEnds(capsule, wider, inwards),
                ],
        ),
      );
    }
    final pending = hidden && waiting.isNotEmpty
        ? [_Change(waiting.last.page, host._now, null)]
        : [
            for (final change in waiting)
              if (window.taken && identical(change.page, _stands))
                _Change(change.page, host._now, null)
              else
                change,
          ];
    final stand = _navigation ? host._stand : null;
    final slides = stand?.rule != null;
    if (stand != null && (slides || _slid)) {
      // A sliding bar stands on the layout of the page that has one, and on the
      // shown page's once it stops: at once where none was in the window or the
      // app put another page there, on the change under way where one goes on.
      _slid = slides;
      final page = stand.page;
      if (resized || !stand.seen) {
        _go(
          _Change(
            page,
            host._now,
            null,
            fromEmpty: !stand.seen && !identical(page, _stands),
          ),
        );
      } else if (!listEquals(_layoutFor(page), islandLayout)) {
        final change = waiting
            .where(
              (change) =>
                  identical(change.page, page) ||
                  identical(change.page, _stands),
            )
            .lastOrNull;
        final spec = change == null && identical(page, _stands)
            ? BarTransition.standard
            : change?.spec;
        _go(_Change(page, host._now, spec));
      }
      stand.laidOut();
      publish();
      return;
    }
    _toOneLayout(pending).forEach(_go);
    final moved = stood != null && !listEquals(stood, layout);
    if (pending.isEmpty && !refits && (resized || moved)) {
      final spec = glides
          ? BarTransition.standard
          : resized
          ? null
          : moves;
      if (redrawn && moved && (motion.isSettled || _redrewJustNow)) {
        _redrawnAt = host._now;
      }
      redraws = redrawn && spec != null;
      _go(_Change(host._shown, host._now, spec));
    }
    if (_navigation && host._swiped != null) host._drift();
    _raised();
    stand?.laidOut();
    publish();
  }

  // Whether [layout] is of the capsules and the items of [stood], wherever they
  // are.
  static bool _hasIds(
    List<GlassBarCapsuleLayout>? stood,
    List<GlassBarCapsuleLayout> layout,
  ) =>
      stood != null &&
      stood.length == layout.length &&
      stood.indexed.every((each) {
        final (i, GlassBarCapsuleLayout(:id, :items)) = each;
        return id == layout[i].id &&
            listEquals(
              [for (final item in items) item.id],
              [for (final item in layout[i].items) item.id],
            );
      });

  // The waiting changes, one for a page that several animate to: they head to
  // one layout, so the second would find nothing left to move and cut the
  // glass the first moves. The search's turn is the one that says where the
  // items come from.
  List<_Change> _pending() {
    final pending = <_Change>[];
    for (final change in changes) {
      final last = pending.lastOrNull;
      if (last == null ||
          last.spec == null ||
          change.spec == null ||
          !identical(last.page, change.page)) {
        pending.add(change);
      } else if (change.searchTurn && !last.searchTurn && !last.fromEmpty) {
        pending.last = change;
      }
    }
    changes.clear();
    return pending;
  }

  // One of [changes] for several in a row that head to one layout on different
  // pages, as a page popped and another one pushed in one frame do where
  // neither page has a bar: again the second would cut the first.
  List<_Change> _toOneLayout(List<_Change> changes) {
    final result = <_Change>[];
    for (final change in changes) {
      if (result.lastOrNull case final last?
          when last.spec != null &&
              change.spec != null &&
              !change.fromEmpty &&
              !change.searchTurn &&
              listEquals(_layoutFor(last.page), _layoutFor(change.page))) {
        result.last = last.to(change.page);
      } else {
        result.add(change);
      }
    }
    return result;
  }

  // How the items of [page] stand in this bar, as they were last laid out.
  List<GlassBarCapsuleLayout> _layoutFor(GlassPageBarLink? page) =>
      page?._layouts[kind] ?? const [];

  // Takes the bar's items and the glass under them on [step] together: the
  // only writer of where the bar stands, its motion's layout and the
  // islands'.
  void _go(_Step step) {
    if (step case _Change(:final page)) {
      _stands = page;
      // The glass sets out for where the capsules lean in the new layout.
      _leaned = const {};
    }
    final layout = switch (step) {
      _Change(:final page) => _layoutFor(page),
      _Widened(:final layout) => layout,
      _Carried(:final by) => [
        for (final capsule in islandLayout) _movedBy(capsule, by),
      ],
    };
    final before = islandLayout;
    final slicesBefore = islandSlices;
    islandLayout = layout;
    islandSlices = {
      for (final capsule in layout)
        for (final (item, slice) in slicesOf(capsule)) item: slice,
    };
    switch (step) {
      case _Change():
        _change(step, layout, before, slicesBefore);
      case _Widened(:final by, :final inwards):
        motion.refit(
          host._now,
          layout,
          (segment) => _withEnd(segment, by, inwards),
        );
        _widenIslands(by, inwards, from: before, to: layout);
        _rebuildIslands();
      case _Carried(:final by):
        motion.shiftItems(host._now, islandSlices.keys, by);
        islandsCarry += by;
        _rebuildIslands();
    }
  }

  // The page whose layout the bar heads to or stands on.
  GlassPageBarLink? _stands;

  // How far a capsule of [segment] goes as the bar gets [by] wider and its
  // items stand [inwards] further in from its sides.
  Offset _withEnd(Object? segment, double by, double inwards) => Offset(
    switch ((segment, rtl)) {
      (GlassBarSegment.leading, false) ||
      (GlassBarSegment.trailing, true) => inwards,
      (GlassBarSegment.trailing, false) ||
      (GlassBarSegment.leading, true) => by - inwards,
      _ => by / 2,
    },
    0,
  );

  // [capsule] in a bar that is [by] wider, whose items stand [inwards] further
  // in: it goes with its end of the bar, and one that takes the room the others
  // leave it goes with both.
  GlassBarCapsuleLayout _withEnds(
    GlassBarCapsuleLayout capsule,
    double by,
    double inwards,
  ) {
    if (!_takesRoom(capsule, sideInset - inwards, width - by)) {
      return _movedBy(capsule, _withEnd(capsule.segment, by, inwards));
    }
    Rect wider(Rect rect) => Rect.fromLTRB(
      rect.left + inwards,
      rect.top,
      math.max(rect.left + inwards, rect.right + by - inwards),
      rect.bottom,
    );
    return GlassBarCapsuleLayout(
      capsule.id,
      wider(capsule.rect),
      items: [
        for (final item in capsule.items)
          GlassBarItemLayout(item.id, wider(item.rect)),
      ],
      segment: capsule.segment,
      anonymous: capsule.anonymous,
    );
  }

  // Whether [capsule] is as wide as the room the others leave it in a bar of
  // [width], whose items stand [inset] in from its sides: it reaches from what
  // stands on one side of it to what stands on the other.
  bool _takesRoom(GlassBarCapsuleLayout capsule, double inset, double width) {
    if (!capsule.items.any((item) => buttons[item.id]?.fills ?? false)) {
      return false;
    }
    final Rect(:left, :right) = capsule.rect;
    var before = left - inset;
    var after = width - inset - right;
    for (final GlassBarCapsuleLayout(:rect) in islandLayout) {
      if (rect.right <= left) before = math.min(before, left - rect.right);
      if (rect.left >= right) after = math.min(after, rect.left - right);
    }
    final most = metrics.groupGap + precisionErrorTolerance;
    return before <= most && after <= most;
  }

  // How the bar's widths moved the glass since its islands were last built: how
  // much wider the bar got, how much further in its items stand, and where each
  // capsule that stood in it all along went.
  ({double by, double inwards, Map<Object, ({Rect from, Rect to})> capsules})?
  _islandsWidened;

  void _widenIslands(
    double by,
    double inwards, {
    required List<GlassBarCapsuleLayout> from,
    required List<GlassBarCapsuleLayout> to,
  }) {
    final placeOf = {for (final capsule in to) capsule.id: capsule.rect};
    final was = _islandsWidened;
    _islandsWidened = (
      by: (was?.by ?? 0) + by,
      inwards: (was?.inwards ?? 0) + inwards,
      capsules: {
        ...?was?.capsules,
        for (final capsule in from)
          if (placeOf[capsule.id] case final place?)
            capsule.id: switch (was?.capsules[capsule.id]) {
              (from: final first, to: final last) => (
                from: first,
                to: _carried(last, from: capsule.rect, to: place),
              ),
              null => (from: capsule.rect, to: place),
            },
      },
    );
  }

  // Where [rect] in or around the box [from] is once that went [to] another.
  static Rect _carried(Rect rect, {required Rect from, required Rect to}) {
    double along(
      double at,
      double start,
      double length,
      double to,
      double by,
    ) => length == by || length == 0
        ? at + to - start
        : to + (at - start) * by / length;
    double across(double x) =>
        along(x, from.left, from.width, to.left, to.width);
    double down(double y) => along(y, from.top, from.height, to.top, to.height);
    return Rect.fromLTRB(
      across(rect.left),
      down(rect.top),
      across(rect.right),
      down(rect.bottom),
    );
  }

  /// Carries the glass with the capsules of the bar, in the build of the
  /// islands after the bar got wider.
  void carryWidened() {
    final widened = _islandsWidened;
    if (widened == null) return;
    _islandsWidened = null;
    final (:by, :inwards, :capsules) = widened;
    final row = Offset(0, rowTop);
    islands.carryUnions(
      (union, rect) => switch (union) {
        _CapsuleUnion(:final id, :final segment) => switch (capsules[id]) {
          (:final from, :final to) => _carried(
            rect,
            from: from.shift(row),
            to: to.shift(row),
          ),
          null => rect.shift(_withEnd(segment, by, inwards)),
        },
        _ => rect,
      },
    );
  }

  /// Runs the changes of the bar's islands on the bar's transitions, and
  /// nothing else of the frame on them.
  final islands = GlassContainerController()
    ..ownWidth()
    ..turnUnions();

  /// How far the islands' places moved since they were last built, all of
  /// them alike: their build carries their glass that far
  /// ([GlassContainerController.carry]), in the frame that moves them.
  Offset islandsCarry = Offset.zero;

  /// The builder of the bar's islands, which the bar marks once it has
  /// measured and moved them.
  Element? islandsView;

  // Whether the islands build again in the items' resolve phase.
  bool _islandsDirty = false;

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
    if (islandsView case final view? when view.mounted) view.markNeedsBuild();
  }

  /// The look the islands were last built in.
  GlassBarLook? islandsLook;

  /// Builds the islands again where the shown page has an app draw its capsules
  /// in another way: a build of the view alone leaves them as they are, and what
  /// only draws them moves none.
  void drawCapsulesAnew() {
    final was = islandsLook;
    final now = look;
    final drawn = was?.capsuleBuilder != null || now?.capsuleBuilder != null;
    if (drawn &&
        (was?.capsuleBuilder != now?.capsuleBuilder ||
            was?.theme != now?.theme ||
            was?.renderer != now?.renderer)) {
      _rebuildIslands();
    }
  }

  /// The capsules the bar's islands stand at.
  List<GlassBarCapsuleLayout> islandLayout = const [];

  /// Each item's slice of its capsule in [islandLayout], where its island
  /// stands, in the bar's coordinates.
  Map<Object, Rect> islandSlices = const {};

  /// Each item's box in [capsule]: the capsule cut halfway between its items,
  /// across a row and down a column, so the boxes together are the capsule.
  List<(Object, Rect)> slicesOf(GlassBarCapsuleLayout capsule) {
    final down = _column;
    double start(Rect rect) => down ? rect.top : rect.left;
    double end(Rect rect) => down ? rect.bottom : rect.right;
    final items = [...capsule.items]
      ..sort((a, b) => start(a.rect).compareTo(start(b.rect)));
    final rect = capsule.rect;
    double cut(int k) => switch (k) {
      0 => start(rect),
      _ when k == items.length => end(rect),
      _ => (end(items[k - 1].rect) + start(items[k].rect)) / 2,
    };
    return [
      for (final (k, item) in items.indexed)
        (
          item.id,
          down
              ? Rect.fromLTRB(rect.left, cut(k), rect.right, cut(k + 1))
              : Rect.fromLTRB(cut(k), rect.top, cut(k + 1), rect.bottom),
        ),
    ];
  }

  final Set<_RenderLean> _leanBoxes = {};

  /// How [item]'s island leans with its capsule toward the page below while
  /// a finger drags its page, in the island's coordinates: null while the
  /// capsule stands where it is laid out.
  Matrix4? leanOf(Object item) {
    // Asked of every island in every frame, mostly with no finger on a page.
    if (!motion.isDrifting) return null;
    final slice = islandSlices[item];
    if (slice == null) return null;
    for (final capsule in islandLayout) {
      if (!capsule.items.any((each) => each.id == item)) continue;
      final from = capsule.rect;
      final to = motion.leaning(item, from);
      if (to == from || from.isEmpty) return null;
      final sx = to.width / from.width;
      final sy = to.height / from.height;
      return Matrix4.translationValues(
        to.left + (slice.left - from.left) * sx - slice.left,
        to.top + (slice.top - from.top) * sy - slice.top,
        0,
      )..scaleByDouble(sx, sy, 1, 1);
    }
    return null;
  }

  // How far each capsule's glass leaned when it was last told of it.
  Map<Object, Offset> _leaned = const {};

  // The capsules lean further with the finger. Each island paints where it
  // leans, and its container, which reads where its islands are painted every
  // frame, takes the glass there at once; glass still on its way in a change of
  // the bar goes on, as much further as its capsule leans. Where they [turned]
  // toward another layout, the glass goes there on the spring its capsules do.
  void _leans({required bool turned}) {
    final was = _leaned;
    _leaned = {
      for (final capsule in islandLayout)
        if (capsule.items.firstOrNull case final item?)
          capsule.id:
              motion.leaning(item.id, capsule.rect).center -
              capsule.rect.center,
    };
    if (turned && was.isNotEmpty) {
      islands.animate();
    } else if (motion.isSettled) {
      islands.cut();
    } else {
      final leaned = _leaned;
      islands.carryUnions(
        (union, rect) => switch (union) {
          _CapsuleUnion(:final id) => switch ((was[id], leaned[id])) {
            (final before?, final now?) => rect.shift(now - before),
            _ => rect,
          },
          _ => rect,
        },
      );
    }
    _paintLeans();
  }

  // The finger let go: the container slides the islands home on its spring,
  // unless the change the lift commits asks for its own.
  void _leansNoMore() {
    _leaned = const {};
    islands.animate();
    _paintLeans();
  }

  void _paintLeans() {
    for (final lean in _leanBoxes) {
      lean.markNeedsPaint();
    }
  }

  /// The islands' generation: a change in place gives the bar new islands,
  /// so every island goes and every one comes, the ones of items both
  /// layouts have included, and no glass moves between them. The islands of
  /// a capsule it changes nothing in keep theirs ([epochOf]).
  int islandsEpoch = 0;

  // The generation of the islands a cross-fade left as they stood.
  Map<Object, int> _standingEpochs = const {};

  /// The generation of [item]'s island.
  int epochOf(Object item) => _standingEpochs[item] ?? islandsEpoch;

  /// The generation of [capsule]'s glass: of the item in it that stood longest,
  /// whose glass one that joins it later shares.
  int epochIn(GlassBarCapsuleLayout capsule) => capsule.items.fold(
    islandsEpoch,
    (epoch, item) => math.min(epoch, epochOf(item.id)),
  );

  /// When the bar's change of this frame started, or null where it has none.
  double? changedAt;

  // The items and the islands head to [layout] on [change], or stand there at
  // once with no spec; the islands stood in [before], at [slicesBefore]. A
  // change that moves no island cuts what it does change, a capsule's tint
  // as its button turns on or off, as the bar's capsules did. One that no
  // item survives starts when a group that comes or goes in place does, the
  // others when a capsule's frame moves (bars passport, "Spec - per-segment
  // transitions"). Where another change of the frame moves them, as the push of
  // the first of two pages that come at once does, they go on it.
  void _change(
    _Change change,
    List<GlassBarCapsuleLayout> layout,
    List<GlassBarCapsuleLayout> before,
    Map<Object, Rect> slicesBefore,
  ) {
    final _Change(:page, :time, :fromEmpty) = change;
    final from = change.searchTurn && page != null
        ? _searchOrigins(page)
        : const <GlassBarCapsuleLayout>[];
    motion.inOwnLook = look?.itemStyle?.transition != null;
    _keepLifts(time, slicesBefore, animated: change.spec != null);
    _keepGlass();
    if (fromEmpty) motion.setLayout(time, const [], animated: false);
    final turned = motion.setLayout(
      time,
      layout,
      animated: change.spec != null,
      transition: change.spec,
      from: from,
      toward: _navigation ? host._leansTo : null,
    );
    final spec = change.spec;
    final goesOn = changedAt != null;
    if (spec != null) {
      _handOver(time);
      changedAt = time;
      // After the frame: a flag reset, the items' content turned in its layout.
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => changedAt = null,
        debugLabel: 'GlassBar.changedAt',
      );
    }
    final toolbar = spec?.toolbar;
    if (toolbar != null) _replaceToolbar(layout, before);
    if (fromEmpty) {
      // What the bar shows comes in anew: the glass of a page that one which
      // is not a glass page covers stood under that, and one that slides out
      // of the window takes its glass along.
      _leaveAtOnce(gone: before);
      // After the frame: a flag reset, the glass that stood under the page left
      // in the frame's build.
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => _leaveAtOnce(),
        debugLabel: 'GlassBar.uncovered',
      );
      islandsEpoch++;
      _standingEpochs = const {};
    }
    final moves =
        fromEmpty ||
        turned ||
        !mapEquals(islandSlices, slicesBefore) ||
        !listEquals(
          [for (final capsule in layout) capsule.id],
          [for (final capsule in before) capsule.id],
        );
    if (spec == null) return _islandsCut();
    if (!moves && !spec.inPlace) {
      return goesOn ? _rebuildIslands() : _islandsCut();
    }
    if (spec.inPlace) {
      _leaveWithZooms(before);
      final standing = {
        for (final item in motion.standing) item: epochOf(item),
      };
      islandsEpoch++;
      _standingEpochs = standing;
    }
    final was = {for (final capsule in before) capsule.id};
    final survives =
        !fromEmpty && slicesBefore.keys.any(islandSlices.containsKey);
    // A capsule that comes in comes from its place in [from], as its items
    // do ([BarItemMotion.setLayout]).
    final row = Offset(0, rowTop);
    islands.animate(
      unionOrigins: {
        for (final capsule in from)
          if (!was.contains(capsule.id))
            _CapsuleUnion(islandsEpoch, capsule.id, capsule.segment): capsule
                .rect
                .shift(row),
        for (final MapEntry(key: id, value: rect) in motion.replacing.entries)
          _CapsuleUnion(islandsEpoch, id, GlassBarSegment.trailing): rect.shift(
            row,
          ),
      },
      change: GlassContainerChange(
        variant: spec.glassVariant,
        matches: !spec.inPlace && spec.grows,
        cutsUnmatchedInserts: spec.appearsAtOnce,
        delay: _until(
          time + (survives ? spec.frameDelay : spec.segmentDelay),
        ),
      ),
      animation: spec.inPlace ? spec.frameAnimation : null,
    );
    if (toolbar != null) {
      islands.animateApart(
        {
          for (final capsule in layout)
            if (capsule.segment == GlassBarSegment.trailing)
              _CapsuleUnion(epochIn(capsule), capsule.id, capsule.segment),
        },
        change: GlassContainerChange(
          matches: false,
          cutsUnmatchedInserts: toolbar.appearsAtOnce,
          delay: _until(time + toolbar.segmentDelay),
        ),
        animation: toolbar.frameAnimation,
      );
    }
    _rebuildIslands();
  }

  // The glass of the capsules [before] that a zoom goes on drawing as their
  // items fade out of them leaves at once ([_goesWithZoom]).
  void _leaveWithZooms(List<GlassBarCapsuleLayout> before) {
    final zoomed = {
      for (final input in _inputs.values)
        if (motion.fadesOut(input.id)) ?input.zoomsFrom?.id,
    };
    final gone = {
      for (final capsule in before)
        if (zoomed.contains(capsule.id))
          for (final item in capsule.items) ...[
            _ownIdentityOf(capsule, item.id),
            if (_explicitKeyOf(item.id) case final key?) _keyIdentityOf(key),
          ],
    };
    if (gone.isEmpty) return;
    islands.leavesAtOnce = {...islands.leavesAtOnce, ...gone};
    // After the frame: a flag reset, the glass left in the frame's build.
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => _leaveAtOnce(),
      debugLabel: 'GlassBar.zoomed',
    );
  }

  // From now until [time], for the glass container.
  Duration _until(double time) => Duration(
    microseconds: ((time - host._now) * Duration.microsecondsPerSecond).round(),
  );

  // The groups of a column's toolbar change to those of [layout], another
  // page's: the glass of those that stood [before] goes at once but where one
  // of the other toolbar stands, which goes on in it.
  void _replaceToolbar(
    List<GlassBarCapsuleLayout> layout,
    List<GlassBarCapsuleLayout> before,
  ) {
    bool inToolbar(GlassBarCapsuleLayout capsule) =>
        capsule.segment == GlassBarSegment.trailing;
    _leaveAtOnce(gone: [...before.where(inToolbar)]);
    // After the frame: a flag reset, the glass left in the frame's build.
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => _leaveAtOnce(),
      debugLabel: 'GlassBar.replaced',
    );
    final epochs = {for (final capsule in before) capsule.id: epochIn(capsule)};
    final born = motion.replacing;
    final epoch = islandsEpoch;
    _standingEpochs = {
      for (final capsule in layout)
        if (!born.containsKey(capsule.id))
          for (final item in capsule.items)
            item.id: inToolbar(capsule)
                ? epochs[capsule.id] ?? epoch
                : epochOf(item.id),
    };
    if (born.isNotEmpty) islandsEpoch = epoch + 1;
  }

  void _islandsCut() {
    islands.cut();
    _rebuildIslands();
  }

  // The space between the bar's box and a focused search, which stands closer
  // to its sides than the items at rest.
  double get _focusedInset =>
      math.min(sideInset, SearchTuning.focusedSideInset);

  /// [page]'s search turned toward the focus or back, with the keyboard
  /// [keyboard] high: the bar lays the page out focused or at rest, and the
  /// shown page's bar heads there on the search's spring, from this frame,
  /// where its glass can start too.
  void searchTurned(
    GlassPageBarLink page, {
    required bool focused,
    required double keyboard,
  }) {
    final search = page._search;
    if (search == null || search.focused == focused) return;
    search.stand = focused
        ? _SearchFocused(keyboard)
        : const _SearchReturning();
    _raised();
    if (identical(page, host._shown)) {
      enqueue(
        _Change(page, host._now, BarTransition.search, searchTurn: true),
      );
    } else {
      rebuild();
    }
  }

  /// The keyboard under [page]'s focused search stands [keyboard] high now:
  /// the field and its close button move with it at once, on their way.
  void searchKeyboard(GlassPageBarLink page, double keyboard) {
    final search = page._search;
    if (search == null) return;
    if (search.stand
        case _SearchFocused(
          keyboard: final was,
        )
        when was != keyboard) {
      search.stand = _SearchFocused(keyboard);
      if (page._layouts[kind] == null ||
          _items == null ||
          changes.isNotEmpty ||
          !identical(page, host._shown)) {
        rebuild();
        return;
      }
      _go(_Carried(Offset(0, was - keyboard)));
      page._layouts[kind] = islandLayout;
      publish();
    }
  }

  /// [page]'s search, while no slot hosts its field, stands as its
  /// controller has it: open, focused over the keyboard there is, which another
  /// page may have had up; closed, at rest.
  /// The bar reads it as the page declares its toolbar, which it may lay out
  /// before its view builds, and before it builds the page's items. So a
  /// field built again (its page shown again after a push, its tab chosen
  /// again) starts where its search stands, with no turn, and whatever change
  /// heads to the page heads to that layout.
  void standAsControlled(GlassPageBarLink page) {
    final search = _searchOf(page);
    if (search == null || search.slot != null) return;
    final open = search.controller?.isOpen ?? false;
    search
      ..stand = open ? _SearchFocused(_keyboardHeight) : const _SearchAtRest()
      ..lift = open ? 1 : 0;
  }

  // 0 while no view stands in the tree, one on its way from a page's slot to
  // another's among them, which is still mounted: as it builds there the
  // searches stand anew ([_BarRuns.roster]).
  double get _keyboardHeight {
    final view = this.view;
    if (view == null || !(view.renderObject?.attached ?? false)) return 0;
    final media = view.getInheritedWidgetOfExactType<MediaQuery>();
    return media?.data.viewInsets.bottom ?? 0;
  }

  /// [page]'s search field left the bar, its search closed: the page
  /// stands at rest at once.
  void searchGone(GlassPageBarLink page) {
    final search = page._search;
    if (search == null) return;
    search.end = null;
    if (search.stand is _SearchAtRest) return;
    search.stand = const _SearchAtRest();
    _raised();
    if (identical(page, host._shown)) {
      enqueue(_Change(page, host._now, null));
    } else {
      rebuild();
    }
  }

  /// [page]'s search field is back where it rests.
  void searchReturned(GlassPageBarLink page) {
    final search = page._search;
    if (search?.stand is! _SearchReturning) return;
    search!.stand = const _SearchAtRest();
    _raised();
  }

  // The bar's box reaches over the screen while the search of a page it
  // lays out stands away from its rest.
  void _raised() {
    final away = host
        ._measured(this)
        .any(
          (page) => switch (page._search?.stand) {
            null || _SearchAtRest() => false,
            _SearchFocused() || _SearchReturning() => true,
          },
        );
    final raise = away
        ? math.max<double>(0, reach - metrics.capsuleHeight - bottomInset)
        : 0.0;
    final sink = away ? bottomInset : 0.0;
    if (raise == this.raise && sink == this.sink) return;
    this.raise = raise;
    this.sink = sink;
    rebuild();
    _rebuildIslands();
  }

  // Where what comes in place as [page]'s search turns comes from: as it
  // turns to the focus, the close button from its place in the layout at
  // rest; as it turns back, the items from theirs in the focused layout
  // over no keyboard (search passport, "Spec - bottom search toolbar").
  List<GlassBarCapsuleLayout> _searchOrigins(GlassPageBarLink page) {
    final made = _made(page);
    final focused = made.focused;
    if (focused == null) return const [];
    return (page._search?.focused ?? false)
        ? _layoutOf(page, focused, inset: sideInset, top: 0).layout
        : _layoutOf(
            page,
            made.runs,
            inset: _focusedInset,
            top: bottomInset - SearchTuning.keyboardGap,
          ).layout;
  }

  static GlassBarCapsuleLayout _movedBy(
    GlassBarCapsuleLayout capsule,
    Offset offset,
  ) => GlassBarCapsuleLayout(
    capsule.id,
    capsule.rect.shift(offset),
    items: [
      for (final item in capsule.items)
        GlassBarItemLayout(item.id, item.rect.shift(offset)),
    ],
    segment: capsule.segment,
    anonymous: capsule.anonymous,
  );

  // A search field never goes into the overflow menu, where nothing could
  // stand for it, while anything else can.
  static const int _fieldPriority = 1 << 30;

  // A page's capsules and what its overflow menu holds, from the bar's
  // measures. A toolbar whose search is focused stands [_focusedInset] from its
  // sides and above the keyboard; [inset] and [top] place [runs] elsewhere.
  // [fit] tells how wide a fitted title item's content is in its room.
  ({List<GlassBarCapsuleLayout> layout, _Overflow? overflow}) _layoutOf(
    GlassPageBarLink page,
    List<List<List<(Object, _Button)>>> runs, {
    double? inset,
    double? top,
    double Function(Object item, double room)? fit,
  }) {
    final metrics = _lookOf(page)?.metrics ?? this.metrics;
    final gaps = _made(page).gaps;
    final search = _searchOf(page);
    final searchRoom = _searchRoomOf(page);
    final (standsIn, standsAt) = switch (search?.stand) {
      _SearchFocused(:final keyboard) => (
        _focusedInset,
        bottomInset - keyboard - SearchTuning.keyboardGap,
      ),
      null || _SearchAtRest() || _SearchReturning() => (sideInset, 0.0),
    };
    final side = inset ?? standsIn;
    final rowTop = top ?? standsAt;
    // A title item's capsule is as wide as [title] at least, and [widest] at
    // most.
    final titleWidth =
        page._declaration?.titleItemWidth ?? const GlassTitleItemWidth.fill();
    var widest = titleWidth.max;
    var title = math.min(metrics.titleItemMinWidth, widest);
    List<GlassBarCapsuleSpec> specs(List<List<(Object, _Button)>> run) => [
      for (final capsule in run)
        if (capsule case [(final id, final button)] when button.fills)
          GlassBarCapsuleSpec(
            flexible: true,
            maxWidth: button.field ? double.infinity : widest,
            spaceBefore: gaps[id] ?? 0,
            [
              if (button.field)
                GlassBarButtonSpec(
                  id,
                  metrics.titleItemMinWidth,
                  GlassBarButtonKind.field,
                )
              else
                GlassBarButtonSpec(
                  id,
                  _titleContentIn(title, button, metrics),
                  GlassBarButtonKind.custom,
                  removesPadding: button.unpadded,
                ),
            ],
          )
        else
          GlassBarCapsuleSpec(spaceBefore: gaps[capsule.first.$1] ?? 0, [
            for (final (id, button) in capsule)
              if (button.back case final back?)
                _backSpec(page, id, back)
              else
                GlassBarButtonSpec(
                  id,
                  widths[id] ?? 0,
                  button.kind,
                  removesPadding: button.unpadded,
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
      widths[more] ?? _MoreGlyph._width,
      GlassBarButtonKind.icon,
    );
    List<int> priorities(List<List<(Object, _Button)>> run) => [
      for (final capsule in run)
        for (final (_, button) in capsule)
          if (button.field)
            _fieldPriority
          else
            (button.item?.visibilityPriority ?? GlassBarItemPriority.normal)
                .value,
    ];
    // The buttons that stand in a capsule of their own.
    Set<Object> apart(Iterable<List<(Object, _Button)>> capsules) => {
      for (final capsule in capsules)
        for (final (id, button) in capsule)
          if (button.item case final item?
              when (item is GlassBarButton && item.prominent) ||
                  !item.sharesBackground)
            id,
    };
    if (_sides(page) case final sides? when _column) {
      final (:groups, overflowed: items) = layoutGlassColumn(
        fixed: specs(sides.fixed),
        leading: specs(sides.leading),
        trailing: specs(sides.trailing),
        toolbar: trailing,
        trailingPriorities: priorities(sides.trailing),
        toolbarPriorities: priorities(runs.last),
        more: moreSpec,
        room: page._column!.place.room,
        metrics: metrics,
        apart: apart(sides.trailing),
      );
      return (
        layout: groups,
        overflow: items.isEmpty
            ? null
            : (
                items: items,
                more: true,
                titleMenu: false,
                titleFolds: false,
                truncatedTitle: null,
              ),
      );
    }
    if (kind == GlassBarKind.toolbar) {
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
        leadingInset: side,
        trailingInset: side,
        metrics: metrics,
        apart: apart(runs.expand((run) => run)),
      );
      if (overflow.overflowed.isNotEmpty) {
        leading = overflow.leading;
        center = overflow.center;
        trailing = overflow.trailing;
        overflowed = (
          items: overflow.overflowed,
          more: overflow.more,
          titleMenu: false,
          titleFolds: false,
          truncatedTitle: null,
        );
      }
    }
    if (_sides(page) case final sides? when _mayOverflow(page)) {
      final declaration = page._declaration!;
      final titleMenu = declaration.titleMenu != null;
      final titleItem = sides.title.isNotEmpty;
      // A plain title's own width moves no item: only that the row has one
      // counts.
      final natural = titleItem
          ? title
          : !declaration.titled
          ? 0.0
          : titleMenu
          ? page.inlineTitle.box?.getMaxIntrinsicWidth(double.infinity) ?? 0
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
        trailingInset: sideInset + searchRoom,
        metrics: metrics,
        title: natural,
        titleKind: titleItem
            ? GlassBarTitleKind.item
            : titleMenu
            ? GlassBarTitleKind.menu
            : GlassBarTitleKind.text,
        regularWidth: declaration.regularWidth,
        apart: apart(sides.trailing),
      );
      leading = overflow.leading;
      trailing = overflow.trailing;
      if (titleItem && overflow.title < title) {
        title = math.max(0, overflow.title);
        center = [for (var i = 1; i < runs.length - 1; i++) specs(runs[i])];
      }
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
    List<GlassBarCapsuleLayout> laidOut() => layoutGlassBar(
      leading: leading,
      trailing: trailing,
      center: center,
      width: width,
      top: rowTop,
      leadingInset: side,
      trailingInset: side + searchRoom,
      metrics: metrics,
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    );
    var layout = laidOut();
    if (_sides(page)?.title case [[(final id, final button)]]
        when button.fitted && fit != null) {
      final room = layout
          .expand((capsule) => capsule.items)
          .firstWhere((item) => item.id == id)
          .rect
          .width;
      final padding = glassBarLonePadding(button.kind, metrics);
      final item = GlassBarButtonSpec(
        id,
        fit(id, math.max(0, room - 2 * padding)),
        button.kind,
        removesPadding: button.unpadded,
      );
      widest = math.min(widest, glassBarLoneWidth(item, metrics));
      title = math.min(title, widest);
      center = [for (var i = 1; i < runs.length - 1; i++) specs(runs[i])];
      layout = laidOut();
    }
    if (search == null) return (layout: layout, overflow: overflowed);
    final fields = {
      for (final run in runs)
        for (final capsule in run)
          for (final (id, button) in capsule)
            if (button.field) id,
    };
    final close = _closeIdOf(page);
    return (
      layout: [
        for (final capsule in layout)
          switch (capsule.items) {
            [final item] when fields.contains(item.id) || item.id == close =>
              GlassBarCapsuleLayout(
                fields.contains(item.id) ? _fieldCapsuleId : _closeCapsuleId,
                capsule.rect,
                items: capsule.items,
                segment: capsule.segment,
              ),
            _ => capsule,
          },
      ],
      overflow: overflowed,
    );
  }

  // The back button of [page]: its chevron and its title, or what the app
  // builds in their place, which fills its capsule as a field does.
  GlassBarButtonSpec _backSpec(GlassPageBarLink page, Object id, _Back back) {
    final look = _lookOf(page);
    final shown = back.shown;
    final width = _backWidths[_backIn(look, shown)] ?? widths[id] ?? 0;
    if (look?.itemStyle?.builder != null) {
      return GlassBarButtonSpec(id, width, GlassBarButtonKind.field);
    }
    final title = shown == null
        ? 0.0
        : width -
              metrics.backChevronInset -
              metrics.backChevronWidth -
              metrics.backChevronGap -
              metrics.backTrailingPadding;
    return GlassBarButtonSpec(
      id,
      math.max(0, title),
      GlassBarButtonKind.back,
    );
  }

  /// The space between an inline title and the capsules beside it.
  static const double _titleControlPadding = 12;

  // The room of a page's title in [layout]: none once an item of the bar has
  // no room for a plain title, or a title with a menu has none left;
  // a title with a menu truncated keeps only its width of it.
  GlassTitleRoom _titleRoomOf(
    GlassPageBarLink page,
    List<GlassBarCapsuleLayout> layout,
  ) {
    final overflow = _overflows[page];
    if (overflow != null &&
        (overflow.titleFolds ||
            (overflow.items.isNotEmpty && !overflow.titleMenu))) {
      return (start: sideInset, end: sideInset);
    }
    final room = _roomOf(layout, searchRoom: _searchRoomOf(page));
    final title = overflow?.truncatedTitle;
    if (title == null || room.end - room.start <= title) return room;
    return rtl
        ? (start: room.end - title, end: room.end)
        : (start: room.start, end: room.start + title);
  }

  // What a search field at the trailing end of [page]'s row takes from it.
  double _searchRoomOf(GlassPageBarLink page) =>
      _navigation ? page._declaration?.searchRoom ?? 0 : 0;

  GlassTitleRoom _roomOf(
    List<GlassBarCapsuleLayout> layout, {
    required double searchRoom,
  }) {
    const padding = _titleControlPadding;
    var start = sideInset + (rtl ? searchRoom : 0);
    var end = width - sideInset - (rtl ? 0 : searchRoom);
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

  // The bar draws the capsules again whose items went to another page while a
  // zoom held them: they go on from where they stand in the change to come.
  void _takeBack() {
    for (final input in _inputs.values) {
      input.settleZooms();
    }
    final held = {
      for (final item in _heldItems)
        if (menuShows(item) || _zoomHolds(item)) item,
    };
    if (held.length == _heldItems.length) return;
    _heldItems = held;
    _endHandOver();
    _leaveAtOnce();
    _islandsCut();
  }

  /// The frame's layout is over: what zooms back into the items from the pages
  /// before goes with the bar's change ([_ItemInput.turnZooms]).
  void turnZooms() {
    for (final input in _inputs.values) {
      input.turnZooms(changedAt);
    }
  }

  // A page whose search stands open under another keeps what it was told last.
  void _tellSearchRise() {
    final page = host._shown;
    if (page == null) return;
    final rise = switch (page._search) {
      null || _PageSearch(stand: _SearchAtRest()) => 0.0,
      _PageSearch(slot: _SearchSlotState(:final widget)) => math.max<double>(
        0,
        -(_capsuleOf(widget.id)?.rect.top ?? 0),
      ),
      _ => page._searchRise.value,
    };
    if (rise == page._searchRise.value) return;
    void tell() => page._searchRise.write(motion.clock.now, rise);
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      return runInResolve(tell);
    }
    tell();
  }

  void publish() {
    _loseLifts();
    final held = _heldItemsNow();
    // What a menu held is gone with its capsule, and what stays shows again.
    final letGo = !held.containsAll(_heldItems);
    if (letGo) _endHandOver();
    _heldItems = held;
    _leftOf.removeWhere((item, _) => !held.contains(item));
    // An item that left for good under its menu keeps its place there.
    itemFrames.removeWhere((item, _) => !held.contains(item));
    final row = Offset(0, rowTop);
    final transition = look?.itemStyle?.transition;
    for (final drawn in motion.items) {
      final aside = _aside(drawn);
      final frame = row == Offset.zero && aside == Offset.zero
          ? drawn
          : drawn.movedBy(row, aside: aside);
      itemFrames[frame.id] = transition == null
          ? frame
          : frame.wearing(
              (progress, {required incoming}) => transition
                  .wornAt(
                    progress,
                    direction: rtl ? TextDirection.rtl : TextDirection.ltr,
                    incoming: incoming,
                  )
                  .wornUnder(motion.traits),
            );
    }
    for (final item in held) {
      final frame = itemFrames[item];
      if (frame == null) continue;
      if (motion.capsuleOf(item) case final capsule?) {
        _leftOf[item] = (
          capsule: capsule.id,
          at: frame.alignmentIn(capsule.rect.shift(row)),
        );
      } else if ((_capsuleOf(item), _leftOf[item]) case (
        final capsule?,
        final left?,
      )) {
        // The capsule may stand elsewhere by now, as in another window.
        itemFrames[item] = frame.goneFrom(capsule.rect.shift(row), left.at);
      }
    }
    items?.moved();
    frames.notify();
    if (kind == GlassBarKind.toolbar) _tellSearchRise();
    if (letGo) {
      _leaveAtOnce();
      _islandsCut();
    }
    final along = {
      for (final item in held)
        for (final (id, _) in capsuleItems(item)) id,
    };
    if (!setEquals(along, _heldAlong)) {
      _heldAlong = along;
      if (held.isNotEmpty) rebuild();
    }
    final ids = {for (final f in motion.items) f.id, ...held};
    // A new item joins the roster; one that has left drops from it.
    if (!built.containsAll(ids) ||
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
  List<List<(Object, _Button)>> title,
  List<List<(Object, _Button)>> trailing,
});

// A page's sides and runs with what they were made from.
final class _Made(
  final List<Object?> from,
  final _Sides? sides,
  // The runs at rest.
  final List<List<List<(Object, _Button)>>> runs,
  // The room fixed spacers leave before capsules, by their first button.
  final Map<Object, double> gaps, {
  // A toolbar's runs while its search is focused: its field in its run,
  // and the close button at the end of the last run; null without a
  // search, and for a navigation bar, whose items the search leaves.
  final List<List<List<(Object, _Button)>>>? focused,
});
