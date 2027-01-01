part of 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold.dart';

enum _SideForm() {
  hidden,
  rail,
  sidebar,
}

// The rail's width and the sidebar's narrowest, between which the side's
// content changes from the rail's to the sidebar's.
@immutable
final class const _SideWidths({
  required final double rail,
  required final double minimum,
}) {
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

  @override
  bool operator ==(Object other) =>
      other is _SideWidths && other.rail == rail && other.minimum == minimum;

  @override
  int get hashCode => Object.hash(rail, minimum);
}

typedef _SideToggle = ({VoidCallback onPressed, String semanticLabel});

double _lerp(double a, double b, double t) => a + (b - a) * t;

// Lays the side's content out at the side's [width], at the edge it stands
// at, or with [edge] the divider centered on the side's trailing edge.
class _SideLayout(
  final ValueListenable<double> width, {
  required final bool rtl,
  required final double margin,
  final bool edge = false,
}) extends SingleChildLayoutDelegate {
  this : super(relayout: width.inFrame);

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

// Where the chrome lays the side out: the room the side fills the height of
// less its margin, the edge it stands at, its corner radius, the place of its
// button on it, and the place of that button with the side hidden, from the
// room's top and the edge the side stands at.
typedef _Place = ({
  Size size,
  bool rtl,
  double margin,
  double radius,
  _ToggleSpot toggle,
  Offset alone,
});

// Where the sidebar's button stands on a side of any width: at the sidebar's
// trailing side, and in the middle of the rail, below the window buttons there.
@immutable
final class const _ToggleSpot({
  required final _SideWidths widths,
  required final double top,
  required final double railDrop,
  required final bool beside,
}) {
  // How far below the top the button and the rows stand, at [open].
  double topAt(double open) => top + railDrop * (1 - open);

  // How far the button stands from the side's trailing edge, at [open].
  double endAt(double open) => _lerp(
    widths.railInset(_Regular.circle),
    beside ? _Regular.circleEndBeside : _Regular.circleEnd,
    open,
  );

  // The button's place from the leading top corner of a side [width] wide.
  Offset on(double width) {
    final open = widths.openAt(width);
    return Offset(width - endAt(open) - _Regular.circle, topAt(open));
  }

  @override
  bool operator ==(Object other) =>
      other is _ToggleSpot &&
      other.widths == widths &&
      other.top == top &&
      other.railDrop == railDrop &&
      other.beside == beside;

  @override
  int get hashCode => Object.hash(widths, top, railDrop, beside);
}

// How far from the edge the side's button stands at the content's bars start:
// past the [button], and past the window's [own] buttons once the content has
// made room for the side; the reach of the window's buttons at the [other]
// edge, and the [line] of them all.
typedef _Reserve = ({
  double button,
  double own,
  double? other,
  double line,
  bool rtl,
});

// The corner radius of a side [margin] from the window's edges: concentric
// with the window's where they are known, the button's elsewhere.
double _floatingRadius(BuildContext context, double margin) {
  final window = GlassEnvironment.of(context).windowCornerRadius;
  return window == null ? _Regular.circle / 2 : math.max(0, window - margin);
}

// A flush side: its opaque fill and a hairline on the content's side, over the
// side's [frame], or over the whole box without one. It only paints: the
// scaffold's spans the whole chrome, and the sidebar's rows over it take their
// own touches.
class _FlushPanel({
  required final Color fill,
  required final Color line,
  required final double hairline,
  required final bool rtl,
  final ValueListenable<GlassFrame>? frame,
}) extends CustomPainter {
  this : super(repaint: frame?.inFrame);

  // The panel of [look] in [context], filled with [fill] unless [look]
  // names a fill.
  factory _FlushPanel.of(
    BuildContext context,
    GlassTabSidebarStyle look, {
    required Color fill,
    ValueListenable<GlassFrame>? frame,
  }) => _FlushPanel(
    fill: GlassDynamicColor.resolve(look.backgroundColor ?? fill, context),
    line: GlassDynamicColor.resolve(
      look.separatorColor ?? GlassColors.separator,
      context,
    ),
    hairline: 1 / GlassTraits.of(context).viewPixelRatio,
    rtl: context.isRightToLeft,
    frame: frame,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final rect = frame == null ? Offset.zero & size : frame!.value.rect;
    if (rect == null) return;
    canvas
      ..drawRect(rect, Paint()..color = fill)
      ..drawRect(
        Rect.fromLTWH(
          rtl ? rect.left : rect.right - hairline,
          rect.top,
          hairline,
          rect.height,
        ),
        Paint()..color = line,
      );
  }

  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_FlushPanel oldDelegate) =>
      oldDelegate.frame != frame ||
      oldDelegate.fill != fill ||
      oldDelegate.line != line ||
      oldDelegate.hairline != hairline ||
      oldDelegate.rtl != rtl;
}

