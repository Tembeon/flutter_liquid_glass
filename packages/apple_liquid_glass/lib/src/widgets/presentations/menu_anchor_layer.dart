part of 'menu_anchor.dart';

/// The open menu on the overlay: its glass, the source drawn live on it,
/// its rows and the submenu cards over them, each following the motion's
/// frames without a rebuild.
///
/// The targets of the top card are the zones of one host: one Tab stop,
/// whose arrows, Home and End move the focus among them, Space and Enter
/// choose, the arrow toward the trailing edge opens a submenu and the one
/// toward the leading edge or Escape goes back. The focused row is the
/// highlighted one; the mouse focuses the row it rests on. A finger slides
/// across the rows from a row, a header or a gap between sections: the row
/// under it lights, the one it lifts from is chosen, and a submenu row it
/// rests on opens its card. The motion follows that finger over the whole
/// menu for its stretch and glow: one that lands on the layer, and one its
/// source or the early capture hands on through the host's port once the
/// menu shows under it. Off the rows, where that finger lands and lifts
/// closes the menu or sends a submenu card back ([_OffRows]). A drag on a
/// card taller than the menu scrolls it instead, and chooses nothing.
class const _MenuLayer({required final _MenuHost<StatefulWidget> host})
    extends StatefulWidget {
  @override
  State<_MenuLayer> createState() => _MenuLayerState();
}

class _MenuLayerState() extends State<_MenuLayer> implements MenuLayerScope {
  late final _scroll = MenuLayerScroll(this);
  final _ids = MenuZoneIds();
  late final _highlight = MenuLayerHighlight(this, zones: _zones, ids: _ids);
  late final _keys = MenuLayerKeys(
    this,
    zones: _zones,
    ids: _ids,
    scroll: _scroll,
  );
  late final _hover = MenuLayerHover(this, keys: _keys);
  late final _cards = MenuLayerCards(
    this,
    scroll: _scroll,
    highlight: _highlight,
  );
  final _zones = InputZonesController<int>();
  late final _items = ZoneStatesMirror<int>(_zones);

  // A row's interactions by card, zone id and whether it opens a submenu:
  // new ones on another card end the touch on the old row.
  final Map<(int, int, bool), List<Interaction>> _rowInputs = {};
  late MenuLayerStructure _built;

  _MenuHost<StatefulWidget> get _host => widget.host;

  @override
  late final MotionSelection<MenuMotion> frames = _host._steps!;

  // Where the rows are: the scroll moves them while the motion rests.
  late final _zoneFrames = Listenable.merge([frames, _scroll.scrolls]);

  late final _follow = FollowInteraction(
    _FollowedTouch(
      onDown: _host._layerDown,
      onMove: _host._pointerMove,
      onUp: _host._pointerUp,
      onCancel: _host._pointerCancel,
    ),
    role: InteractionRole.content,
  );

  late final _offRows = _OffRows(_host);

  late final _offClick = _OffClick(_host);

  late final _hoverInput = _HoverInput(onHover: _hovered);

  @override
  MenuMotion get motion => _host._motion!;

  @override
  MenuLayerStructure get built => _built;

  @override
  MenuContent get content => _host._content;

  @override
  void command(
    void Function(MenuMotion motion, double t) command, {
    double? at,
  }) => _host._command(command, at: at);

  @override
  void initState() {
    super.initState();
    frames.addListener(_tick);
    _zones.addListener(_keys.focusMoved);
    _zones.addListener(_focusChanged);
    _built = _structure();
    _highlight.refresh();
  }

  // A host that builds again may have taken rows, or the row of an open card,
  // from the motion in this build, before the motion tells it.
  @override
  void didUpdateWidget(_MenuLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _restructure();
  }

