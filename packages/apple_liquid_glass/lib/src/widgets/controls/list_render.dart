part of 'list.dart';

/// Paints a row's separator over it, or nothing without a [color] or while its
/// [line] hides.
class const _RowSeparator({
  required final Color? color,
  required final double textStart,
  required final double editTextStart,
  required final ValueListenable<double>? edit,
  required final double? indent,
  required final double endIndent,

  // How far in from the row's edges its insets begin.
  required final EdgeInsets sides,
  required final ValueListenable<double>? leadingWidth,
  required final SwipeLine? line,

  // How lifted the row is: one in the hand stands beside no other.
  required final ValueListenable<double>? lift,
  required final TextDirection direction,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderRowSeparator createRenderObject(BuildContext context) =>
      _RenderRowSeparator(
        color: color,
        textStart: textStart,
        editTextStart: editTextStart,
        edit: edit,
        indent: indent,
        endIndent: endIndent,
        sides: sides,
        leadingWidth: leadingWidth,
        line: line,
        lift: lift,
        direction: direction,
      )..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderRowSeparator renderObject,
  ) {
    renderObject.color = color;
    renderObject
      ..textStart = textStart
      ..editTextStart = editTextStart
      ..edit = edit
      ..indent = indent
      ..endIndent = endIndent
      ..sides = sides;
    renderObject.leadingWidth = leadingWidth;
    renderObject.line = line;
    renderObject.lift = lift;
    renderObject.direction = direction;
    renderObject.following = followsMotion(context);
  }
}

class _RenderRowSeparator({
  required var Color? _color,
  required var double _textStart,
  required var double _editTextStart,
  required var ValueListenable<double>? _edit,
  required var double? _indent,
  required var double _endIndent,
  required var EdgeInsets _sides,
  required var ValueListenable<double>? _leadingWidth,
  required var SwipeLine? _line,
  required var ValueListenable<double>? _lift,
  required var TextDirection _direction,
}) extends RenderProxyBox with RenderMotionFollowMixin {
  this {
    _hear();
  }

  Color? get color => _color;
  set color(Color? value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  // Where the row's content starts, which the text starts at past a
  // leading slot.
  double get textStart => _textStart;
  set textStart(double value) {
    if (value == _textStart) return;
    _textStart = value;
    markNeedsPaint();
  }

  // Where the content starts in editing, and how far into editing the row
  // is: the text's start moves between the two.
  double get editTextStart => _editTextStart;
  set editTextStart(double value) {
    if (value == _editTextStart) return;
    _editTextStart = value;
    markNeedsPaint();
  }

  ValueListenable<double>? get edit => _edit;
  set edit(ValueListenable<double>? value) {
    if (identical(value, _edit)) return;
    _edit = value;
    _hear();
    markNeedsPaint();
  }

  // The style's start of the separator, or null to follow the text.
  double? get indent => _indent;
  set indent(double? value) {
    if (value == _indent) return;
    _indent = value;
    markNeedsPaint();
  }

  double get endIndent => _endIndent;
  set endIndent(double value) {
    if (value == _endIndent) return;
    _endIndent = value;
    markNeedsPaint();
  }

  EdgeInsets get sides => _sides;
  set sides(EdgeInsets value) {
    if (value == _sides) return;
    _sides = value;
    markNeedsPaint();
  }

  // The width of the row's leading slot, which moves the text and the
  // separator in.
  ValueListenable<double>? get leadingWidth => _leadingWidth;
  set leadingWidth(ValueListenable<double>? value) {
    if (identical(value, _leadingWidth)) return;
    _leadingWidth = value;
    _hear();
    markNeedsPaint();
  }

  SwipeLine? get line => _line;
  set line(SwipeLine? value) {
    if (value == _line) return;
    _line = value;
    _hear();
    _lineChanged();
  }

  ValueListenable<double>? get lift => _lift;
  set lift(ValueListenable<double>? value) {
    if (identical(value, _lift)) return;
    _lift = value;
    _hear();
    markNeedsPaint();
  }

  // Whether the separator hid as it was last painted.
  bool _hidden = false;

  void _lineChanged() {
    if ((_line?.hides ?? false) != _hidden) markNeedsPaint();
  }

  TextDirection get direction => _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsPaint();
  }

  void _hear() => motionFollow.hear([
    if (_line case final line?) (line.swiped, _lineChanged),
    if (_lift case final lift?) (lift, markNeedsPaint),
    if (_leadingWidth case final width?) (width, markNeedsPaint),
    if (_edit case final edit?) (edit, markNeedsPaint),
  ]);

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    _hidden = _line?.hides ?? false;
    final color = _color;
    if (_hidden || color == null) return;
    final end = _endIndent;
    final ltr = _direction == TextDirection.ltr;
    final content = switch (_edit) {
      null => _textStart,
      final edit => lerpDouble(_textStart, _editTextStart, edit.value)!,
    };
    final text = switch (_leadingWidth) {
      null => content,
      final width => content + width.value,
    };
    final start = _indent ?? math.max(text, _Metrics.separatorStart);
    final left = _sides.left + (ltr ? start : end);
    final right = size.width - _sides.right - (ltr ? end : start);
    final line = Paint();
    final lies = 1 - (_lift?.value ?? 0).clamp(0.0, 1.0);
    line.color = color.withValues(alpha: color.a * lies);
    context.canvas.drawRect(
      Rect.fromLTRB(
        left,
        size.height - _Metrics.separatorThickness,
        right,
        size.height,
      ).shift(offset),
      line,
    );
  }
}

/// The insets of a row's content, in the reading direction, out of editing
/// and in it, and how far between the two the row stands.
@immutable
class const _EditInsets({
  // How far into editing the row is, and whether it goes there or back.
  required final ValueListenable<double> progress,
  required final bool editing,
  required final double start,
  required final double end,
  required final double editStart,
  required final double editEnd,
}) {
  // The progress the row comes to rest at.
  double get rest => editing ? 1 : 0;

  double startAt(double t) => lerpDouble(start, editStart, t)!;
  double endAt(double t) => lerpDouble(end, editEnd, t)!;

  // How much less room than at rest the content has on the way.
  double get narrows {
    final more = editStart + editEnd - start - end;
    return editing ? -more : more;
  }

  @override
  bool operator ==(Object other) =>
      other is _EditInsets &&
      identical(other.progress, progress) &&
      other.editing == editing &&
      other.start == start &&
      other.end == end &&
      other.editStart == editStart &&
      other.editEnd == editEnd;

  @override
  int get hashCode =>
      Object.hash(progress, editing, start, end, editStart, editEnd);
}

