import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:apple_liquid_glass/src/motion_laws/swipe_actions_motion.dart'
    show SwipeContentMotion;
import 'package:apple_liquid_glass/src/raw/swipe_actions.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/held_ground.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/raw.dart'
    show
        GlassSwipeAction,
        GlassSwipeActionDetails,
        GlassSwipeActionsController,
        GlassSwipeSide;

part 'package:apple_liquid_glass/src/widgets/controls/swipe_actions.style.g.dart';

/// The look of a [GlassSwipeActions] row, like Flutter's `ButtonStyle`.
///
/// A row looks a field up in its own style, then in the theme's, then in its
/// defaults; [merge] combines two styles the same way. An action's own
/// [GlassSwipeAction.backgroundColor] and [GlassSwipeAction.foregroundColor]
/// win over the style.
///
/// See also:
///
///  * [GlassSwipeActions], the row it styles.
///  * [GlassSwipeActionButton], the action it draws by default.
@immutable
final class const GlassSwipeActionsStyle({
  /// What a swiped row is drawn on, until it starts home: systemGray5 by
  /// default.
  final Color? swipedColor,

  /// What shows behind the open strip: the page's background, as UIKit cuts
  /// the card there. A list section sets its page's (systemGroupedBackground,
  /// systemBackground in a plain list) where the theme sets none; outside a
  /// section it is systemGroupedBackground. A [GlassColorScheme.background]
  /// takes the place of both.
  final Color? revealColor,

  /// The fill of an action that does not destroy: systemGray3 by default.
  final Color? backgroundColor,

  /// The fill of a destructive action: the destructive color of
  /// [GlassTheme.colorsOf], systemRed, by default.
  final Color? destructiveBackgroundColor,

  /// The color of an action's label on the style's fills: white by default.
  /// On an action's own [GlassSwipeAction.backgroundColor], and on a
  /// [GlassColorScheme.destructive] of the app's, the label takes white or
  /// black, whichever reads on it.
  final Color? foregroundColor,

  /// The title's style, before the text size setting scales it: the footnote
  /// role by default.
  ///
  /// Its color does nothing: [foregroundColor] colors the title.
  final TextStyle? textStyle,

  /// The ring around an action focused from the keyboard, and inside the edge
  /// of a row that holds no control to focus; null derives it from systemBlue
  /// as Flutter's Cupertino controls do, and a transparent color draws none.
  final Color? focusColor,

  /// What a mouse over an action adds to it; null for a pressed glass's
  /// wash, and a transparent color shows none.
  final Color? hoverColor,

  /// Builds each action in place of [GlassSwipeActionButton]; the row then
  /// draws its actions with no other field but [swipedColor] and
  /// [revealColor], and by [motion].
  ///
  /// Null leaves it to the theme's builder, then the default look.
  final GlassSwipeActionBuilder? builder,

  /// The springs the row and its actions move on in place of the measured
  /// ones.
  ///
  /// It merges field by field. Null leaves it to the theme's style, then the
  /// measured motion.
  final GlassSwipeActionsMotionStyle? motion,
}) extends GlassStyle<GlassSwipeActionsStyle> with _$GlassSwipeActionsStyle {
  /// Creates a style.
  this;
}

/// The springs a swiped row and its actions move on in place of the measured
/// iOS 27 ones; a null field leaves it to the theme's style, then the measured
/// motion.
///
/// ```dart
/// const GlassSwipeActionsStyle(
///   motion: GlassSwipeActionsMotionStyle(
///     actionSpring: Spring.bouncy,
///     stagger: Duration(milliseconds: 50),
///   ),
/// )
/// ```
///
/// The rest of the law stays measured: how the row follows a finger, where a
/// full swipe takes over, and how a deleted row leaves. Under Reduce Motion
/// the row moves on the measured springs, whatever this says.
///
/// See also:
///
///  * [GlassSwipeActionsStyle.motion], which holds it.
///  * `GlassMenuMotionStyle` and `GlassSheetMotionStyle`, the same for menus
///    and sheets.
@immutable
final class const GlassSwipeActionsMotionStyle({
  /// The spring the row opens, closes and settles on.
  final Spring? spring,

  /// The spring the actions scale on: in as the row opens, out as it closes,
  /// and under a finger to what it has opened of each one's place.
  final Spring? actionSpring,

  /// The time between two actions that scale in as the row opens, the
  /// outermost first; none by default.
  final Duration? stagger,
}) with Diagnosticable, _$GlassSwipeActionsMotionStyle {
  /// Creates a style.
  this;

  /// The style between [a] and [b] at [t].
  static GlassSwipeActionsMotionStyle? lerp(
    GlassSwipeActionsMotionStyle? a,
    GlassSwipeActionsMotionStyle? b,
    double t,
  ) => _$lerpGlassSwipeActionsMotionStyle(a, b, t);
}

