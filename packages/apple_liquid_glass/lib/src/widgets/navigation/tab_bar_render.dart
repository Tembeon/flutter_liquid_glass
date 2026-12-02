part of 'tab_bar.dart';

/// A tab's glyph, title and badge where UIKit places them, not as a column
/// or a row.
///
/// Under the glyph (a compact bar): the glyph's center 24 points from the
/// top and the title's bottom at 51, so a title in a taller script grows
/// upward and moves nothing; the badge's leading edge 5 points inside the
/// glyph's trailing edge and its top 2 points below the tab button's (tab
/// bar passport, iOS 27.2 simulator).
///
/// Beside the glyph (a wide bar): the glyph, 8 points and the title
/// centred in the button and on its middle line; the badge's leading edge
/// 6 points before the title's trailing edge and its top on the button's
/// (tab bar passport, iOS 27.2 simulator in landscape).
///
/// [morph] takes the title away by [titleGoneAt] as the bar turns into
/// its circle; without [titleGoneAt] the title stays, to go with the rest
/// of the bar's content.
class _TabItem extends MultiChildRenderObjectWidget {
  const _TabItem({
    required this.morph,
    required this.titleGoneAt,
    required this.metrics,
    required super.children,
    this.circleBadge = false,
  });

  final ValueListenable<double>? morph;
  final double? titleGoneAt;
  final GlassTabBarMetrics metrics;

  /// Whether the badge moves to its place on the minimized circle as the
  /// bar turns into it: on the selected tab's copy, which travels there.
  final bool circleBadge;

  @override
  _RenderTabItem createRenderObject(BuildContext context) => _RenderTabItem(
    morph,
    titleGoneAt,
    metrics,
    Directionality.of(context),
    following: followsMotion(context),
    circleBadge: circleBadge,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderTabItem renderObject) {
    renderObject.morph = morph;
    renderObject.titleGoneAt = titleGoneAt;
    renderObject.circleBadge = circleBadge;
    renderObject.metrics = metrics;
    renderObject.direction = Directionality.of(context);
    renderObject.following = followsMotion(context);
  }
}

