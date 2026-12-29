part of 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar.dart';

/// line of the capsules' centers, when it fits in the room between the
/// page's capsules; else from the room's leading end, truncated at the
/// other.
class _TitleLayout(
  // The page's end of its bar, which has the title's room and is told where
  // it stands there.
  final GlassPageBarLink link,
  final TextDirection direction, {

  /// Where the bar's items stand in the row.
  required final BarSides sides,

  /// The nearest the title itself comes to the sides of the row
  /// ([BarRoom.navigationRowOf]).
  required final BarSides titles,

  /// How far the bar's items stand in from the sides of its box, before
  /// what covers them ([BarRoom.navigationInsetOf]).
  required final double inset,

  /// How far below the row's top the capsules are centered, and with them
  /// a title with no [top]: they sit at the top of the row, the title's center
  /// on theirs on an iPhone and an iPad (device recordings, iOS 27.2
  /// simulator). On iPhone Duo the title's line is not measured (NEAR).
  required final double capsuleCenter,

  /// How much of the row's sides the title leaves out of what it centers on
  /// ([BarRoom.titlesBesideOf]), where the window buttons and the safe area
  /// leave it on the window's center.
  required final BarSides beside,

  /// The title's own line, or null for a title that goes after its block.
  final _TitleLine? line,

  /// Whether the title stands at the leading side, as a large title in the
  /// bar does and every one of text beside iPhone Duo's column, rather than
  /// centered; a view of the app's own stands there in the middle between the
  /// row's [sides], whatever stands beside it.
  final bool leads = false,

  /// How far below the row's top the title stands, or null on the line of the
  /// capsules.
  final double? top,
}) extends SingleChildLayoutDelegate {
  this : super(relayout: link.inlineTitle.room.inFrame);

  // Whether a title of text is to stand at the leading side.
  bool get _leads => leads && (line?.isText ?? true);

  GlassTitleRoom _roomIn(Size size) {
    final bandLeft = sides.left - inset;
    final room = link.inlineTitle.room.value;
    final (start, end) = (titles.left, size.width - titles.right);
    if (room == null) return (start: start, end: end);
    return (
      start: math.max(start, bandLeft + room.start),
      end: math.min(end, bandLeft + room.end),
    );
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final room = _roomIn(constraints.biggest);
    return BoxConstraints(
      maxWidth: math.max(0, room.end - room.start),
      maxHeight: constraints.maxHeight,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final (:place, :centered) = _placeOf(size, childSize);
    final inset = _leads ? 0.0 : line?.inset ?? 0;
    link.inlineTitle.stands(
      switch (direction) {
        TextDirection.ltr => place.dx + inset,
        TextDirection.rtl => place.dx + childSize.width - inset,
      },
      from: direction,
      centered: centered,
      width: size.width,
    );
    return place;
  }

  ({Offset place, bool centered}) _placeOf(Size size, Size childSize) {
    final room = _roomIn(size);
    final first = direction == TextDirection.rtl
        ? room.end - childSize.width
        : room.start;
    final top = this.top ?? capsuleCenter - childSize.height / 2;
    if (_leads) return (place: Offset(first, top), centered: false);
    final (:left, :right) = leads ? sides : beside;
    final center = (left + size.width - right) / 2;
    final half = childSize.width / 2;
    final fits =
        center - half >= room.start - 0.01 && center + half <= room.end + 0.01;
    return (place: Offset(fits ? center - half : first, top), centered: fits);
  }

  @override
  bool shouldRelayout(_TitleLayout oldDelegate) =>
      leads != oldDelegate.leads ||
      top != oldDelegate.top ||
      !identical(line, oldDelegate.line) ||
      !identical(link, oldDelegate.link) ||
      direction != oldDelegate.direction ||
      sides != oldDelegate.sides ||
      titles != oldDelegate.titles ||
      inset != oldDelegate.inset ||
      capsuleCenter != oldDelegate.capsuleCenter ||
      beside != oldDelegate.beside;
}

/// An inline title in the room the bar gives it, drawn, hit and read
/// only while it shows there ([glassBarTitleShows]): truncated down to 75
/// points and then gone for a wider title, down to nothing for a narrower
/// one. One that goes as the bar's items change fades at the width it had
/// ([GlassInlineTitle.shown]).
///
/// Like a label in UIKit, a title takes a hit only where something in it
/// takes input (a listener, a mouse region, an editable), so a window is
/// dragged by a title of text as by the rest of the bar.
class const _CrampedTitleDrops({
  // The page's end of its bar, which asks the title for its width.
  required final GlassPageBarLink link,
  // Whether the title opens a menu, and so takes every hit on it while it
  // shows more than half: not under a large title at rest.
  required final bool opensMenu,
  // Told where the title's own line starts as it is laid out.
  required final _TitleLine line,
  // Which side its words start at.
  required final TextDirection direction,
  required final ValueListenable<double> shown,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderCrampedTitleDrops createRenderObject(BuildContext context) =>
      _RenderCrampedTitleDrops(line)
        ..link = link
        ..direction = direction
        ..opensMenu = opensMenu
        ..shown = shown;

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderCrampedTitleDrops renderObject,
  ) {
    renderObject
      ..line = line
      ..link = link
      ..direction = direction
      ..opensMenu = opensMenu
      ..shown = shown;
  }
}

/// A title's own line in its block.
///
/// The title's box writes it as it is laid out, before the layout around it
/// places it. Two bars may share a page's link, so neither reads the title of
/// the other there.
final class _TitleLine() {
  /// How far in from the side of its block it starts: a subtitle wider than it,
  /// cut or not, leaves it in the middle.
  double inset = 0;

  /// Whether it is text and nothing else, whatever wraps it, rather than a view
  /// of the app's own.
  bool isText = true;
}

// Whether all that [box] draws is text, and no [Icon], which Flutter draws as a
// paragraph of one character for private use.
bool _isText(RenderObject box) {
  if (box is RenderParagraph) {
    return switch (box.text.toPlainText().runes.toList()) {
      [>= 0xE000 && <= 0xF8FF || >= 0xF0000] => false,
      _ => true,
    };
  }
  var holds = false;
  var all = true;
  box.visitChildren((child) {
    holds = true;
    all = all && _isText(child);
  });
  return holds && all;
}

/// A title's line over its subtitle's: each in the middle of the other, or
/// where the title [leads] and is text, both from the leading side.
class const _TitleLines({
  required final bool leads,
  required super.children,
}) extends MultiChildRenderObjectWidget {
  @override
  _RenderTitleLines createRenderObject(BuildContext context) =>
      _RenderTitleLines(leads, Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTitleLines renderObject,
  ) => renderObject
    ..leads = leads
    ..textDirection = Directionality.of(context);
}

class _RenderTitleLines(var bool _leads, TextDirection direction)
    extends RenderFlex {
  this
    : super(
        direction: Axis.vertical,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        textDirection: direction,
      );

  bool get leads => _leads;
  set leads(bool value) {
    if (value == _leads) return;
    _leads = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    super.performLayout();
    if (_leads && _isText(firstChild!)) return;
    for (var line = firstChild; line != null; line = childAfter(line)) {
      final at = line.parentData! as FlexParentData;
      at.offset = Offset((size.width - line.size.width) / 2, at.offset.dy);
    }
  }
}

/// A line of the title, which its key moves as a subtitle comes or goes: what
/// it says to assistive technology is told anew where it lands. Flutter keeps
/// the place of a node moved whole under another that is told anew.
class const _MovedLine({required super.child})
    extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMovedLine();
}

