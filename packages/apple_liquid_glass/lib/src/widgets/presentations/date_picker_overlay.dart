part of 'date_picker.dart';

class const _OverlayView({
  required final ValueListenable<_PickerConfig?> config,
  required final GlassAnchor? Function(_Part part) anchorOf,
  required final ValueChanged<_Part> onSwitched,
  required final ValueChanged<DateTime> onChanged,
  required final DatePickerMotion motion,
  required final _Part part,
  required final GlassAnchor anchor,
  required final FocusNode days,
  required final FocusNode wheels,
}) extends StatefulWidget {
  @override
  State<_OverlayView> createState() => _OverlayViewState();
}

/// Hears where a touch outside the overlay's box lifts, in global
/// coordinates.
final class _OutsideTap(final void Function(Offset position) onTap)
    extends Interaction {
  @override
  bool accepts(PointerDownInput down) => true;

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerUpInput():
        onTap(input.globalPosition);
      default:
    }
    return InteractionUpdate.none;
  }
}

class _OverlayViewState() extends State<_OverlayView> {
  // The picker as the overlay opened, kept once the picker is gone.
  late _PickerConfig _config = widget.config.value!;
  late DateTime _value = _bounded(_picker.value);
  late _Part _part = widget.part;
  late GlassAnchor _anchor = widget.anchor;
  _Part? _fromPart;
  GlassAnchor? _fromAnchor;
  late final List<Interaction> _outside = [_OutsideTap(_tappedOutside)];

  // The tree rebuilds only when this flips; every other frame reads the
  // motion through the overlay's render object.
  late final _switching = _motion.select((m) => m.switching);
  late final _pose = _motion.select(
    (m) => (m.progress, m.opacity, m.scale, m.swap),
  );
  final _frame = ValueNotifier(
    const GlassFrame(shape: _DatePickerLook.shape, opacity: 0),
  );

  // Safe one frame late: the overlay stays transparent for at least the
  // reopen delay after the lift. A screen reader goes in at the first frame,
  // to what it finds there.
  late bool _contentReady =
      context
          .getInheritedWidgetOfExactType<MediaQuery>()
          ?.data
          .accessibleNavigation ??
      false;
  VoidCallback? _cancelReady;
  VoidCallback? _cancelReconcile;
  GlassCompactDatePicker? _shown;
  bool? _shownTwentyFour;
  _PickerLanguage? _shownLanguage;

  DatePickerMotion get _motion => widget.motion;

  GlassCompactDatePicker get _picker => _config.picker;

  bool get _twentyFour => _config.twentyFour;

  bool get _hostGone => widget.config.value == null;

  bool get _enabled => !_hostGone && _picker.onChanged != null;

  double get _now => _motion.clock.now;

  @override
  void initState() {
    super.initState();
    widget.config.addListener(_hostChanged);
    _cancelReady = _motion.clock.schedulePublish(() {
      _cancelReady = null;
      if (!mounted) return;
      setState(() => _contentReady = true);
      if (_part == _Part.time) widget.wheels.requestFocus();
    });
  }

  @override
  void dispose() {
    _cancelReady?.call();
    _cancelReconcile?.call();
    widget.config.removeListener(_hostChanged);
    _frame.dispose();
    super.dispose();
  }

  // The host's build is not this route's, so its change reaches the
  // overlay in the next publish phase, before that frame's build.
  void _hostChanged() {
    _cancelReconcile ??= _motion.clock.schedulePublish(() {
      _cancelReconcile = null;
      _reconcile();
    });
  }

  _Part? _otherLabelAt(Offset position) {
    for (final part in _Part.values) {
      if (part == _part) continue;
      final rect = widget.anchorOf(part)?.locate();
      if (rect != null && rect.contains(position)) return part;
    }
    return null;
  }

  void _tappedOutside(Offset position) {
    final other = _otherLabelAt(position);
    if (other == null) {
      _close(DismissTrigger.outsideTap);
    } else {
      _switchTo(other);
    }
  }

  void _switchTo(_Part part) {
    final back = _switching.value && part == _fromPart;
    final anchor = back ? _fromAnchor : widget.anchorOf(part)?.opening;
    if (anchor == null || !_motion.isOpen) return;
    _motion.switchPicker(_now, back: back);
    setState(() {
      _fromPart = _part;
      _fromAnchor = _anchor;
      _part = part;
      _anchor = anchor;
    });
    widget.onSwitched(part);
  }