class _TabItemParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderTabItem extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TabItemParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TabItemParentData>,
        RenderMotionFollowMixin {
  _RenderTabItem(
    this._morph,
    this._titleGoneAt,
    this._metrics,
    this._direction, {
    required bool following,
    this._circleBadge = false,
  }) {
    this.following = following;
    _hear();
  }

  static const double _titleBottom = 51;
  static const double _badgeInset = 5;
  static const double _badgeDrop = 2;
  // On the minimized circle the badge's top is 2 below the circle's and its
  // leading edge 7 inside the glyph's trailing edge (iOS 27.2 simulator).
  static const double _circleBadgeDrop = 2;
  static const double _circleBadgeInset = 7;
  static const double _besideGap = 8;
  static const double _besideBadgeOverlap = 6;

  ValueListenable<double>? _morph;
  ValueListenable<double>? get morph => _morph;
  set morph(ValueListenable<double>? value) {
    if (identical(value, _morph)) return;
    _morph = value;
    _hear();
    markNeedsPaint();
  }

  void _hear() => motionFollow.hear([
    if (_morph case final morph?) (morph, markNeedsPaint),
  ]);

  bool _circleBadge;
  bool get circleBadge => _circleBadge;
  set circleBadge(bool value) {
    if (value == _circleBadge) return;
    _circleBadge = value;
    markNeedsPaint();
  }

  double? _titleGoneAt;
  double? get titleGoneAt => _titleGoneAt;
  set titleGoneAt(double? value) {
    if (value == _titleGoneAt) return;
    _titleGoneAt = value;
    markNeedsPaint();
  }

  GlassTabBarMetrics _metrics;
  GlassTabBarMetrics get metrics => _metrics;
  set metrics(GlassTabBarMetrics value) {
    if (value == _metrics) return;
    _metrics = value;
    markNeedsLayout();
  }

  TextDirection _direction;
  TextDirection get direction => _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  RenderBox get _glyph => firstChild!;
  RenderBox get _title => childAfter(_glyph)!;
  RenderBox? get _badge => childAfter(_title);

  bool get _rtl => _direction == TextDirection.rtl;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TabItemParentData) {
      child.parentData = _TabItemParentData();
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      computeMaxIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) {
    final glyph = _glyph.getMaxIntrinsicWidth(double.infinity);
    final title = _title.getMaxIntrinsicWidth(double.infinity);
    return _metrics.titlesBeside
        ? glyph + _besideGap + title
        : math.max(glyph, title);
  }

  @override
  double computeMinIntrinsicHeight(double width) => _metrics.height;

  @override
  double computeMaxIntrinsicHeight(double width) => _metrics.height;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.constrain(
        Size(
          constraints.hasBoundedWidth
              ? constraints.maxWidth
              : computeMaxIntrinsicWidth(_metrics.height),
          _metrics.height,
        ),
      );

  void _place(RenderBox child, Offset offset) =>
      (child.parentData! as _TabItemParentData).offset = offset;

  Offset _at(RenderBox child) =>
      (child.parentData! as _TabItemParentData).offset;

  @override
  void performLayout() {
    size = computeDryLayout(constraints);
    _glyph.layout(const BoxConstraints(), parentUsesSize: true);
    if (_metrics.titlesBeside) {
      _layOutBeside();
    } else {
      _layOutStacked();
    }
  }

  void _layOutStacked() {
    final glyph = _glyph.size;
    _place(
      _glyph,
      Offset(
        (size.width - glyph.width) / 2,
        _metrics.glyphCenter - glyph.height / 2,
      ),
    );
    _title.layout(
      BoxConstraints(
        maxWidth: math.max(0, size.width - TabBarLayout.titleMargin),
      ),
      parentUsesSize: true,
    );
    _place(
      _title,
      Offset(
        (size.width - _title.size.width) / 2,
        _titleBottom - _title.size.height,
      ),
    );
    final badge = _badge;
    if (badge == null) return;
    badge.layout(const BoxConstraints(), parentUsesSize: true);
    final at = _at(_glyph);
    _place(
      badge,
      Offset(
        _rtl
            ? at.dx + _badgeInset - badge.size.width
            : at.dx + glyph.width - _badgeInset,
        TabBarLayout.buttonInset + _badgeDrop,
      ),
    );
  }

  void _layOutBeside() {
    final glyph = _glyph.size;
    final outset = 2 * (_metrics.slotInset - TabBarLayout.buttonInset);
    _title.layout(
      BoxConstraints(
        maxWidth: math.max(
          0,
          size.width - outset - glyph.width - _besideGap,
        ),
      ),
      parentUsesSize: true,
    );
    final title = _title.size;
    final start = (size.width - glyph.width - _besideGap - title.width) / 2;
    final middle = size.height / 2;
    final glyphLeft = _rtl ? start + title.width + _besideGap : start;
    final titleLeft = _rtl ? start : start + glyph.width + _besideGap;
    _place(_glyph, Offset(glyphLeft, middle - glyph.height / 2));
    _place(_title, Offset(titleLeft, middle - title.height / 2));
    final badge = _badge;
    if (badge == null) return;
    badge.layout(const BoxConstraints(), parentUsesSize: true);
    _place(
      badge,
      Offset(
        _rtl
            ? titleLeft + _besideBadgeOverlap - badge.size.width
            : titleLeft + title.width - _besideBadgeOverlap,
        TabBarLayout.buttonInset,
      ),
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  // How far the badge of the copy that travels to the minimized circle has
  // moved toward its place there, [morph] of the way.
  Offset _toCircle(double morph) {
    if (!_circleBadge || _metrics.titlesBeside || morph == 0) {
      return Offset.zero;
    }
    const along = _circleBadgeInset - _badgeInset;
    final up =
        (TabBarLayout.buttonInset + _badgeDrop - _metrics.glyphCenter) -
        (_circleBadgeDrop - _metrics.minimizedSize / 2);
    return Offset(_rtl ? along : -along, -up) * morph.clamp(0.0, 1.0);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    context.paintChild(_glyph, offset + _at(_glyph));
    final title = offset + _at(_title);
    final morph = _morph?.value ?? 0;
    final goneAt = _titleGoneAt;
    if (morph == 0 || goneAt == null) {
      context.paintChild(_title, title);
    } else {
      final left = 1 - morph / goneAt;
      if (left > 0) {
        context.pushOpacity(
          title,
          Color.getAlphaFromOpacity(left.clamp(0.0, 1.0)),
          (context, offset) => context.paintChild(_title, offset),
        );
      }
    }
    if (_badge case final badge?) {
      context.paintChild(badge, offset + _at(badge) + _toCircle(morph));
    }
  }
}

/// A tab's title squeezed into its room as iOS 27.2 squeezes it: drawn as
/// it is where it fits; else with each glyph 1.2 points closer, cut by an
/// ellipsis where even that is too wide; else with the least tightening
/// that fits, found by halving 0 to 1.2 down to a step of 1.2 / 64 and
/// keeping the last one tried, which may leave a title a hair too wide
/// (iOS 27.2 simulator). A width is measured rounded up to the display's
/// pixels. The tightening adds to the size's own tracking.
///
/// A `Text` with a plain string tightens: it is built again in its room
/// with the closer spacing; other titles stand as they are. The fit is kept
/// while the text, its layout style, the room and the display hold, so a
/// tab that rebuilds for a press or a selection measures nothing.
///
/// Fidelity. NEAR: CoreText's kern also turns pair kerning off, which the
/// tightening here leaves on.
class _TabTitle extends StatefulWidget {
  const _TabTitle({required this.scale, required this.child});

  final GlassTextScale scale;
  final Widget child;

  @override
  State<_TabTitle> createState() => _TabTitleState();
}

class _TabTitleState extends State<_TabTitle> {
  /// The most a title tightens each glyph, and the step the search for the
  /// least tightening that fits stops at.
  static const double _most = 1.2;
  static const double _step = _most / 64;

  ({
    String text,
    TextStyle style,
    TextDirection direction,
    double pixelRatio,
    GlassTextScale scale,
    double room,
    double tightening,
  })?
  _fit;

  @override
  Widget build(BuildContext context) {
    final label = widget.child;
    final data = label is Text ? label.data : null;
    if (label is! Text || data == null) return label;
    final traits = GlassTraits.of(context);
    var style = DefaultTextStyle.of(context).style.merge(label.style);
    if (traits.boldText) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    final direction = Directionality.of(context);
    final pixelRatio = traits.viewPixelRatio;
    final measured = widget.scale
        .measure(data, style, textDirection: direction, maxLines: 1)
        .size;
    return _TitleSize(
      size: measured,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tightening = _tighteningFor(
            data,
            style,
            direction,
            pixelRatio,
            constraints.maxWidth,
          );
          if (tightening == 0) return label;
          final own = label.style ?? const TextStyle();
          return Text(
            data,
            key: label.key,
            style: own.copyWith(
              letterSpacing: (style.letterSpacing ?? 0) - tightening,
            ),
            strutStyle: label.strutStyle,
            textAlign: label.textAlign,
            textDirection: label.textDirection,
            locale: label.locale,
            softWrap: label.softWrap,
            overflow: label.overflow,
            maxLines: label.maxLines,
            semanticsLabel: label.semanticsLabel,
            textWidthBasis: label.textWidthBasis,
            textHeightBehavior: label.textHeightBehavior,
            selectionColor: label.selectionColor,
          );
        },
      ),
    );
  }

  double _tighteningFor(
    String text,
    TextStyle style,
    TextDirection direction,
    double pixelRatio,
    double room,
  ) {
    final fit = _fit;
    if (fit != null &&
        fit.text == text &&
        fit.style.compareTo(style) != RenderComparison.layout &&
        fit.direction == direction &&
        fit.pixelRatio == pixelRatio &&
        fit.scale == widget.scale &&
        fit.room == room) {
      return fit.tightening;
    }
    double width(double tightening) {
      final measured = widget.scale
          .measure(
            text,
            style.copyWith(
              letterSpacing: (style.letterSpacing ?? 0) - tightening,
            ),
            textDirection: direction,
            maxLines: 1,
          )
          .size
          .width;
      return (measured * pixelRatio - 1e-6).ceilToDouble() / pixelRatio;
    }

    final tightening = switch (room) {
      _ when room >= width(0) => 0.0,
      _ when width(_most) >= room => _most,
      _ => _search(width, room),
    };
    _fit = (
      text: text,
      style: style,
      direction: direction,
      pixelRatio: pixelRatio,
      scale: widget.scale,
      room: room,
      tightening: tightening,
    );
    return tightening;
  }

  static double _search(double Function(double) width, double room) {
    var low = 0.0;
    var high = _most;
    var tried = 0.0;
    while (high - low > _step) {
      tried = (low + high) / 2;
      final measured = width(tried);
      if (measured > room) {
        low = tried;
      } else if (measured < room) {
        high = tried;
      } else {
        break;
      }
    }
    return tried;
  }
}

/// Answers a row's question about a title's own size with the size of its
/// text set untightened, where the title lays out in a builder that cannot.
class _TitleSize extends SingleChildRenderObjectWidget {
  const _TitleSize({required this.size, required super.child});

  final Size size;

  @override
  _RenderTitleSize createRenderObject(BuildContext context) =>
      _RenderTitleSize(size);

  @override
  void updateRenderObject(BuildContext context, _RenderTitleSize renderObject) {
    renderObject.textSize = size;
  }
}

class _RenderTitleSize extends RenderProxyBox {
  _RenderTitleSize(this._size);

  Size _size;
  Size get textSize => _size;
  set textSize(Size value) {
    if (value == _size) return;
    _size = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicWidth(double height) => _size.width;

  @override
  double computeMaxIntrinsicWidth(double height) => _size.width;

  @override
  double computeMinIntrinsicHeight(double width) => _size.height;

  @override
  double computeMaxIntrinsicHeight(double width) => _size.height;
}