class _RenderMovedLine() extends RenderProxyBox {
  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    clearSemantics();
    // One that moves with what is around it is asked for again too.
    parent?.markNeedsSemanticsUpdate();
  }
}

class _RenderCrampedTitleDrops(var _TitleLine line) extends RenderProxyBox {
  bool _dropped = false;

  // The room it showed in last, whose width it keeps as it goes.
  double? _stood;

  TextDirection _direction = TextDirection.ltr;
  TextDirection get direction => _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  bool opensMenu = false;
  ValueListenable<double>? shown;

  GlassPageBarLink? _link;
  GlassPageBarLink? get link => _link;
  set link(GlassPageBarLink? value) {
    if (identical(value, _link)) return;
    if (attached) _release();
    _link = value;
    if (!attached) return;
    value?.inlineTitle.box = this;
    markNeedsLayout();
  }

  void _release() {
    if (identical(_link?.inlineTitle.box, this)) _link?.inlineTitle.box = null;
  }

  @override
  void markNeedsLayout() {
    super.markNeedsLayout();
    if (identical(_link?.inlineTitle.box, this)) {
      _link?.inlineTitle.changed();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _link?.inlineTitle.box = this;
  }

  @override
  void detach() {
    _release();
    super.detach();
  }

  double get _lineInset {
    double? line;
    void find(RenderObject child) {
      if (line != null) return;
      if (child is RenderParagraph) {
        line = child.textSize.width;
      } else if (child
          case RenderBox(
            :final constraints,
          )
          when constraints.isTight) {
        // A box of a size of its own is the line: the text in it may be laid
        // out after this one.
        line = constraints.maxWidth;
      } else {
        child.visitChildren(find);
      }
    }

    visitChildren(find);
    return switch (line) {
      final line? => (child!.size.width - line) / 2,
      null => 0,
    };
  }

  // The title's own line in [block], beside its subtitle and its menu's glyph.
  static RenderObject _ownLine(RenderObject block) {
    RenderObject? line;
    void find(RenderObject child) {
      if (line != null) return;
      if (child is _RenderMovedLine) {
        line = child;
      } else {
        child.visitChildren(find);
      }
    }

    find(block);
    return line ?? block;
  }

  @override
  void performLayout() {
    super.performLayout();
    final child = this.child;
    final room = constraints.maxWidth;
    // A title narrower than its room fits; one that fills a room of the
    // minimum width or more shows truncated whatever its own width.
    final dropped =
        child != null &&
        child.size.width >= room - 0.01 &&
        room < glassBarTitleMinWidth &&
        (room <= 0 ||
            !glassBarTitleShows(
              child.getMaxIntrinsicWidth(constraints.maxHeight),
              room,
            ));
    if (!dropped) {
      _stood = room;
    } else if (_stood case final stood?) {
      child.layout(constraints.copyWith(maxWidth: stood), parentUsesSize: true);
      size = constraints.constrain(child.size);
    }
    line
      ..inset = child == null ? 0 : _lineInset
      ..isText = child == null || _isText(_ownLine(child));
    _link?.inlineTitle.fits(fits: !dropped);
    if (dropped == _dropped) return;
    _dropped = dropped;
    markNeedsSemanticsUpdate();
  }

  // Where the title starts in its box, which one that goes is wider than: from
  // the side its words start at.
  double get _overhang => switch (_direction) {
    TextDirection.ltr => 0,
    TextDirection.rtl => size.width - child!.size.width,
  };

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(_overhang, 0, 0, 1);

  @override
  bool paintsChild(RenderBox child) =>
      !_dropped || (_link?.inlineTitle.isGoing ?? false);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child case final child? when paintsChild(child)) {
      super.paint(context, offset + Offset(_overhang, 0));
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_dropped) return false;
    if (opensMenu) {
      if ((shown?.value ?? 1) <= 0.5) return false;
      return super.hitTestChildren(result, position: position);
    }
    final probe = BoxHitTestResult();
    if (!super.hitTestChildren(probe, position: position)) return false;
    if (!probe.path.any((entry) => _takesInput(entry.target))) return false;
    return super.hitTestChildren(result, position: position);
  }

  static bool _takesInput(Object target) => switch (target) {
    TextSpan(:final recognizer, :final onEnter, :final onExit) =>
      recognizer != null || onEnter != null || onExit != null,
    RenderPointerListener() ||
    MouseTrackerAnnotation() ||
    RenderEditable() => true,
    _ => false,
  };

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (!_dropped) super.visitChildrenForSemantics(visitor);
  }
}