  static const _choosing = <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
  };

  @override
  void dispose() {
    frames.removeListener(_tick);
    _zones.removeListener(_keys.focusMoved);
    _zones.removeListener(_focusChanged);
    _cancelRefresh?.call();
    _hover.dispose();
    _items.dispose();
    _zones.dispose();
    _scroll.dispose();
    super.dispose();
  }

  MenuLayerStructure _structure() {
    final cards = motion.cards;
    return MenuLayerStructure(
      layouts: [for (final card in cards) card.layout],
      hidden: [
        for (var i = 0; i < cards.length; i++)
          motion.coveredTargets(motion.cardIdentity(i)),
      ],
      leaving: [
        for (final identity in motion.leavingCards)
          if (motion.leavingCard(identity) case (:final card, parent: _))
            (
              identity: identity,
              layout: card.layout,
              hidden: motion.coveredTargets(identity),
            ),
      ],
      open: motion.isOpen,
      scrolls: [
        for (final (i, card) in cards.indexed)
          card.layout.height > motion.cardHeight(i) + 0.5 || _scroll.returns(i),
      ],
      top: motion.topCard,
      bodySize: content.bodySize,
      rtl: content.rtl,
    );
  }

  VoidCallback? _cancelRefresh;

  // A focus that moves is read where the frame settles it, not at each
  // change a touch's handover goes through.
  void _focusChanged() {
    if (_cancelRefresh != null) return;
    final clock = frames.clock;
    _cancelRefresh = clock.schedule(clock.now, (_) {
      _cancelRefresh = null;
      _highlight.refresh();
    });
  }

  void _tick() {
    if (_restructure()) setState(() {});
    _highlight.refresh();
  }

  /// Takes what the motion shows now for the next build; answers whether it
  /// is not what the last one showed.
  bool _restructure() {
    final structure = _structure();
    if (structure == _built) return false;
    if (structure.top != _built.top) {
      _keys.cardChanged(structure.top);
      _hover.cardChanged();
    } else {
      final was = _built.layouts[_built.top];
      final now = structure.layouts[structure.top];
      if (!identical(was, now)) _keys.cardRelaid(was, now);
    }
    _scroll.cover(structure.scrolls);
    _built = structure;
    return true;
  }

  @override
  bool get current => motion.isOpen && motion.topCard == _built.top;

  @override
  FocusNode get menuFocus => _host._menuFocus;

  void _hovered(Offset local) => _hover.hovered(
    _host._local(
      (context.findRenderObject()! as RenderBox).localToGlobal(local),
    ),
  );

  List<Interaction> _inputsOf(int id, MenuTarget target) {
    final card = _built.top;
    final submenu = target.kind == MenuTargetKind.submenu;
    return _rowInputs.putIfAbsent(
      (card, id, submenu),
      () => [
        _HoverInput(
          onHover: (_) => _hover.rowEntered(id),
          onExit: () => _hover.rowExited(id),
        ),
        PressInteraction(
          role: InteractionRole.content,
          onHighlightChanged: (t, {required highlighted}) =>
              _rowPressed(card, id, t, highlighted: highlighted),
          onTap: (t) {
            if (_built.top != card) return;
            _keys.choose(_ids.targetOf(id), pending: -1, at: t);
          },
        ),
        if (submenu)
          DwellInteraction(
            duration: motion.tuning.hoverOpenDelay,
            hovers: false,
            onDwell: (t) {
              if (!current || _built.top != card) return;
              command(
                (motion, t) => motion.openCard(t, _ids.targetOf(id)),
                at: t,
              );
            },
          ),
      ],
    );
  }

  void _rowPressed(int card, int id, double t, {required bool highlighted}) {
    if (!current || _built.top != card) return;
    final index = _ids.targetOf(id);
    if (highlighted) {
      command((motion, t) => motion.highlight(t, index), at: t);
    } else if (motion.highlighted == index && motion.highlightedCard == card) {
      command((motion, t) => motion.highlight(t, null), at: t);
    }
  }

  int? _zoneAt(Offset position) {
    if (!_host._rowsTake) return null;
    final row = motion.rowAt(position);
    return row == null ? null : _ids.idOf(row);
  }

  static MotionHaptic? _feedback(int id, InteractionEvent event) =>
      switch (event) {
        ScrubChangeEvent() => MotionHaptic.selection,
        _ => null,
      };

  MotionDriven _driven(
    SingleChildRenderObjectWidget Function(MenuMotion motion) template, {
    Widget? child,
    Key? key,
  }) => menuDriven(frames, template, child: child, key: key);

  // A blur too small to see costs a layer and shows nothing.
  late final _contentBlur = MotionSelection<double>(() {
    final motion = frames.value;
    return GlassFrame.visibleBlur(motion.contentBlur / motion.contentScale);
  }, clock: frames.clock);

  late final _lookBlur = MotionSelection<double>(
    () => GlassFrame.visibleBlur(frames.value.buttonLookBlur),
    clock: frames.clock,
  );

  late final _source = MotionSelection<MenuSource>(
    () => frames.value.source,
    clock: frames.clock,
  );

  Matrix4 _contentTransform() {
    final scale = motion.contentScale;
    final stretch = motion.contentStretch;
    return Matrix4.diagonal3Values(scale * stretch.dx, scale * stretch.dy, 1);
  }

  // A control's own look stretches across the blob as it grows; a picture
  // of a bar capsule's glyphs rides the blob as it is, every glyph inside.
  Matrix4 _lookTransform() {
    final blob = motion.buttonBlob;
    final stretch = _host._sourceLook == null ? motion.buttonLookStretch : 1.0;
    return Matrix4.diagonal3Values(blob.scale * stretch, blob.scale, 1);
  }

  @override
  Widget build(BuildContext context) {
    final structure = _built;
    final style = _host._said.style;
    final layouts = structure.layouts;
    final top = layouts.length - 1;
    final under = top == 0 ? layouts.length : top;
    final content = Stack(
      clipBehavior: Clip.none,
      children: [
        // A fade in a chain drops what it hides from screen readers, as
        // a transition's would not; the rows of an open menu are read from
        // its first frame, where they are clear yet.
        _driven(
          (motion) => Opacity(
            opacity: motion.contentOpacity.clamp(0.0, 1.0),
            alwaysIncludeSemantics: motion.isOpen,
          ),
          child: MotionTransition(
            blur: _contentBlur,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < under; i++)
                  _cards.card(i, layouts[i], style),
                for (final card in structure.leaving)
                  _cards.leaving(card, style),
              ],
            ),
          ),
        ),
        if (top > 0) _cards.card(top, layouts[top], style),
      ],
    );
    final sourceLook = IgnorePointer(
      child: _driven(
        (motion) => menuPlacement(
          motion.buttonBlob.localRect,
          Transform(
            alignment: Alignment.center,
            transform: _lookTransform(),
            child: Opacity(
              opacity:
                  motion.buttonLookOpacity.clamp(0.0, 1.0) * _host._sourceFade,
            ),
          ),
        ),
        // The source, which screen readers read in its place.
        child: ExcludeSemantics(
          child: MotionTransition(
            blur: _lookBlur,
            child: switch (_host._sourceLook) {
              final look? => MenuLookScope(
                source: _source,
                child: Center(child: look),
              ),
              null => _SourceMirror(host: _host, frames: frames),
            },
          ),
        ),
      ),
    );
    // A menu fading in place lies over its source, which fades on glass of
    // its own.
    final fades = motion.drawsSource && motion.fadesInPlace;
    // Whether the menu is no glass its source's could turn into.
    final ownBackground = style.backgroundBuilder != null;
    final shown = structure.open ? layouts[structure.top] : null;
    _items.update([
      for (final (i, target)
          in (shown?.targets ?? const <MenuTarget>[]).indexed)
        if (target.entry case GlassMenuItem(
          :final statesController?,
          :final enabled,
        ))
          (controller: statesController, zone: _ids.idOf(i), enabled: enabled),
      for (final element in shown?.elements ?? const <MenuPlaced>[])
        if (element.entry case GlassMenuItem(
          :final statesController?,
          :final enabled,
        ))
          (controller: statesController, zone: null, enabled: enabled),
    ]);
    final layer = InputZones<int>(
      zones: structure.open
          ? _keys.zonesOf(layouts[structure.top], _inputsOf)
          : const [],
      frameOf: _keys.frameOf,
      frames: _zoneFrames,
      controller: _zones,
      port: _host._port,
      slides: true,
      slidesFrom: (position) =>
          motion.areaAt(position) == MenuArea.list ||
          motion.onPreview(position),
      takesStops: true,
      zoneAt: _zoneAt,
      feedback: _feedback,
      arrows: InputZoneArrows.grid,
      stops: InputZoneStops.one,
      onEdge: _keys.edge,
      onReveal: _keys.reveal,
      onType: _keys.typeSelect,
      takesSpace: _keys.typesSpace,
      excludeChildSemantics: false,
      semanticsPolicy: MotionSemanticsPolicy.atRest,
      interactions: [_follow, _offRows, _offClick, _hoverInput],
      child: Stack(
        fit: StackFit.expand,
        children: [
          ..._host._backdrop(this),
          if (motion.drawsSource &&
              (fades || ownBackground) &&
              !_host._drawsSourceWhole)
            MenuBackground(
              live: frames,
              frameOf: () => menuSourceFrame(
                motion,
                sourceTint: _host._sourceTint,
                sourceGlass: _host._sourceGlass,
              ),
              builder: (context, frame) => GlassSurface.live(
                role: GlassRole.panel,
                frame: frame,
                child: const SizedBox.expand(),
              ),
            ),
          if (fades) sourceLook,
          MenuBackground(
            live: frames,
            frameOf: () => menuFrame(
              motion,
              sourceTint: ownBackground ? null : _host._sourceTint,
              drawsSourceWhole: ownBackground || _host._drawsSourceWhole,
              sourceGlass: _host._sourceGlass,
              opacity: motion.glassOpacity,
            ),
            builder: (context, frame) =>
                style.background(context, frame, isSubmenu: false),
          ),
          if (motion.drawsSource && !fades) sourceLook,
          _driven(
            (motion) => ClipRRect(
              clipper: MenuClip(
                motion.cards.length < 2 && motion.leavingCards.isEmpty
                    ? motion.menuBlob.rrect
                    : RRect.fromRectAndRadius(Rect.largest, Radius.zero),
              ),
              child: menuPlacement(
                motion.contentRect.topLeft & motion.menuRect.size,
                Transform(
                  alignment: Alignment.topLeft,
                  transform: _contentTransform(),
                ),
              ),
            ),
            child: IgnorePointer(
              ignoring: !structure.open,
              child: _KeptReading(
                bodySize: structure.bodySize,
                rtl: structure.rtl,
                child: content,
              ),
            ),
          ),
        ],
      ),
    );
    return InputCommands(
      shortcuts: menuShortcuts(_host._entries),
      actions: {
        DismissIntent: _MenuEscape(this),
        DirectionalFocusIntent: _MenuArrow(this),
        MenuItemIntent: _MenuKey(_host),
      },
      child: TypeSelectFocus(
        focusNode: _host._menuFocus,
        onType: (character, time) => _keys.typeSelect(-1, character, time),
        takesSpace: _keys.typesSpace,
        // A row that has the focus is chosen, though the keys that do it are
        // those of another item, or of the page.
        child: InputCommands(
          shortcuts: _choosing,
          child: _RoomWatcher(host: _host, child: layer),
        ),
      ),
    );
  }
}

