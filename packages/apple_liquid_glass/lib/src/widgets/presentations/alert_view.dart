part of 'alert.dart';

// The presentation around an alert's body: the grey tint under it, the
// pop that waits for an enabled cancel action, the place (centered on a
// part of the view, or a popover at the anchor), the appear scale and the
// result.
class _AlertViewState() extends State<_AlertView> {
  late final _progress = widget.motion.select((m) => m.opacity);
  late final _opacity = widget.motion.select(
    (m) => switch (m) {
      AlertMotion(:final pose) || PopoverMotion(:final pose) => pose.opacity,
      _ => m.opacity,
    },
  );
  late GlassAlertStyle _look;
  ValueListenable<bool>? _cancelEnabling;

  @override
  void initState() {
    super.initState();
    _hearCancel();
  }

  // An alert waits for its cancel action, which may be enabled while it
  // shows, before it lets a pop through.
  void _hearCancel() {
    _cancelEnabling?.removeListener(_cancelChanged);
    _cancelEnabling = _cancelOf(widget.actions)?.enabledListenable
      ?..addListener(_cancelChanged);
  }

  void _cancelChanged() => setState(() {});

  @override
  void dispose() {
    _cancelEnabling?.removeListener(_cancelChanged);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _readLook();
  }

  void _readLook() {
    _look = _lookOf(context, widget.style);
    if (widget.motion case final AlertMotion motion) {
      motion.dimOpacity = glassDimmingColorOf(context, _look.dimmingColor).a;
    }
  }

  @override
  void didUpdateWidget(_AlertView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _hearCancel();
    _readLook();
  }

  void _choose(GlassAlertAction<Object> action) {
    if (!action.isEnabled) return;
    final handle = PresentationHandle.of(context);
    if (handle.isDismissing) return;
    widget.onAnswer(action);
    handle.dismiss(DismissTrigger.programmatic, action.value);
  }

  @override
  Widget build(BuildContext context) {
    final cancel = _cancelOf(widget.actions);
    final builder = _look.builder;
    final Widget body;
    if (builder == null) {
      body = GlassAlert(
        title: widget.title,
        message: widget.message,
        textFields: widget.textFields,
        actions: widget.actions,
        onChosen: _choose,
        form: widget.form,
        style: widget.style,
        opacity: _opacity,
      );
    } else {
      final details = GlassAlertDetails(
        title: widget.title,
        message: widget.message,
        textFields: widget.textFields,
        actions: widget.actions,
        form: widget.form,
        opacity: _opacity,
        onChosen: _choose,
      );
      body = _AlertFieldsScope(
        hasTextFields: widget.textFields.isNotEmpty,
        child: TextFieldTapRegion(
          child: Builder(builder: (context) => builder(context, details)),
        ),
      );
    }
    return GlassTintDimming(
      progress: _progress,
      child: PopScope(
        canPop:
            widget.form != GlassAlertForm.alert || (cancel?.isEnabled ?? true),
        child: _place(body, context),
      ),
    );
  }

  Widget _place(Widget body, BuildContext context) {
    final metrics = _look.metrics!;
    final scale = GlassTextScale.of(context);
    if (widget.anchor case final anchor?) {
      return RawGlassPopover(
        anchor: anchor,
        motion: widget.motion as PopoverMotion,
        permittedArrowDirections: widget.permitted,
        canOverlapAnchor: true,
        maxWidth: metrics.popoverWidth * _AlertLook.widthGrowth(scale),
        defaultContentSize: null,
        backgroundBuilder: (context, details) => _background(
          context,
          GlassAlertBackgroundDetails(
            opacity: details.opacity,
            style: _look,
            popoverShape: details.shape,
          ),
        ),
        child: body,
      );
    }
    return RawGlassAlert(
      motion: widget.motion as AlertMotion,
      anchorPoint: widget.anchorPoint,
      pivot: widget.pivot,
      margin: EdgeInsets.symmetric(
        horizontal: scale.isAccessibilitySize
            ? math.min(metrics.screenMargin, _AlertLook.largeTextMargin)
            : metrics.screenMargin,
        vertical: metrics.safeAreaInset,
      ),
      child: body,
    );
  }
}