  void _close(DismissTrigger trigger) {
    if (!_motion.isOpen) return;
    PresentationHandle.of(context).dismiss(trigger);
  }

  DateTime _bounded(DateTime value) =>
      GlassDateBounds(_picker.minimumDate, _picker.maximumDate).clamp(value);

  void _pick(DateTime value) {
    if (!_enabled) return;
    final next = _bounded(value);
    setState(() => _value = next);
    // After the frame: the host has heard the app's answer in its build. The
    // overlay shows [next] until then, and moves only where the app did not
    // take it, one that throws included.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _hostChanged();
    });
    widget.onChanged(next);
  }

  void _reconcile() {
    final config = widget.config.value;
    if (!mounted || config == null) return;
    _config = config;
    if (!_enabled) {
      _close(DismissTrigger.programmatic);
      return;
    }
    final value = _bounded(_picker.value);
    final shown = _shown;
    if (_value == value &&
        _twentyFour == _shownTwentyFour &&
        _config.language == _shownLanguage &&
        shown != null &&
        _showsAlike(shown, _picker)) {
      return;
    }
    setState(() => _value = value);
  }

  // A predicate may answer anew while it stays the same function.
  static bool _showsAlike(GlassCompactDatePicker a, GlassCompactDatePicker b) =>
      a.selectableDayPredicate == null &&
      b.selectableDayPredicate == null &&
      a.mode == b.mode &&
      a.style == b.style &&
      a.minuteInterval == b.minuteInterval &&
      a.minimumDate == b.minimumDate &&
      a.maximumDate == b.maximumDate &&
      a.firstDayOfWeek == b.firstDayOfWeek &&
      a.today == b.today;

  Size _sizeFor(_Part part) => part == _Part.time
      ? DatePickerMotion.timeSize
      : DatePickerCalendarMotion.calendarSize;

  Widget _content(_Part part) => part == _Part.time
      ? GlassTimePicker(
          value: _value,
          minimumDate: _picker.minimumDate,
          maximumDate: _picker.maximumDate,
          minuteInterval: _picker.minuteInterval,
          use24HourFormat: _twentyFour,
          style: _picker.style,
          focusNode: widget.wheels,
          onChanged: _pick,
        )
      : GlassDatePicker(
          value: _value,
          onChanged: _pick,
          minimumDate: _picker.minimumDate,
          maximumDate: _picker.maximumDate,
          selectableDayPredicate: _picker.selectableDayPredicate,
          firstDayOfWeek: _picker.firstDayOfWeek,
          today: _picker.today,
          style: _picker.style,
          focusNode: widget.days,
          defersDays: !_contentReady,
        );

  @override
  Widget build(BuildContext context) {
    _shown = _picker;
    _shownTwentyFour = _twentyFour;
    final language = _shownLanguage = _config.language;
    final look = GlassDatePickerStyleInternal.resolve(context, _picker.style);
    final text = GlassTextScale.of(
      context,
      max: GlassDatePickerStyleInternal.maxTextScale,
      role: GlassDatePickerStyleInternal.labelRole,
    );
    final style = look.labelStyle(context, text);
    // Keyed by its picker, a content keeps its state while a switch fades
    // it out.
    Widget content(_Part part) => KeyedSubtree(
      key: ValueKey<_Part>(part),
      child: text.apply(
        DefaultTextStyle(
          style: style,
          child: RepaintBoundary(
            child: SizedBox.fromSize(
              size: _sizeFor(part),
              child: part == _Part.time && !_contentReady
                  ? const SizedBox.shrink()
                  : _content(part),
            ),
          ),
        ),
      ),
    );
    final part = _part;
    final from = _fromPart;
    // The menu's material: over black the native overlay reads 32 gray on an
    // iPhone 16 Pro film, as the native menu does.
    final glass = GlassSurface.live(
      role: GlassRole.panel,
      glass: Glass.regular(tint: look.backgroundColor),
      frame: _frame,
      child: const SizedBox.expand(),
    );
    final shown = content(part);
    final padding = GlassInsets.paddingAboveKeyboardOf(context);
    final displayFeatures = MediaQuery.displayFeaturesOf(context);
    final overlay = Stack(
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            child: InputRegion(
              interactions: _outside,
              child: const SizedBox.expand(),
            ),
          ),
        ),
        Positioned.fill(
          child: ListenableBuilder(
            listenable: _switching,
            builder: (BuildContext context, Widget? _) => _OverlayBox(
              anchor: _anchor,
              source: from == null ? null : _fromAnchor,
              platterSize: _sizeFor(part),
              sourceSize: from == null ? null : _sizeFor(from),
              motion: _motion,
              pose: _pose,
              frame: _frame,
              padding: padding,
              displayFeatures: displayFeatures,
              direction: language.direction,
              glass: glass,
              content: shown,
              leaving: from != null && _switching.value ? content(from) : null,
            ),
          ),
        ),
      ],
    );
    return language.around(overlay);
  }
}