/// A row that a finger swipes sideways to show its actions: [trailing]
/// toward its trailing edge, [leading] toward its leading edge.
///
/// UIKit: `trailingSwipeActionsConfigurationForRowAt` and
/// `leadingSwipeActionsConfigurationForRowAt`. SwiftUI: `swipeActions`.
/// Flutter: `Slidable` of flutter_slidable.
///
/// Its behavior is [RawGlassSwipeActions]'s: the row follows the finger and
/// settles open or closed by the direction of a release faster than 50
/// points a second, by how far it stands open below that; a full swipe
/// ([trailingFullSwipe], [leadingFullSwipe]) commits only as the finger
/// moves the row most of its width, or, for a destructive action, comes near
/// the far edge of the list, and performs the side's first action on
/// release, as UIKit's `performsFirstActionWithFullSwipe`: a destructive
/// trailing one with the row swept off, for the app to remove, any other with
/// the row on its way home; a quick short flick only opens the row. A tap on a
/// destructive first trailing action sweeps the row off too, which comes home
/// unless the app removes it. A row the app removes from a section's `ids`
/// while it stands open or swept off, or as its action runs, is covered by its
/// first action as the rows below close up; one already closing goes on
/// closing. A tap on the open row closes it, and so does a
/// scroll, or a swipe of another row of the same `GlassListSection` or
/// `GlassSliverListSection`. A [controller] opens and closes it from code
/// and hears which side is open; an action's [GlassSwipeAction.confirm]
/// holds the row until it answers.
///
/// It draws UIKit 27.2's look, which [style] changes: the swiped row turns
/// systemGray5, until it starts home, with corners of 26 points toward the
/// actions (a round end where it is up to 52 tall), the strip behind them shows
/// the page's background, and each action is a [GlassSwipeActionButton] 8
/// points shorter than the strip under the row (44 in a 53 point row), up to 80
/// where its side has an action with a title alone and up to 50 otherwise, in
/// its fill (systemRed for a destructive one, systemGray3 otherwise): a white
/// title in the footnote style, 13 points at the default text size and up to 17
/// at XXL, with 12 points on each side, or an [GlassSwipeAction.icon], 60
/// points wide alone and 50, a circle, once its side's buttons are capped at 50
/// tall. The actions of a side with a title alone have corners of 16 points,
/// the others are capsules. The buttons of a side share the widest one's width
/// where the row holds them so, else each takes its own; where the row does not
/// hold even that, an action with an icon drops its title, as it does when the
/// title is taller than its button. A title is never cut to its button: one
/// wider than the row the list cuts. Where every action of a side has an icon
/// and a title and the strip is 60 points tall or more with room for a button
/// 30 tall, the icon stands in a capsule 60 wide (a 50 point circle once there
/// is room for one) with the title beneath it, 4 points below, in
/// secondaryLabel, as iOS stands them at the accessibility text sizes. Each
/// scales in whole, about its middle, as the strip opens; in a full swipe the
/// first stretches past the others. A destructive first action
/// stretched past the commit stands its content at its edge toward the row, 16
/// points in (32 for an icon alone), and hides a title beneath its icon, until
/// the swipe comes back under the commit or the row is back inside its strip.
///
/// Accessibility offers the actions as custom actions of the row, as UIKit
/// does, which is also how iOS's Full Keyboard Access reaches them (its
/// actions command, Tab-Z). A closed row's actions are no Tab stops; an
/// open row's actions are, before the row, and Space and Enter press the
/// focused one. The context menu key and Shift+F10 open the row the keyboard
/// focus is in, on [trailing] first and on [leading] with the next press, where
/// no context menu has them, and Escape closes it; a row that holds no control
/// is a Tab stop for that. A focused action draws Flutter's Cupertino focus
/// ring inside its edge and a mouse over it washes it, by the rule of the glass
/// controls (an approximation, not measured).
///
/// Fidelity. Measured on the iOS 27.2 simulator: the geometry and colors (swipe
/// actions passport, "Geometry" and "Look"), and that the separators above and
/// below a swiped row of a list hide, as in UIKit's list layout, where a table
/// keeps the one below; on the iOS 27.3 simulator: how the actions come in and
/// go, and how a stretched one's content goes to its edge and back. Fitted to
/// the same frames: the springs. NEAR: the separators come back as the row
/// starts home, with its own ground, a frame not measured; in rows 63.67 and
/// 69.67 tall (AX1, AX2) iOS draws the button over a title beneath 0.67 shorter
/// than its room leaves (30.67 and 36.67 where this draws 31.33 and 37.33), as
/// if from the strip's whole points.
///
/// NEAR: an icon alone or over its title is 20 points up to XXXL and 36 at AX3,
/// measured at Large and AX3; in between it grows with the body text, and past
/// AX3 it stays 36.
///
/// NEAR, ours: the footnote title's sizes and the icon over its title in a tall
/// strip; in UIKit both follow the font, and its code names no size for them.
/// NEAR, ours too: the keys that open a row, which iOS gives to none.
///
/// See also:
///
///  * [RawGlassSwipeActions], the core it is built on, in `raw.dart`.
///  * [GlassSwipeAction], one of its actions.
///  * [GlassSwipeActionsStyle], its look.
///  * `GlassListRow`, a row it usually wraps.
class const GlassSwipeActions({
  /// The row.
  required final Widget child,

  /// The trailing actions, the first at the trailing edge.
  final List<GlassSwipeAction> trailing = const [],

  /// The leading actions, the first at the leading edge.
  final List<GlassSwipeAction> leading = const [],

  /// Whether a full swipe performs the first trailing action: a
  /// [GlassSwipeAction.destructive] one sweeps the row off, for the app to
  /// remove, and any other sends it home.
  final bool trailingFullSwipe = true,

  /// Whether a full swipe performs the first leading action.
  final bool leadingFullSwipe = true,

  /// Opens and closes the row from code and hears which side is open, or
  /// null.
  final GlassSwipeActionsController? controller,

  /// Where the row publishes its states (dragged), or null.
  final WidgetStatesController? statesController,

  /// The row's look over the theme's; null leaves it to the theme, then the
  /// defaults.
  final GlassSwipeActionsStyle? style,
  super.key,
}) extends StatelessWidget {
  /// Creates a row that shows [trailing] and [leading] when swiped.
  this;

  /// The text size setting an action's title stops growing at: UIKit
  /// draws it in the footnote style up to XXL, 17 points (13 at the
  /// default size).
  static const double _maxTitleScale = 21 / 17;

  /// The tallest an action stands where its side has an action with a title
  /// alone, and where it has none (as iOS 27.2 sizes them).
  static const double _maxTitledHeight = 80;
  static const double _maxIconHeight = 50;

  /// A corner radius past half any action's height: a capsule.
  static const double _capsule = 1000;

  /// The room on each side of a title, an icon's width inside its 60 point
  /// capsule alone, and its room and gap before a title.
  static const double _titlePadding = 12;
  static const double _iconWidth = 36;
  static const double _iconRoom = 20;
  static const double _iconGap = 4;

  /// The size of an icon alone or over its title where body text is [body]
  /// points: 20 up to the largest size before the accessibility ones, from
  /// there with the text to 36 at AX3, which fills a 50 point circle.
  static double _iconGlyphAt(double body) {
    final sizes = GlassTextRole.body.sizes;
    final (standard, largest) = (sizes[6], sizes[9]);
    final t = (body - standard) / (largest - standard);
    return lerpDouble(20, _iconWidth, t.clamp(0, 1))!;
  }

  static double _maxHeightOf(List<GlassSwipeAction> side) =>
      side.any((action) => action.icon == null)
      ? _maxTitledHeight
      : _maxIconHeight;

  static GlassSwipeActionsStyle _defaultsOf(BuildContext context) =>
      GlassSwipeActionsStyle(
        swipedColor: GlassColors.systemGray5,
        revealColor:
            GlassTheme.colorSchemeOf(context)?.background ??
            GlassColors.systemGroupedBackground,
        backgroundColor: GlassColors.systemGray3,
        destructiveBackgroundColor: GlassTheme.colorsOf(context).destructive,
        foregroundColor: const Color(0xFFFFFFFF),
        textStyle: GlassTheme.textStyleOf(context, GlassTextRole.footnote),
      );

  @override
  Widget build(BuildContext context) {
    final look = GlassTheme.resolveStyle(context, style, _defaultsOf(context));
    return RawGlassSwipeActions(
      trailing: trailing,
      leading: leading,
      trailingFullSwipe: trailingFullSwipe,
      leadingFullSwipe: leadingFullSwipe,
      controller: controller,
      statesController: statesController,
      spring: look.motion?.spring,
      actionSpring: look.motion?.actionSpring,
      stagger: look.motion?.stagger ?? Duration.zero,
      swipedColor: GlassDynamicColor.resolve(look.swipedColor!, context),
      revealColor: GlassDynamicColor.resolve(look.revealColor!, context),
      focusDecoration: _RowFocus(
        GlassHighlightLook.of(context, focusColor: look.focusColor),
        HeldGround.cornersOf(context),
      ),
      actionBuilder:
          look.builder ??
          (context, details) =>
              GlassSwipeActionButton(details: details, style: style),
      child: child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        IterableProperty<GlassSwipeAction>(
          'trailing',
          trailing,
          defaultValue: const <GlassSwipeAction>[],
        ),
      )
      ..add(
        IterableProperty<GlassSwipeAction>(
          'leading',
          leading,
          defaultValue: const <GlassSwipeAction>[],
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'trailingFullSwipe',
          trailingFullSwipe,
          defaultValue: true,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'leadingFullSwipe',
          leadingFullSwipe,
          defaultValue: true,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassSwipeActionsController>(
          'controller',
          controller,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<WidgetStatesController>(
          'statesController',
          statesController,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassSwipeActionsStyle>(
          'style',
          style,
          defaultValue: null,
        ),
      );
  }
}

/// What an action shows: a title alone, an icon alone, or both.
enum _ActionKind() {
  title,
  icon,
  iconAndTitle,
}

_ActionKind _kindOf(GlassSwipeAction action) => action.icon == null
    ? _ActionKind.title
    : action.showsTitle
    ? _ActionKind.iconAndTitle
    : _ActionKind.icon;

/// The focus ring inside the edge of a row that is a Tab stop of its own, by
/// the rule of [GlassHighlights].
class const _RowFocus(
  final GlassHighlightLook look,

  /// The corners the row's card gives it.
  final BorderRadius corners,
) extends Decoration {
  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _RowFocusPainter(this, onChanged!);

  @override
  bool operator ==(Object other) =>
      other is _RowFocus && other.look == look && other.corners == corners;

  @override
  int get hashCode => Object.hash(look, corners);
}

class _RowFocusPainter(
  final _RowFocus _focus,
  VoidCallback super.onChanged,
) extends BoxPainter {
  this {
    _ring.addListener(onChanged!);
  }

  late final _ring = GlassHighlight(
    look: _focus.look,
    held: const {WidgetState.focused},
  );

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) =>
      _ring.paint(
        canvas,
        shape: LiquidRoundedSuperellipse.vertical(
          top: _focus.corners.topLeft.x,
          bottom: _focus.corners.bottomLeft.x,
        ),
        body: offset & configuration.size!,
        inside: true,
      );

  @override
  void dispose() {
    _ring.removeListener(onChanged!);
    super.dispose();
  }
}

/// An action of a [GlassSwipeActions] row in UIKit 27.2's look, the part a
/// [GlassSwipeActionsStyle.builder] may keep: its fill on a rounded rectangle
/// (beside a title alone) or a capsule, its label centered, or, on a
/// destructive action stretched by a full swipe, at its edge toward the row; an
/// action with an icon and a title also stands its title beneath its icon where
/// the room calls for it.
///
/// It sizes itself by the actions of its side
/// ([GlassSwipeActionDetails.actions]) and draws with [style] over the
/// theme's [GlassSwipeActionsStyle] over the defaults; [GlassSwipeActions]
/// describes the look. The row's zone for the action takes its input and
/// speaks for it.
///
/// See also:
///
///  * [GlassSwipeActions], the row that builds it.
///  * [RawGlassSwipeActions], whose builder may keep it.
class const GlassSwipeActionButton({
  /// The action and where it stands.
  required final GlassSwipeActionDetails details,

  /// The look it draws with over the theme's and the defaults; the row
  /// passes its own.
  final GlassSwipeActionsStyle? style,
  super.key,
}) extends StatelessWidget {
  /// Draws the action [details] describes.
  this;

  /// How far a stretched destructive action's content stands in from its
  /// edge toward the row: a title's, and an icon's alone.
  static const double _stretchedInset = 16;
  static const double _stretchedIconInset = 32;

  @override
  Widget build(BuildContext context) => details.action.destructive
      ? _ContentAtEdge(
          atEdge: details.fullSwiped,
          builder: _button,
        )
      : _button(context, null);

  // The button, its content gone to its edge toward the row by [atEdge], or
  // always in the middle.
  Widget _button(BuildContext context, ValueListenable<double>? atEdge) {
    final look = GlassTheme.resolveStyle(
      context,
      style,
      GlassSwipeActions._defaultsOf(context),
    );
    final action = details.action;
    final maxHeight = GlassSwipeActions._maxHeightOf(details.actions);
    final fill = GlassDynamicColor.resolve(
      action.backgroundColor ??
          (action.destructive
              ? look.destructiveBackgroundColor!
              : look.backgroundColor!),
      context,
    );
    final ownFill =
        action.backgroundColor != null ||
        action.destructive &&
            GlassTheme.colorSchemeOf(context)?.destructive != null &&
            GlassTheme.givenStyle(context, style)?.foregroundColor == null;
    final foreground = GlassDynamicColor.resolve(
      action.foregroundColor ??
          (ownFill
              ? GlassTheme.contentColorOf(context)(fill)
              : look.foregroundColor!),
      context,
    );
    final icon = action.icon;
    final kind = _kindOf(action);
    final scale = GlassTextScale.of(
      context,
      max: GlassSwipeActions._maxTitleScale,
      role: GlassTextRole.footnote,
    );
    final title = look.textStyle!;
    Widget text(Color color) => scale.apply(
      Text(
        action.title,
        maxLines: 1,
        softWrap: false,
        style: scale.resolve(title.copyWith(color: color)).alone,
      ),
    );
    Widget glyph(double width, double size) => SizedBox(
      width: width,
      child: Center(
        child: IconTheme.merge(
          data: IconThemeData(color: foreground, size: size),
          child: icon!,
        ),
      ),
    );
    final squared = maxHeight == GlassSwipeActions._maxTitledHeight;
    Widget pill({required double inset, required Widget label}) => _pill(
      look,
      fill: fill,
      squared: squared,
      inset: inset,
      atEdge: atEdge,
      label: label,
    );
    final iconSize = GlassSwipeActions._iconGlyphAt(
      GlassTextRole.body.sizeFor(GlassTextScale.of(context).scaler),
    );
    final alone = icon == null
        ? null
        : pill(
            inset:
                _stretchedIconInset -
                (GlassSwipeActions._iconWidth - iconSize) / 2,
            // A row shorter than the text size makes it holds a smaller icon.
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: glyph(GlassSwipeActions._iconWidth, iconSize),
            ),
          );
    return _ActionLayout(
      kind: kind,
      maxHeight: maxHeight,
      stacks: details.actions.every(
        (action) => _kindOf(action) == _ActionKind.iconAndTitle,
      ),
      compact: details.compact,
      stretched: atEdge,
      children: [
        if (kind != _ActionKind.icon)
          pill(
            inset: _stretchedInset,
            label: icon == null
                ? text(foreground)
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      glyph(GlassSwipeActions._iconRoom, 17),
                      const SizedBox(width: GlassSwipeActions._iconGap),
                      text(foreground),
                    ],
                  ),
          ),
        ?alone,
        if (kind == _ActionKind.iconAndTitle)
          text(GlassTheme.colorsOf(context).secondaryLabel),
      ],
    );
  }

  Widget _pill(
    GlassSwipeActionsStyle look, {
    required Color fill,
    required bool squared,
    required double inset,
    required ValueListenable<double>? atEdge,
    required Widget label,
  }) {
    final radius = BorderRadius.all(
      Radius.circular(squared ? 16 : GlassSwipeActions._capsule),
    );
    final leading = details.side == GlassSwipeSide.leading;
    const middle = EdgeInsetsDirectional.symmetric(
      horizontal: GlassSwipeActions._titlePadding,
    );
    final edge = leading
        ? EdgeInsetsDirectional.only(end: inset)
        : EdgeInsetsDirectional.only(start: inset);
    final placed = MotionDriven(
      template: () {
        final share = atEdge?.value ?? 0;
        return OverflowBox(
          alignment: AlignmentDirectional(leading ? share : -share, 0),
          minWidth: 0,
          maxWidth: double.infinity,
          child: Padding(
            padding: EdgeInsetsDirectional.lerp(middle, edge, share)!,
          ),
        );
      },
      child: label,
    );
    return ClipRRect(
      borderRadius: radius,
      child: ColoredBox(
        color: fill,
        child: GlassHighlightPaint(
          statesListenable: details.statesListenable,
          focusColor: look.focusColor,
          hoverColor: look.hoverColor,
          shape: LiquidRoundedRectangle(radius: radius.topLeft.x),
          inside: true,
          wash: true,
          child: Center(child: placed),
        ),
      ),
    );
  }
}

