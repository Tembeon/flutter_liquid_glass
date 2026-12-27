part of 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold.dart';

// The chrome of a regular width as the tab sidebar passport measures it on
// the 11 inch iPad Pro (iOS 27.2), unless a line says otherwise.
abstract final class _Regular() {
  static const double glyphSize = 21;

  static const double circle = 44;
  // The sidebar's button from the sidebar's trailing side, over the content
  // and beside it (iPad window passport: at 220 and 226 on a sidebar 280
  // wide).
  static const double circleEnd = 16;
  static const double circleEndBeside = 10;
  static const double rowsTop = 63;
  static const double rowInset = 20;
  static const double rowWidth = 244;
  static const double rowHeight = 44;
  static const double rowIconBox = 31;
  static const double rowIconCenter = 30;
  static const double rowTitleStart = 54;
  static const double rowIconSize = 24;
  // The 11 inch iPad Pro's width in landscape.
  static const double windowWidth = 1210;
  static final double rowEndInset =
      GlassTabLayout.defaultSidebarWidth.preferredIn(windowWidth) -
      rowInset -
      rowWidth;
  static final rowsPadding = EdgeInsetsDirectional.fromSTEB(
    rowInset,
    rowsTop,
    rowEndInset,
    rowInset,
  );

  // The rail centers its circles, the hide button's and each row's pill; a
  // row's title fades with the side's width between the sidebar's minimum
  // and the rail's, so a fold's spring dissolves it before the edge cuts
  // it, and lies on the sidebar's narrowest row's width while it does
  // (_SideWidths). The package's own.

  // Past a row's title and badge, and between them: not measured.
  static const double rowEnd = 16;
  static const double badgeGap = 8;

  // The selected row beside a list column: (116, 116, 128, 0.08) in light, the
  // system fill that the selected row of UIKit's sidebar lists is measured in,
  // which has values of its own in dark and under Increase Contrast. NEAR: the
  // tab sidebar itself is measured in light alone.
  static const Color quietPill = GlassColors.quaternarySystemFill;

  // Under a sidebar over the content: not measured, a sheet's dimming.
  static const Color dimming = Color(0x33000000);

  // One label read: 187 wide for a title about 147 wide.
  static const double accessoryHeight = 64;
  static const double accessoryInset = 20;
  static const double accessoryPadding = 20;

  // What an accessory that fills its room leaves at each side: not measured,
  // as far as it stands above the bottom.
  static const double accessoryMargin = accessoryInset;

  static const TextStyle selectedRow = TextStyle(fontWeight: FontWeight.w500);
}

// Whether the side shows, as the rail or as the sidebar, and the width of
// the sidebar as drawn.
typedef _Side = ({bool shown, bool rail, double width});