/// The overlay's box at one time: where it sits before the scale, and how
/// it scales about its anchor.
class const _BoxFrame({
  /// The box before the scale, in the overlay's coordinates.
  required final Rect box,

  /// The point the box scales about, in the overlay's coordinates.
  required final Offset anchor,

  /// The scale about [anchor].
  required final double scale,
}) {
  factory _BoxFrame.of(
    DatePickerMotion motion,
    DatePickerPlacement placement, {
    required bool below,
  }) {
    final rect = placement.rect;
    final h = math.min(rect.height, motion.height(rect.height));
    return _BoxFrame(
      box: Rect.fromLTWH(
        rect.left,
        below ? rect.top : rect.bottom - h,
        rect.width,
        math.max(0, h),
      ),
      anchor: placement.anchor,
      scale: motion.scale,
    );
  }

  /// The scale about [anchor].
  Matrix4 get transform {
    final transform = Matrix4.diagonal3Values(scale, scale, 1);
    transform.setTranslationRaw(
      anchor.dx - scale * anchor.dx,
      anchor.dy - scale * anchor.dy,
      0,
    );
    return transform;
  }

  /// The center of [box] once scaled.
  Offset get center => anchor + (box.center - anchor) * scale;
}

/// The overlay's platter at its label: placed in layout against the label
/// found in the resolve phase, and grown out of it as the motion runs with
/// no layout or build per frame. The glass draws the frames it is given in
/// its box, laid out once at the platter's resting place; the content keeps
/// its size and is scaled, clipped to the growing box and faded in paint.
///
/// Its children: the glass, the content, and while a switch runs the content
/// it fades out, which neither takes touches nor reaches screen readers.
class const _OverlayBox._({
  required final GlassAnchor anchor,
  required final GlassAnchor? source,
  required final Size platterSize,
  required final Size? sourceSize,
  required final DatePickerMotion motion,
  required final Listenable pose,
  required final ValueNotifier<GlassFrame> frame,
  required final EdgeInsets padding,
  required final List<DisplayFeature> displayFeatures,
  required final TextDirection direction,
  required super.children,
}) extends MultiChildRenderObjectWidget {
  factory _OverlayBox({
    required GlassAnchor anchor,
    required GlassAnchor? source,
    required Size platterSize,
    required Size? sourceSize,
    required DatePickerMotion motion,
    required Listenable pose,
    required ValueNotifier<GlassFrame> frame,
    required EdgeInsets padding,
    required List<DisplayFeature> displayFeatures,
    required TextDirection direction,
    required Widget glass,
    required Widget content,
    Widget? leaving,
  }) => _OverlayBox._(
    anchor: anchor,
    source: source,
    platterSize: platterSize,
    sourceSize: sourceSize,
    motion: motion,
    pose: pose,
    frame: frame,
    padding: padding,
    displayFeatures: displayFeatures,
    direction: direction,
    children: [glass, content, ?leaving],
  );

  @override
  _RenderOverlayBox createRenderObject(BuildContext context) =>
      _RenderOverlayBox(
        anchor: anchor,
        source: source,
        platterSize: platterSize,
        sourceSize: sourceSize,
        motion: motion,
        pose: pose,
        frame: frame,
        padding: padding,
        displayFeatures: displayFeatures,
        direction: direction,
      )..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderOverlayBox renderObject,
  ) {
    renderObject.update(
      anchor: anchor,
      source: source,
      platterSize: platterSize,
      sourceSize: sourceSize,
      padding: padding,
      displayFeatures: displayFeatures,
      direction: direction,
    );
    renderObject.following = followsMotion(context);
  }
}

class _OverlayParentData() extends ContainerBoxParentData<RenderBox> {}