/// Has the content of a destructive action go to its edge toward the row as a
/// full swipe stretches the action, and back ([SwipeContentMotion]).
class const _ContentAtEdge({
  required final ValueListenable<bool> atEdge,
  required final Widget Function(
    BuildContext context,
    ValueListenable<double> share,
  )
  builder,
}) extends StatefulWidget {
  @override
  State<_ContentAtEdge> createState() => _ContentAtEdgeState();
}

class _ContentAtEdgeState() extends State<_ContentAtEdge> {
  late final _motion = SwipeContentMotion(clock: MotionClockScope.of(context));
  late final _share = _motion.select((m) => m.atEdge);
  bool _stood = false;

  @override
  void initState() {
    super.initState();
    widget.atEdge.addListener(_turn);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_stood) return;
    _stood = true;
    _motion.stand(_motion.clock.now, atEdge: widget.atEdge.value);
  }

  @override
  void didUpdateWidget(_ContentAtEdge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.atEdge, widget.atEdge)) return;
    oldWidget.atEdge.removeListener(_turn);
    widget.atEdge.addListener(_turn);
    _turn();
  }

  @override
  void dispose() {
    widget.atEdge.removeListener(_turn);
    super.dispose();
  }

  void _turn() => _motion.turn(_motion.clock.now, atEdge: widget.atEdge.value);

  @override
  Widget build(BuildContext context) => MotionScope(
    motion: _motion,
    child: Builder(builder: (context) => widget.builder(context, _share)),
  );
}