/// The text of a row, laid out.
abstract interface class const _RowText() {
  // How much of its width the text and the detail left free, or null where
  // an app's own widget has all of it.
  double? get free;
}

/// The title of a row over its subtitle.
class const _Titles({required super.children, super.spacing}) extends Column {
  this
    : super(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
      );

  @override
  _RenderTitles createRenderObject(BuildContext context) => _RenderTitles(
    textDirection: getEffectiveTextDirection(context),
    spacing: spacing,
  );
}

class _RenderTitles({required super.textDirection, super.spacing})
    extends RenderFlex
    implements _RowText {
  this
    : super(
        direction: Axis.vertical,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
      );

  @override
  double free = 0;

  @override
  void performLayout() {
    super.performLayout();
    free = size.width;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      free = math.min(free, size.width - child.size.width);
    }
  }
}

/// A row's text and its detail: side by side when the title, the subtitle and
/// the detail each fit there on one line, the detail at the trailing edge, and
/// the detail under the text otherwise, or always while [stacked].
///
/// Measured on the iOS 27.3 simulator with a title, a subtitle and a value in a
/// row of 330 points: a subtitle never wraps beside the value, which goes under
/// it instead. 10 points between the two are enough to stand side by side and
/// 6 are not, so the least gap is taken for the accessories' 8.
class const _ValueRow._({
  required final bool stacked,
  required super.children,
}) extends MultiChildRenderObjectWidget {
  factory _ValueRow({
    required bool stacked,
    required Widget text,
    required Widget detail,
  }) => _ValueRow._(stacked: stacked, children: [text, detail]);

  @override
  _RenderValueRow createRenderObject(BuildContext context) => _RenderValueRow(
    stacked: stacked,
    direction: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderValueRow renderObject) {
    renderObject.stacked = stacked;
    renderObject.direction = Directionality.of(context);
  }
}

class _ValueRowParentData() extends ContainerBoxParentData<RenderBox> {}