/// [child] at the text size setting whose body text is [bodySize] tall and in
/// the reading direction it was laid out in, where those are no longer the ones
/// around it.
class const _KeptReading({
  required final double bodySize,
  required final bool rtl,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final size = GlassTextRole.body.size;
    final kept = bodySize / size;
    final around = GlassTextScale.of(context);
    final scale = around.scaler.scale(size) == bodySize
        ? around
        : GlassTextScale.of(context, min: kept, max: kept);
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: scale.apply(child),
    );
  }
}

/// Tells the host whether the room the menu was laid out in still stands,
/// in each frame's resolve phase in which it changed while the menu shows.
class const _RoomWatcher({
  required final _MenuHost<StatefulWidget> host,
  super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRoomWatcher(host);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderRoomWatcher renderObject,
  ) => renderObject.host = host;
}

class _RenderRoomWatcher(var _MenuHost<StatefulWidget> host)
    extends RenderProxyBox
    with MotionResolveHost {
  @override
  bool get resolvesEveryFrame => host._wantsResolve();

  @override
  void resolve() => host._resolve();
}

/// The source's content as it is now, drawn where it stands in the source,
/// in a box of the source's size: its own layer, which leaves the hidden
/// source for the menu's while the menu holds the source.
class const _SourceMirror({
  required final _MenuHost<StatefulWidget> host,
  required final Listenable frames,
}) extends LeafRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSourceMirror(host, frames)..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSourceMirror renderObject,
  ) => renderObject
    ..host = host
    ..frames = frames
    ..following = followsMotion(context);
}