/// A label as the overlay follows it.
class _FollowedLabel(final GlassAnchor anchor) {
  /// Where it was found last, in the overlay's coordinates.
  Rect? rect;

  /// Its center in global coordinates, which a hinge's parts are measured in.
  Offset? center;

  /// The point the overlay hangs from, in the overlay's coordinates: the
  /// label's center as it was found first, moved as the label moved since.
  ///
  /// A label that takes another width, as its date does with each day picked,
  /// takes no overlay along: that one stays under the finger that picks.
  ///
  /// Measured on the iOS 27.3 simulator: UIKit's calendar stays where it is
  /// under a label at either side of the screen and in its middle.
  Offset? hangsFrom;

  /// Finds it; whether it is elsewhere than it was.
  bool follow(Offset origin) {
    final at = anchor.whereabouts(found: rect != null);
    if (at == null) return false;
    final now = at.shift(-origin);
    final was = rect;
    if (now == was) return false;
    rect = now;
    center = at.center;
    hangsFrom = was == null
        ? now.center
        : hangsFrom! +
              Offset(
                _moved((was.left, was.right), (now.left, now.right)),
                _moved((was.top, was.bottom), (now.top, now.bottom)),
              );
    return true;
  }

  // How far the side or the center went that went least: a label that grows
  // from one of them has that one where it was.
  static double _moved(
    (double start, double end) was,
    (double start, double end) now,
  ) {
    final start = now.$1 - was.$1;
    final end = now.$2 - was.$2;
    if (start.sign != end.sign) return 0;
    return start.abs() < end.abs() ? start : end;
  }
}