class _RenderValueRow({
  required var bool _stacked,
  required var TextDirection _direction,
}) extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ValueRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ValueRowParentData>
    implements _RowText {
  // What floating point leaves of two widths that fit exactly.
  static const double _fitTolerance = 1e-3;

  bool get stacked => _stacked;
  set stacked(bool value) {
    if (value == _stacked) return;
    _stacked = value;
    markNeedsLayout();
  }

  TextDirection get direction => _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  RenderBox get _text => firstChild!;
  RenderBox get _detail => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ValueRowParentData) {
      child.parentData = _ValueRowParentData();
    }
  }

  bool _stacks(double width) {
    if (_stacked) return true;
    final room =
        width -
        _Metrics.gap -
        _detail.getMaxIntrinsicWidth(double.infinity) +
        _fitTolerance;
    return _text.getMaxIntrinsicWidth(double.infinity) > room;
  }

  double _widthOf(BoxConstraints constraints) => constraints.hasBoundedWidth
      ? constraints.maxWidth
      : getMaxIntrinsicWidth(double.infinity);

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _text.getMinIntrinsicWidth(double.infinity),
    _detail.getMinIntrinsicWidth(double.infinity),
  );

  @override
  double computeMaxIntrinsicWidth(double height) {
    final text = _text.getMaxIntrinsicWidth(double.infinity);
    final detail = _detail.getMaxIntrinsicWidth(double.infinity);
    return _stacked ? math.max(text, detail) : text + _Metrics.gap + detail;
  }

  double _height(double width, double Function(RenderBox, double) of) {
    if (_stacks(width)) {
      return of(_text, width) + _Metrics.stackedDetailGap + of(_detail, width);
    }
    final detail = _detail.getMaxIntrinsicWidth(double.infinity);
    return math.max(
      of(_text, math.max(0, width - _Metrics.gap - detail)),
      of(_detail, detail),
    );
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height(width, (child, width) => child.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height(width, (child, width) => child.getMaxIntrinsicHeight(width));

  // Lays the children out with [layout] and gives this row's size and
  // where the text and the detail go in it.
  (Size, Offset, Offset) _place(
    BoxConstraints constraints,
    ChildLayouter layout,
  ) {
    final width = _widthOf(constraints);
    final ltr = _direction == TextDirection.ltr;
    final detail = layout(_detail, BoxConstraints(maxWidth: width));
    if (_stacks(width)) {
      final text = layout(_text, BoxConstraints.tightFor(width: width));
      final size = constraints.constrain(
        Size(
          width,
          text.height + _Metrics.stackedDetailGap + detail.height,
        ),
      );
      return (
        size,
        Offset.zero,
        Offset(
          ltr ? 0 : width - detail.width,
          text.height + _Metrics.stackedDetailGap,
        ),
      );
    }
    final double textWidth = math.max(0, width - _Metrics.gap - detail.width);
    final text = layout(_text, BoxConstraints.tightFor(width: textWidth));
    final size = constraints.constrain(
      Size(width, math.max(text.height, detail.height)),
    );
    return (
      size,
      Offset(ltr ? 0 : width - textWidth, (size.height - text.height) / 2),
      Offset(
        ltr ? width - detail.width : 0,
        (size.height - detail.height) / 2,
      ),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _place(constraints, ChildLayoutHelper.dryLayoutChild).$1;

  @override
  void performLayout() {
    final (size, text, detail) = _place(
      constraints,
      ChildLayoutHelper.layoutChild,
    );
    this.size = size;
    (_text.parentData! as _ValueRowParentData).offset = text;
    trails = !_stacks(_widthOf(constraints));
    _detailLaid = detail;
    detailRest = _direction == TextDirection.ltr
        ? detail
        : mirroredIn(detail & _detail.size, size.width).topLeft;
    _placeDetail();
    final apart = size.width - _detail.size.width;
    final room = switch (_text) {
      final _RowText words => words.free,
      _ => null,
    };
    free = room == null || trails ? room : math.min(room, apart);
    freeApart = room == null || !trails
        ? free
        : math.min(room + _Metrics.gap + _detail.size.width, apart);
  }

  // Whether the detail was laid out beside the text, at the trailing edge.
  bool trails = false;

  // Where the detail was laid out, and where that is from the leading edge.
  Offset _detailLaid = Offset.zero;
  Offset detailRest = Offset.zero;

  @override
  double? free;

  // How much of the width the text and the detail would leave free each on a
  // line of its own.
  double? freeApart;

  // How far the detail stands from where it was laid out, across in the reading
  // direction.
  Offset get detailTravel => _detailTravel;
  Offset _detailTravel = Offset.zero;
  set detailTravel(Offset value) {
    if (value == _detailTravel) return;
    _detailTravel = value;
    _placeDetail();
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  void _placeDetail() {
    (_detail.parentData! as _ValueRowParentData).offset = _detailLaid.translate(
      _direction == TextDirection.ltr ? _detailTravel.dx : -_detailTravel.dx,
      _detailTravel.dy,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// A row's text and its trailing accessories, [_Metrics.gap] before each,
/// centered across the row, which is [minHeight] tall at least.
///
/// The accessories take their room first, from the trailing end inwards,
/// each at most what is left of the row, and the text takes the rest, as
/// UIKit's content view ends where the first trailing slot begins. Where
/// that leaves the text less than half the row, the text keeps its longest
/// word, up to half the row, and the accessories narrow to what is left: an
/// accessory never runs past the row's end.
///
/// Into and out of editing the content lays out once, as it rests, and its
/// ends move to their places with the marks. Content that would not fit
/// between the insets of the way like that, and an app's own, whose width is
/// all there is, lays out between the insets of each frame.
class const _AccessoryRow({
  required final double minHeight,
  required final _EditInsets insets,

  // The width of the leading slot and the gap after it, or zero without one.
  required final double leading,

  // The size of the row's text.
  required final double textSize,
  required super.children,
}) extends MultiChildRenderObjectWidget {
  @override
  _RenderAccessoryRow createRenderObject(BuildContext context) =>
      _RenderAccessoryRow(
        Directionality.of(context),
        minHeight,
        insets,
        leading,
        textSize,
      )..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderAccessoryRow renderObject,
  ) => renderObject
    ..direction = Directionality.of(context)
    ..minHeight = minHeight
    ..insets = insets
    ..leading = leading
    ..textSize = textSize
    ..following = followsMotion(context);
}

// How tall a row is and where its content starts in it.
typedef _RowHeight = ({double height, double top});

class _AccessoryRowParentData() extends ContainerBoxParentData<RenderBox> {
  // Where the last layout put the child.
  Offset rest = Offset.zero;
}

class _RenderAccessoryRow(
  var TextDirection _direction,
  var double _minHeight,
  var _EditInsets _insets,
  var double _leading,
  var double _textSize,
) extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _AccessoryRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _AccessoryRowParentData>,
        RenderMotionFollowMixin {
  this {
    _hear();
  }

  double get minHeight => _minHeight;
  set minHeight(double value) {
    if (value == _minHeight) return;
    _minHeight = value;
    markNeedsLayout();
  }

  _EditInsets get insets => _insets;
  set insets(_EditInsets value) {
    if (value == _insets) return;
    _insets = value;
    _moves = true;
    _hear();
    markNeedsLayout();
  }

  void _hear() => motionFollow.hear([
    (
      _insets.progress,
      () => _moves && _off == _still ? _move() : markNeedsLayout(),
    ),
  ]);

  // Whether the content lies as it rests and moves, or lies where the
  // insets stand.
  bool _moves = true;

  double get _laidAt => _moves ? _insets.rest : _insets.progress.value;

  double get _inset => _insets.startAt(_laidAt) + _insets.endAt(_laidAt);

  RenderFlex get _beside => (_text as RenderPadding).child! as RenderFlex;

  // The content beside the row's leading symbol.
  RenderBox get _content => _beside.lastChild!;

  // The content, or null for an app's own.
  _RowText? get _words => switch (_content) {
    final _RowText words => words,
    _ => null,
  };

  _RenderLeadingSlot? get _slot => switch (_beside.firstChild) {
    RenderProxyBox(child: final _RenderLeadingSlot slot) => slot,
    _ => null,
  };

  // A detail that comes up beside its text is there only at the end of its way.
  double? get _free => switch (_words) {
    final _RenderValueRow row
        when _detailOff != Offset.zero ||
            _detailStood != null && _detailStood!.trails != row.trails =>
      row.freeApart,
    final words => words?.free,
  };

  bool get _fits =>
      _insets.progress.value == _insets.rest ||
      switch (_free) {
        null => _insets.narrows == 0,
        final free => free + _fitTolerance >= _insets.narrows,
      };

  void _move() {
    final sign = _direction == TextDirection.ltr ? 1 : -1;
    final now = _insets.progress.value;
    final start = _insets.startAt(now) - _insets.startAt(_laidAt);
    final end = _insets.endAt(_laidAt) - _insets.endAt(now);
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as _AccessoryRowParentData;
      data.offset = data.rest.translate(
        sign * (child == firstChild ? start : end),
        0,
      );
    }
    if (_words case final _RenderValueRow row) {
      _moveDetail(row, end - start);
    } else {
      _detailStood = null;
    }
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  // How the detail was last laid out and where it stood then, and how far off
  // its way it stands with the insets at [_detailOffAt].
  ({bool trails, Offset at})? _detailStood;
  Offset _detailOff = Offset.zero;
  double _detailOffAt = 0;

  // The detail goes with what it lies by: under the text with the text, and
  // beside it with the row's end, [across] from the text's way, in the middle
  // of the row. One that is laid out by the other from here on sets out from
  // where it stood and goes straight to its place with what is left of the way.
  //
  // Measured on the iOS 27.3 simulator: a detail that goes under its title as
  // its table goes into editing, and comes up again, goes both ways at once on
  // the spring the row goes on, and neither fades nor jumps.
  void _moveDetail(_RenderValueRow row, double across) {
    final (rest, now) = (_insets.rest, _insets.progress.value);
    final way = row.trails ? Offset(across, _besideText) : Offset.zero;
    final (stood, left) = (_detailStood, rest - _detailOffAt);
    if (now == rest) {
      _detailOff = Offset.zero;
    } else if (stood != null && stood.trails != row.trails) {
      _detailOff = stood.at - row.detailRest - way;
    } else if (left != 0) {
      _detailOff *= clampDouble((rest - now) / left, 0, 1);
    }
    _detailOffAt = now;
    row.detailTravel = way + _detailOff;
    _detailStood = (
      trails: row.trails,
      at: row.detailRest + row.detailTravel,
    );
  }

  // What floating point leaves of two widths that fit exactly.
  static const double _fitTolerance = 1e-3;

  TextDirection get direction => _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  double get leading => _leading;
  set leading(double value) {
    if (value == _leading) return;
    _leading = value;
    markNeedsLayout();
  }

  // Text of another size is as tall at once, also on the way into or out of
  // editing.
  double get textSize => _textSize;
  set textSize(double value) {
    if (value == _textSize) return;
    _textSize = value;
    _rests = null;
    _off = _still;
    _detailStood = null;
    _detailOff = Offset.zero;
    markNeedsLayout();
  }

  RenderBox get _text => firstChild!;

  List<RenderBox> get _accessories {
    final accessories = <RenderBox>[];
    var child = childAfter(_text);
    while (child != null) {
      accessories.add(child);
      child = childAfter(child);
    }
    return accessories;
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _AccessoryRowParentData) {
      child.parentData = _AccessoryRowParentData();
    }
  }

  double _sum(double Function(RenderBox) of) {
    var sum = 0.0;
    var child = firstChild;
    while (child != null) {
      sum += of(child);
      child = childAfter(child);
    }
    return sum + _Metrics.gap * (childCount - 1);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _sum((child) => child.getMinIntrinsicWidth(height)) + _inset;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _sum((child) => child.getMaxIntrinsicWidth(height)) + _inset;

  // The widths the accessories take in [width], last first, each at most
  // what is left once [floor] is kept for the text, from [widthOf].
  List<double> _accessoryWidths(
    double width,
    double floor,
    double Function(RenderBox, double) widthOf,
  ) {
    final accessories = _accessories;
    final widths = List<double>.filled(accessories.length, 0);
    var room = width - floor - _Metrics.gap * accessories.length;
    for (var i = accessories.length - 1; i >= 0; i--) {
      widths[i] = widthOf(accessories[i], math.max(0, room));
      room -= widths[i];
    }
    return widths;
  }

  double _textWidth(double width, List<double> accessories) => math.max(
    0,
    width - accessories.fold(0.0, (sum, w) => sum + w + _Metrics.gap),
  );

  // The width the text is laid out in where [room] is left for it. A row too
  // narrow for its leading slot lets the slot reach past that room, as nothing
  // squeezes it.
  double _laidWidth(double room) => math.max(room, _leading);

  // The leading slot as last laid out: an image wider than its least makes it
  // wider than [leading].
  double get _slotWidth => _slot?.laidWidth ?? 0;

  // The accessories' widths in [width], laid out again with the text's
  // floor where they leave the text less than half the row.
  List<double> _fit(
    double width,
    double Function(RenderBox, double) widthOf,
  ) {
    final widths = _accessoryWidths(width, 0, widthOf);
    final half = width / 2;
    final text = _textWidth(width, widths);
    if (text + _fitTolerance >= half) return widths;
    final floor = math.min(_text.getMinIntrinsicWidth(double.infinity), half);
    if (text + _fitTolerance >= floor) return widths;
    return _accessoryWidths(width, floor, widthOf);
  }

  double _widthOf(BoxConstraints constraints) => constraints.hasBoundedWidth
      ? constraints.maxWidth
      : getMaxIntrinsicWidth(double.infinity);

  double _height(double extent, double Function(RenderBox, double) of) {
    final width = math.max<double>(0, extent - _inset);
    final widths = _fit(
      width,
      (child, room) =>
          math.min(child.getMaxIntrinsicWidth(double.infinity), room),
    );
    final accessories = _accessories;
    var height = math.max(
      minHeight,
      of(_text, _laidWidth(_textWidth(width, widths))),
    );
    for (var i = 0; i < accessories.length; i++) {
      height = math.max(height, of(accessories[i], widths[i]));
    }
    return height;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height(width, (child, width) => child.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height(width, (child, width) => child.getMaxIntrinsicHeight(width));

  // Lays the children out with [layout] and gives the size of the content and
  // where each child goes across it, the text first.
  (Size, List<double>) _place(
    BoxConstraints constraints,
    ChildLayouter layout,
  ) {
    final extent = constraints.constrainWidth(_widthOf(constraints));
    final width = math.max<double>(0, extent - _inset);
    final maxHeight = _stretches ? double.infinity : constraints.maxHeight;
    final laid = <RenderBox, Size>{};
    final widths = _fit(
      width,
      (child, room) => (laid[child] = layout(
        child,
        BoxConstraints(maxWidth: room, maxHeight: maxHeight),
      )).width,
    );
    final sizes = [for (final child in _accessories) laid[child]!];
    final textWidth = _textWidth(width, widths);
    final laidWidth = _laidWidth(textWidth);
    Size layText(double width) => layout(
      _text,
      BoxConstraints.tightFor(width: width).copyWith(maxHeight: maxHeight),
    );
    var text = layText(laidWidth);
    if (_slotWidth > laidWidth) text = layText(_slotWidth);
    final height = [
      text,
      ...sizes,
    ].fold(minHeight, (height, size) => math.max(height, size.height));
    final ltr = _direction == TextDirection.ltr;
    double at(double start, Size child) =>
        ltr ? start : extent - start - child.width;
    var start = _insets.startAt(_laidAt);
    final lefts = [at(start, text)];
    start += textWidth;
    for (final child in sizes) {
      start += _Metrics.gap;
      lefts.add(at(start, child));
      start += child.width;
    }
    return (Size(extent, height), lefts);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    _place(constraints, ChildLayoutHelper.dryLayoutChild).$1,
  );

  @override
  void performLayout() {
    if (_insets.progress.value == _insets.rest) _moves = true;
    var placed = _place(constraints, ChildLayoutHelper.layoutChild);
    if (_moves && !_fits) {
      _moves = false;
      placed = _place(constraints, ChildLayoutHelper.layoutChild);
    }
    final (content, lefts) = placed;
    if (!_stretches) _standAt(constraints.constrainHeight(content.height));
    size = constraints.constrain(Size(content.width, _own.height));
    final top = _hangText();
    var child = firstChild;
    for (final left in lefts) {
      (child!.parentData! as _AccessoryRowParentData).rest = Offset(
        left,
        child == _text ? top : _centered(child),
      );
      child = childAfter(child);
    }
    _besideText = _centered(_text) - top;
    _slot?.drop = _besideText;
    _move();
  }

  double _centered(RenderBox child) => (size.height - child.size.height) / 2;

  // The row, whose card may be drawn at another height on the way than it asks
  // for.
  _RenderRowStack? _around;

  bool get _stretches => _around?.stretches ?? false;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var around = parent;
    while (around != null && around is! _RenderRowStack) {
      around = around.parent;
    }
    _around = around as _RenderRowStack?;
  }

  @override
  void detach() {
    _around = null;
    super.detach();
  }

  // Where the content lies in the row's text.
  double get _contentTop {
    double of(RenderBox box) => (box.parentData! as BoxParentData).offset.dy;
    return of(_content) + of(_beside);
  }

  static const _RowHeight _still = (height: 0, top: 0);

  // How the row asks to stand, how it stood as that last changed, and how it is
  // drawn.
  _RowHeight _own = _still;
  _RowHeight? _from;
  _RowHeight? _drawn;

  // Takes the height the row asks for once its content rests in one [height]
  // tall.
  void _standAt(double height) {
    final rests = (
      height: height,
      top: (height - _text.size.height) / 2 + _contentTop,
    );
    final off = _offFor(rests);
    final own = (
      height: constraints.constrainHeight(height + off.height),
      top: rests.top + off.top,
    );
    if (own == _own) return;
    _own = own;
    _from = _drawn;
  }

  // The top of the text's box in the row as tall as its card draws it. The
  // content goes from where it stood to its place with the height, and all else
  // in the row stays in its middle.
  //
  // Ours, and not what iOS 27.3 does, whose rows were measured in a table and
  // in a collection view list. There a growing row keeps the text as it was, in
  // the middle, for 0.25 s and then shows it laid out anew in one frame, the
  // title up to 19 points higher. In a shrinking one the title stands at its
  // new top at once, and the row cuts the rest off from below. The symbol and
  // the chevron stay in the middle there too.
  double _hangText() {
    final (height: to, top: own) = _own;
    final height = size.height;
    final top = switch (_from) {
      null => own + (height - to) / 2,
      final from when from.height == to => own,
      final from => lerpDouble(
        from.top,
        own,
        clampDouble((height - from.height) / (to - from.height), 0, 1),
      )!,
    };
    _drawn = (height: height, top: top);
    return top - _contentTop;
  }

  // How far down from the text's box what stands beside the content is centered
  // in the row.
  double _besideText = 0;

  // How the content was last laid out to rest, how far from that the row stood,
  // and where the insets were then.
  _RowHeight? _rests;
  _RowHeight _off = _still;
  double _offAt = 0;

  // How far the row stands from content that lays out as [rests] now. Content
  // that takes another height on the way into or out of editing, as its text
  // wraps anew or its detail goes under it, starts where it stood, and the row
  // goes to its new height with what is left of the way: neither the content
  // nor the rows below jump. What is centered across the row stays so.
  //
  // Ours: a row whose text wraps anew does on iOS 27.3 what one that takes
  // another height does ([_hangText]). NEAR: not measured on the way into or
  // out of editing.
  _RowHeight _offFor(_RowHeight rests) {
    final (rest, now) = (_insets.rest, _insets.progress.value);
    final (last, left) = (_rests ?? rests, rest - _offAt);
    _rests = rests;
    _offAt = now;
    if (now == rest) return _off = _still;
    final share = left == 0 ? 0.0 : clampDouble((rest - now) / left, 0, 1);
    return _off = (
      height: _off.height * share + last.height - rests.height,
      top: _off.top * share + last.top - rests.top,
    );
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToHighestActualBaseline(baseline);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  // On its way the detail shows past the end of the text's box and the leading
  // symbol above or below it, which hits nothing there.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (defaultHitTestChildren(result, position: position)) return true;
    bool hit(RenderBox child) => result.addWithPaintTransform(
      transform: transformBetween(child, this),
      position: position,
      hitTest: (result, local) => child.hitTest(result, position: local),
    );
    if (_words case final _RenderValueRow row
        when row.detailTravel != Offset.zero && hit(row._detail)) {
      return true;
    }
    return switch (_slot) {
      _RenderLeadingSlot(:final child?, :final drop) => drop != 0 && hit(child),
      _ => false,
    };
  }
}

/// A row on its piece of the card, over the fill, as tall as the row's place in
/// the list is drawn, which goes to the row's own height with the rows
/// around it.
///
/// The row is laid out once, at its own height, from the top of the piece, and
/// what the piece is short of does not show. A [_RowStack] that is all of the
/// row is drawn at the height of the piece.
class const _CardRow._({required super.children})
    extends MultiChildRenderObjectWidget {
  factory _CardRow({required Widget fill, required Widget row}) =>
      _CardRow._(children: [fill, row]);

  @override
  _RenderCardRow createRenderObject(BuildContext context) => _RenderCardRow();
}

class _CardRowParentData() extends ContainerBoxParentData<RenderBox> {}

class _RenderCardRow()
    extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _CardRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _CardRowParentData>,
        HeldCard {
  final List<_RenderRowStack> _stacks = [];

  RenderBox get _row => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _CardRowParentData) {
      child.parentData = _CardRowParentData();
    }
  }

  // The stack that has been all of the row since it last stood at its own
  // height. One that was a part of a row of an app's keeps its height as the
  // rest of the row goes.
  _RenderRowStack? _whole;

  // Whether the last layout gave the row its own height.
  bool _stood = false;

  bool _isWhole(_RenderRowStack stack) =>
      _row.hasSize && stack.own == _row.size;

  @override
  void performLayout() {
    final row = _row;
    final own = constraints.widthConstraints();
    final stands = !constraints.hasBoundedHeight;
    if (stands && _stood) _whole = _stacks.where(_isWhole).firstOrNull;
    _stood = stands;
    row.layout(own, parentUsesSize: true);
    size = constraints.constrain(row.size);
    firstChild!.layout(BoxConstraints.tight(size));
    if (!stands && _whole?.own != row.size) _whole = null;
    final height = size.height == row.size.height ? null : size.height;
    double? heightOf(_RenderRowStack stack) => stack == _whole ? height : null;
    if (_stacks.every((stack) => stack.height == heightOf(stack))) return;
    invokeLayoutCallback<BoxConstraints>((_) {
      for (final stack in _stacks) {
        stack.height = heightOf(stack);
      }
    });
    row.layout(own, parentUsesSize: true);
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.constrain(
        _row.getDryLayout(constraints.widthConstraints()),
      );

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  bool get _cuts => _row.size.height > size.height;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_cuts) {
      layer = null;
      return _paintPiece(context, offset);
    }
    layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      _paintPiece,
      oldLayer: layer as ClipRectLayer?,
    );
  }

  void _paintPiece(PaintingContext context, Offset offset) {
    if (holes.isEmpty) return defaultPaint(context, offset);
    context.paintChild(_row, offset);
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _cuts ? Offset.zero & size : null;
}

/// What a row draws, its marks over the rest: as large as the rest asks for,
/// and drawn as tall as the [_CardRow] around it.
class const _RowStack({required super.children}) extends Stack {
  this : super(fit: StackFit.passthrough);

  @override
  _RenderRowStack createRenderObject(BuildContext context) => _RenderRowStack(
    textDirection: Directionality.of(context),
  );
}

class _RenderRowStack({required super.textDirection}) extends RenderStack {
  this : super(fit: StackFit.passthrough);

  _RenderCardRow? _card;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var around = parent;
    while (around != null && around is! _RenderCardRow) {
      around = around.parent;
    }
    _card = around as _RenderCardRow?;
    _card?._stacks.add(this);
  }

  @override
  void detach() {
    if (_card case final card?) {
      card._stacks.remove(this);
      if (card._whole == this) card._whole = null;
    }
    _card = null;
    super.detach();
  }

  /// The size of the row.
  Size? own;

  /// The height the row is drawn at, or null where that is its own.
  double? get height => _height;
  double? _height;
  set height(double? value) {
    if (value == _height) return;
    _height = value;
    markNeedsLayout();
  }

  /// Whether the children are being laid out at the height of the card.
  bool stretches = false;

  // What the children's constraints leave them to be smaller or larger by,
  // which nobody sees: held to one size to the last digit, they would keep to
  // themselves that what is in them has changed.
  static const double _slack = 1e-10;

  @override
  void performLayout() {
    super.performLayout();
    own = size;
    final height = _height;
    if (height == null) return;
    stretches = true;
    final drawn = BoxConstraints(
      minWidth: size.width,
      maxWidth: size.width,
      minHeight: math.max(0, height - _slack),
      maxHeight: height + _slack,
    );
    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as StackParentData;
      if (data.isPositioned) {
        RenderStack.layoutPositionedChild(
          child,
          data,
          Size(size.width, height),
          alignment.resolve(textDirection),
        );
      } else {
        child.layout(drawn, parentUsesSize: true);
      }
      child = data.nextSibling;
    }
    stretches = false;
  }
}

/// A row's leading slot: [width] wide with the symbol centered, or as wide as a
/// wider image, which it never squeezes, and the [gap] before the text.
class const _LeadingSlot({
  // The slot's least width at the text size.
  required final double width,
  required final double gap,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderLeadingSlot createRenderObject(BuildContext context) =>
      _RenderLeadingSlot(width, gap, Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLeadingSlot renderObject,
  ) => renderObject
    ..width = width
    ..gap = gap
    ..direction = Directionality.of(context);
}

class _RenderLeadingSlot(
  var double _width,
  var double _gap,
  var TextDirection _direction,
) extends RenderShiftedBox {
  this : super(null);

  double get width => _width;
  set width(double value) {
    if (value == _width) return;
    _width = value;
    markNeedsLayout();
  }

  double get gap => _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  TextDirection get direction => _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(_width, child?.getMinIntrinsicWidth(height) ?? 0) + _gap;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      math.max(_width, child?.getMaxIntrinsicWidth(height) ?? 0) + _gap;

  /// The width of the last layout, for the row, which is no parent of it.
  double laidWidth = 0;

  /// How far under its place in the row's text the symbol stands, in the middle
  /// of a row on the way to another height.
  double get drop => _drop;
  double _drop = 0;
  set drop(double value) {
    if (value == _drop) return;
    _drop = value;
    _placeChild();
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  // Where the last layout put the symbol.
  Offset _rest = Offset.zero;

  void _placeChild() {
    if (child?.parentData case final BoxParentData data) {
      data.offset = _rest.translate(0, _drop);
    }
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.constrain(Size(_width + _gap, 0));
      laidWidth = size.width;
      return;
    }
    child.layout(constraints.loosen(), parentUsesSize: true);
    size = constraints.constrain(
      Size(
        math.max(_width, child.size.width) + _gap,
        child.size.height,
      ),
    );
    laidWidth = size.width;
    final room = size.width - _gap - child.size.width;
    _rest = Offset(
      room / 2 + (_direction == TextDirection.ltr ? 0 : _gap),
      (size.height - child.size.height) / 2,
    );
    _placeChild();
  }
}

/// Sizes a label as tall as a `UILabel` with its text: each line's height
/// rounded up to the device pixel, where the text engine rounds it to a
/// whole point (20.33 points for 17 point SF Pro at 3x).
class const _LabelHeight({required super.child})
    extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLabelHeight(GlassTraitsInternal.viewPixelRatioAt(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderLabelHeight).pixelRatio =
        GlassTraitsInternal.viewPixelRatioAt(context);
  }
}

class _RenderLabelHeight(var double _pixelRatio) extends RenderProxyBox {
  double get pixelRatio => _pixelRatio;
  set pixelRatio(double value) {
    if (value == _pixelRatio) return;
    _pixelRatio = value;
    markNeedsLayout();
  }

  double? _line;

  double _height(double height) {
    final line = _line;
    if (line == null) return height;
    final rounded = line.roundToDouble();
    if (rounded <= 0) return height;
    final lines = (height / rounded).round();
    if (lines < 1 || (lines * rounded - height).abs() > 0.01) return height;
    return upToDevicePixels(lines * line, _pixelRatio);
  }

  // The text [child] is as tall as, itself or under proxies; its own size is
  // its parent's alone to read.
  static RenderParagraph? _paragraph(RenderBox child) {
    RenderObject? box = child;
    while (box is RenderProxyBox) {
      box = box.child;
    }
    if (box is! RenderParagraph) return null;
    // A paragraph under other boxes is not this one's to read the size of.
    final size = box.constraints.constrain(box.textSize);
    return size == child.size ? box : null;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height(super.computeMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height(super.computeMaxIntrinsicHeight(width));

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    final size = child.getDryLayout(constraints);
    return constraints.constrain(Size(size.width, _height(size.height)));
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      _line = null;
      size = constraints.smallest;
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    _line = _paragraph(
      child,
    )?.getFullHeightForCaret(const TextPosition(offset: 0));
    size = constraints.constrain(
      Size(child.size.width, _height(child.size.height)),
    );
  }
}

/// A lifted row's shadow outside its card, black at 0.2 with a blur of 16,
/// 2 down, scaled by [lift] as it lands; inside the card nothing, as the
/// lifted fill shows what lies under it. Every row has one, so lifting a
/// row keeps its elements, and the touch that lifted it. Over the row it draws
/// the [edges] of a grouped card.
class const _LiftShadow({
  required final ValueListenable<double>? lift,
  required final BorderRadius radius,

  // The lines a grouped card draws over the row's edges, or null.
  required final _EdgeLines? edges,
  required Widget super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderLiftShadow createRenderObject(BuildContext context) =>
      _RenderLiftShadow(lift, radius, edges);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLiftShadow renderObject,
  ) {
    renderObject
      ..lift = lift
      ..radius = radius
      ..edges = edges;
  }
}

class _RenderLiftShadow(
  var ValueListenable<double>? _lift,
  var BorderRadius _radius,
  var _EdgeLines? _edges,
) extends RenderProxyBox with RenderMotionFollowMixin {
  this {
    _hear();
  }

  void _hear() => motionFollow.hear([
    if (_lift case final lift?) (lift, markNeedsPaint),
  ]);

  ValueListenable<double>? get lift => _lift;
  set lift(ValueListenable<double>? value) {
    if (identical(value, _lift)) return;
    _lift = value;
    _hear();
    markNeedsPaint();
  }

  BorderRadius get radius => _radius;
  set radius(BorderRadius value) {
    if (value == _radius) return;
    _radius = value;
    markNeedsPaint();
  }

  _EdgeLines? get edges => _edges;
  set edges(_EdgeLines? value) {
    if (value == _edges) return;
    _edges = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final lift = _lift?.value ?? 0;
    // A canvas no one draws on is a layer of its own.
    if (lift > 0) {
      final card = LiquidRoundedSuperellipse.vertical(
        top: _radius.topLeft.x,
        bottom: _radius.bottomLeft.x,
      );
      LiftShadow.carried.paint(
        context.canvas,
        offset & size,
        card.getOuterPath,
        lift,
      );
    }
    super.paint(context, offset);
    _edges?.paint(context.canvas, offset & size);
  }
}

/// A box that lays out a sliver at its whole length, as a list section
/// does in a column: no viewport, no scrolling of its own, every row built.
///
/// It has no intrinsic size and no dry layout, as a viewport has none: a
/// sliver lays out only at a scroll offset in a viewport's extent. Asking
/// asserts in debug and gets zero in release, as from a viewport.
class const _SliverBox({required Widget sliver})
    extends SingleChildRenderObjectWidget {
  this : super(child: sliver);

  @override
  _RenderSliverBox createRenderObject(BuildContext context) =>
      _RenderSliverBox(Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, _RenderSliverBox renderObject) {
    renderObject.textDirection = Directionality.of(context);
  }
}

class _RenderSliverBox(var TextDirection _textDirection)
    extends RenderBox
    with RenderObjectWithChildMixin<RenderSliver> {
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! SliverPhysicalParentData) {
      child.parentData = SliverPhysicalParentData();
    }
  }

  static const _noIntrinsics =
      'A GlassListSection has no intrinsic size: its rows lay out as '
      'slivers, which have none. Give it a width, or use a '
      'GlassSliverListSection in a scroll view.';

  @override
  double computeMinIntrinsicWidth(double height) {
    assert(RenderObject.debugCheckingIntrinsics, _noIntrinsics);
    return 0;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    assert(RenderObject.debugCheckingIntrinsics, _noIntrinsics);
    return 0;
  }

  @override
  double computeMinIntrinsicHeight(double width) {
    assert(RenderObject.debugCheckingIntrinsics, _noIntrinsics);
    return 0;
  }

  @override
  double computeMaxIntrinsicHeight(double width) {
    assert(RenderObject.debugCheckingIntrinsics, _noIntrinsics);
    return 0;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    assert(
      debugCannotComputeDryLayout(reason: _noIntrinsics),
      _noIntrinsics,
    );
    return Size.zero;
  }

  @override
  void performLayout() {
    final sliver = child;
    if (sliver == null) {
      size = constraints.smallest;
      return;
    }
    sliver.layout(
      SliverConstraints(
        axisDirection: AxisDirection.down,
        growthDirection: GrowthDirection.forward,
        userScrollDirection: ScrollDirection.idle,
        scrollOffset: 0,
        precedingScrollExtent: 0,
        overlap: 0,
        remainingPaintExtent: double.infinity,
        crossAxisExtent: constraints.maxWidth,
        crossAxisDirection: _textDirection == TextDirection.ltr
            ? AxisDirection.right
            : AxisDirection.left,
        viewportMainAxisExtent: double.infinity,
        remainingCacheExtent: double.infinity,
        cacheOrigin: 0,
      ),
      parentUsesSize: true,
    );
    size = constraints.constrain(
      Size(constraints.maxWidth, sliver.geometry!.scrollExtent),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final sliver = child;
    if (sliver != null && sliver.geometry!.visible) {
      context.paintChild(sliver, offset);
    }
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {}

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final sliver = child;
    if (sliver == null) return false;
    return sliver.hitTest(
      SliverHitTestResult.wrap(result),
      mainAxisPosition: position.dy,
      crossAxisPosition: position.dx,
    );
  }
}

enum _CardSlot() {
  fill,
  rows,
}

/// The [rows] of a section over one [fill] of their card, in the card's
/// [corners]: the fill lies under every row the sliver shows, so the card
/// reads what lies under it once and not once a row.
class const _SliverCardFill({
  required final Widget fill,
  required final BorderRadius corners,
  required final Widget rows,

  // When the card shows, or null for one that always does.
  final ValueListenable<bool>? parted,
  super.key,
}) extends SlottedMultiChildRenderObjectWidget<_CardSlot, RenderObject> {
  @override
  Iterable<_CardSlot> get slots => _CardSlot.values;

  @override
  Widget childForSlot(_CardSlot slot) => switch (slot) {
    _CardSlot.fill => fill,
    _CardSlot.rows => rows,
  };

  @override
  _RenderSliverCardFill createRenderObject(BuildContext context) =>
      _RenderSliverCardFill(corners, parted)
        ..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSliverCardFill renderObject,
  ) {
    renderObject
      ..corners = corners
      ..parted = parted
      ..following = followsMotion(context);
  }
}

class _RenderSliverCardFill(
  var BorderRadius _corners,
  var ValueListenable<bool>? _parted,
) extends RenderSliver
    with
        SlottedContainerRenderObjectMixin<_CardSlot, RenderObject>,
        RenderMotionFollowMixin,
        HeldCard {
  this {
    _hear();
  }

  void _hear() => motionFollow.hear([
    if (_parted case final parted?) (parted, markNeedsPaint),
  ]);

  ValueListenable<bool>? get parted => _parted;
  set parted(ValueListenable<bool>? value) {
    if (identical(value, _parted)) return;
    _parted = value;
    _hear();
    markNeedsPaint();
  }

  BorderRadius get corners => _corners;
  set corners(BorderRadius value) {
    if (value == _corners) return;
    _corners = value;
    markNeedsPaint();
  }

  RenderBox? get _fill => childForSlot(_CardSlot.fill) as RenderBox?;
  RenderSliver? get _rows => childForSlot(_CardSlot.rows) as RenderSliver?;

  final _clip = LayerHandle<ClipRSuperellipseLayer>();
  final _holed = LayerHandle<ClipPathLayer>();

  @override
  void performLayout() {
    final rows = _rows;
    if (rows == null) {
      geometry = SliverGeometry.zero;
      return;
    }
    rows.layout(constraints, parentUsesSize: true);
    final laid = rows.geometry!;
    geometry = laid;
    if (laid.scrollOffsetCorrection != null) return;
    final cross = constraints.crossAxisExtent;
    _fill?.layout(
      BoxConstraints.tight(switch (constraints.axis) {
        Axis.vertical => Size(cross, laid.paintExtent),
        Axis.horizontal => Size(laid.paintExtent, cross),
      }),
    );
  }

  // The whole card where the sliver paints, the part scrolled away included.
  Rect get _card {
    final shown = geometry!.paintExtent;
    final length = _rows!.geometry!.maxPaintExtent;
    final scrolled = constraints.scrollOffset;
    final direction = applyGrowthDirectionToAxisDirection(
      constraints.axisDirection,
      constraints.growthDirection,
    );
    final start = axisDirectionIsReversed(direction)
        ? shown + scrolled - length
        : -scrolled;
    final cross = constraints.crossAxisExtent;
    return switch (constraints.axis) {
      Axis.vertical => Rect.fromLTWH(0, start, cross, length),
      Axis.horizontal => Rect.fromLTWH(start, 0, length, cross),
    };
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final rows = _rows;
    if (rows == null || !geometry!.visible) return;
    if (_fill case final fill? when _parted?.value ?? true) {
      if (_corners == BorderRadius.zero) {
        _clip.layer = null;
        _paintFill(context, offset, fill);
      } else {
        final card = _card;
        _clip.layer = context.pushClipRSuperellipse(
          fill.needsCompositing,
          offset,
          card,
          RSuperellipse.fromRectAndCorners(
            card,
            topLeft: _corners.topLeft,
            topRight: _corners.topRight,
            bottomLeft: _corners.bottomLeft,
            bottomRight: _corners.bottomRight,
          ),
          (context, offset) => _paintFill(context, offset, fill),
          oldLayer: _clip.layer,
        );
      }
    }
    context.paintChild(rows, offset);
  }

  void _paintFill(PaintingContext context, Offset offset, RenderBox fill) {
    final holes = this.holes;
    if (holes.isEmpty) {
      _holed.layer = null;
      return context.paintChild(fill, offset);
    }
    final shown = Offset.zero & fill.size;
    final path = Path()..addRect(shown);
    _holed.layer = context.pushClipPath(
      fill.needsCompositing,
      offset,
      shown,
      holes.fold(
        path,
        (left, hole) => Path.combine(
          PathOperation.difference,
          left,
          Path()..addRect(hole),
        ),
      ),
      (context, offset) => context.paintChild(fill, offset),
      oldLayer: _holed.layer,
    );
  }

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) =>
      _rows?.hitTest(
        result,
        mainAxisPosition: mainAxisPosition,
        crossAxisPosition: crossAxisPosition,
      ) ??
      false;

  @override
  double childMainAxisPosition(RenderObject child) => 0;

  @override
  double childScrollOffset(RenderObject child) => 0;

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {}

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_rows case final rows?) visitor(rows);
  }

  @override
  void dispose() {
    _clip.layer = null;
    _holed.layer = null;
    super.dispose();
  }
}
