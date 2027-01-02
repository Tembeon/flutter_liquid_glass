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

  // A group's header: its title's start, the room its chevron's box leaves at
  // the row's end, and the space above it.
  static const double groupTitleStart = 16;
  static const double groupChevronEnd = 1;
  static const double groupSpacing = 10;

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

  // The last strip of a side that leaves, which fades its glass: one so narrow
  // shows nothing but the blur of what lies beside it, and its shadow would go
  // all at once. The package's own.
  static const double fadesUnder = 32;

  static const TextStyle selectedRow = TextStyle(fontWeight: FontWeight.w500);
  static const TextStyle groupTitle = TextStyle(fontWeight: FontWeight.w500);
}

// Whether the side shows, as the rail or as the sidebar, and the width of
// the sidebar as drawn, within its limits for the window.
typedef _Side = ({bool shown, bool rail, double width});

// The chrome of a regular width: the tab sidebar over the content or beside
// it, its rail beside it, or its button alone, with the content's safe area
// grown for them, and the bottom accessory over the content's bottom. The side
// slides in whole from the window's edge and back past it, and the content's
// edge goes with its own. Its button goes along as far as the place it has
// alone, and stays there as the side goes on without it. A hand on the side's
// edge resizes the sidebar, folds it into the rail past its minimum and hides
// the rail past its width.
class const _RegularChrome({
  // The size the scaffold lays the chrome out in.
  required final Size size,
  required final List<GlassTabDestination> items,
  required final int? selected,
  required final ValueChanged<int> onSelected,
  required final bool beside,
  required final _Side side,
  required final ValueChanged<bool> onSidebar,
  required final ValueChanged<bool> onRail,
  // The sidebar's button: hides the side, or folds the sidebar into the
  // rail and back.
  required final _SideToggle? toggle,
  required final double minSidebarWidth,
  required final double maxSidebarWidth,
  required final double railWidth,
  // The side as the scaffold has it now: what a hand changes is there at
  // once, and in [side] from the next build on.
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
  required final Widget? toggleIcon,
  required final GlassTabSidebarRowBuilder? rowBuilder,
  required final Set<String> collapsedGroups,
  required final ValueChanged<Set<String>> onCollapsedGroups,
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
    side: widget.side.width,
    rest: () => MotionRest.scale(_side.target + 2 * widget.margin),
  );
  MotionValue<double> get _reveal => _motion.revealValue;
  MotionValue<double> get _room => _motion.roomValue;
  MotionValue<double> get _side => _motion.sideValue;
  // The side's glass, how far its content stands from its place, and its
  // button, for the place the chrome lays them out in.
  late MotionSelection<GlassFrame> _frame;
  late MotionSelection<Offset> _slide;
  late MotionSelection<Offset> _toggleAt;
  late final _revealed = MotionSelection(_shown, clock: _clock);
  late final _dimming = MotionSelection(
    () => _shown() * _widths.openAt(_side.value),
    clock: _clock,
  );
  late final _dismiss = TapInteraction(
    onTap: (_, _) => widget.onSidebar(false),
  );
  final _toggleFocus = FocusNode(debugLabel: 'GlassTabScaffold sidebar');
  // The content's leading inset, made for whether the layout stands the
  // sidebar beside the content, and for the side's margin.
  late MotionSelection<double> _inset;
  late MotionSelection<double> _accessoryShift;
  (bool, double)? _insetFor;
  late MotionSelection<GlassWindowControls?> _controls;
  _Reserve? _reserve;
  // The side's width, as its box and its edge are laid out.
  late MotionSelection<double> _width;
  // Whether a build put the side or its width at once where they go. The
  // values drawn from them tell of it in the next frame, so the build that
  // did it takes them anew and lays out where they are.
  bool _put = true;
  // The hand on the side's edge, through the side's forms.
  ColumnFold? _fold;
  bool? _rail;
  _Place? _place;
  bool? _shows;
  bool _beside = false;
  // Whether the side rests in the window or past its edge, and whether its
  // width rests.
  bool _slid = true;
  bool _sized = true;
  bool _aiming = false;

  List<MotionValue<double>> get _values => [_reveal, _side];

  double _shown() => _reveal.value.clamp(0.0, 1.0);

  // How far the side stands past the window's edge: with its margin on both
  // sides, which the content leaves it too, so the two stay as far apart.
  double _away(double margin) =>
      (1 - _reveal.value) * (_side.value + 2 * margin);

  MotionSelection<GlassFrame> _frameAt(_Place place) => MotionSelection(() {
    final _Place(:size, :margin, :rtl) = place;
    final side = _side.value;
    final start = margin - _away(margin);
    return GlassFrame(
      shape: LiquidRoundedSuperellipse(radius: place.radius),
      rect: Rect.fromLTWH(
        rtl ? size.width - start - side : start,
        margin,
        side,
        size.height - 2 * margin,
      ),
      opacity: ((start + side) / _Regular.fadesUnder).clamp(0.0, 1.0),
    );
  }, clock: _clock);

  MotionSelection<Offset> _slideAt(_Place place) => MotionSelection(() {
    final away = _away(place.margin);
    return Offset(place.rtl ? away : -away, 0);
  }, clock: _clock);

  // The side's button: on the side as far as the side carries it, and where it
  // stands alone from there on. On a rail it may stand nearer the edge than
  // that, and goes the way between as the rail does.
  MotionSelection<Offset> _toggleAtIn(_Place place) => MotionSelection(() {
    final _Place(:size, :margin, :rtl, :toggle, :alone) = place;
    final on = toggle.on(_side.value).translate(margin, 0);
    final shown = _shown();
    final start = math.max(
      on.dx - _away(margin),
      _lerp(alone.dx, math.min(alone.dx, on.dx), shown),
    );
    return Offset(
      rtl ? size.width - start - _Regular.circle : start,
      _lerp(alone.dy, on.dy, shown),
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
    return (
      button: reach,
      own: _insetAtRest < reach + BarRoom.controlsGap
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
  bool get _placedNow =>
      widget.side.shown && (widget.beside || widget.side.rail);

  // Slides the side in or out, and the content clear of it or back: at once
  // on the first build and on a change between over and beside (a rotated
  // window is laid out anew), else on their spring.
  void _aim({required bool shown, required bool beside}) {
    final first = _shows == null;
    if (first) {
      for (final value in _values) {
        value.addListener(_rest);
      }
    }
    final jump = first || beside != _beside;
    _shows = shown;
    _beside = beside;
    _aiming = true;
    final now = _clock.now;
    if (jump) {
      _motion.jump(now, shown: shown, beside: _placedNow);
      _put = true;
      _slid = true;
    } else {
      _motion.show(now, shown: shown, beside: _placedNow);
      _slid = _reveal.settledAt(now);
    }
    _aiming = false;
  }

  void _rest() {
    if (_aiming) return;
    final now = _clock.now;
    final slid = _slid || _reveal.settledAt(now);
    final sized = _sized || (_fold == null && _side.settledAt(now));
    if (slid == _slid && sized == _sized) return;
    setState(() {
      _slid = slid;
      _sized = sized;
    });
  }

  MotionSelection<double> _widthNow() =>
      MotionSelection(() => _side.value, clock: _clock);

  // The inset of a content that has made room for a side [side] wide: no more
  // than the rail's where the sidebar would cover the content.
  double _insetOf(
    double side, {
    required bool beside,
    required double margin,
  }) => (beside ? side : math.min(side, widget.railWidth)) + 2 * margin;

  // That of the side as it stands, or would if it showed.
  double get _insetAtRest => _insetOf(
    widget.side.rail ? widget.railWidth : widget.side.width,
    beside: widget.beside,
    margin: widget.margin,
  );

  // The content's leading inset: as much of the side's as the content has made
  // room for.
  MotionSelection<double> _insetAt({
    required bool beside,
    required double margin,
  }) => MotionSelection(() {
    final side = _side.value;
    return _insetOf(side, beside: beside, margin: margin) * _room.value;
  }, clock: _clock);

  // How far the bottom accessory moves toward the trailing side: beside, as
  // far as the content; over the content, past the side as it slides in, so it
  // stands in the middle of what the side leaves, above the dimming (tab bar
  // minimize passport, an iPad's sidebar over the content).
  MotionSelection<double> _accessoryShiftAt({
    required bool beside,
    required double margin,
  }) => beside
      ? _inset
      : MotionSelection(
          () => (_side.value + 2 * margin) * _shown(),
          clock: _clock,
        );

  // Sends the side to the rail's width or the sidebar's: on the fold's spring
  // when the form turns, or when the side comes back before it was gone, at
  // once otherwise. A hand on the edge moves it alone, and a side that hides
  // keeps the width it has.
  void _aimSide(_Side side) {
    final (:shown, :rail, :width) = side;
    if (!shown) return;
    final to = rail ? widget.railWidth : width;
    final springs = (_shows ?? false) ? _rail != rail : !_slid;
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
          width: widget.side.width,
          min: widget.minSidebarWidth,
          max: widget.maxSidebarWidth,
        ),
      },
  ];

  // The form the side is drawn in; the scaffold draws only a form the
  // layout offers.
  _SideForm get _kind => !widget.side.shown
      ? _SideForm.hidden
      : widget.side.rail
      ? _SideForm.rail
      : _SideForm.sidebar;

  int get _form => _kinds.indexOf(_kind);

  double get _formWidth => switch (_kind) {
    _SideForm.hidden => 0,
    _SideForm.rail => widget.railWidth,
    _SideForm.sidebar => widget.side.width,
  };

  // Writes a change of the side's form, or of the sidebar's width, between
  // the forms at [from] and [to] of [_kinds].
  void _go(int from, int to, double width) {
    final kinds = _kinds;
    final was = kinds[from];
    final now = kinds[to];
    if (now == was) {
      if (now == _SideForm.sidebar && width != widget.side.width) {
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
  // A hand whose edge goes with the layout, as a phone turns, lets go too.
  void _released() {
    final fold = _fold;
    if (fold == null) return;
    _fold = null;
    if (mounted) setState(() => _sized = _side.settledAt(_clock.now));
    if (fold.form == fold.forms.length - 1 &&
        fold.width != fold.forms.last.width) {
      widget.onSidebarWidth(fold.width);
    }
    if (mounted) _aimSide(widget.sideNow());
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
      child: MotionTransition(
        offset: _slide,
        child: CustomSingleChildLayout(
          delegate: _SideLayout(
            _width,
            rtl: rtl,
            margin: widget.margin,
            edge: true,
          ),
          child: _read(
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
      ),
    );
  }

  void _aimAll() {
    _aimSide(widget.side);
    _aim(shown: widget.side.shown, beside: widget.beside);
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
  }

  @override
  void dispose() {
    if (_shows != null) {
      for (final value in _values) {
        value.removeListener(_rest);
      }
    }
    _toggleFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final size = widget.size;
    final (:shown, :rail, width: _) = widget.side;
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
    final (top: rowTop, :sides, titles: _) = BarRoom.navigationRowOf(context);
    final button = Rect.fromLTWH(
      rtl ? size.width - sides.right - _Regular.circle : sides.left,
      rowTop,
      _Regular.circle,
      _Regular.circle,
    );
    final sideLook = _sidebarLook(context, widget.sidebarStyle);
    final place = (
      size: size,
      rtl: rtl,
      margin: widget.margin,
      radius: widget.margin > 0 ? _floatingRadius(context, widget.margin) : 0.0,
      toggle: GlassTabSidebar._toggleSpot(context, _widths, beside: beside),
      alone: Offset(rtl ? sides.right : sides.left, rowTop),
    );
    if (_put) _width = _widthNow();
    if (_put || place != _place) {
      _place = place;
      _frame = _frameAt(place);
      _slide = _slideAt(place);
      _toggleAt = _toggleAtIn(place);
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
    final withSide = shown || !_slid;
    final over = !beside && withSide && (!rail || !_sized);
    final strings = GlassLocalizations.of(context);
    final toggle = shown
        ? widget.toggle
        : (
            onPressed: () => widget.onSidebar(true),
            semanticLabel: strings.showSidebarLabel,
          );
    return MotionScope(
      motion: _motion,
      child: ChromeHost(
        edges: ChromeEdges(
          top: null,
          topExtent: top,
          bottom: null,
          bottomExtent: bottom,
          background: widget.background,
        ),
        tabBar: _hiding,
        child: _ChromeParts(
          children: [
            _SideInset(
              live: _inset,
              settled: _placedNow ? _insetAtRest : 0,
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
                  child: _read(3, widget.child),
                ),
              ),
            ),
            if (over)
              Positioned.fill(
                key: const ValueKey('dimming'),
                child: _read(
                  1,
                  Leaving(
                    leaving: !shown || rail,
                    child: MotionTransition(
                      opacity: _dimming,
                      child: InputRegion(
                        interactions: [_dismiss],
                        semantics: SemanticsProperties(
                          label: strings.hideSidebarLabel,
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
                          4,
                          GlassTabSidebarAccessory(
                            style: widget.look,
                            padding: _Regular.accessoryPadding,
                            child: accessory,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (withSide)
              Positioned.fill(
                key: const ValueKey('glass'),
                child: widget.opaque
                    ? CustomPaint(
                        painter: _FlushPanel.of(
                          context,
                          sideLook,
                          fill: widget.background,
                          frame: _frame,
                        ),
                      )
                    : GlassSurface.live(
                        role: GlassRole.bar,
                        frame: _frame,
                        glass: Glass.regular(
                          tint:
                              sideLook.backgroundColor ??
                              widget.look.backgroundColor?.resolve(const {}),
                        ),
                        child: const SizedBox.expand(),
                      ),
              ),
            Positioned.fill(
              key: const ValueKey('side'),
              child: _read(
                0,
                _SideParts(
                  side: !withSide
                      ? null
                      : ClipRect(
                          clipper: _FrameClip(_frame),
                          clipBehavior: _sized ? Clip.none : Clip.hardEdge,
                          child: MotionTransition(
                            offset: _slide,
                            child: CustomSingleChildLayout(
                              delegate: _SideLayout(
                                _width,
                                rtl: rtl,
                                margin: widget.margin,
                              ),
                              child: Leaving(
                                leaving: !shown,
                                child: GlassTabSidebar(
                                  destinations: widget.items,
                                  selectedIndex: widget.selected,
                                  onDestinationSelected: widget.onSelected,
                                  quietSelection: widget.quiet,
                                  style: widget.sidebarStyle,
                                  header: widget.header,
                                  footer: widget.footer,
                                  topBackground: widget.topBackground,
                                  rowBuilder: widget.rowBuilder,
                                  collapsedGroups: widget.collapsedGroups,
                                  onCollapsedGroupsChanged:
                                      widget.onCollapsedGroups,
                                  action: action,
                                  railWidth: widget.railWidth,
                                  minWidth: widget.minSidebarWidth,
                                  panel: null,
                                  besideContent: beside,
                                ),
                              ),
                            ),
                          ),
                        ),
                  toggleAt: _toggleAt,
                  toggle: toggle == null
                      ? null
                      : _circle(
                          onPressed: toggle.onPressed,
                          semanticLabel: toggle.semanticLabel,
                          focusNode: _toggleFocus,
                          background: widget.look.backgroundColor?.resolve(
                            const {},
                          ),
                          child: _ToggleGlyph(
                            revealed: _revealed,
                            onSide: GlassTheme.tintOf(context),
                            alone: StateColors(
                              context,
                              const {},
                            )(widget.look.foregroundColor),
                            icon: widget.toggleIcon,
                          ),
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
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TabbedParts(
    child: Stack(fit: StackFit.expand, children: children),
  );
}

// The side's content and its button over it at [toggleAt], which comes before
// the rows in reading and for Tab, wherever the two stand.
class const _SideParts({
  required final Widget? side,
  required final ValueListenable<Offset> toggleAt,
  required final Widget? toggle,
}) extends StatelessWidget {
  static final _order = OrderedTraversalPolicy();

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    child: FocusTraversalGroup(
      policy: _order,
      child: Stack(
        children: [
          if (side case final side?)
            Positioned.fill(
              key: const ValueKey('sidebar'),
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                sortKey: const OrdinalSortKey(1),
                child: _GlassTabSidebarState._tabbed(1, side),
              ),
            ),
          if (toggle case final toggle?)
            Positioned(
              key: const ValueKey('button'),
              left: 0,
              top: 0,
              child: MotionTransition(
                offset: toggleAt,
                child: Semantics(
                  container: true,
                  sortKey: const OrdinalSortKey(0),
                  child: _GlassTabSidebarState._tabbed(0, toggle),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

// A part of the chrome in its place in the reading order: the side, what
// covers the content while the side lies over it, the side's edge, the
// content, the accessory. They lie over one another, so where they stand
// gives them no order. NEAR: that the edge comes before the content, as in a
// split view.
Widget _read(double order, Widget child) =>
    ReadingPart(order: order, child: child);