Widget _background(BuildContext context, GlassAlertBackgroundDetails details) =>
    details.style.backgroundBuilder?.call(context, details) ??
    GlassAlertBackground(details: details);

// Whether the alert a builder body stands in has text fields: its
// GlassAlertActions leave the focus to the first of them.
class const _AlertFieldsScope({
  required final bool hasTextFields,
  required super.child,
}) extends InheritedWidget {
  static bool of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_AlertFieldsScope>()
          ?.hasTextFields ??
      false;

  @override
  bool updateShouldNotify(_AlertFieldsScope oldWidget) =>
      hasTextFields != oldWidget.hasTextFields;
}

// What GlassAlert and GlassAlertActions share: the order and the row of the
// actions, and their buttons.
mixin _AlertActionsHost<T extends Object, W extends StatefulWidget>
    on State<W> {
  List<GlassAlertAction<T>> get _actions;
  GlassAlertForm get _form;
  GlassAlertStyle? get _style;
  ValueChanged<GlassAlertAction<T>> get _onChosen;

  // Whether the enabled default action takes the focus when it is built.
  bool get _autofocus;

  late GlassAlertStyle _look;
  late GlassTextScale _text;
  late TextStyle _labelBase;
  late TextDirection _direction;

  List<GlassAlertAction<T>> _shown = const [];
  bool _row = false;

  GlassAlertMetrics get _metrics => _look.metrics!;

  // The width of the platter, where its box allows it.
  double get _platterWidth =>
      (_form == GlassAlertForm.popover
          ? _metrics.popoverWidth
          : _metrics.width) *
      _AlertLook.widthGrowth(_text);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _deriveLook();
  }

  @override
  void didUpdateWidget(W oldWidget) {
    super.didUpdateWidget(oldWidget);
    _deriveLook();
  }

  // The look and the direction are settled where they change, not in build:
  // the row and the order come from the width in layout ([_layOutActions]).
  void _deriveLook() {
    _look = _lookOf(context, _style);
    _direction = Directionality.of(context);
    _text = GlassTextScale.of(context, role: GlassTextRole.body);
    _labelBase = GlassTheme.textStyleOf(context, GlassTextRole.body);
  }

  // Settles the row and the order for a block of buttons [width] wide.
  void _layOutActions(double width) {
    _row =
        _form == GlassAlertForm.alert &&
        _actions.length == 2 &&
        _fitsInRow(width);
    _shown = _ordered(_actions, row: _row, form: _form);
  }

  // Whether each label fits half the block, measured as it draws: a Text,
  // plain or rich, at the alert's text scale. Any other label has no width
  // to measure, nor has a span that holds a widget. At the accessibility text
  // sizes a button has the whole width: measured on the iOS 27.2 simulator at
  // the third with OK and Cancel, NEAR at the others.
  bool _fitsInRow(double width) {
    if (_text.isAccessibilitySize) return false;
    final metrics = _metrics;
    final each = (width - metrics.buttonGap) / 2;
    for (final action in _actions) {
      final label = action.child;
      if (label is! Text) return false;
      final span = label.textSpan ?? TextSpan(text: label.data);
      if (!span.visitChildren((child) => child is! PlaceholderSpan)) {
        return false;
      }
      final measured = _text.measureSpan(
        span,
        _AlertLook.labelStyle(
          action,
          look: _look,
          scale: _text,
          base: _labelBase,
        ),
        textDirection: _direction,
        maxLines: 1,
      );
      if (measured.size.width + 2 * metrics.buttonTextInset > each) {
        return false;
      }
    }
    return true;
  }

  Widget _buttons(BuildContext context, RawGlassAlertActionsDetails details) {
    final gap = _metrics.buttonGap;
    final buttons = [
      for (final (i, action) in _shown.indexed)
        details.button(
          i,
          child: _button(
            context,
            GlassAlertActionDetails(
              action: action,
              statesListenable: details.states(i),
              style: _look,
            ),
          ),
        ),
    ];
    if (_row) {
      return Row(
        spacing: gap,
        children: [for (final button in buttons) Expanded(child: button)],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: buttons,
    );
  }

  Widget _button(BuildContext context, GlassAlertActionDetails details) =>
      details.style.actionBuilder?.call(context, details) ??
      GlassAlertActionButton(details: details);

  Widget _withActions(
    RawGlassAlertActionsBuilder builder, {
    EdgeInsets scrollPadding = EdgeInsets.zero,
  }) => _text.apply(
    RawGlassAlertActions<T>(
      actions: _shown,
      onChosen: _onChosen,
      arrows: _row ? InputZoneArrows.horizontal : InputZoneArrows.vertical,
      autofocus: _autofocus,
      scrollPadding: scrollPadding,
      builder: builder,
    ),
  );
}