// The chrome of a regular width: the tab sidebar over the content or beside
// it, its rail beside it, or its button alone, with the content's safe area
// grown for them, and the bottom accessory over the content's bottom. The
// button's circle and the side are one glass whose frame springs between
// them, each one's content over it, clipped to it and fading with it. A
// hand on the side's edge resizes the sidebar, folds it into the rail past
// its minimum and hides the rail past its width.
class const _RegularChrome({
  // The size the scaffold lays the chrome out in.
  required final Size size,
  required final List<GlassTabDestination> items,
  required final int? selected,
  required final ValueChanged<int> onSelected,
  required final bool beside,
  required final bool sidebarShown,
  required final ValueChanged<bool> onSidebar,
  required final bool rail,
  required final ValueChanged<bool> onRail,
  // The sidebar's button: hides the side, or folds the sidebar into the
  // rail and back.
  required final _SideToggle? toggle,
  // The sidebar's width as drawn, within its limits for [size].
  required final double sidebarWidth,
  required final double minSidebarWidth,
  required final double maxSidebarWidth,
  required final double railWidth,
  // The side as the scaffold has it now: what a hand changes is there at
  // once, and in the values above from the next build on.
  required final _Side Function() sideNow,
  required final bool hides,
  required final bool folds,
  required final ValueChanged<double> onSidebarWidth,
  required final VoidCallback onSidebarReset,
  required final bool resizable,
  // How far a floating side stands from the window's edges and the
  // content, 0 where it touches them.
  required final double margin,
  // Whether the side is a flush panel, an opaque fill the glass fades into.
  required final bool opaque,
  required final bool quiet,
  required final GlassTabBarStyle look,
  required final String? semanticLabel,
  required final Widget? accessory,
  required final GlassTabBarAction? action,
  required final Widget? header,
  required final Widget? footer,
  required final Widget? topBackground,
  required final GlassTabSidebarRowBuilder? rowBuilder,
  required final GlassTabSidebarStyle? sidebarStyle,
  required final Color background,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_RegularChrome> createState() => _RegularChromeState();
}

class _RegularChromeState() extends State<_RegularChrome> {
  late final MotionClock _clock = MotionClockScope.of(context);
  late final _hiding = GlassTabBarHiding(
    clock: _clock,
    floats: false,
    navigator: Navigator.maybeOf(context),
  );
  late final _motion = TabSidebarMotion(
    clock: _clock,
    side: widget.sidebarWidth,
    acrossRest: () => _restOver(_acrossSpan),
    downRest: () => _restOver(_downSpan),
    roomRest: () => _restOver(_side.target + 2 * widget.margin),
  );
  MotionValue<double> get _across => _motion.acrossValue;
  MotionValue<double> get _down => _motion.downValue;
  MotionValue<double> get _room => _motion.roomValue;
  MotionValue<double> get _side => _motion.sideValue;
  late MotionSelection<GlassFrame> _frame;
  late final _buttonOpacity = MotionSelection(
    () => 1 - _shareOf(_across),
    clock: _clock,
  );
  late final _sidebarOpacity = MotionSelection(
    () => _shareOf(_down),
    clock: _clock,
  );
  late final _dimming = MotionSelection(
    () => _shareOf(_down) * _widths.openAt(_side.value),
    clock: _clock,
  );
  late final _dismiss = TapInteraction(
    onTap: (_, _) => widget.onSidebar(false),
  );
  // The button that shows the side, and the side's own.
  final _showFocus = FocusNode(debugLabel: 'GlassTabScaffold show sidebar');
  final _hideFocus = FocusNode(debugLabel: 'GlassTabScaffold hide sidebar');
  // The content's leading inset, made for whether the layout stands the
  // sidebar beside the content, and for the side's margin.
  late MotionSelection<double> _inset;
  late MotionSelection<double> _accessoryShift;
  (bool, double)? _insetFor;
  late MotionSelection<GlassWindowControls?> _controls;
  _Reserve? _reserve;
  // The side's width, as its box and its edge are laid out.
  late MotionSelection<double> _width;
  // Whether a build put the side or the glass at once where they go. The
  // values drawn from them tell of it in the next frame, so the build that
  // did it takes them anew and lays out where they are.
  bool _put = true;
  // The hand on the side's edge, through the side's forms.
  ColumnFold? _fold;
  bool? _rail;
  // Whether the side stands beside the content.
  bool? _placed;

  _Place? _place;
  bool? _toSidebar;
  bool _beside = false;
  // Whether the glass rests at the button or the side, and whether the
  // side's width rests.
  bool _morphed = true;
  bool _sized = true;
  bool _aiming = false;

  List<MotionValue<double>> get _values => [_across, _down, _side];

  static double _shareOf(MotionValue<double> value) =>
      value.value.clamp(0.0, 1.0);

  // A progress rests where the glass it moves over [span] stops moving.
  static double _restOver(double span) => MotionRest.scale(span);

  double get _acrossSpan {
    final place = _place;
    if (place == null) return 0;
    final width = _side.target;
    final left = place.rtl
        ? place.size.width - place.margin - width
        : place.margin;
    return math.max(
      (left - place.button.left).abs(),
      (width - place.button.width).abs(),
    );
  }

  double get _downSpan {
    final place = _place;
    if (place == null) return 0;
    return math.max(
      (place.button.top - place.margin).abs(),
      (place.size.height - 2 * place.margin - place.button.height).abs(),
    );
  }

  // The glass at the progress of [_across] and [_down] between the button
  // and the side of [place]; a page that hides the tab bar leaves the
  // button in place.
  MotionSelection<GlassFrame> _frameAt(_Place place) => MotionSelection(() {
    final button = place.button;
    final size = place.size;
    final margin = place.margin;
    final across = _across.value;
    final down = _down.value;
    final side = _side.value;
    final width = button.width + (side - button.width) * across;
    final height =
        button.height + (size.height - 2 * margin - button.height) * down;
    final start = place.rtl ? size.width - margin - side : margin;
    final left = button.left + (start - button.left) * across;
    final grown = _shareOf(_down);
    final tint = place.tint;
    return GlassFrame(
      shape: LiquidRoundedSuperellipse(
        radius: math.min(
          _lerp(_Regular.circle / 2, place.radius, grown),
          math.min(width, height) / 2,
        ),
      ),
      rect: Rect.fromLTWH(
        left,
        button.top + (margin - button.top) * down,
        width,
        height,
      ),
      tint: tint,
      tintAmount: tint == null ? 1 : grown,
      opacity: place.opaque ? 1 - grown : 1,
    );
  }, clock: _clock);

  // What the content's bars start past while the side's button stands at
  // [button], on their row: the button, at its own edge, and the window
  // buttons at the other edge where their line runs through the row.
  _Reserve _reserveOf(Rect button, {required bool rtl}) {
    final controls = GlassEnvironment.of(context).windowControls;
    final onRow = BarRoom.controlsCross(
      context,
      top: button.top,
      height: GlassNavigationBar.heightOf(context),
    );
    final left = onRow ? controls.left : null;
    final right = onRow ? controls.right : null;
    final reach = rtl ? widget.size.width - button.left : button.right;
    final width = widget.beside && !widget.rail
        ? widget.sidebarWidth
        : widget.railWidth;
    return (
      button: reach,
      own: width + 2 * widget.margin < reach + BarRoom.controlsGap
          ? (rtl ? right : left) ?? 0
          : reach,
      other: rtl ? left : right,
      line: button.center.dy,
      rtl: rtl,
    );
  }

  // The window buttons of the content: [reserve] until the content has made
  // room for the side, and then the window's own, for which this is null. The
  // bars of a content that goes past the button wait there for its edge, and
  // those of one that does not go back to where they stand beside the side.
  MotionSelection<GlassWindowControls?> _controlsAt(_Reserve reserve) =>
      MotionSelection(() {
        final room = _room.value.clamp(0.0, 1.0);
        if (room == 1) return null;
        final reach = _lerp(reserve.button, reserve.own, room);
        return GlassWindowControls(
          left: reserve.rtl ? reserve.other : reach,
          right: reserve.rtl ? reach : reserve.other,
          lineCenter: reserve.line,
        );
      }, clock: _clock);

  // Whether the side stands beside the content, as a rail does over it too.
  bool get _placedNow => widget.sidebarShown && (widget.beside || widget.rail);

  // Sends the glass to the side or the button, and the content clear of the
  // side or back: at once on the first build and on a change between over and
  // beside (a rotated window is laid out anew), else on the morph's springs.
  void _aim({required bool toSidebar, required bool beside}) {
    final first = _toSidebar == null;
    if (first) {
      for (final value in _values) {
        value.addListener(_rest);
      }
    }
    final turned = _toSidebar != toSidebar;
    final jump = first || beside != _beside;
    final placed = _placedNow;
    final moved = _placed != placed;
    _toSidebar = toSidebar;
    _beside = beside;
    _placed = placed;
    _aiming = true;
    final now = _clock.now;
    if (jump) {
      _motion
        ..jump(now, toSidebar: toSidebar)
        ..jumpRoom(now, beside: placed);
      _put = true;
      _morphed = true;
    } else if (turned) {
      _motion.morph(now, toSidebar: toSidebar);
      _morphed = _across.settledAt(now) && _down.settledAt(now);
    }
    if (moved && !jump) _motion.makeRoom(now, beside: placed);
    _aiming = false;
  }

  void _rest() {
    if (_aiming) return;
    final now = _clock.now;
    final morphed =
        _morphed || (_across.settledAt(now) && _down.settledAt(now));
    final sized = _sized || (_fold == null && _side.settledAt(now));
    if (morphed == _morphed && sized == _sized) return;
    setState(() {
      _morphed = morphed;
      _sized = sized;
    });
  }

  MotionSelection<double> _widthNow() =>
      MotionSelection(() => _side.value, clock: _clock);

  // The content's leading inset: as much of the side's width as the content
  // has made room for, and no more than the rail's where the sidebar would
  // cover the content.
  MotionSelection<double> _insetAt({
    required bool beside,
    required double margin,
  }) => MotionSelection(() {
    final side = _side.value;
    final width = beside ? side : math.min(side, widget.railWidth);
    return (width + 2 * margin) * _room.value;
  }, clock: _clock);

  // How far the bottom accessory moves toward the trailing side: beside, as
  // far as the content; over the content, past the side as the glass grows
  // into it, so it stands in the middle of what the side leaves, above the
  // dimming (tab bar minimize passport, an iPad's sidebar over the content).
  MotionSelection<double> _accessoryShiftAt({
    required bool beside,
    required double margin,
  }) => beside
      ? _inset
      : MotionSelection(
          () => (_side.value + 2 * margin) * _shareOf(_down),
          clock: _clock,
        );

  // Sends the side to the rail's width or the sidebar's: on the fold's
  // spring when the form turns, or when the side comes back before the glass
  // reached its button, at once otherwise. A hand on the edge moves it alone,
  // and a side that hides takes the width it has along to the button.
  void _aimSide(_Side side) {
    final (:shown, :rail, :width) = side;
    if (!shown) return;
    final to = rail ? widget.railWidth : width;
    final springs = (_toSidebar ?? false) ? _rail != rail : !_morphed;
    _rail = rail;
    if (_fold != null || _side.target == to) return;
    _aiming = true;
    if (springs) {
      _motion.fold(_clock.now, to: to);
      _sized = false;
    } else {
      _motion.jumpSide(_clock.now, to: to);
      _put = true;
    }
    _aiming = false;
  }

  _SideWidths get _widths =>
      _SideWidths(rail: widget.railWidth, minimum: widget.minSidebarWidth);

  // The side's forms the layout offers, narrowest first: hidden (its button
  // alone), the rail and the sidebar.
  List<_SideForm> get _kinds => [
    if (widget.hides) _SideForm.hidden,
    if (widget.folds) _SideForm.rail,
    _SideForm.sidebar,
  ];

  List<ColumnForm> get _forms => [
    for (final kind in _kinds)
      switch (kind) {
        _SideForm.hidden => const ColumnForm(width: 0),
        _SideForm.rail => ColumnForm(width: widget.railWidth),
        _SideForm.sidebar => ColumnForm(
          width: widget.sidebarWidth,
          min: widget.minSidebarWidth,
          max: widget.maxSidebarWidth,
        ),
      },
  ];

  // The form the side is drawn in; the scaffold draws only a form the
  // layout offers.
  _SideForm get _kind => !widget.sidebarShown
      ? _SideForm.hidden
      : widget.rail
      ? _SideForm.rail
      : _SideForm.sidebar;

  int get _form => _kinds.indexOf(_kind);

  double get _formWidth => switch (_kind) {
    _SideForm.hidden => 0,
    _SideForm.rail => widget.railWidth,
    _SideForm.sidebar => widget.sidebarWidth,
  };

  // Writes a change of the side's form, or of the sidebar's width, between
  // the forms at [from] and [to] of [_kinds].
  void _go(int from, int to, double width) {
    final kinds = _kinds;
    final was = kinds[from];
    final now = kinds[to];
    if (now == was) {
      if (now == _SideForm.sidebar && width != widget.sidebarWidth) {
        widget.onSidebarWidth(width);
      }
    } else if (now == _SideForm.hidden) {
      widget.onSidebar(false);
    } else if (was == _SideForm.hidden) {
      widget.onSidebar(true);
    } else {
      widget.onRail(now == _SideForm.rail);
    }
  }

  void _dragStarted() {
    final form = _form;
    setState(() {
      _fold = ColumnFold(_forms, form: form, width: _formWidth);
      _sized = false;
    });
  }

  // The side follows the hand 1:1 while it rests, and a fold springs it to
  // its new form's width; a hand that moves on while the spring runs aims
  // the spring again.
  void _dragged(double travel) {
    final fold = _fold;
    if (fold == null) return;
    final from = fold.form;
    final folded = fold.update(travel);
    final to = fold.form;
    if (_kinds[to] != _SideForm.hidden) {
      _aiming = true;
      final now = _clock.now;
      if (folded || !_side.settledAt(now)) {
        _motion.fold(now, to: fold.width);
      } else {
        _motion.jumpSide(now, to: fold.width);
      }
      _aiming = false;
    }
    if (folded) _go(from, to, fold.width);
  }

  // Writes the sidebar's width where the hand let it go, unless it came
  // back to the width it had, and sends the side to what the scaffold then
  // has: where the hand left it, or back where the app does not take that.
  void _released() {
    final fold = _fold;
    if (fold == null || !mounted) return;
    setState(() {
      _fold = null;
      _sized = _side.settledAt(_clock.now);
    });
    if (fold.form == fold.forms.length - 1 &&
        fold.width != fold.forms.last.width) {
      widget.onSidebarWidth(fold.width);
    }
    _aimSide(widget.sideNow());
  }

  ColumnFoldStep _stepped(double by) =>
      ColumnFold.step(_forms, form: _form, width: _formWidth, by: by);

  void _step(ValueCommand command) {
    final form = _form;
    final shape = _forms[form];
    final from = _formWidth;
    final by = GlassColumnDivider.stepOf(
      command,
      width: widget.size.width,
      from: from,
      min: shape.min,
      max: shape.max,
    );
    if (by == 0) return;
    final to = _stepped(by);
    _go(form, to.form, to.width);
  }

  Widget _edge({required bool rtl}) {
    final strings = GlassLocalizations.of(context);
    final room = widget.size.width;
    String value(double width) =>
        strings.percentValue(room > 0 ? width / room : 0);
    final step = GlassColumnDivider.keyStepOf(room);
    return Positioned.fill(
      key: const ValueKey('edge'),
      child: CustomSingleChildLayout(
        delegate: _SideLayout(
          _width,
          rtl: rtl,
          margin: widget.margin,
          edge: true,
        ),
        child: _read(
          context,
          2,
          GlassColumnDivider(
            range: AdjustRange.of(
              _formWidth,
              min: _forms.first.min,
              max: widget.maxSidebarWidth,
            ),
            value: value(_formWidth),
            increasedValue: value(_stepped(step).width),
            decreasedValue: value(_stepped(-step).width),
            onDragStart: _dragStarted,
            onDragUpdate: _dragged,
            onDragEnd: _released,
            onStep: _step,
            onReset: widget.onSidebarReset,
          ),
        ),
      ),
    );
  }

  void _aimAll() {
    _aimSide((
      shown: widget.sidebarShown,
      rail: widget.rail,
      width: widget.sidebarWidth,
    ));
    _aim(toSidebar: widget.sidebarShown, beside: widget.beside);
  }

  @override
  void initState() {
    super.initState();
    _aimAll();
  }

  @override
  void didUpdateWidget(_RegularChrome oldWidget) {
    super.didUpdateWidget(oldWidget);
    _aimAll();
    if (widget.sidebarShown != oldWidget.sidebarShown) _carryFocus();
  }

  // The side's button and the one that shows the side are one to a reader: the
  // keyboard goes on from the button that takes the pressed one's place.
  void _carryFocus() {
    final shown = widget.sidebarShown;
    if (!(shown ? _showFocus : _hideFocus).hasFocus) return;
    // After the frame: it builds the button the focus goes to, and where the
    // focus is moves nothing.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.sidebarShown != shown) return;
      final to = shown ? _hideFocus : _showFocus;
      if (to.context != null) to.requestFocus();
    });
  }

  @override
  void dispose() {
    if (_toSidebar != null) {
      for (final value in _values) {
        value.removeListener(_rest);
      }
    }
    _showFocus.dispose();
    _hideFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final size = widget.size;
    final shown = widget.sidebarShown;
    final rail = widget.rail;
    final beside = widget.beside;
    final top = media.padding.top;
    final accessory = widget.accessory;
    final bottom = accessory == null
        ? media.padding.bottom
        : BarRoom.clearOf(
            context,
            inset: _Regular.accessoryInset,
            height: _Regular.accessoryHeight,
          );
    final action = widget.action;
    final rtl = context.isRightToLeft;
    final (top: rowTop, :sides) = BarRoom.navigationRowOf(context);
    final button = Rect.fromLTWH(
      rtl ? size.width - sides.right - _Regular.circle : sides.left,
      rowTop,
      _Regular.circle,
      _Regular.circle,
    );
    final sideLook = _sidebarLook(context, widget.sidebarStyle);
    final place = (
      button: button,
      size: size,
      rtl: rtl,
      margin: widget.margin,
      radius: widget.margin > 0 ? _floatingRadius(context, widget.margin) : 0.0,
      opaque: widget.opaque,
      tint: widget.opaque || sideLook.backgroundColor == null
          ? null
          : GlassDynamicColor.resolve(sideLook.backgroundColor!, context),
    );
    if (_put) _width = _widthNow();
    if (_put || place != _place) {
      _place = place;
      _frame = _frameAt(place);
    }
    final margin = widget.margin;
    if (_put || (beside, margin) != _insetFor) {
      _insetFor = (beside, margin);
      _inset = _insetAt(beside: beside, margin: margin);
      _accessoryShift = _accessoryShiftAt(beside: beside, margin: margin);
    }
    final reserve = _reserveOf(button, rtl: rtl);
    if (_put || reserve != _reserve) {
      _reserve = reserve;
      _controls = _controlsAt(reserve);
    }
    _put = false;
    final withButton = !shown || !_morphed;
    final withSidebar = shown || !_morphed;
    final over = !beside && withSidebar && (!rail || !_sized);
    return MotionScope(
      motion: _motion,
      child: ChromeHost(
        edges: ChromeEdges(
          top: null,
          topExtent: top,
          scrolledUnderAfter: 0,
          bottom: null,
          bottomExtent: bottom,
          background: widget.background,
        ),
        tabBar: _hiding,
        child: _ChromeParts(
          children: [
            _SideInset(
              inset: _inset,
              child: MediaQuery(
                data: media.copyWith(
                  padding: media.padding.copyWith(top: top, bottom: bottom),
                ),
                child: ListenableBuilder(
                  listenable: _controls,
                  builder: (context, child) => GlassEnvironmentOverride(
                    windowControls: _controls.value,
                    child: child!,
                  ),
                  child: _read(context, 3, widget.child),
                ),
              ),
            ),
            if (over)
              Positioned.fill(
                key: const ValueKey('dimming'),
                child: _read(
                  context,
                  1,
                  _leaving(
                    !shown || rail,
                    MotionTransition(
                      opacity: _dimming,
                      child: InputRegion(
                        interactions: [_dismiss],
                        semantics: SemanticsProperties(
                          label: GlassLocalizations.of(context)
                              .hideSidebarLabel,
                          button: true,
                        ),
                        child: ColoredBox(
                          color: GlassDynamicColor.resolve(
                            GlassTheme.colorSchemeOf(context)?.dimming ??
                                _Regular.dimming,
                            context,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (accessory != null)
              PositionedDirectional(
                key: const ValueKey('accessory'),
                start: 0,
                end: 0,
                bottom: BarRoom.bottomOf(
                  context,
                  inset: _Regular.accessoryInset,
                ),
                height: _Regular.accessoryHeight,
                child: ClearOfToasts(
                  edge: AxisDirection.down,
                  child: CustomSingleChildLayout(
                    delegate: _Shifted(_accessoryShift, rtl: rtl),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: _Regular.accessoryMargin,
                      ),
                      child: Center(
                        child: _read(
                          context,
                          4,
                          _RegularAccessory(child: accessory),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              key: const ValueKey('glass'),
              child: GlassSurface.live(
                role: GlassRole.bar,
                frame: _frame,
                glass: Glass.regular(
                  tint: widget.look.backgroundColor?.resolve(const {}),
                ),
                child: const SizedBox.expand(),
              ),
            ),
            if (widget.opaque)
              Positioned.fill(
                key: const ValueKey('panel'),
                child: CustomPaint(
                  painter: _FlushPanel.of(
                    context,
                    sideLook,
                    fill: widget.background,
                    frame: _frame,
                    grown: _sidebarOpacity,
                  ),
                ),
              ),
            Positioned.fill(
              key: const ValueKey('content'),
              child: ClipRect(
                clipper: _FrameClip(_frame),
                clipBehavior: _morphed && _sized ? Clip.none : Clip.hardEdge,
                child: _read(
                  context,
                  0,
                  Stack(
                    children: [
                      if (withButton)
                        Positioned.fromRect(
                          key: const ValueKey('button'),
                          rect: button,
                          child: MotionTransition(
                            opacity: _buttonOpacity,
                            child: _leaving(
                              shown,
                              _SidebarButton(
                                onPressed: () => widget.onSidebar(true),
                                focusNode: _showFocus,
                                look: widget.look,
                              ),
                            ),
                          ),
                        ),
                      if (withSidebar)
                        Positioned.fill(
                          key: const ValueKey('sidebar'),
                          child: CustomSingleChildLayout(
                            delegate: _SideLayout(
                              _width,
                              rtl: rtl,
                              margin: widget.margin,
                            ),
                            child: MotionTransition(
                              opacity: _sidebarOpacity,
                              child: _leaving(
                                !shown,
                                GlassTabSidebar(
                                  destinations: widget.items,
                                  selectedIndex: widget.selected,
                                  onDestinationSelected: widget.onSelected,
                                  quietSelection: widget.quiet,
                                  style: widget.sidebarStyle,
                                  header: widget.header,
                                  footer: widget.footer,
                                  topBackground: widget.topBackground,
                                  rowBuilder: widget.rowBuilder,
                                  action: action,
                                  onToggle: widget.toggle?.onPressed,
                                  toggleSemanticLabel:
                                      widget.toggle?.semanticLabel,
                                  toggleFocusNode: _hideFocus,
                                  railWidth: widget.railWidth,
                                  minWidth: widget.minSidebarWidth,
                                  panel: null,
                                  besideContent: beside,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (widget.resizable && (shown || _fold != null)) _edge(rtl: rtl),
          ],
        ),
      ),
    );
  }
}

// The parts of the chrome over one another, each in its [_read].
class const _ChromeParts({required final List<Widget> children})
    extends StatefulWidget {
  @override
  State<_ChromeParts> createState() => _ChromePartsState();
}

class _ChromePartsState() extends State<_ChromeParts> {
  final _order = _ChromeOrder();

  @override
  Widget build(BuildContext context) => FocusTraversalGroup(
    policy: _order,
    child: Stack(fit: StackFit.expand, children: widget.children),
  );
}

// Tab goes through the parts by their places in the reading order. Each part
// is one group, so no two nodes here have one place.
class _ChromeOrder() extends ReadingOrderTraversalPolicy {
  double _placeOf(FocusNode node) =>
      node.context!.getInheritedWidgetOfExactType<_ChromePlace>()!.order;

  @override
  Iterable<FocusNode> sortDescendants(
    Iterable<FocusNode> descendants,
    FocusNode currentNode,
  ) => [...descendants]..sort((a, b) => _placeOf(a).compareTo(_placeOf(b)));
}

// The place of a part, which is no [FocusTraversalOrder]: that would give a
// place to everything in the part that has none in an order of the app's own.
class const _ChromePlace({
  required final double order,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_ChromePlace oldWidget) => false;
}

// A part of the chrome in its place in the reading order: the side, what
// covers the content while the side lies over it, the side's edge, the
// content, the accessory. They lie over one another, so where they stand
// gives them no order: Tab would go through them as they came. NEAR: that the
// edge comes before the content, as in a split view. Within a part Tab goes on
// by the policy around the chrome, whose [context] this is.
Widget _read(BuildContext context, double order, Widget child) => Semantics(
  container: true,
  explicitChildNodes: true,
  sortKey: OrdinalSortKey(order),
  child: _ChromePlace(
    order: order,
    child: FocusTraversalGroup(
      policy: FocusTraversalGroup.maybeOf(context),
      child: child,
    ),
  ),
);
