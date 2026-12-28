part of 'sheet.dart';

/// Lays what it holds in the part of the view left of a band that splits the
/// view from top to bottom, as [RawGlassSheet] lays its sheet: the glass
/// sheet's route lays its own wrappers there too, so what they read is the
/// media the sheet stands in. Laid twice, it changes nothing the second time:
/// the part it gives holds no band.
///
/// UIKit's page sheet on the iPhone Duo half open stands in that part in
/// either reading direction (fold passport). A band across the view, in the
/// laptop posture, leaves the sheet across it.
///
/// The part is no window of its own: it keeps the size classes of the window it
/// is a part of, and a bar column at the right stands past the band.
@internal
class const GlassSheetBand({required final Widget child, super.key})
    extends StatelessWidget {
  /// Lays [child] left of the band.
  this;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // The same widgets with a band and without one: a fold that opens under
    // the sheet keeps the state of its content.
    final band = media.verticalBand;
    final width = band?.center.dx ?? media.size.width;
    final environment = GlassEnvironment.of(context);
    return Padding(
      padding: EdgeInsets.only(right: media.size.width - width),
      child: MediaQuery(
        data: band == null ? media : _leftOf(band, media),
        child: GlassEnvironmentOverride(
          horizontalSizeClass: environment.horizontalSizeClass,
          verticalSizeClass: environment.verticalSizeClass,
          barColumn:
              band != null &&
                  environment.barColumn.side == GlassBarColumnSide.right
              ? GlassBarColumn.none
              : environment.barColumn,
          child: child,
        ),
      ),
    );
  }

  static MediaQueryData _leftOf(Rect band, MediaQueryData media) {
    final part = Offset.zero & Size(band.center.dx, media.size.height);
    final inner = part.width - band.left;
    return media.copyWith(
      size: part.size,
      padding: media.padding.copyWith(right: inner),
      viewPadding: media.viewPadding.copyWith(right: inner),
      viewInsets: media.viewInsets.copyWith(right: 0),
      displayFeatures: [
        for (final feature in media.displayFeatures)
          if (feature.bounds != band && feature.bounds.overlaps(part)) feature,
      ],
    );
  }
}

class const _SheetView({required final RawGlassSheet sheet})
    extends StatefulWidget {
  @override
  State<_SheetView> createState() => _SheetViewState();
}