class _RenderSourceMirror(
  var _MenuHost<StatefulWidget> host,
  var Listenable _frames,
) extends RenderBox with RenderMotionFollowMixin {
  this {
    motionFollow.hear([(_frames, _moved)]);
  }

  Listenable get frames => _frames;
  set frames(Listenable value) {
    if (identical(value, _frames)) return;
    _frames = value;
    motionFollow.hear([(_frames, _moved)]);
    markNeedsPaint();
  }

  // The content is no child here, so its own changes mark what is over it in
  // the source and never this: each frame that shows it takes its place and its
  // layer anew, the first one after the look was clear as well.
  void _moved() {
    if ((host._motion?.buttonLookOpacity ?? 0) > 0) markNeedsPaint();
  }

  final _transform = LayerHandle<TransformLayer>();

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final content = host.mounted ? host._sourceContent() : null;
    final overlay = host._overlayBox;
    final motion = host._motion;
    if (content == null ||
        overlay == null ||
        motion == null ||
        !host._heldSource.isHidden) {
      _transform.layer = null;
      return;
    }
    host._mirrored = content;
    _transform.layer = context.pushTransform(
      true,
      offset - motion.source.shape.topLeft,
      host._contentTo(overlay, content),
      (context, offset) => context.paintChild(content, offset),
      oldLayer: _transform.layer,
    );
  }

  @override
  void dispose() {
    _transform.layer = null;
    super.dispose();
  }
}