/// A large title that scrolls away with the content: it paints its child
/// moved by the content's offset and cut off at its own top, following the
/// scroll view without building or laying out.
class const _ScrollAway({
  required final ValueListenable<double> shift,
  required final ValueListenable<double> opacity,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ClipRect(
      clipper: const BelowTop(),
      child: MotionTransition(
        translateY: shift,
        opacity: opacity,
        child: child,
      ),
    ),
  );
}

/// The circle a title menu shows after the title: 20 points, a 17.67 point
/// disc of secondarySystemFill with a chevron down 8.67 by 5 in the
/// secondary label color, its middle half a point below the disc's
/// (screenshot of the iOS 27.2 simulator at 3x), all of it as much larger
/// as the title makes the circle ([sizeOf]).
class const _TitleMenuGlyph() extends StatelessWidget {
  static const double gap = 6;
  static const double _size = 20;

  /// How wide the circle is at [context]: 20 points beside a title of 17, and
  /// 25 beside one of 21, the largest a bar draws, at the third accessibility
  /// size.
  ///
  /// A fit to two readings on the iOS 27.2 simulator, a line through both along
  /// the title's size: NEAR at every other size.
  static double sizeOf(BuildContext context) {
    const role = GlassTextRole.headline;
    final title = glassBarTextScaleOf(context, role).scaler.scale(role.size);
    return _size + (title - role.size) * (25 - _size) / (21 - 17);
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(sizeOf(context)),
      painter: _TitleMenuPainter(
        disc: GlassDynamicColor.resolve(
          GlassColors.secondarySystemFill,
          context,
        ),
        chevron: GlassTheme.colorsOf(context).secondaryLabel,
      ),
    ),
  );
}