/// Stands an action's button in its room as iOS 27.2 does: the button
/// beside its title, as tall as the room up to [maxHeight] and centered on
/// it; an icon alone 60 wide, or 50 once the button is capped at 50; the
/// title dropped where the side is [compact] or the title is taller than
/// the button (or 50); and, where the side [stacks], the strip is 60 tall
/// or more and the room leaves the button 30 under the title and its gap,
/// the icon alone in a capsule as tall as that up to 50 (60 wide, a 50
/// circle at 50) with the title 4 below, the two centered on the room; a
/// room wider than that leaves the button its width unless the action is
/// [stretched].
///
/// Its children: the button beside its title (none for an icon alone), the
/// button with the icon alone (none for a title alone), and the title
/// beneath (only with both).
class const _ActionLayout({
  required final _ActionKind kind,
  required final double maxHeight,
  required final bool stacks,
  required final ValueListenable<bool> compact,

  /// How far a full swipe has taken the content of the action it stretches to
  /// its edge toward the row, a destructive one's: an icon over its title takes
  /// the room and the title fades with it.
  required final ValueListenable<double>? stretched,
  required super.children,
}) extends MultiChildRenderObjectWidget {
  @override
  MultiChildRenderObjectElement createElement() => _ActionLayoutElement(this);

  @override
  _RenderActionLayout createRenderObject(BuildContext context) =>
      _RenderActionLayout(
        kind: kind,
        maxHeight: maxHeight,
        stacks: stacks,
        compact: compact,
        stretched: stretched,
      )..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderActionLayout renderObject,
  ) {
    renderObject
      ..kind = kind
      ..maxHeight = maxHeight
      ..stacks = stacks
      ..compact = compact
      ..stretched = stretched
      ..following = followsMotion(context);
  }
}

