part of 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold.dart';

// The chrome of a regular width as the tab sidebar passport measures it on
// the 11 inch iPad Pro (iOS 27.2), unless a line says otherwise.
abstract final class _Regular {
  static const double glyphSize = 21;

  static const double circle = 44;
  static const double circleEnd = 16;
  static const double rowsTop = 63;
  static const double rowInset = 20;
  static const double rowWidth = 244;
  static const double rowHeight = 44;
  static const double rowIconBox = 31;
  static const double rowIconCenter = 30;
  static const double rowTitleStart = 54;
  static const double rowIconSize = 24;
  static final double rowEndInset =
      GlassTabLayout.defaultSidebarWidth.preferred - rowInset - rowWidth;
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

  // A row's badge: not measured.
  static const double rowEnd = 16;

  // The selected row beside a list column: (116, 116, 128, 0.08).
  static const Color quietPill = Color(0x14747480);

  // Under a sidebar over the content: not measured, a sheet's dimming.
  static const Color dimming = Color(0x33000000);

  // One label read: 187 wide for a title about 147 wide.
  static const double accessoryHeight = 64;
  static const double accessoryInset = 20;
  static const double accessoryPadding = 20;

  static const TextStyle row = TextStyle(fontSize: 17);
  static const TextStyle selectedRow = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w500,
  );

  // Not measured: the bottom bar's cap.
  static const double maxTextScale = 1.25;
}

// The chrome of a regular width: the tab sidebar over the content or beside
// it, its rail beside it, or its button alone, with the content's safe area
// grown for them, and the bottom accessory over the content's bottom. The
// button's circle and the side are one glass whose frame springs between
// them, each one's content over it, clipped to it and fading with it. A
// hand on the side's edge resizes the sidebar, folds it into the rail past
// its minimum and hides the rail past its width.
class _RegularChrome extends StatefulWidget {
  const _RegularChrome({
    required this.size,
    required this.items,
    required this.selected,
    required this.onSelected,
    required this.beside,
    required this.sidebarShown,
    required this.onSidebar,
    required this.rail,
    required this.onRail,
    required this.toggle,
    required this.sidebarWidth,
    required this.minSidebarWidth,
    required this.maxSidebarWidth,
    required this.railWidth,
    required this.hides,
    required this.folds,
    required this.onSidebarWidth,
    required this.onSidebarReset,
    required this.resizable,
    required this.margin,
    required this.opaque,
    required this.quiet,
    required this.look,
    required this.semanticLabel,
    required this.accessory,
    required this.action,
    required this.header,
    required this.footer,
    required this.topBackground,
    required this.rowBuilder,
    required this.sidebarStyle,
    required this.background,
    required this.child,
  });

  // The size the scaffold lays the chrome out in.
  final Size size;
  final List<GlassTabDestination> items;
  final int? selected;
  final ValueChanged<int> onSelected;
  final bool beside;
  final bool sidebarShown;
  final ValueChanged<bool> onSidebar;
  final bool rail;
  final ValueChanged<bool> onRail;
  // The sidebar's button: hides the side, or folds the sidebar into the
  // rail and back.
  final _SideToggle? toggle;
  // The sidebar's width as drawn, within its limits for [size].
  final double sidebarWidth;
  final double minSidebarWidth;
  final double maxSidebarWidth;
  final double railWidth;
  final bool hides;
  final bool folds;
  final ValueChanged<double> onSidebarWidth;
  final VoidCallback onSidebarReset;
  final bool resizable;
  // How far a floating side stands from the window's edges and the
  // content, 0 where it touches them.
  final double margin;
  // Whether the side is a flush panel, an opaque fill the glass fades into.
  final bool opaque;
  final bool quiet;
  final GlassTabBarStyle? look;
  final String? semanticLabel;
  final Widget? accessory;
  final GlassTabBarAction? action;
  final Widget? header;
  final Widget? footer;
  final Widget? topBackground;
  final GlassTabSidebarRowBuilder? rowBuilder;
  final GlassTabSidebarStyle? sidebarStyle;
  final Color background;
  final Widget child;

  @override
  State<_RegularChrome> createState() => _RegularChromeState();
}

