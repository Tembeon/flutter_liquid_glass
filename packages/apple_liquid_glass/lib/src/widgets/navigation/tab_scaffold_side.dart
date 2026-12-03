part of 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold.dart';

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