// Clips the side's content to the glass it lies on while the side folds.
class _FrameClip(final ValueListenable<GlassFrame> frame)
    extends CustomClipper<Rect> {
  this : super(reclip: frame.inFrame);

  @override
  Rect getClip(Size size) => frame.value.rect ?? Offset.zero & size;

  @override
  bool shouldReclip(_FrameClip oldClipper) => oldClipper.frame != frame;
}

Widget _circle({
  required VoidCallback? onPressed,
  required String semanticLabel,
  required Widget child,
  FocusNode? focusNode,
  Color? color,
  Color? background,
}) => SizedBox.square(
  dimension: _Regular.circle,
  child: GlassButton(
    onPressed: onPressed,
    semanticLabel: semanticLabel,
    focusNode: focusNode,
    style: GlassButton.styleFrom(
      minimumSize: const Size.square(_Regular.circle),
      padding: EdgeInsets.zero,
      backgroundColor: background,
      iconColor: color,
      iconSize: _Regular.glyphSize,
    ),
    child: child,
  ),
);

// The glyph of the sidebar's button, which turns from the color it has [alone]
// to the one it has [onSide] as the side is [revealed].
class const _ToggleGlyph({
  required final ValueListenable<double> revealed,
  required final Color onSide,
  required final Color alone,
  required final Widget? icon,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: revealed,
    builder: (context, glyph) => IconTheme.merge(
      data: IconThemeData(color: Color.lerp(alone, onSide, revealed.value)),
      child: glyph!,
    ),
    child: icon ?? const GlassSidebarGlyph(),
  );
}

// The leading inset the chrome gives the tabs: the side's width while it stands
// beside the content, [live] as it moves with a hand on its edge or a fold and
// [settled] as the last build of the chrome has it.
class const _SideInset({
  required final ValueListenable<double> live,
  required final double settled,
  required super.child,
}) extends InheritedWidget {
  static _SideInset? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SideInset>();

  @override
  bool updateShouldNotify(_SideInset oldWidget) =>
      live != oldWidget.live || settled != oldWidget.settled;
}

// The leading inset of a tab, by a build in every frame that moves it, as the
// window's own safe area reaches what reads it: the tab stands still, what it
// fills the window with included, and what keeps clear of the side follows the
// side's edge. A tab out of sight has the settled one, a tab beside no side
// none, and one that comes or goes at the same inset keeps what it has built.
class const _TabInset({
  required final Widget Function(double inset, Widget? child) builder,
  final Widget? child,
}) extends StatefulWidget {
  @override
  State<_TabInset> createState() => _TabInsetState();
}

class _TabInsetState() extends State<_TabInset> {
  (double, Widget)? _built;

  Widget _at(double inset) {
    if (_built case (final was, final built) when was == inset) return built;
    final built = widget.builder(inset, widget.child);
    _built = (inset, built);
    return built;
  }

  @override
  void didUpdateWidget(_TabInset oldWidget) {
    super.didUpdateWidget(oldWidget);
    _built = null;
  }

  @override
  Widget build(BuildContext context) {
    final side = _SideInset.maybeOf(context);
    final live = GlassTabShown.of(context) ? side?.live : null;
    return ListenableBuilder(
      listenable: live ?? const AlwaysStoppedAnimation<double>(0),
      builder: (context, _) => _at(live?.value ?? side?.settled ?? 0),
    );
  }
}

// Lays a child out [shift] toward the trailing side, and that much narrower.
class _Shifted(
  final ValueListenable<double> shift, {
  required final bool rtl,
}) extends SingleChildLayoutDelegate {
  this : super(relayout: shift.inFrame);

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tightFor(
        width: math.max(0, constraints.maxWidth - shift.value),
        height: constraints.maxHeight,
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      Offset(rtl ? 0 : shift.value, 0);

  @override
  bool shouldRelayout(_Shifted oldDelegate) =>
      oldDelegate.shift != shift || oldDelegate.rtl != rtl;
}

// A plain tab beside the sidebar: its leading safe area and its bars start
// past the sidebar, as UIKit's content beside a tab sidebar gets the
// sidebar's width as its leading safe area.
class const _Beside({required final Widget child}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => _TabInset(
    builder: (inset, child) => GlassPane(
      covered: EdgeInsetsDirectional.only(start: inset),
      child: child!,
    ),
    child: child,
  );
}