class _RegularChromeState extends State<_RegularChrome> {
  final _active = ValueNotifier<MotionScroll?>(null);
  late final MotionClock _clock = MotionClockScope.of(context);
  late final _hiding = GlassTabBarHiding(clock: _clock);
  // How far the glass has gone from the button to the side, 0 to 1:
  // across, its place and width; down, its top and height.
  late final _across = MotionValue<double>(
    0,
    clock: _clock,
    restDistance: () => _restOver(_acrossSpan),
  );
  late final _down = MotionValue<double>(
    0,
    clock: _clock,
    restDistance: () => _restOver(_downSpan),
  );
  // The side's width.
  late final _side = MotionValue<double>(widget.sidebarWidth, clock: _clock);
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
  late final _dismiss = TapInteraction(onTap: (_) => widget.onSidebar(false));
  // The content's leading inset, made for whether the side stands beside
  // the content and whether the layout is beside.
  late MotionSelection<double> _inset;
  (bool, bool, double)? _insetFor;
  // The hand on the side's edge, through the side's forms.
  ColumnFold? _fold;
  bool? _rail;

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

  // The window buttons the content's bars start past while the side leaves
  // its button at [button] on their row: the button, at the edge it stands
  // at, and the window's own at the other edge where their line runs
  // through the row.
  GlassWindowControls _buttonReserve(Rect button, {required bool rtl}) {
    final controls = GlassEnvironment.of(context).windowControls;
    final onRow = BarRoom.controlsCross(
      context,
      top: button.top,
      height: GlassNavigationBar.heightOf(context),
    );
    return GlassWindowControls(
      left: rtl ? (onRow ? controls.left : null) : button.right,
      right: rtl
          ? widget.size.width - button.left
          : (onRow ? controls.right : null),
      lineCenter: button.center.dy,
    );
  }