class _RenderOverlayBox({
  required GlassAnchor anchor,
  required GlassAnchor? source,
  required var Size _platterSize,
  required var Size? _sourceSize,
  // The overlay state's, which live as long as the state.
  required final DatePickerMotion motion,
  required final Listenable pose,
  required final ValueNotifier<GlassFrame> frame,
  required var EdgeInsets _padding,
  required var List<DisplayFeature> _displayFeatures,
  required var TextDirection _direction,
}) extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _OverlayParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _OverlayParentData>,
        MotionResolveHost,
        RenderMotionFollowMixin {
  this
    : _label = _FollowedLabel(anchor),
      _source = source == null ? null : _FollowedLabel(source) {
    motionFollow.hear([(pose, _moved)]);
  }

  _FollowedLabel _label;

  /// The label a switch leaves.
  _FollowedLabel? _source;

  void update({
    required GlassAnchor anchor,
    required GlassAnchor? source,
    required Size platterSize,
    required Size? sourceSize,
    required EdgeInsets padding,
    required List<DisplayFeature> displayFeatures,
    required TextDirection direction,
  }) {
    if (anchor != _label.anchor || source != _source?.anchor) {
      // A switch leaves the label the overlay hangs from, or turns back to it.
      final followed = [_label, ?_source];
      _FollowedLabel of(GlassAnchor anchor) => followed.firstWhere(
        (label) => label.anchor == anchor,
        orElse: () => _FollowedLabel(anchor),
      );
      _label = of(anchor);
      _source = source == null ? null : of(source);
      markNeedsLayout();
    }
    if (platterSize == _platterSize &&
        sourceSize == _sourceSize &&
        padding == _padding &&
        listEquals(displayFeatures, _displayFeatures) &&
        direction == _direction) {
      return;
    }
    _platterSize = platterSize;
    _sourceSize = sourceSize;
    _padding = padding;
    _displayFeatures = displayFeatures;
    _direction = direction;
    markNeedsLayout();
  }

  DatePickerPlacement? _target;
  DatePickerPlacement? _from;

  final _transformLayer = LayerHandle<TransformLayer>();
  final _clipLayer = LayerHandle<ClipRSuperellipseLayer>();
  final _opacityLayer = LayerHandle<OpacityLayer>();
  final _contentLayer = LayerHandle<OpacityLayer>();
  final _leavingLayer = LayerHandle<OpacityLayer>();

  RenderBox get _glass => firstChild!;
  RenderBox get _content => childAfter(_glass)!;
  RenderBox? get _leaving => childAfter(_content);

  // The box in this frame, or null before the label is found.
  _BoxFrame? get _box {
    final target = _target;
    if (target == null) return null;
    final from = _from;
    final q = motion.swap;
    return _BoxFrame.of(
      motion,
      from == null
          ? target
          : DatePickerPlacement(
              rect: Rect.lerp(from.rect, target.rect, q)!,
              anchor: Offset.lerp(from.anchor, target.anchor, q)!,
            ),
      below: target.below,
    );
  }

  bool get _shown => _target != null && motion.opacity > 0;

  // The content's semantics take the box's scale and clip.
  void _moved() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  // Every frame of the motion repaints the overlay alone.
  @override
  bool get isRepaintBoundary => true;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _OverlayParentData) {
      child.parentData = _OverlayParentData();
    }
  }

  @override
  void dispose() {
    _transformLayer.layer = null;
    _clipLayer.layer = null;
    _opacityLayer.layer = null;
    _contentLayer.layer = null;
    _leavingLayer.layer = null;
    super.dispose();
  }

  // Across, the overlay keeps its margin from the screen's sides, not the
  // safe area's, and from a hinge on the label's part of the view.
  EdgeInsets get _insets {
    EdgeInsets onPart(EdgeInsets insets) =>
        GlassMediaQueryDataInternal.onSubScreenIn(
          insets,
          size: size,
          displayFeatures: _displayFeatures,
          anchorPoint: _label.center,
        );
    final overlay = onPart(_padding);
    final hinge = onPart(EdgeInsets.zero);
    return EdgeInsets.fromLTRB(
      hinge.left,
      overlay.top,
      hinge.right,
      overlay.bottom,
    );
  }

  // [platter], or the size it is drawn smaller at between the margins of a
  // screen, or a hinge's part of it, narrower than it, as a phone's of 320
  // points: the pickers fit the place they are given.
  Size _fitted(Size platter, EdgeInsets padding) {
    final room =
        size.width -
        padding.horizontal -
        2 * GlassEnvironment.phoneLayoutMargin(size.width);
    return room >= platter.width
        ? platter
        : platter * (math.max(0, room) / platter.width);
  }

  DatePickerPlacement? _place(
    Size? platter,
    _FollowedLabel? label,
    EdgeInsets padding,
  ) => switch ((platter, label?.rect)) {
    (final platter?, final rect?) => placeDatePicker(
      size: platter,
      label: rect,
      about: label!.hangsFrom,
      screen: size,
      padding: padding,
      textDirection: _direction,
    ),
    _ => null,
  };

  @override
  void performLayout() {
    size = constraints.biggest;
    // Locating the labels reads their ancestors' sizes, which layout may
    // not: the first layout places nothing, and the resolve phase after it
    // finds the labels and lays the overlay out again in the same frame.
    final padding = _insets;
    final platterSize = _fitted(_platterSize, padding);
    final fromSize = switch (_sourceSize) {
      final size? => _fitted(size, padding),
      null => null,
    };
    final target = _target = _place(platterSize, _label, padding);
    _from = _place(fromSize, _source, padding);
    _content.layout(BoxConstraints.tight(platterSize), parentUsesSize: true);
    _leaving?.layout(
      BoxConstraints.loose(fromSize ?? platterSize),
      parentUsesSize: true,
    );
    _glass.layout(BoxConstraints.tight(target?.rect.size ?? Size.zero));
    scheduleResolve();
  }

  // The labels can move without laying the overlay out: a scroll or a
  // transform above them.
  @override
  bool get resolvesEveryFrame => true;

  // Found elsewhere than it was laid out for, the overlay lays out again in
  // the same frame; otherwise it writes its glass's frame for this frame.
  @override
  void resolve() {
    if (!motion.standsStill && _follow()) return markNeedsLayout();
    final box = _box;
    if (box == null) return;
    // The glass rests at the platter's place and draws the box there,
    // scaled about its own center to where the anchor's scale puts it.
    final platter = _target!.rect;
    frame.value = GlassFrame(
      shape: _DatePickerLook.shape,
      rect: Rect.fromCenter(
        center: box.center - platter.topLeft,
        width: box.box.width,
        height: box.box.height,
      ),
      scaleX: box.scale,
      scaleY: box.scale,
      opacity: motion.opacity,
    );
  }

  // Finds the labels; whether one is elsewhere than the overlay was laid out
  // for.
  bool _follow() {
    final origin = localToGlobal(Offset.zero);
    final moved = _label.follow(origin);
    return (_source?.follow(origin) ?? false) || moved;
  }

  // A content keeps its size and sits in the box's corner at the label's
  // side, which the growing box reveals it from.
  Offset _cornerOf(RenderBox child, Rect box) => Offset(
    _direction == TextDirection.ltr ? box.left : box.right - child.size.width,
    _target!.below ? box.top : box.bottom - child.size.height,
  );

  static OpacityLayer? _fade(
    PaintingContext context,
    Offset offset,
    double opacity,
    PaintingContextCallback painter,
    OpacityLayer? oldLayer,
  ) {
    final alpha = Color.getAlphaFromOpacity(opacity.clamp(0.0, 1.0));
    if (alpha == 0) return null;
    if (alpha == 255) {
      painter(context, offset);
      return null;
    }
    return context.pushOpacity(offset, alpha, painter, oldLayer: oldLayer);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final box = _box;
    if (box == null || !_shown) {
      _transformLayer.layer = null;
      _clipLayer.layer = null;
      _opacityLayer.layer = null;
      _contentLayer.layer = null;
      _leavingLayer.layer = null;
      return;
    }
    context.paintChild(_glass, offset + _target!.rect.topLeft);
    final content = _content;
    final leaving = _leaving;
    final swap = motion.swap;
    void paintAt(PaintingContext context, Offset offset, RenderBox child) =>
        context.paintChild(child, offset + _cornerOf(child, box.box));
    _transformLayer.layer = context.pushTransform(
      needsCompositing,
      offset,
      box.transform,
      (context, offset) {
        _clipLayer.layer = context.pushClipRSuperellipse(
          needsCompositing,
          offset,
          box.box,
          RSuperellipse.fromRectAndRadius(
            box.box,
            const Radius.circular(_DatePickerLook.cornerRadius),
          ),
          (context, offset) {
            _opacityLayer.layer = _fade(context, offset, motion.opacity, (
              context,
              offset,
            ) {
              _leavingLayer.layer = leaving == null
                  ? null
                  : _fade(
                      context,
                      offset,
                      1 - swap,
                      (context, offset) => paintAt(context, offset, leaving),
                      _leavingLayer.layer,
                    );
              _contentLayer.layer = _fade(
                context,
                offset,
                leaving == null ? 1 : swap,
                (context, offset) => paintAt(context, offset, content),
                _contentLayer.layer,
              );
            }, _opacityLayer.layer);
          },
          oldLayer: _clipLayer.layer,
        );
      },
      oldLayer: _transformLayer.layer,
    );
  }

  // The platter takes the touches its content leaves, as a view does, and
  // none past its box as drawn; the content a switch fades out takes none.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final box = _box;
    if (box == null || !_shown) return false;
    final transform = box.transform;
    final inverse = Matrix4.tryInvert(transform);
    if (inverse == null) return false;
    if (!box.box.contains(MatrixUtils.transformPoint(inverse, position))) {
      return false;
    }
    final content = _content;
    result.addWithPaintTransform(
      transform: transform,
      position: position,
      hitTest: (result, position) => result.addWithPaintOffset(
        offset: _cornerOf(content, box.box),
        position: position,
        hitTest: (result, position) =>
            content.hitTest(result, position: position),
      ),
    );
    return true;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final box = _box;
    if (box == null) return;
    if (identical(child, _glass)) {
      final at = _target!.rect.topLeft;
      transform.multiply(Matrix4.translationValues(at.dx, at.dy, 0));
      return;
    }
    final corner = _cornerOf(child, box.box);
    transform.multiply(box.transform);
    transform.multiply(Matrix4.translationValues(corner.dx, corner.dy, 0));
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) {
    if (identical(child, _glass)) return null;
    final box = _box;
    return box == null
        ? Rect.zero
        : MatrixUtils.transformRect(box.transform, box.box);
  }

  // A screen reader finds the whole picker from its first frame on, where it
  // goes in: what the box has yet to reveal is no less there. NEAR: when
  // VoiceOver goes into UIKit's popover is not measured.
  @override
  Rect? describeSemanticsClip(RenderObject? child) {
    final box = _box;
    if (box == null || !identical(child, _content)) return null;
    return MatrixUtils.transformRect(
      box.transform,
      _cornerOf(_content, box.box) & _content.size,
    );
  }

  @override
  bool paintsChild(RenderBox child) => _shown;

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_target != null) visitor(_content);
  }
}