class _GlassAlertState<T extends Object>()
    extends State<GlassAlert<T>>
    with _AlertActionsHost<T, GlassAlert<T>> {
  late final _clock = MotionClockScope.of(context);
  late final _press = GlassPressMotion(clock: _clock);
  late final _lifted = _press.selectContent();
  // A scroll of the content takes the touch from the platter and from the
  // actions, which cancels the lift and the press.
  late final List<Interaction> _platter = [
    FollowInteraction(_press, role: InteractionRole.content),
  ];
  final _scroll = ScrollController();
  late final _opaque = MotionSelection(() => 1.0, clock: _clock);
  ValueListenable<bool>? _dismissing;

  @override
  List<GlassAlertAction<T>> get _actions => widget.actions;

  @override
  GlassAlertForm get _form => widget.form;

  @override
  GlassAlertStyle? get _style => widget.style;

  @override
  ValueChanged<GlassAlertAction<T>> get _onChosen => widget.onChosen;

  // A text field takes the focus first, as UIKit raises the keyboard.
  @override
  bool get _autofocus => widget.textFields.isEmpty;

  bool get _inPopover => widget.form == GlassAlertForm.popover;

  @override
  void dispose() {
    _dismissing?.removeListener(_dismissingChanged);
    _scroll.dispose();
    super.dispose();
  }

  // A presentation is inert from its dismissal on; a finger already down
  // stops lifting the platter.
  void _dismissingChanged() {
    if (_dismissing!.value && _press.isPressed) {
      _press.pointerCancel(_clock.now);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final dismissing = PresentationHandle.maybeOf(context)?.dismissing;
    if (!identical(dismissing, _dismissing)) {
      _dismissing?.removeListener(_dismissingChanged);
      _dismissing = dismissing?..addListener(_dismissingChanged);
    }
  }

  @override
  Widget build(BuildContext context) {
    // As in UIKit, a touch anywhere on the alert leaves its text field
    // focused, where Flutter on a desktop drops the focus of a touch
    // outside the field.
    final card = TextFieldTapRegion(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(_platterWidth, constraints.maxWidth);
          _layOutActions(width - 2 * _metrics.buttonInset);
          return _withActions(
            (context, details) => _buildCard(width, context, details),
            scrollPadding: EdgeInsets.all(_metrics.buttonInset),
          );
        },
      ),
    );
    return MotionScope(
      motion: _press,
      child: _inPopover
          ? card
          : MotionTransition(
              offset: _lifted.offset,
              scaleX: _lifted.scaleX,
              scaleY: _lifted.scaleY,
              child: card,
            ),
    );
  }

  Widget _buildCard(
    double width,
    BuildContext context,
    RawGlassAlertActionsDetails details,
  ) {
    final metrics = _metrics;
    final colors = GlassTheme.colorsOf(context);
    final label = colors.label;
    final title = widget.title;
    final message = widget.message;
    final both = title != null && message != null;
    Widget text(
      GlassTextRole role,
      TextStyle own,
      TextStyle? look,
      Widget child, {
      Key? key,
    }) => GlassDefaultTextStyle(
      key: key,
      role: role,
      style: own.merge(look),
      child: child,
    );

    final header = <Widget>[
      if (title != null)
        text(
          GlassTextRole.headline,
          TextStyle(
            height: GlassTextRole.headline.height,
            fontWeight: both ? FontWeight.w600 : _AlertLook.singleHeaderWeight,
            color: label,
          ),
          _look.titleTextStyle,
          title,
        ),
      if (both) SizedBox(height: metrics.titleGap),
      if (message != null)
        text(
          both ? GlassTextRole.subheadline : GlassTextRole.body,
          both
              ? TextStyle(
                  height: _AlertLook.messageHeight,
                  // NEAR, ours: iOS keeps its secondary label, too faint over
                  // what the card lets through for who asked for contrast.
                  color: GlassTraitsInternal.appearanceAt(context).highContrast
                      ? label
                      : colors.secondaryLabel,
                )
              : TextStyle(height: GlassTextRole.body.height, color: label),
          _look.messageTextStyle,
          message,
          key: const ValueKey('message'),
        ),
    ];
    final headerBottom = both
        ? metrics.headerBottom
        : metrics.singleHeaderBottom;
    final content = Padding(
      padding: EdgeInsets.only(
        top: header.isNotEmpty ? metrics.headerTop : 0,
        bottom: metrics.buttonInset,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(
                left: metrics.textInset,
                right: metrics.textInset,
                bottom: headerBottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: header,
              ),
            ),
          if (widget.textFields.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(
                top: header.isEmpty ? 0 : metrics.fieldsTop - headerBottom,
                left: metrics.fieldInset,
                right: metrics.fieldInset,
              ),
              child: GlassAlertFields(fields: widget.textFields),
            ),
          if (_shown.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(
                top: widget.textFields.isEmpty
                    ? metrics.buttonInset
                    : metrics.buttonsBelowFields,
                left: metrics.buttonInset,
                right: metrics.buttonInset,
              ),
              child: _buttons(context, details),
            ),
        ],
      ),
    );
    // The actions' input spans the card, outside its scroll view, where a press
    // is not held back for the scroll; the platter's lift sits below it, as a
    // region above it would answer its Space and Enter.
    final card = _card(width, context, content);
    return _inPopover ? card : InputRegion(interactions: _platter, child: card);
  }

  Widget _faded(Widget child) =>
      MotionTransition(opacity: widget.opacity, child: child);

  Widget _card(double width, BuildContext context, Widget content) {
    final scrolled = Stack(
      children: [
        ListView(
          controller: _scroll,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const ClampingScrollPhysics(),
          scrollCacheExtent: const ScrollCacheExtent.pixels(
            _AlertLook.readExtent,
          ),
          children: [content],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: _AlertLook.scrollEdgeHeight,
          child: IgnorePointer(
            child: CustomPaint(painter: _ScrollEdge(_scroll)),
          ),
        ),
      ],
    );
    return SizedBox(
      width: width,
      // A popover clips its content to its body.
      child: _inPopover
          ? _faded(scrolled)
          : Stack(
              children: [
                Positioned.fill(
                  child: _background(
                    context,
                    GlassAlertBackgroundDetails(
                      opacity: widget.opacity ?? _opaque,
                      style: _look,
                    ),
                  ),
                ),
                _faded(
                  ClipRSuperellipse(
                    borderRadius: BorderRadius.circular(_metrics.cornerRadius),
                    child: scrolled,
                  ),
                ),
              ],
            ),
    );
  }
}