  // Sends the glass to the side or the button: at once on the first build and
  // on a change between over and beside (a rotated window is laid out
  // anew), else on the morph's springs.
  void _aim({required bool toSidebar, required bool beside}) {
    final first = _toSidebar == null;
    if (first) {
      for (final value in _values) {
        value.addListener(_rest);
      }
    }
    final turned = _toSidebar != toSidebar;
    final jump = first || beside != _beside;
    _toSidebar = toSidebar;
    _beside = beside;
    _aiming = true;
    if (jump) {
      final to = toSidebar ? 1.0 : 0.0;
      _across.target = to;
      _down.target = to;
      _morphed = true;
    } else if (turned) {
      TabSidebarMotion.morph(_across, _down, toSidebar: toSidebar);
      final now = _clock.now;
      _morphed = _across.settledAt(now) && _down.settledAt(now);
    }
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

  // The content's leading inset: the side's width beside the content, and
  // no more than the rail's where the sidebar would cover the content.
  MotionSelection<double> _insetAt({
    required bool placed,
    required bool beside,
    required double margin,
  }) => MotionSelection(() {
    if (!placed) return 0.0;
    final side = _side.value;
    return (beside ? side : math.min(side, widget.railWidth)) + 2 * margin;
  }, clock: _clock);

  // Sends the side to the rail's width or the sidebar's: on the fold's
  // spring when the form turns, at once otherwise. A hand on the edge
  // moves it alone.
  void _aimSide({required bool rail, required double width}) {
    final to = rail ? widget.railWidth : width;
    final turned = _rail != null && _rail != rail;
    _rail = rail;
    if (_fold != null || _side.target == to) return;
    _aiming = true;
    if (turned) {
      TabSidebarMotion.fold(_side, to: to);
      _sized = false;
    } else {
      _side.target = to;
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
      if (folded || !_side.settledAt(_clock.now)) {
        TabSidebarMotion.fold(_side, to: fold.width);
      } else {
        _side.target = fold.width;
      }
      _aiming = false;
    }
    if (folded) _go(from, to, fold.width);
  }

  // Writes the sidebar's width where the hand let it go, unless it came
  // back to the width it had.
  void _released() {
    final fold = _fold;
    if (fold == null) return;
    setState(() {
      _fold = null;
      _sized = _side.settledAt(_clock.now);
    });
    if (fold.form == fold.forms.length - 1 &&
        fold.width != fold.forms.last.width) {
      widget.onSidebarWidth(fold.width);
    }
  }

  (int, double) _stepped(double by) =>
      ColumnFold.step(_forms, form: _form, width: _formWidth, by: by);

  void _step(ValueCommand command) {
    final form = _form;
    final shape = _forms[form];
    final from = _formWidth;
    final by = GlassColumnDividerInternal.stepOf(
      command,
      width: widget.size.width,
      from: from,
      min: shape.min,
      max: shape.max,
    );
    if (by == 0) return;
    final (to, width) = _stepped(by);
    _go(form, to, width);
  }

  Widget _edge({required bool rtl}) {
    final strings = GlassLocalizations.of(context);
    final room = widget.size.width;
    String value(double width) =>
        strings.percentValue(room > 0 ? width / room : 0);
    final step = GlassColumnDividerInternal.keyStepOf(room);
    return Positioned.fill(
      key: const ValueKey('edge'),
      child: CustomSingleChildLayout(
        delegate: _SideLayout(
          _side,
          rtl: rtl,
          margin: widget.margin,
          edge: true,
        ),
        child: GlassColumnDivider(
          range: AdjustRange.of(
            _formWidth,
            min: _forms.first.min,
            max: widget.maxSidebarWidth,
          ),
          value: value(_formWidth),
          increasedValue: value(_stepped(step).$2),
          decreasedValue: value(_stepped(-step).$2),
          onDragStart: _dragStarted,
          onDragUpdate: _dragged,
          onDragEnd: _released,
          onStep: _step,
          onReset: widget.onSidebarReset,
        ),
      ),
    );
  }

  @override
  void dispose() {
    if (_toSidebar != null) {
      for (final value in _values) {
        value.removeListener(_rest);
      }
    }
    _active.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final size = widget.size;
    final shown = widget.sidebarShown;
    final rail = widget.rail;
    final beside = widget.beside;
    final placed = shown && (beside || rail);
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
    if (place != _place) {
      _place = place;
      _frame = _frameAt(place);
    }
    final margin = widget.margin;
    if ((placed, beside, margin) != _insetFor) {
      _insetFor = (placed, beside, margin);
      _inset = _insetAt(placed: placed, beside: beside, margin: margin);
    }
    _aimSide(rail: rail, width: widget.sidebarWidth);
    _aim(toSidebar: shown, beside: beside);
    final withButton = !shown || !_morphed;
    final withSidebar = shown || !_morphed;
    final over = !beside && withSidebar && (!rail || !_sized);
    return GlassChrome(
      edges: ChromeEdges(
        top: ChromeBar.none,
        topExtent: top,
        scrolledUnderAfter: 0,
        bottom: ChromeBar.none,
        bottomExtent: bottom,
        background: widget.background,
      ),
      active: _active,
      outer: GlassChrome.maybeOf(context),
      tabBar: _hiding,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _SideInset(
            inset: _inset,
            child: MediaQuery(
              data: media.copyWith(
                padding: media.padding.copyWith(top: top, bottom: bottom),
              ),
              // Beside the side's button the content's bars start past it.
              child: GlassEnvironmentOverride(
                windowControls: placed
                    ? null
                    : _buttonReserve(button, rtl: rtl),
                child: widget.child,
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
              child: CustomSingleChildLayout(
                delegate: _InsetShift(_inset, settled: 0, rtl: rtl),
                child: Center(child: _RegularAccessory(child: accessory)),
              ),
            ),
          if (over)
            Positioned.fill(
              key: const ValueKey('dimming'),
              child: _leaving(
                !shown || rail,
                MotionTransition(
                  opacity: _dimming,
                  child: InputRegion(
                    interactions: [_dismiss],
                    semantics: SemanticsProperties(
                      label: GlassLocalizations.of(context).hideSidebarLabel,
                      button: true,
                    ),
                    child: const ColoredBox(color: _Regular.dimming),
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
                tint: widget.look?.backgroundColor?.resolve(const {}),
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
              child: Stack(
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
                          _side,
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
                              toggleSemanticLabel: widget.toggle?.semanticLabel,
                              railWidth: widget.railWidth,
                              minimumWidth: widget.minSidebarWidth,
                              panel: null,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (widget.resizable && (shown || _fold != null)) _edge(rtl: rtl),
        ],
      ),
    );
  }
}

enum _SideForm { hidden, rail, sidebar }

// The rail's width and the sidebar's narrowest, between which the side's
// content changes from the rail's to the sidebar's.
@immutable
final class _SideWidths {
  const _SideWidths({required this.rail, required this.minimum});

  final double rail;
  final double minimum;

  // How far the side has opened from the rail to the sidebar's narrowest,
  // 0 to 1, at [width].
  double openAt(double width) => minimum <= rail
      ? (width > rail ? 1.0 : 0.0)
      : ((width - rail) / (minimum - rail)).clamp(0.0, 1.0);

  // How far a circle [extent] wide stands from the rail's sides.
  double railInset(double extent) => (rail - extent) / 2;

  // The width a row's title lies on while it fades, in [room].
  double narrowestRow(EdgeInsetsDirectional room) =>
      minimum - room.start - room.end;
}

typedef _SideToggle = ({VoidCallback onPressed, String semanticLabel});

double _lerp(double a, double b, double t) => a + (b - a) * t;

// Lays the side's content out at the side's [width], at the edge it stands
// at, or with [edge] the divider centered on the side's trailing edge.
class _SideLayout extends SingleChildLayoutDelegate {
  _SideLayout(
    this.width, {
    required this.rtl,
    required this.margin,
    this.edge = false,
  }) : super(relayout: width);

  final ValueListenable<double> width;
  final bool rtl;
  final double margin;
  final bool edge;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tightFor(
        width: edge ? GlassColumnDivider.width : math.max(0, width.value),
        height: constraints.maxHeight,
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final start = margin + (edge ? width.value - childSize.width / 2 : 0.0);
    return Offset(rtl ? size.width - start - childSize.width : start, 0);
  }

  @override
  bool shouldRelayout(_SideLayout oldDelegate) =>
      oldDelegate.width != width ||
      oldDelegate.rtl != rtl ||
      oldDelegate.margin != margin ||
      oldDelegate.edge != edge;
}

// Where the chrome lays the glass out: the side's button, the room the side
// fills the height of less its margin, the edge the side stands at, the
// side's corner radius, whether the glass fades into a flush panel's fill,
// and the tint the glass takes on as it grows into the side.
typedef _Place = ({
  Rect button,
  Size size,
  bool rtl,
  double margin,
  double radius,
  bool opaque,
  Color? tint,
});

// The corner radius of a side [margin] from the window's edges: concentric
// with the window's where they are known, the button's elsewhere.
double _floatingRadius(BuildContext context, double margin) {
  final window = GlassEnvironment.of(context).windowCornerRadius;
  return window == null ? _Regular.circle / 2 : math.max(0, window - margin);
}

// A flush side: its opaque fill and a hairline on the content's side, over
// the glass's [frame] and as present as the side has [grown], or over the
// whole box without them. It only paints: the scaffold's spans the whole
// chrome, and the sidebar's rows over it take their own touches.
class _FlushPanel extends CustomPainter {
  _FlushPanel({
    required this.fill,
    required this.line,
    required this.hairline,
    required this.rtl,
    this.frame,
    this.grown,
  }) : super(repaint: Listenable.merge([frame, grown]));

  // The panel of [look] in [context], filled with [fill] unless [look]
  // names a fill.
  factory _FlushPanel.of(
    BuildContext context,
    GlassTabSidebarStyle look, {
    required Color fill,
    ValueListenable<GlassFrame>? frame,
    ValueListenable<double>? grown,
  }) => _FlushPanel(
    fill: GlassDynamicColor.resolve(look.backgroundColor ?? fill, context),
    line: GlassDynamicColor.resolve(
      look.separatorColor ?? GlassColors.separator,
      context,
    ),
    hairline: 1 / GlassTraits.of(context).viewPixelRatio,
    rtl: context.isRightToLeft,
    frame: frame,
    grown: grown,
  );

  final Color fill;
  final Color line;
  final double hairline;
  final bool rtl;
  final ValueListenable<GlassFrame>? frame;
  final ValueListenable<double>? grown;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = frame == null ? Offset.zero & size : frame!.value.rect;
    final present = grown?.value ?? 1;
    if (rect == null || present <= 0) return;
    Paint paint(Color color) =>
        Paint()..color = color.withValues(alpha: color.a * present);
    canvas
      ..drawRect(rect, paint(fill))
      ..drawRect(
        Rect.fromLTWH(
          rtl ? rect.left : rect.right - hairline,
          rect.top,
          hairline,
          rect.height,
        ),
        paint(line),
      );
  }

  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_FlushPanel oldDelegate) =>
      oldDelegate.frame != frame ||
      oldDelegate.grown != grown ||
      oldDelegate.fill != fill ||
      oldDelegate.line != line ||
      oldDelegate.hairline != hairline ||
      oldDelegate.rtl != rtl;
}

// Clips the chrome's content to the glass it lies on while the glass
// morphs.
class _FrameClip extends CustomClipper<Rect> {
  _FrameClip(this.frame) : super(reclip: frame);

  final ValueListenable<GlassFrame> frame;

  @override
  Rect getClip(Size size) => frame.value.rect ?? Offset.zero & size;

  @override
  bool shouldReclip(_FrameClip oldClipper) => oldClipper.frame != frame;
}

// The side of the chrome the glass is leaving: it takes no touches and
// reads to no screen reader while it fades.
Widget _leaving(bool leaving, Widget child) => IgnorePointer(
  ignoring: leaving,
  child: ExcludeSemantics(excluding: leaving, child: child),
);

Widget _circle({
  required VoidCallback? onPressed,
  required String semanticLabel,
  required Widget child,
  Color? color,
}) => SizedBox.square(
  dimension: _Regular.circle,
  child: GlassButton(
    onPressed: onPressed,
    semanticLabel: semanticLabel,
    style: GlassButton.styleFrom(
      minimumSize: const Size.square(_Regular.circle),
      padding: EdgeInsets.zero,
      iconColor: color,
      iconSize: _Regular.glyphSize,
    ),
    child: child,
  ),
);

Color _foreground(
  BuildContext context,
  GlassTabBarStyle? look, {
  required bool selected,
}) => GlassDynamicColor.resolve(
  look?.foregroundColor?.resolve({if (selected) WidgetState.selected}) ??
      (selected
          ? GlassTheme.tintOf(
              context,
              GlassTheme.primaryColorOf(context) ?? GlassTabBar.selected,
            )
          : GlassTabBar.unselected),
  context,
);

// The button that shows the sidebar, alone on the glass circle the hidden
// side morphs from.
class _SidebarButton extends StatelessWidget {
  const _SidebarButton({required this.onPressed, required this.look});

  final VoidCallback onPressed;
  final GlassTabBarStyle? look;

  @override
  Widget build(BuildContext context) => RawGlassButton(
    onPressed: onPressed,
    semanticLabel: GlassLocalizations.of(context).showSidebarLabel,
    builder: (context, details) => Center(child: details.label),
    child: IconTheme.merge(
      data: IconThemeData(
        color: _foreground(context, look, selected: false),
        size: _Regular.glyphSize,
      ),
      child: const GlassSidebarGlyph(),
    ),
  );
}

// The bottom accessory over the content on a regular width: its own glass
// capsule, as wide as its content and 20 a side.
class _RegularAccessory extends StatelessWidget {
  const _RegularAccessory({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => GlassSurface(
    role: GlassRole.bar,
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: _Regular.accessoryPadding,
      ),
      child: Center(widthFactor: 1, child: child),
    ),
  );
}

// The leading inset the chrome gives the tab shown: the side's width while
// it stands beside the content, moving with a hand on its edge or a fold.
class _SideInset extends InheritedWidget {
  const _SideInset({required this.inset, required super.child});

  final ValueListenable<double> inset;

  static ValueListenable<double>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SideInset>()?.inset;

  @override
  bool updateShouldNotify(_SideInset oldWidget) => inset != oldWidget.inset;
}

// A tab beside the side: its safe area takes the [settled] inset, and the
// tab shown is laid out as far toward the trailing side again as the
// side's live edge has gone past it, so its content follows the edge
// without a rebuild while a hand or a fold moves it.
class _TabInset extends StatelessWidget {
  const _TabInset({
    required this.settled,
    required this.live,
    required this.child,
  });

  final double settled;
  final bool live;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomSingleChildLayout(
    delegate: _InsetShift(
      live ? _SideInset.maybeOf(context) : null,
      settled: settled,
      rtl: context.isRightToLeft,
    ),
    child: child,
  );
}

// Lays a child out as far toward the trailing side as [live] stands past
// [settled], and that much narrower.
class _InsetShift extends SingleChildLayoutDelegate {
  _InsetShift(this.live, {required this.settled, required this.rtl})
    : super(relayout: live);

  final ValueListenable<double>? live;
  final double settled;
  final bool rtl;

  double get _shift => (live?.value ?? settled) - settled;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tightFor(
        width: math.max(0, constraints.maxWidth - _shift),
        height: constraints.maxHeight,
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      Offset(rtl ? 0 : _shift, 0);

  @override
  bool shouldRelayout(_InsetShift oldDelegate) =>
      oldDelegate.live != live ||
      oldDelegate.settled != settled ||
      oldDelegate.rtl != rtl;
}

// A plain tab beside the sidebar: its leading safe area and its bars start
// past the sidebar, as UIKit's content beside a tab sidebar gets the
// sidebar's width as its leading safe area.
class _Beside extends StatelessWidget {
  const _Beside({required this.inset, required this.child});

  final double inset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final padding = media.padding;
    final ltr = Directionality.of(context) == TextDirection.ltr;
    return MediaQuery(
      data: inset == 0
          ? media
          : media.copyWith(
              padding: padding.copyWith(
                left: ltr ? math.max(padding.left, inset) : null,
                right: ltr ? null : math.max(padding.right, inset),
              ),
            ),
      child: GlassBarInset(leading: inset, child: child),
    );
  }
}