class _SheetViewState()
    extends State<_SheetView>
    with RestorationMixin<_SheetView>, _RestoresDetent<_SheetView>
    implements GlassSheet {
  // Everything _publish reads, so a frame that moved the sheet publishes it
  // and one that did not costs nothing.
  late final MotionSelection<Object?> _frames = widget.sheet.motion.select((m) {
    final layout = m.lastLayout;
    if (layout == null) return null;
    return (
      m.laidHeight,
      m.visibleRect(layout.size.height),
      m.zoom,
      m.liquid?.rounding,
      m.bottomRadius,
      m.fill,
      _raised.isNotEmpty,
    );
  });
  // What the motion raised and the sheet has not answered yet.
  final List<SheetEvent> _raised = [];
  // The touches on the sheet, on the page above it and in its content, one of
  // which may drag it.
  late final _fingers = _SheetFingers(this);
  // The sheet's container, whose place on the screen a source the sheet
  // zooms out of is placed against.
  final _container = GlobalKey();
  // How the container lies on the screen, read as its size reaches the law:
  // a build may have it out of the tree, on its way to another place.
  Matrix4 _toScreen = Matrix4.identity();
  final _contentKey = GlobalKey();
  // The source's look while the sheet zooms, stretched over the container:
  // its size and how opaque it is, and the container in the sheet's
  // coordinates.
  late final MotionSelection<_LookPose?> _look = widget.sheet.motion.select((
    m,
  ) {
    final zoom = m.zoom;
    final zoomed = _zoomed(m, Radius.zero, Radius.zero);
    if (zoom == null || zoomed == null) return null;
    return (size: zoom.source, over: zoomed.body.size, opacity: zoom.look);
  });
  // What is shown from inside the sheet stands on.
  late final _SheetStack _stack = _SheetStack(this);
  // What the sheet was built with first, which it lets go of as it goes
  // whatever a later build gives.
  late final GlassSheetController? _controller = _spec.controller;
  late final GlassStackHost? _stackedOn = _spec.stackedOn;
  // Whether the sheet below is docked, which leaves a band of it showing
  // above this one, until it goes: heard as it changes. A host of the app's own
  // is read as the sheet's place is.
  late final MotionSelection<bool>? _belowDocked = switch (_stackedOn) {
    GlassSheetStackHost(:final _sheet?) => _sheet.widget.sheet.motion.select(
      (m) =>
          m.dock >= 1 &&
          switch (m.presence) {
            PresenceStatus.opening || PresenceStatus.shown => true,
            PresenceStatus.leaving || PresenceStatus.hidden => false,
          },
    ),
    _ => null,
  };
  // How much of the band its place leaves above it the sheet has gone down by,
  // 0 to 1: on its way with the sheet's top, on the sheet's own spring, as the
  // sheet below docks or leaves its dock.
  late final _band = MotionValue<double>(
    0,
    spring: widget.sheet.motion.ownSpring,
    clock: widget.sheet.motion.clock,
  );
  late final GlassSheetStackHost? _stackHost = _spec.stackHost;
  final _frame = ValueNotifier(
    _Frame(
      height: 0,
      room: 0,
      transform: Matrix4.identity(),
      body: RSuperellipse.zero,
    ),
  );
  final ValueNotifier<double> _fill = ValueNotifier<double>(0);
  // What the content sits on: the glass share, 1 - [_fill].
  final ValueNotifier<double> _glassShare = ValueNotifier<double>(1);
  // How far the sheet has become a capsule, which a page in it reads.
  late final _SheetCapsule _capsule = _SheetCapsule(widget.sheet.motion);
  // Whether the sheet grows out of a glass source or back into it, its glass
  // and the source's fused on the container (SheetMotionLiquid.liquid).
  late final MotionSelection<bool> _liquid = widget.sheet.motion.select(
    (m) => m.liquid != null,
  );
  // Whether that fused glass draws: not where the sheet's docked fill, whole,
  // covers it.
  late final MotionSelection<bool> _fusedGlass = widget.sheet.motion.select(
    (m) => m.liquid != null && m.fill < 1,
  );
  // Whether the sheet draws its own background: in a liquid zoom only its
  // docked fill, over the fused glass ([_glassFrame]).
  late final MotionSelection<bool> _ownBackground = widget.sheet.motion.select(
    (m) => m.liquid == null || m.fill > 0,
  );
  // How opaque the whole sheet is as it zooms: as its source is there.
  late final MotionSelection<double> _opacity = widget.sheet.motion.select(
    (m) => m.zoom?.opacity ?? 1,
  );
  // How far the sheet's content shows through a liquid zoom.
  late final MotionSelection<double> _shown = widget.sheet.motion.select(
    (m) => 1 - (m.liquid?.look ?? 0),
  );
  // The fused glass of a liquid zoom, in the container's coordinates: the
  // sheet's corners of the moment, the source's glass, and the source's
  // tint as long as its look shows.
  late final MotionSelection<GlassFrame> _liquidFrame = widget.sheet.motion
      .select((m) {
        final liquid = m.liquid;
        if (liquid == null) return const GlassFrame();
        final tint = liquid.glass.tint;
        return GlassFrame(
          outline: _fusedOutline(m),
          tint: tint?.withValues(alpha: tint.a * liquid.look),
        );
      });
  GlassOutline? _fusedOutline(SheetMotion motion) => motion.liquid?.outline(
    motion.topRadius,
    motion.bottomRadius,
  );
  // The glass's outline: the top corners' radius and the bottom corners'
  // of the moment, one shape, so its rim runs round the bottom corners. It
  // hides while a liquid zoom draws the glass ([_liquidFrame]).
  late final MotionSelection<GlassFrame> _glassFrame = widget.sheet.motion
      .select((m) {
        if (!m.isLaidOut) {
          return GlassFrame(
            shape: LiquidRoundedSuperellipse.vertical(
              top: m.topRadius,
              bottom: m.topRadius,
            ),
          );
        }
        final top = Radius.circular(m.topRadius);
        final bottom = Radius.circular(m.bottomRadius);
        final zoomed = _zoomed(m, top, bottom);
        return GlassFrame(
          shape: LiquidRoundedSuperellipse.vertical(
            top: (zoomed?.top ?? top).x,
            bottom: (zoomed?.bottom ?? bottom).x,
          ),
          rect: zoomed?.body,
          opacity: m.liquid == null ? 1 : 0,
        );
      });

  // Where the sheet draws in its container and how tall it is laid out there:
  // as its motion has it, less what it gives way under the sheets stacked on
  // it.
  //
  // One that floats draws in to where a shorter sheet over it stands, in step
  // with that one's way in, so nothing of it is left to vanish as it hides, and
  // grows back as that one leaves. A docked one gives no way, and one under a
  // sheet as tall or taller has none to give.
  //
  // Measured on the iOS 27.3 simulator: sheets of 200, 260 and 300 points that
  // come and go over one at medium, and over one at large. NEAR: under a finger
  // that pulls the upper one, under a capsule, whose sides stand further in,
  // and as the lower one docks or zooms.
  ({Rect rect, double height}) _drawn(SheetMotion motion) {
    final rect = motion.visibleRect(motion.lastLayout!.size.height);
    final height = motion.laidHeight;
    final floats = 1 - motion.dock;
    final place = motion.place!;
    var left = place;
    for (final above in _stack._above.whereType<_SheetPresence>()) {
      final covered = above.place?.intersect(left) ?? left;
      if (floats <= 0 || covered == left) continue;
      left = Rect.lerp(left, covered, above.entry * floats)!;
    }
    if (left == place) return (rect: rect, height: height);
    final across = rect.width / place.width;
    final down = rect.height / place.height;
    return (
      rect: Rect.fromLTRB(
        rect.left + (left.left - place.left) * across,
        rect.top + (left.top - place.top) * down,
        rect.right + (left.right - place.right) * across,
        rect.bottom + (left.bottom - place.bottom) * down,
      ),
      height: height * left.height / place.height * place.width / left.width,
    );
  }

  // A sheet zooming out of its source or back into it, in its own
  // coordinates: laid out at its size, it is drawn scaled to cover the
  // container from its top leading corner, so the container never shows
  // past the sheet; its body is the container, and its corners are on
  // their way from the source's to its own.
  ({double scale, Rect body, Radius top, Radius bottom})? _zoomed(
    SheetMotion motion,
    Radius top,
    Radius bottom,
  ) {
    final zoom = motion.zoom;
    final width = motion.lastLayout?.size.width ?? 0;
    if (zoom == null || width <= 0) return null;
    final (:rect, :height) = _drawn(motion);
    if (height <= 0) return null;
    final scale = math.max(rect.width / width, rect.height / height);
    if (scale <= 0) return null;
    final body = Rect.fromLTWH(0, 0, rect.width / scale, rect.height / scale);
    if (motion.liquid case final liquid?) {
      return (
        scale: scale,
        body: body,
        top: Radius.circular(liquid.radiusFor(top.x) / scale),
        bottom: Radius.circular(liquid.radiusFor(bottom.x) / scale),
      );
    }
    final from = Radius.circular(zoom.sourceRadius / scale);
    return (
      scale: scale,
      body: body,
      top: Radius.lerp(from, top, zoom.reach)!,
      bottom: Radius.lerp(from, bottom, zoom.reach)!,
    );
  }

  // The detent the sheet rests at or heads to, as an index of its detents.
  @override
  final _DetentIndex _detent = _DetentIndex();
  // The route's detents until the app sets others.
  late List<GlassSheetDetent> _detents = _spec.detents;
  late GlassSheetDetent? _largestUndimmed = _spec.largestUndimmedDetent;
  // The app's detent while its resolver makes it inactive: the sheet rests
  // at the active detent nearest its height meanwhile, and returns to it.
  GlassSheetDetent? _wanted;
  // The layout the law last took, which orders the detents the drag handle
  // steps through.
  final _laidOut = ValueNotifier<SheetLayout?>(null);
  late final _range = _DetentRange(this);
  late final List<Interaction> _detentInput = [
    CommandInteraction(onAdjust: (input) => _step(input.time, input.command)),
  ];
  // Where the sheet stands, which [_stand] alone writes, from its first
  // dependencies on.
  _SheetPlace? _stands;
  _SheetPlace get _place => _stands!;
  SheetStance get _stance => _place.stance;
  // The size of the container the law lays the sheet out in, null before it is
  // measured.
  late Size? _size = widget.sheet.motion.lastLayout?.size;
  bool get _fullScreen => _stance is FullScreenSheetStance;
  // The keyboard the sheet lays out over: where the guide sends it, the
  // keyboard's rest while UIKit announces it moving.
  late final GlassKeyboardGuide _guide = GlassKeyboardGuide(
    clock: widget.sheet.motion.clock,
  );
  // The keyboard in this frame, which the content's insets read.
  double _liveKeyboard = 0;
  double _restKeyboard = 0;
  double _keyboardCover = 0;
  // How far the keyboard went in the frame it last moved in, over the screen or
  // over the content, whichever is more.
  ({double at, double by}) _keyboardStep = (at: double.nan, by: 0);
  // This sheet as the presentation it stacks on reads it.
  late final _SheetPresence _presence = _SheetPresence(this);
  // What the sheet dims what lies under it with, alpha included.
  final _dimming = ValueNotifier(const Color(0x00000000));
  double? _fitted;
  // How tall a card that fits its content is: as its content, but where the
  // keyboard covers some of the card, whose content may give it room. A card
  // that followed it would leave more or less of itself to cover.
  double? _cardHeight;
  // What measures it, anew each time [_fitted] is forgotten: one that stays
  // tells no height it has told.
  Key _fit = UniqueKey();
  final _dragHandleRegion = GlobalKey();
  final _dragHandleStates = WidgetStatesController();
  final _body = GlobalKey();

  @override
  RawGlassSheet get _spec => widget.sheet;

  SheetMotion? get _motion =>
      widget.sheet.motion.isLaidOut ? widget.sheet.motion : null;

  bool get _dismissing => _spec.dismissing.value;

  double get _now => widget.sheet.motion.clock.now;

  // The time a release or a cancel acts at: the frame's, not an earlier
  // stamp's.
  double get _frameTime => widget.sheet.motion.clock.frameTime;

  @override
  List<GlassSheetDetent> get detents => _detents;

  @override
  GlassSheetDetent? get largestUndimmedDetent => _largestUndimmed;

  @override
  GlassSheetDetent get detent => detents[_detent.value];

  @override
  void initState() {
    super.initState();
    assert(
      _spec.detents.isNotEmpty,
      'The detents of a sheet are empty: name a height it rests at, such '
      'as GlassSheetDetent.medium.',
    );
    _detent.value = math.max(
      0,
      detents.indexOf(_spec.initialDetent ?? detents[0]),
    );
    _frames
      // What a layout or a source it moves changes shows in its own frame.
      ..addRenderListener(_publish)
      ..addListener(_stepped);
    widget.sheet.motion.host = _raised.add;
    _controller?._attach(this);
    _stack.addListener(_publish);
    _stackHost?._sheet = this;
    _belowDocked?.addListener(_restand);
    _band.addListener(_publish);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _guide.read(context, jump: true);
    _readDimming();
    final live = GlassKeyboard.heightOf(context);
    _stepKeyboard(live - _liveKeyboard);
    _liveKeyboard = live;
    _restKeyboard = GlassKeyboard.of(context).restHeight;
    _fingers.arm(context);
    widget.sheet.motion.displayRadius = MediaQuery.maybeDisplayCornerRadiiOf(
      context,
    )?.bottomLeft.x;
    _stand();
    _publish();
  }

  void _readDimming() {
    final dimming = glassDimmingColorOf(context, _spec.dimmingColor);
    _dimming.value = dimming;
    widget.sheet.motion.dimOpacity = dimming.a;
  }

  // Read as it is heard: a dock that turns and turns back between two steps of
  // the clock is then told again, where the selection would else tell of none.
  bool get _overDocked => switch (_stackedOn) {
    null || GlassSheetStackHost(_sheet: null) => false,
    final host => _belowDocked?.value ?? host.dock >= 1,
  };

  // Whether the sheet is stacked on what it was shown from: a card is not.
  bool _stacked = false;

  void _restack() {
    final host = _stackedOn;
    final stacks = host != null && _stance is! FormSheetStance;
    if (stacks == _stacked) return;
    _stacked = stacks;
    if (stacks) {
      host.stack(_presence);
    } else {
      host?.unstack(_presence);
    }
  }

  // Whether the sheet stacks on the one below, and the one shown from it on
  // the sheet, follows where each of them stands. A card takes no part in it
  // wherever it goes, over a keyboard or as its content grows.
  void _stoodElsewhere(SheetStance was) {
    if (was is FormSheetStance && _stance is FormSheetStance) return;
    widget.sheet.motion.restacked();
    if (_stackedOn case GlassSheetStackHost(:final _sheet?)) {
      _sheet._stack._moved();
    }
    for (final _SheetPresence(:_sheet)
        in _stack._shown.whereType<_SheetPresence>()) {
      _sheet.widget.sheet.motion.restacked();
    }
  }

  // Whether what the sheet was shown from draws itself under it.
  bool get _stacks =>
      _stacked &&
      switch (_stackedOn) {
        GlassSheetStackHost(:final _sheet?) => _sheet._stack._takes(this),
        _ => true,
      };

  // Reads where the sheet stands and, where that or its detents changed, lays
  // it out there; whether it did.
  bool _stand({bool detentsChanged = false}) {
    final fitsCard =
        _spec.placement == GlassSheetPlacement.automatic &&
        _detents.every((detent) => detent.isFitted);
    final place = _placeOf(
      context,
      _spec,
      detented: !fitsCard && _detents.any((detent) => !detent.isLarge),
      keyboard: _guide.target,
      overDocked: _overDocked,
      cardHeight: fitsCard ? _cardHeight ?? double.infinity : null,
    );
    if (place == _stands && !detentsChanged) return false;
    final size = _sizeAt(place);
    final stood = _stands;
    final was = stood?.stance;
    _stands = place;
    if (stood?.banded != place.banded) {
      final band = place.banded ? 1.0 : 0.0;
      stood?.window == place.window
          ? _band.retarget(_now, band)
          : _band.snap(_now, band);
    }
    _restack();
    if (was != null && was != _stance) _stoodElsewhere(was);
    widget.sheet.motion.preferredRadius = place.cornerRadius;
    return _layout(_now, size);
  }

  // The container's size at [place]: a window that changes its size lays out a
  // container across it later in this frame, and the law hears of the size and
  // the place that belong together. What layout finds otherwise it tells
  // ([_SheetMeasure]).
  Size? _sizeAt(_SheetPlace place) {
    final was = _stands;
    return was != null && was.window != place.window && _size == was.room
        ? place.room
        : _size;
  }

  @override
  void didUpdateWidget(_SheetView oldWidget) {
    super.didUpdateWidget(oldWidget);
    assert(
      identical(oldWidget.sheet.motion, widget.sheet.motion),
      'A RawGlassSheet was given another motion: give the sheet the same '
      'one in every build, or another key.',
    );
    if (oldWidget.sheet.dimmingColor != _spec.dimmingColor) _readDimming();
    _restand();
  }

  void _restand() {
    if (_stand()) _publish();
  }

  @override
  void dispose() {
    _belowDocked?.removeListener(_restand);
    _band.removeListener(_publish);
    if (_stacked) _stackedOn?.unstack(_presence);
    _stack
      ..removeListener(_publish)
      ..dispose();
    final host = _stackHost;
    if (identical(host?._sheet, this)) host?._sheet = null;
    _guide.dispose();
    _dimming.dispose();
    _controller?._detach(this);
    _fingers.dispose();
    _frames
      ..removeRenderListener(_publish)
      ..removeListener(_stepped);
    final motion = widget.sheet.motion;
    if (motion.host == _raised.add) motion.host = null;
    _dragHandleStates.dispose();
    _laidOut.dispose();
    _frame.dispose();
    _fill.dispose();
    _glassShare.dispose();
    _detent.dispose();
    super.dispose();
  }

  void _stepped() {
    _deliver();
    // A sheet that comes over a keyboard builds its content before its first
    // layout says where it rests.
    if (_coverOf(widget.sheet.motion) != _keyboardCover) setState(() {});
  }

  // How much of the content, in its own points, the keyboard covers. A
  // card's frame springs on its own when the keyboard is announced, ahead
  // of or behind the keyboard, so its content measures the keyboard
  // against the frame drawn in this frame, not the rest the frame heads to.
  double _coverOf(SheetMotion motion) {
    final layout = motion.lastLayout;
    if (_stance is! FormSheetStance || layout == null) {
      return motion.keyboardOver(_liveKeyboard);
    }
    final drawn = motion.visibleRect(layout.size.height);
    if (drawn.height <= 0) return 0;
    final over = drawn.bottom - (layout.size.height - _liveKeyboard);
    return over.clamp(0.0, drawn.height) * motion.laidHeight / drawn.height;
  }

  @override
  void animateTo(GlassSheetDetent detent) {
    final i = detents.indexOf(detent);
    final motion = _motion;
    if (i < 0 || motion == null || _dismissing) return;
    final at = motion.indexOfDetent(i);
    if (at < 0) return;
    _wanted = null;
    motion.animateTo(_now, at);
    // A sheet the keyboard has raised may stand there already: it stays
    // there once the keyboard has gone.
    _detent.value = i;
    _deliver();
  }

  @override
  void setDetents(
    List<GlassSheetDetent> detents, {
    GlassSheetDetent? selected,
    GlassSheetDetent? largestUndimmedDetent,
  }) {
    assert(
      detents.isNotEmpty,
      'The detents of a sheet are empty: name a height it rests at, such '
      'as GlassSheetDetent.medium.',
    );
    if (_dismissing) return;
    // The law tells of its detents by their index in those it has now.
    _deliver();
    final current = _wanted ?? detent;
    var keep = detents.indexOf(current);
    if (keep < 0 && selected != null) keep = detents.indexOf(selected);
    if (keep < 0) keep = _nearestIn(detents);
    bool fitted(List<GlassSheetDetent> list) => list.any((d) => d.isFitted);
    final refit = fitted(detents) != fitted(_detents);
    _detents = List.unmodifiable(detents);
    _largestUndimmed = largestUndimmedDetent;
    _wanted = null;
    if (refit) {
      _content = null;
      _fitted = null;
      _cardHeight = null;
      _fit = UniqueKey();
    }
    _detent.point(
      keep,
      changed: detents[keep] != current,
      layOut: () {
        _keepDetent();
        setState(() {});
        if (_stand(detentsChanged: true)) _publish();
      },
    );
  }

  // The position in [detents] of the detent nearest the height the sheet
  // rests at or heads to; the first before the sheet's first layout.
  int _nearestIn(List<GlassSheetDetent> detents) {
    final size = _size;
    if (size == null) return 0;
    final resolved = _layoutOf(
      size,
      detents: detents,
      selected: detents.first,
    ).resolve();
    return _nearestOf(resolved.heights, resolved.order);
  }

  // Of the detents at [order] with [heights], the position of the one
  // nearest the height the sheet heads to, the lowest before its first
  // layout.
  int _nearestOf(List<double> heights, List<int> order) {
    final motion = widget.sheet.motion;
    final from = motion.isLaidOut ? motion.heights[motion.index] : 0.0;
    var best = 0;
    for (var i = 1; i < heights.length; i++) {
      if ((heights[i] - from).abs() < (heights[best] - from).abs()) best = i;
    }
    return order[best];
  }

  @override
  void invalidateDetents() {
    if (_dismissing) return;
    if (_layout(_now, _size, resolve: true)) {
      _publish();
    }
  }

  void _deliver() {
    final motion = _motion;
    if (motion == null) return;
    final raised = List.of(_raised);
    _raised.clear();
    for (final event in raised) {
      if (!mounted) return;
      switch (event) {
        case SheetDetentChanged(:final index, :final byUser):
          _detent.value = motion.detentAt(index);
          // UIKit reports a detent the user picks, not one set from code.
          if (byUser) {
            _wanted = null;
            final at = detent;
            tellApp(() => _spec.onDetentChanged?.call(at));
          }
        case SheetDismissed() || SheetDismissRefused():
          if (!_dismissing) tellApp(_spec.onDismiss);
      }
    }
  }

  bool get _dismissAllowed => _spec.canDismiss();

  // Reads where the container stands on the screen, which a window that grows
  // changes without its size. The last one stands while a build has it out of
  // the tree.
  void _readPlace() {
    final box = switch (_container.currentContext) {
      RenderObjectElement(:final renderObject) => renderObject,
      _ => null,
    };
    if (box == null || !box.attached) return;
    _toScreen = box.getTransformTo(null);
    widget.sheet.motion.origin = MatrixUtils.transformPoint(
      _toScreen,
      Offset.zero,
    );
  }

  // The container's size reaches the law in the frame's resolve phase, so
  // the sheet's first frame draws it where it starts.
  void _sized(Size size) {
    if (!mounted) return;
    final t = _now;
    _readPlace();
    _layout(t, size);
    _publish();
  }

  void _stepKeyboard(double by) {
    if (by == 0) return;
    final t = _frameTime;
    final last = _keyboardStep;
    _keyboardStep = (
      at: t,
      by: last.at == t ? math.max(last.by, by.abs()) : by.abs(),
    );
  }

  // What the content's height changes by moves the sheet on its spring, but
  // for as much as the keyboard moved in this frame: content that folds under
  // it, or pads for it, changes with it, and the sheet too.
  void _fittedHeight(double t, Size size) {
    final was = _fitted;
    final height = size.height;
    if (!mounted || was == height) return;
    final motion = widget.sheet.motion;
    final first = !motion.isLaidOut;
    final step = _keyboardStep;
    if (was != null && step.at == _frameTime) {
      final by = height - was;
      _fitted = by.abs() <= step.by ? height : was + step.by * by.sign;
      _layout(t, _size, fittedOver: _liveKeyboard);
    }
    final refits = _fitted != height;
    _fitted = height;
    if (_fitCard()) {
      motion.clock.schedulePublish(() {
        if (mounted) setState(() {});
      });
    }
    if (refits) _layout(t, _size);
    if (first) _publish();
  }

  // Gives a card that fits its content the height of it, where it may take it;
  // whether that moved the card.
  bool _fitCard() {
    if (_cardHeight == _fitted || _cardHeight != null && _keyboardCover > 0) {
      return false;
    }
    _cardHeight = _fitted;
    final was = _place;
    _restand();
    return _place != was;
  }

  SheetLayout _layoutOf(
    Size size, {
    required List<GlassSheetDetent> detents,
    required GlassSheetDetent selected,
    GlassSheetDetent? largestUndimmed,
  }) => SheetLayout(
    size: size,
    padding: _place.padding,
    keyboard: _place.keyboard,
    fittedHeight: _fitted,
    detents: detents,
    selected: selected,
    largestUndimmed: largestUndimmed,
    stance: _stance,
    topOffset: _place.topOffset,
    horizontalSizeClass: _place.horizontalSizeClass,
    verticalSizeClass: _place.verticalSizeClass,
  );

  bool _layout(
    double t,
    Size? size, {
    bool resolve = false,
    double? fittedOver,
  }) {
    if (size == null) return false;
    _size = size;
    final motion = widget.sheet.motion;
    // One that fits its content waits for the content's height, measured right
    // after its container: it comes in as tall as it stands.
    if (_fitted == null &&
        !motion.isLaidOut &&
        detents.any((detent) => detent.isFitted)) {
      return false;
    }
    // A form sheet's card has the one detent, its frame.
    if (_stance is FormSheetStance) {
      motion.layout(
        t,
        resolve: resolve,
        keyboardSprings: _guide.springs,
        _layoutOf(
          size,
          detents: const [GlassSheetDetent.large],
          selected: GlassSheetDetent.large,
        ),
      );
      _laidOut.value = motion.lastLayout;
      return true;
    }
    var layout = _layoutOf(
      size,
      detents: detents,
      selected: _wanted ?? detent,
      largestUndimmed: _largestUndimmed,
    );
    // The law resolves the detents again only on a new layout or when asked
    // to, and so does the sheet: a resolver that changed its answer waits
    // for invalidateDetents.
    final last = motion.lastLayout;
    if (!resolve &&
        last != null &&
        layout.copyWith(selected: last.selected) == last) {
      return true;
    }
    final resolved = layout.resolve();
    if (!resolved.active) {
      if (kDebugMode) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: FlutterError(
              'Every detent of a glass sheet is inactive.\n'
              'A custom detent whose resolver answers null is inactive, and '
              'a sheet rests at an active one; the sheet keeps the heights '
              'it resolved last.',
            ),
            library: 'apple_liquid_glass',
          ),
        );
      }
      if (motion.isLaidOut) return false;
    }
    final shown = _shownOf(resolved.heights, resolved.order);
    layout = layout.copyWith(selected: detents[shown]);
    motion.layout(
      t,
      layout,
      resolve: resolve,
      keyboardSprings: _guide.springs,
      fittedOver: fittedOver,
    );
    _laidOut.value = motion.lastLayout;
    // The law keeps its place among the heights, not its detent, when the
    // detents change or one turns inactive or active.
    if (!layout.raised && !motion.isDragging && !motion.isDismissing) {
      final at = motion.indexOfDetent(shown);
      if (at != motion.index) {
        motion.animateTo(t, at);
      } else if (_detent.value != shown) {
        motion.clock.schedulePublish(() {
          if (mounted) _detent.value = shown;
        });
      }
    }
    return true;
  }

  // The position in [detents] the sheet shows: the app's detent where it is
  // active, else the active one nearest the height the sheet heads to.
  int _shownOf(List<double> heights, List<int> order) {
    final wanted = _wanted ?? detent;
    final at = detents.indexOf(wanted);
    if (order.contains(at)) {
      _wanted = null;
      return at;
    }
    _wanted = wanted;
    return _nearestOf(heights, order);
  }

  void _publish() {
    final motion = _motion;
    if (motion == null) return;
    // Read as it is drawn: a motion that is back where [_frames] told it last
    // by the time the content is laid out is then told again.
    final _ = _frames.value;
    final size = motion.lastLayout!.size;
    final (rect: drawn, height: h) = _drawn(motion);
    var bottom = Radius.circular(motion.bottomRadius);
    var top = Radius.circular(motion.topRadius);
    var body = Size(size.width, h);
    final zoomed = _zoomed(motion, top, bottom);
    if (zoomed != null) {
      body = zoomed.body.size;
      top = zoomed.top;
      bottom = zoomed.bottom;
    }
    final k =
        zoomed?.scale ?? (size.width <= 0 ? 1.0 : drawn.width / size.width);
    final ky = zoomed == null && motion.stretch != 1 && h > 0
        ? drawn.height / h
        : k;
    final transform = Matrix4.translationValues(drawn.left, drawn.top, 0);
    transform.multiply(Matrix4.diagonal3Values(k, ky, 1));
    var hidden = false;
    var cover = const Color(0x00000000);
    var depth = 0.0;
    var pressed = 0.0;
    for (final stacked in _stack._above) {
      // A sheet dims this one as it dims the page; another presentation
      // stacked here says no color, so this sheet's own stands in.
      final color = stacked is _SheetPresence
          ? stacked.dimmingColor
          : _dimming.value;
      final share =
          SheetLayout.stackCover +
          (SheetLayout.deepStackCover - SheetLayout.stackCover) *
              stacked.stackedDimming;
      cover = Color.alphaBlend(
        color.withValues(
          alpha: (color.a * stacked.dimming * share).clamp(0.0, 1.0),
        ),
        cover,
      );
      depth = _joined(depth, stacked.entry * stacked.dock);
      pressed = _joined(pressed, stacked.recede);
      if (motion.dock <= 0 && stacked.presence == PresenceStatus.shown) {
        hidden = true;
      }
    }
    if (motion.dock > 0 && (depth != 0 || pressed != 0)) {
      // A sheet stacked on this one presses it back as it comes in at its
      // largest, not while it floats over it: the top corners round to the
      // display's. NEAR, not measured: iPhone Duo's, which do not stand in the
      // display's, stay as they are.
      if (_stance is! InsetSheetStance) {
        top = Radius.lerp(top, Radius.circular(motion.dockedRadius), depth)!;
      }
      if (!motion.traits.reduceMotion) {
        final _SheetPlace(:padding, :topOffset, :banded) = _place;
        SheetRecede recede({required bool banded, required double top}) =>
            SheetLayout.recede(
              depth: depth,
              recede: pressed,
              width: size.width,
              top: drawn.top,
              fullTop: top,
              topOffset: topOffset,
              banded: banded,
              insetBothSides: _place.insetBothSides,
            );
        final top = banded ? padding.top - topOffset : padding.top;
        final SheetRecede(:scale, shift: free) = recede(
          banded: false,
          top: top,
        );
        final under = recede(banded: true, top: top + topOffset).shift;
        final shift = free + (under - free) * _band.valueAt(_now);
        transform.setFrom(
          Matrix4.translationValues(shift.dx, shift.dy, 0)
            ..scaleByDouble(scale, scale, 1, 1)
            ..multiply(transform),
        );
      }
    }
    _frame.value = _Frame(
      hidden: hidden,
      cover: cover,
      height: h,
      room: motion.laidHeight,
      transform: transform,
      body: RSuperellipse.fromLTRBAndCorners(
        0,
        0,
        body.width,
        body.height,
        topLeft: top,
        topRight: top,
        bottomLeft: bottom,
        bottomRight: bottom,
      ),
      glassEdge: _fusedOutline(motion)?.path,
    );
    _fill.value = motion.fill;
    _glassShare.value = 1 - motion.fill;
    _controller?._drawnAt(this, _now, () {
      _readPlace();
      return MatrixUtils.transformRect(
        _toScreen,
        MatrixUtils.transformRect(transform, Offset.zero & body),
      );
    });
  }

  // Whether a region that acts lies under [global] in the sheet, other than
  // the drag handle's own.
  bool _controlAt(Offset global) {
    final result = HitTestResult();
    RendererBinding.instance.hitTestInView(
      result,
      global,
      View.of(context).viewId,
    );
    final handle = _dragHandleRegion.currentContext?.findRenderObject();
    return result.path.any(
      (entry) =>
          !identical(entry.target, handle) && InputRegion.actsAt(entry.target),
    );
  }

  // The content widget is reused while its builder holds, so a rebuild of
  // the chrome (each keyboard-inset frame) leaves the builder alone. A
  // detent change hands the scope a new detent over the same content: only
  // what reads the sheet through GlassSheet.of rebuilds.
  Widget? _content;
  WidgetBuilder? _contentBuilder;

  // The background and the drag handle band's drawing likewise: the builders
  // run in elements of their own, again only when the builder, the
  // stance or, for the drag handle, the detents or whether it shows change.
  Widget? _background;
  RawGlassSheetBackgroundBuilder? _backgroundBuilder;
  SheetStance? _backgroundStance;
  Widget? _liquidBackground;
  RawGlassSheetBackgroundBuilder? _liquidBuilder;
  SheetStance? _liquidStance;
  Widget? _dragHandlePart;
  RawGlassSheetDragHandleBuilder? _dragHandleBuilder;
  List<GlassSheetDetent>? _dragHandleDetents;
  bool? _dragHandleShown;

  Widget _contentFor() {
    var content = _content;
    final builder = _spec.builder;
    if (content == null || builder != _contentBuilder) {
      _contentBuilder = builder;
      // Detents that come to fit the content, or no longer do, wrap it
      // another way: the key keeps its state.
      final app = PrimaryScrollController(
        key: _contentKey,
        controller: _fingers.scroll,
        child: Builder(builder: builder),
      );
      content = _content = detents.any((d) => d.isFitted)
          ? Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: double.infinity,
                child: MotionMeasure(
                  key: _fit,
                  onSize: _fittedHeight,
                  child: app,
                ),
              ),
            )
          : app;
    }
    return content;
  }

  Widget _backgroundFor() {
    var background = _background;
    final builder = _spec.backgroundBuilder;
    if (background == null ||
        builder != _backgroundBuilder ||
        _stance != _backgroundStance) {
      _backgroundBuilder = builder;
      _backgroundStance = _stance;
      final details = RawGlassSheetBackgroundDetails(
        frame: _glassFrame,
        fill: _fill,
        stance: _stance,
      );
      background = _background = builder == null
          ? const SizedBox.shrink()
          : Builder(builder: (context) => builder(context, details));
    }
    return background;
  }

  // The sheet's own background, hidden while a liquid zoom of a sheet on
  // glass draws the sheet's glass fused with its source's, where it may grow
  // out of one.
  Widget _hiddenWhileLiquid(Widget child) => _spec.sourceContent == null
      ? child
      : MotionVisibility(visible: _ownBackground, child: child);

  // The sheet's content, which fades in as a liquid zoom opens, where it
  // may grow out of a source's glass.
  Widget _mayFade(Widget child) =>
      _spec.sourceContent == null ? child : _Shown(shown: _shown, child: child);

  Widget _underLook(Widget child) =>
      _spec.sourceLook == null ? child : _UnderLook(look: _look, child: child);

  // The sheet's background drawn in the outline of a liquid zoom, on glass,
  // for a sheet whose source may be glass of its own.
  Widget? _liquidBackgroundFor() {
    final builder = _spec.backgroundBuilder;
    if (builder == null || widget.sheet.motion.glassSource == null) {
      return _liquidBackground = null;
    }
    var background = _liquidBackground;
    if (background == null ||
        builder != _liquidBuilder ||
        _stance != _liquidStance) {
      _liquidBuilder = builder;
      _liquidStance = _stance;
      final details = RawGlassSheetBackgroundDetails(
        frame: _liquidFrame,
        fill: const _NoFill(),
        stance: _stance,
      );
      background = _liquidBackground = Builder(
        builder: (context) => builder(context, details),
      );
    }
    return background;
  }

  Widget _dragHandleFor() {
    var part = _dragHandlePart;
    final builder = _spec.dragHandleBuilder;
    final shown = _spec.showDragHandle;
    if (part == null ||
        builder != _dragHandleBuilder ||
        !identical(detents, _dragHandleDetents) ||
        shown != _dragHandleShown) {
      _dragHandleBuilder = builder;
      _dragHandleDetents = detents;
      _dragHandleShown = shown;
      part = _dragHandlePart = _SheetDragHandlePart(
        builder: builder,
        shown: shown,
        detents: detents,
        statesListenable: _dragHandleStates,
      );
    }
    return part;
  }

  // A step of the keyboard or a screen reader, along the detents by
  // height.
  void _step(double t, ValueCommand command) {
    final motion = _motion;
    if (motion == null || _dismissing) return;
    final at = motion.indexOfDetent(_detent.value);
    if (at < 0) return;
    final last = motion.heights.length - 1;
    final to = switch (command) {
      .increase || .increaseLarge => at + 1,
      .decrease || .decreaseLarge => at - 1,
      .toMinimum => 0,
      .toMaximum => last,
    }.clamp(0, last);
    if (to == at) return;
    motion.pick(t, to);
    _deliver();
  }

  String _detentName(GlassLocalizations strings, int index) {
    final detent = detents[index];
    if (detent.isLarge) return strings.sheetLargeDetentValue;
    if (detent == GlassSheetDetent.medium) {
      return strings.sheetMediumDetentValue;
    }
    final motion = widget.sheet.motion;
    return strings.sheetDetentValue(
      motion.indexOfDetent(index) + 1,
      motion.heights.length,
    );
  }

  // What [insets] of the window's sides reach into a sheet that hangs from its
  // bottom edge: on iPhone Duo what a band at the crease does, and nothing of
  // the bar column, over which the sheet stands. NEAR for the band: measured on
  // a split view's column, which keeps its content off the band's half, not on
  // a sheet.
  EdgeInsets _besideFrame(EdgeInsets insets) {
    if (_stance case InsetSheetStance(:final frame)) {
      final column = GlassEnvironment.of(context).barColumn.side;
      return insets.copyWith(
        left: column == GlassBarColumnSide.left
            ? 0
            : math.max(0, insets.left - frame.left),
        right: column == GlassBarColumnSide.right
            ? 0
            : math.max(0, insets.right - frame.left),
      );
    }
    return insets;
  }

  // The scale of the sheet floating in this window: the target keeps its 44
  // points on screen at the smallest scale the sheet rests at.
  double get _floatingScale => _stance.edgeAttached
      ? _stance.scaleIn(_place.room.width, SheetMotion.floatingInset)
      : 1;

  // The band at the top where a tap cycles the detents, as a target the
  // keyboard and screen readers step the detents with: a box from the
  // sheet's top edge at least 44 points square on screen, so the target
  // stays inside the sheet's clip. No finger reaches it: a touch there is
  // the sheet's drag and tap, and reaches the content below.
  Widget _dragHandle(BuildContext context, Widget drawn) {
    final top =
        _SheetLook.dragHandleOffset - _SheetLook.dragHandleSize.height / 2;
    final side = glassMinimumTargetExtent / _floatingScale;
    return Align(
      alignment: Alignment.topCenter,
      child: InputRegion(
        key: _dragHandleRegion,
        interactions: _detentInput,
        statesController: _dragHandleStates,
        semantics: SemanticsProperties(
          label: GlassLocalizations.of(context).sheetDragHandleLabel,
          sortKey: const OrdinalSortKey(0),
        ),
        adjustRange: _range,
        child: _DetentValue(
          state: this,
          child: SizedBox(
            width: math.max(_SheetLook.dragHandleSize.width, side),
            height: math.max(top + _SheetLook.dragHandleSize.height, side),
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.only(top: top),
                child: ExcludeSemantics(child: drawn),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final content = _contentFor();
    final motion = widget.sheet.motion;
    final keyboard = _coverOf(motion);
    _stepKeyboard(keyboard - _keyboardCover);
    _keyboardCover = keyboard;
    _fitCard();
    final frame = _stance.frame;
    final inner = _sheetMedia(
      media,
      size: switch (frame) {
        null => null,
        final frame when _stance is FormSheetStance => Size(
          frame.width,
          _place.cardRoom ?? frame.height,
        ),
        final frame => Size(frame.width, media.size.height),
      },
      padding: _stance.edgeAttached
          ? _besideFrame(media.padding).copyWith(
              top: 0,
              bottom: math.max(
                0,
                media.bottomPaddingWithoutKeyboard - keyboard,
              ),
            )
          : EdgeInsets.zero,
      viewPadding: _stance.edgeAttached
          ? _besideFrame(media.viewPadding).copyWith(top: 0)
          : EdgeInsets.zero,
      keyboard: keyboard,
      restKeyboard: motion.keyboardOverAtRest(_restKeyboard),
      compactWidth: switch (_stance) {
        FormSheetStance() => true,
        InsetSheetStance() => _spec.sizing == GlassSheetSizing.form,
        EdgeAttachedSheetStance() ||
        FloatingSheetStance() ||
        FullScreenSheetStance() => false,
      },
      // Most frames move the sheet and leave its content as it is: only the
      // chrome around it paints in them.
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        sortKey: const OrdinalSortKey(1),
        child: RepaintBoundary(child: content),
      ),
    );
    final container = LayoutBuilder(
      // It only builds: fitted content lays out in the container's
      // height less the safe area, which only layout knows.
      builder: (context, constraints) => _SheetMeasure(
        view: this,
        child: Stack(
          key: _container,
          children: [
            if (_liquidBackgroundFor() case final glass?)
              Positioned.fill(
                key: const ValueKey('liquid'),
                child: IgnorePointer(
                  child: MotionVisibility(visible: _fusedGlass, child: glass),
                ),
              ),
            Positioned.fill(
              key: const ValueKey('sheet'),
              child: _SheetBox(
                frame: _frame,
                // The sheet's frame is a node of its own under its route's,
                // which covers the screen: a test finds the sheet there.
                child: Semantics(
                  container: true,
                  explicitChildNodes: true,
                  child: ScrollHandoffRegion(
                    handoff: _fingers.handoff,
                    child: InputRegion(
                      interactions: _fingers.interactions,
                      child: Stack(
                        key: _body,
                        fit: StackFit.expand,
                        children: [
                          RepaintBoundary(
                            child: _hiddenWhileLiquid(_backgroundFor()),
                          ),
                          // Fitted content lays out up to the maximum, not
                          // the sheet's height, so content that grows is
                          // measured at its new height in the frame it
                          // grows, while the sheet follows a frame later.
                          if (detents.any((d) => d.isFitted))
                            OverflowBox(
                              alignment: Alignment.topLeft,
                              minHeight: 0,
                              maxHeight: math.max(
                                0,
                                _place.cardRoom ??
                                    constraints.maxHeight -
                                        _place.padding.vertical,
                              ),
                              child: _underLook(_mayFade(inner)),
                            )
                          else
                            _SheetRoom(
                              frame: _frame,
                              child: _underLook(_mayFade(inner)),
                            ),
                          if (!_fullScreen &&
                              _stance is! FormSheetStance &&
                              (_spec.showDragHandle || detents.length > 1))
                            _mayFade(_dragHandle(context, _dragHandleFor())),
                          if (_spec.sourceLook case final look?)
                            ExcludeSemantics(
                              child: _ZoomLook(look: _look, child: look),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (_spec.sourceContent case final content?)
              Positioned.fill(
                key: const ValueKey('source content'),
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: MotionVisibility(visible: _liquid, child: content),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    final sheet = _Shown(shown: _opacity, child: container);
    return _SheetScope(
      state: this,
      child: _DetentScope(
        state: this,
        detent: _detent,
        child: frame == null
            ? sheet
            : Padding(padding: _place.beside, child: sheet),
      ),
    );
  }
}

// A sheet as the presentation it stacks on reads it: a view over its motion
// and over what is stacked on it in turn.
final class _SheetPresence(final _SheetViewState _sheet)
    extends HeardThrough
    implements GlassStackedPresence {
  SheetMotion get _motion => _sheet.widget.sheet.motion;

  @override
  late final List<Listenable> sources = [
    _motion.select((m) => (m.entry, m.dock, m.presence, m.dimming, m.place)),
    _sheet._stack,
    _sheet._dimming,
  ];

  @override
  double get entry => _motion.entry;

  @override
  double get dock => _motion.dock;

  @override
  double get recede => _motion.recede;

  @override
  double get dimming => _motion.dimming;

  Color get dimmingColor => _sheet._dimming.value;

  // Where the sheet stands in its container once it is all the way in, or null
  // before its first layout.
  Rect? get place => _motion.place;

  @override
  PresenceStatus get presence => _motion.presence;

  @override
  double get stackedDimming => _sheet._stack._dimming;
}

// A sheet's capsule as a page in it reads it: a view over its motion that
// notifies only when the share or the height changes.
final class _SheetCapsule(final SheetMotion _motion)
    extends HeardThrough
    implements GlassSheetCapsule {
  @override
  late final List<Listenable> sources = [
    _motion.select((m) => m.isLaidOut ? (m.capsule, m.capsuleHeight) : null),
  ];

  @override
  double get share => _motion.isLaidOut ? _motion.capsule : 0;

  @override
  double get height => _motion.isLaidOut ? _motion.capsuleHeight : 0;
}
