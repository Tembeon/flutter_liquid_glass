part of 'date_picker.dart';

class _CompactLabel extends StatefulWidget {
  const _CompactLabel({
    required this.text,
    required this.minHeight,
    required this.open,
    required this.enabled,
    required this.look,
    required this.semanticLabel,
    required this.onOpen,
    this.fallback,
    super.key,
  });

  final String text;

  // What the label shows where [text] does not fit on its line, cut short
  // in turn where it does not fit either: a date's numeric form.
  final String? fallback;
  final double minHeight;
  final bool open;
  final bool enabled;
  final GlassDatePickerStyle look;
  final String? semanticLabel;
  final void Function(BuildContext anchor) onOpen;

  @override
  State<_CompactLabel> createState() => _CompactLabelState();
}

class _CompactLabelState extends State<_CompactLabel> {
  late final _motion = DatePickerLabelMotion(
    clock: MotionClockScope.of(context),
  );
  late final _dim = _motion.select((m) => m.highlight.clamp(0.0, 1.0));
  final _states = WidgetStatesController();
  late final List<Interaction> _press = [
    PressInteraction(
      onHighlightChanged: (double t, {required bool highlighted}) =>
          highlighted ? _motion.press(t) : _motion.release(t),
      onTap: (_) => widget.onOpen(context),
    ),
  ];

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    final loc = GlassLocalizations.of(context);
    final scale = GlassTextScale.of(
      context,
      max: _DatePickerLook.maxTextScale,
    );
    final label = widget.semanticLabel;
    final color = widget.open ? look.accentColor! : look.labelColor!;
    final dim = widget.enabled ? _motion.highlight.clamp(0.0, 1.0) : 1.0;
    final style = scale
        .resolve(look.labelTextStyle!)
        .copyWith(
          color: dim >= 1 ? color : color.withValues(alpha: color.a * dim),
        );
    Widget text(String text) => _Dimmed(
      opacity: widget.enabled ? _dim : null,
      color: color,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textScaler: scale.scaler,
        style: style,
      ),
    );
    return MotionScope(
      motion: _motion,
      child: InputRegion(
        interactions: _press,
        enabled: widget.enabled,
        statesController: _states,
        semantics: SemanticsProperties(
          label: label == null
              ? widget.text
              : loc.compactDatePickerLabel(label, widget.text),
          button: true,
          expanded: widget.open,
          hint: loc.compactDatePickerHint,
        ),
        child: ExcludeSemantics(
          child: glassPickerHighlight(
            look.highlightsAt(context),
            states: _states,
            child: Container(
              constraints: BoxConstraints(minHeight: widget.minHeight),
              padding: const EdgeInsets.symmetric(
                horizontal: _DatePickerLook.labelPadding,
                vertical: _DatePickerLook.labelVerticalPadding,
              ),
              decoration: widget.enabled
                  ? ShapeDecoration(
                      color: look.labelFillColor,
                      shape: const StadiumBorder(),
                    )
                  : null,
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: switch (widget.fallback) {
                  final fallback? => _FirstThatFits(
                    children: [text(widget.text), text(fallback)],
                  ),
                  null => text(widget.text),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows its first child where it fits on its line in the width it is
/// given, else its second, cut short at its end where that does not fit
/// either: a compact date picker's date falls back to its numeric form
/// before it is cut (iOS 27.2 simulator: "Nov 14, 2026" turns "14/11/2026"
/// in a dateAndTime picker 160 wide at XS, and is cut at 160 at L). Both
/// lay out; only the one shown paints and takes touches.
class _FirstThatFits extends MultiChildRenderObjectWidget {
  const _FirstThatFits({required super.children})
    : assert(children.length == 2, 'A text and its fallback.');

  @override
  _RenderFirstThatFits createRenderObject(BuildContext context) =>
      _RenderFirstThatFits();
}

class _FitsParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderFirstThatFits extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FitsParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FitsParentData> {
  bool _fallsBack = false;

  RenderBox get _preferred => firstChild!;
  RenderBox get _fallback => lastChild!;
  RenderBox get _shown => _fallsBack ? _fallback : _preferred;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FitsParentData) {
      child.parentData = _FitsParentData();
    }
  }

  bool _fits(double maxWidth) =>
      _preferred.getMaxIntrinsicWidth(double.infinity) <= maxWidth;

  @override
  double computeMinIntrinsicWidth(double height) => math.min(
    _preferred.getMinIntrinsicWidth(height),
    _fallback.getMinIntrinsicWidth(height),
  );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _preferred.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      (_fits(width) ? _preferred : _fallback).getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      (_fits(width) ? _preferred : _fallback).getMaxIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      (_fits(constraints.maxWidth) ? _preferred : _fallback).getDryLayout(
        constraints,
      );

  @override
  void performLayout() {
    _fallsBack = !_fits(constraints.maxWidth);
    _preferred.layout(constraints, parentUsesSize: true);
    _fallback.layout(constraints, parentUsesSize: true);
    size = _shown.size;
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _shown.getDistanceToActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _shown.hitTest(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      context.paintChild(_shown, offset);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) =>
      visitor(_shown);
}

/// A date label and a time label in one row, the time at its own width
/// and the date in the width left beside it, 4 points apart at the
/// trailing side: the date falls back and is cut, never wrapped below the
/// time, below the accessibility sizes (iOS 27.2 simulator).
class _LabelRow extends MultiChildRenderObjectWidget {
  const _LabelRow({required super.children})
    : assert(children.length == 2, 'A date and a time.');

  @override
  _RenderLabelRow createRenderObject(BuildContext context) =>
      _RenderLabelRow(Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, _RenderLabelRow renderObject) {
    renderObject.textDirection = Directionality.of(context);
  }
}

class _RenderLabelRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FitsParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FitsParentData> {
  _RenderLabelRow(this._textDirection);

  static const double _gap = _DatePickerLook.labelGap;

  TextDirection _textDirection;
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  RenderBox get _date => firstChild!;
  RenderBox get _time => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FitsParentData) {
      child.parentData = _FitsParentData();
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _date.getMinIntrinsicWidth(height) +
      _gap +
      _time.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _date.getMaxIntrinsicWidth(height) +
      _gap +
      _time.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => math.max(
    _date.getMinIntrinsicHeight(double.infinity),
    _time.getMinIntrinsicHeight(double.infinity),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => math.max(
    _date.getMaxIntrinsicHeight(double.infinity),
    _time.getMaxIntrinsicHeight(double.infinity),
  );

  // The date takes the width the time leaves.
  static BoxConstraints _dateConstraints(
    BoxConstraints constraints,
    double timeWidth,
  ) => constraints.loosen().copyWith(
    maxWidth: math.max(0, constraints.maxWidth - timeWidth - _gap),
  );

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final time = _time.getDryLayout(constraints.loosen());
    final date = _date.getDryLayout(_dateConstraints(constraints, time.width));
    return constraints.constrain(
      Size(
        date.width + _gap + time.width,
        math.max(date.height, time.height),
      ),
    );
  }

  @override
  void performLayout() {
    final date = _date;
    final time = _time;
    time.layout(constraints.loosen(), parentUsesSize: true);
    date.layout(
      _dateConstraints(constraints, time.size.width),
      parentUsesSize: true,
    );
    size = constraints.constrain(
      Size(
        date.size.width + _gap + time.size.width,
        math.max(date.size.height, time.size.height),
      ),
    );
    final timeLeft = _textDirection == TextDirection.ltr
        ? size.width - time.size.width
        : 0.0;
    final dateLeft = _textDirection == TextDirection.ltr
        ? timeLeft - _gap - date.size.width
        : time.size.width + _gap;
    (date.parentData! as _FitsParentData).offset = Offset(
      dateLeft,
      (size.height - date.size.height) / 2,
    );
    (time.parentData! as _FitsParentData).offset = Offset(
      timeLeft,
      (size.height - time.size.height) / 2,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

/// Sets the alpha of its paragraph's text color to [color]'s times
/// [opacity] as the opacity changes, without a rebuild or a layer.
class _Dimmed extends SingleChildRenderObjectWidget {
  const _Dimmed({
    required this.opacity,
    required this.color,
    required super.child,
  });

  final MotionSelection<double>? opacity;
  final Color color;

  @override
  _RenderDimmed createRenderObject(BuildContext context) => _RenderDimmed(
    opacity: opacity,
    color: color,
    following: followsMotion(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderDimmed renderObject) {
    renderObject.opacity = opacity;
    renderObject.color = color;
    renderObject.following = followsMotion(context);
  }
}

class _RenderDimmed extends RenderProxyBox with RenderMotionFollowMixin {
  _RenderDimmed({
    required this._opacity,
    required this.color,
    required bool following,
  }) {
    this.following = following;
    _hear();
  }

  Color color;

  MotionSelection<double>? _opacity;
  MotionSelection<double>? get opacity => _opacity;
  set opacity(MotionSelection<double>? value) {
    if (identical(value, _opacity)) return;
    _opacity = value;
    _hear();
    if (attached) _changed();
  }

  void _hear() => motionFollow.hear([
    if (_opacity case final opacity?) (opacity, _changed),
  ]);

  void _changed() {
    final paragraph = child;
    if (paragraph is! RenderParagraph) return;
    final text = paragraph.text;
    if (text is! TextSpan) return;
    final opacity = _opacity?.value ?? 1;
    final next = opacity >= 1
        ? color
        : color.withValues(alpha: color.a * opacity);
    if (text.style?.color == next) return;
    paragraph.text = TextSpan(
      text: text.text,
      children: text.children,
      style: (text.style ?? const TextStyle()).copyWith(color: next),
      recognizer: text.recognizer,
      semanticsLabel: text.semanticsLabel,
      locale: text.locale,
      spellOut: text.spellOut,
    );
  }
}