/// A title with a menu in a room narrower than its circle and the gap
/// before it: laid out that wide, its text truncated away, and cut where
/// the room ends (what iOS shows there is not measured).
class const _CutTitleMenu({required super.child})
    extends SingleChildRenderObjectWidget {
  static double _glyphWidth(BuildContext context) =>
      _TitleMenuGlyph.gap + _TitleMenuGlyph.sizeOf(context);

  @override
  _RenderCutTitleMenu createRenderObject(BuildContext context) =>
      _RenderCutTitleMenu(_glyphWidth(context));

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderCutTitleMenu renderObject,
  ) => renderObject.minWidth = _glyphWidth(context);
}

class _RenderCutTitleMenu(var double _minWidth) extends RenderProxyBox {
  final _clip = LayerHandle<ClipRectLayer>();

  /// How wide the circle and the gap before it are.
  double get minWidth => _minWidth;
  set minWidth(double value) {
    if (value == _minWidth) return;
    _minWidth = value;
    markNeedsLayout();
  }

  BoxConstraints _widened(BoxConstraints constraints) => constraints.copyWith(
    maxWidth: math.max(constraints.maxWidth, _minWidth),
  );

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    child?.getDryLayout(_widened(constraints)) ?? Size.zero,
  );

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(_widened(constraints), parentUsesSize: true);
    size = constraints.constrain(child.size);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null || child.size.width <= size.width) {
      _clip.layer = null;
      super.paint(context, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: _clip.layer,
    );
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

class _TitleMenuPainter({
  required final Color disc,
  required final Color chevron,
}) extends CustomPainter {
  static const double _stroke = 1.4;

  @override
  void paint(Canvas canvas, Size size) {
    const half = _stroke / 2;
    canvas
      ..scale(size.width / _TitleMenuGlyph._size)
      ..drawCircle(const Offset(10, 10), 17.67 / 2, Paint()..color = disc)
      ..drawPath(
        Path()
          ..moveTo(5.67 + half, 8 + half)
          ..lineTo(10, 13 - half)
          ..lineTo(5.67 + 8.67 - half, 8 + half),
        Paint()
          ..color = chevron
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_TitleMenuPainter oldDelegate) =>
      oldDelegate.disc != disc || oldDelegate.chevron != chevron;
}