// What the layout does not stand is offstage to finders, as an
// IndexedStack's hidden children are.
class _ActionLayoutElement(_ActionLayout super.widget)
    extends MultiChildRenderObjectElement {
  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    final layout = renderObject as _RenderActionLayout;
    var index = 0;
    for (final child in children) {
      if (layout.shows(index)) visitor(child);
      index++;
    }
  }
}

class _ActionLayoutParentData() extends ContainerBoxParentData<RenderBox> {}

class _RenderActionLayout({
  required var _ActionKind _kind,
  required var double _maxHeight,
  required var bool _stacks,
  required var ValueListenable<bool> _compact,
  required var ValueListenable<double>? _stretched,
}) extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ActionLayoutParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ActionLayoutParentData>,
        RenderMotionFollowMixin {
  this {
    _hear();
  }

  /// The least strip, and the least button under a title and its gap, that
  /// stand a title beneath its icon; the gap; the widths of an icon alone
  /// and of one capped at [_circle], the button height that caps it.
  static const double _stackedStrip = 60;
  static const double _stackedButton = 30;
  static const double _stackedGap = 4;
  static const double _iconAlone = 60;
  static const double _circle = 50;

  /// How much shorter the strip's room is than the strip.
  static const double _roomInset = 8;

  _ActionKind get kind => _kind;
  set kind(_ActionKind value) {
    if (value == _kind) return;
    _kind = value;
    markNeedsLayout();
  }

  double get maxHeight => _maxHeight;
  set maxHeight(double value) {
    if (value == _maxHeight) return;
    _maxHeight = value;
    markNeedsLayout();
  }

  bool get stacks => _stacks;
  set stacks(bool value) {
    if (value == _stacks) return;
    _stacks = value;
    markNeedsLayout();
  }

  // Heard as a plain listener, muted ticker or not: the row writes it as it
  // lays out, before it lays this out.
  ValueListenable<bool> get compact => _compact;
  set compact(ValueListenable<bool> value) {
    if (identical(value, _compact)) return;
    if (attached) {
      _compact.removeRenderListener(markNeedsLayout);
      value.addRenderListener(markNeedsLayout);
    }
    _compact = value;
    markNeedsLayout();
  }

  ValueListenable<double>? get stretched => _stretched;
  set stretched(ValueListenable<double>? value) {
    if (identical(value, _stretched)) return;
    _stretched = value;
    _hear();
    markNeedsLayout();
  }

  void _hear() => motionFollow.hear([
    if (_stretched case final stretched?) (stretched, markNeedsLayout),
  ]);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _compact.addRenderListener(markNeedsLayout);
  }

  @override
  void detach() {
    _compact.removeRenderListener(markNeedsLayout);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ActionLayoutParentData) {
      child.parentData = _ActionLayoutParentData();
    }
  }

  RenderBox? get _beside => _kind == _ActionKind.icon ? null : firstChild;

  RenderBox? get _alone => switch (_kind) {
    _ActionKind.title => null,
    _ActionKind.icon => firstChild,
    _ActionKind.iconAndTitle => childAfter(firstChild!),
  };

  RenderBox? get _title => _kind == _ActionKind.iconAndTitle ? lastChild : null;

  // The button and, where it stands beneath, the title at the last layout.
  RenderBox? _button;
  bool _stacked = false;

  /// Whether child [index] stands.
  bool shows(int index) {
    final button = _button;
    if (button == null) return false;
    var child = firstChild;
    for (var i = 0; i < index && child != null; i++) {
      child = childAfter(child);
    }
    return identical(child, button) || (_stacked && identical(child, _title));
  }

  double get _titleHeight =>
      _title?.getMaxIntrinsicHeight(double.infinity) ?? 0;
  double get _titleWidth => _title?.getMaxIntrinsicWidth(double.infinity) ?? 0;

  // The button's height beside its title in a room [room] tall.
  double _besideHeight(double room) => math.min(room, _maxHeight);

  // The width of an icon alone beside a button [height] tall.
  double _aloneWidth(double height) =>
      _maxHeight == _circle && height >= _circle ? _circle : _iconAlone;

  // The height of the button over a title beneath, or null where the title
  // does not stand beneath in a room [room] tall.
  double? _stackedHeight(double room) {
    if (!_stacks || _kind != _ActionKind.iconAndTitle) return null;
    final left = room - _titleHeight - _stackedGap;
    if (room + _roomInset < _stackedStrip || left < _stackedButton) return null;
    return math.min(_circle, left);
  }

  double _stackedWidth(double height) =>
      height >= _circle ? _circle : _iconAlone;

  @override
  double computeMaxIntrinsicWidth(double height) {
    if (_stackedHeight(height) case final stacked?) {
      return math.max(_titleWidth, _stackedWidth(stacked));
    }
    return switch (_kind) {
      _ActionKind.icon => _aloneWidth(_besideHeight(height)),
      _ => _beside!.getMaxIntrinsicWidth(height),
    };
  }

  @override
  double computeMinIntrinsicWidth(double height) {
    if (_stackedHeight(height) != null || _kind != _ActionKind.iconAndTitle) {
      return computeMaxIntrinsicWidth(height);
    }
    return _aloneWidth(_besideHeight(height));
  }

  @override
  double computeMinIntrinsicHeight(double width) => 0;

  @override
  double computeMaxIntrinsicHeight(double width) => 0;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.smallest;

  @override
  void performLayout() {
    size = constraints.smallest;
    final room = size.height;
    final title = _title;
    title?.layout(const BoxConstraints(), parentUsesSize: true);
    final stacked = _stackedHeight(room);
    _stacked = stacked != null;
    final RenderBox button;
    final double width;
    final double height;
    if (stacked != null) {
      final whole = _stackedWidth(stacked);
      final column = stacked + _stackedGap + title!.size.height;
      final top = (room - column) / 2;
      button = _alone!;
      height = stacked;
      width = lerpDouble(
        math.min(size.width, whole),
        size.width,
        _stretched?.value ?? 0,
      )!;
      _at(
        title,
        Offset(
          (size.width - title.size.width) / 2,
          top + stacked + _stackedGap,
        ),
      );
      button.layout(BoxConstraints.tightFor(width: width, height: height));
      _at(button, Offset((size.width - width) / 2, top));
    } else {
      height = _besideHeight(room);
      width = size.width;
      final dropsTitle =
          _kind == _ActionKind.icon ||
          (_kind == _ActionKind.iconAndTitle &&
              (_compact.value || _titleHeight > math.min(height, _circle)));
      button = dropsTitle ? _alone! : _beside!;
      button.layout(BoxConstraints.tightFor(width: width, height: height));
      _at(button, Offset(0, (room - height) / 2));
    }
    _button = button;
  }

  void _at(RenderBox child, Offset offset) =>
      (child.parentData! as _ActionLayoutParentData).offset = offset;

  Offset _of(RenderBox child) =>
      (child.parentData! as _ActionLayoutParentData).offset;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final button = _button;
    if (button == null) return false;
    return result.addWithPaintOffset(
      offset: _of(button),
      position: position,
      hitTest: (result, local) => button.hitTest(result, position: local),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final button = _button;
    if (button == null) return;
    context.paintChild(button, offset + _of(button));
    final title = _title;
    final left = 1 - (_stretched?.value ?? 0);
    if (!_stacked || title == null || left <= 0) return;
    void paintTitle(PaintingContext context, Offset offset) =>
        title.size.width <= size.width
        ? context.paintChild(title, offset + _of(title))
        : context.pushClipRect(
            needsCompositing,
            offset,
            Offset.zero & size,
            (context, offset) => context.paintChild(title, offset + _of(title)),
          );
    left >= 1
        ? paintTitle(context, offset)
        : context.pushOpacity(offset, (left * 255).round(), paintTitle);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _of(child);
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_button case final button?) visitor(button);
  }
}