class _GlassAlertActionsState<T extends Object>()
    extends State<GlassAlertActions<T>>
    with _AlertActionsHost<T, GlassAlertActions<T>> {
  @override
  List<GlassAlertAction<T>> get _actions => widget.actions;

  @override
  GlassAlertForm get _form => widget.form;

  @override
  GlassAlertStyle? get _style => widget.style;

  @override
  ValueChanged<GlassAlertAction<T>> get _onChosen => widget.onChosen;

  // Whether the alert it stands in has text fields, the first of which
  // takes the focus, as in GlassAlert.
  bool _fieldsFirst = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _fieldsFirst = _AlertFieldsScope.of(context);
  }

  @override
  bool get _autofocus => !_fieldsFirst;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.hasBoundedWidth
          ? constraints.maxWidth
          : _platterWidth - 2 * _metrics.buttonInset;
      _layOutActions(width);
      return _withActions(
        (context, details) =>
            SizedBox(width: width, child: _buttons(context, details)),
      );
    },
  );
}

class const _AlertFieldLook({
  required final GlassTextFieldDetails details,
  required final String? placeholder,
  required final bool first,
  required final bool last,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const role = GlassTextRole.body;
    final scale = GlassTextScale.of(context, role: role);
    final text = scale.resolve(
      GlassTheme.textStyleOf(
        context,
        role,
      ).merge(TextStyle(color: GlassTheme.colorsOf(context).label)),
    );
    const radius = Radius.circular(GlassTextFieldBorderStyle.filledRadius);
    final placeholder = this.placeholder;
    final field = DecoratedBox(
      decoration: BoxDecoration(
        color: GlassDynamicColor.resolve(
          GlassColors.tertiarySystemFill,
          context,
        ),
        borderRadius: BorderRadius.vertical(
          top: first ? radius : Radius.zero,
          bottom: last ? radius : Radius.zero,
        ),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: math.max(
            GlassTextFieldBorderStyle.filled.height,
            (scale.readerLineHeight(text) ?? role.lineHeightFor(scale.scaler)) +
                GlassTextFieldBorderStyle.filled.lineRoom,
          ),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: GlassTextFieldBorderStyle.filled.textInset,
          ),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Stack(
              children: [
                if (placeholder != null)
                  Positioned.fill(
                    child: ExcludeSemantics(
                      child: TextEmptyBuilder(
                        controller: details.controller,
                        builder: (context, {required empty}) => Visibility(
                          visible: empty,
                          child: Text(
                            placeholder,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            // The line the typed text stands on, whatever the
                            // script.
                            strutStyle: StrutStyle.fromTextStyle(
                              text,
                              forceStrutHeight: true,
                            ),
                            textScaler: scale.scaler,
                            style: text
                                .copyWith(
                                  color: GlassTheme.colorsOf(
                                    context,
                                  ).tertiaryLabel,
                                )
                                .alone,
                          ),
                        ),
                      ),
                    ),
                  ),
                details.text(
                  style: text,
                  cursorColor: GlassTheme.caretColorOf(context),
                  scale: scale,
                  loupeBuilder: GlassTextLoupe.builder,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (last) return field;
    return CustomPaint(
      foregroundPainter: _FieldSeparator(
        color: GlassDynamicColor.resolve(_AlertLook.fieldSeparator, context),
        direction: Directionality.of(context),
      ),
      child: field,
    );
  }
}

class const _FieldSeparator({
  required final Color color,
  required final TextDirection direction,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final inset = GlassTextFieldBorderStyle.filled.textInset;
    canvas.drawRect(
      Rect.fromLTRB(inset, size.height - 1, size.width - inset, size.height),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_FieldSeparator oldDelegate) =>
      color != oldDelegate.color || direction != oldDelegate.direction;
}

/// The shade at the bottom of an alert whose content scrolls: black from 0 to
/// 0.045 over its last 2 points, faded in over the last 6 points of scroll
/// left, gone with none left (iOS 27.2 simulator).
class _ScrollEdge(final ScrollController scroll) extends CustomPainter {
  this : super(repaint: scroll.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    if (!scroll.hasClients) return;
    final position = scroll.position;
    if (!position.hasContentDimensions) return;
    final left = position.maxScrollExtent - position.pixels;
    final shown = (left / _AlertLook.scrollEdgeFade).clamp(0.0, 1.0);
    if (shown <= 0) return;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0x00000000),
            Color.fromRGBO(0, 0, 0, _AlertLook.scrollEdgeOpacity * shown),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_ScrollEdge oldDelegate) => oldDelegate.scroll != scroll;
}
