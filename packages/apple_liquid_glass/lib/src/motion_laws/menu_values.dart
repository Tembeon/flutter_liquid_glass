import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_layout.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_tuning.dart';
import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

export 'package:apple_liquid_glass/foundation.dart' show GlassOutline;

/// How the page under an open menu dims: black, alpha only, on a spring
/// of its own that starts a delay after the menu's open or close.
@immutable
class const MenuDim({
  /// The spring the dim comes in on.
  required final Spring openSpring,

  /// Seconds from the menu's open to the dim's.
  required final double openDelay,

  /// The spring the dim goes on.
  required final Spring closeSpring,

  /// Seconds from the menu's close to the dim's.
  required final double closeDelay,
}) {
  /// Creates a dim from explicit values.
  this;

  /// The dim of an iOS 27 context menu: in on a response of 0.32 s at damping
  /// 0.8, out on 0.35 s at 0.85.
  ///
  /// Measured: the springs, which UIKit presents and dismisses a menu on
  /// (context-menu passport, "Dismiss without Reduce Motion, preview tap,
  /// accessory"). Measured on an iPhone 16 Pro: the delays (context-menu
  /// passport, "Spec").
  static const context = MenuDim(
    openSpring: Spring.response(0.32, dampingRatio: 0.8),
    openDelay: 0.0145,
    closeSpring: Spring.response(0.35, dampingRatio: 0.85),
    closeDelay: 0.0125,
  );
}

/// How a menu moves under Reduce Motion: it stands at its own frame, at
/// full size, and fades there instead of morphing out of its source or
/// back into it.
@immutable
class const MenuReducedMotion({
  /// The spring a menu fades out on in place, and its source under a menu that
  /// opens.
  required final Spring close,

  /// The spring a menu fades in on in place, and its source under a menu that
  /// closes; null for a menu whose open keeps its morph under Reduce Motion.
  final Spring? open,

  /// Whether the menu slides toward its preview as it fades out, by the space
  /// between the two ([MenuAttachment.gap]) in all.
  final bool closesGap = false,
}) {
  /// Creates a reduced motion from explicit values.
  this;

  /// A menu out of a bar item or a button: the menu and its source
  /// cross-fade in place, no frame moving, on two critically damped springs
  /// that set out together. What comes in does so on a response of 0.5 s, as
  /// the square of its progress; what goes, on one of 0.4 s, the source as the
  /// square of what is left of it and the menu evenly.
  ///
  /// Measured on the iOS 27.3 simulator, a bar item's menu and a button's.
  static const tap = MenuReducedMotion(
    open: Spring.response(0.5),
    close: Spring.response(0.4),
  );

  /// A context menu: its open keeps the morph out of the held view, and its
  /// close fades the menu evenly and slides it over the space to its preview
  /// on one critically damped spring of response 0.4 s, with no scale.
  ///
  /// Measured on the iOS 27.3 simulator, with menus of several heights above
  /// and below the lifted view and an app's own preview.
  static const context = MenuReducedMotion(
    close: Spring.response(0.4),
    closesGap: true,
  );
}

/// The fusion of a liquid morph's two shapes over its turns.
///
/// UIKit's menu out of a button and its zoom out of a glass view run the
/// same liquid morph: every open and every close starts its own envelope
/// ([MenuTuning.fusionEnvelope]), and the fusion radius is the
/// largest envelope still running, limited to
/// [MenuTuning.fusionRadius], so a reversal never makes it jump.
class FusionTurns(
  /// The envelope every turn follows.
  final MenuTuning tuning,
) {
  /// Fuses with [tuning]'s envelope.
  this;

  final List<({double start, bool opening})> _turns = [];

  /// Starts the envelope of an open, or a close when [opening] is false,
  /// at time [t].
  void start(double t, {required bool opening}) =>
      _turns.add((start: t, opening: opening));

  /// The fusion radius at time [t].
  double radiusAt(double t) {
    var radius = 0.0;
    for (final turn in _turns) {
      radius = math.max(
        radius,
        tuning.fusionEnvelope(t - turn.start, opening: turn.opening),
      );
    }
    if (radius < tuning.fusionCutoff) return 0;
    return math.min(radius, tuning.fusionRadius);
  }

  /// Drops every envelope.
  void clear() => _turns.clear();

  /// Whether every envelope has ended by time [t]; the ended ones are
  /// dropped.
  bool endedAt(double t) {
    _turns.removeWhere(
      (({double start, bool opening}) turn) =>
          tuning.fusionEnded(t - turn.start, opening: turn.opening),
    );
    return _turns.isEmpty;
  }
}

/// Where a context menu stands and what it grows out of: UIKit's context
/// menu attaches to the lifted preview of the held view and grows out of
/// the held view's center, on glass of its own.
///
/// [MenuMotion.placeAttached] places the menu beside [preview], and
/// [MenuMotion.previewShift] is how far the preview moves to fit.
///
/// See also:
///
///  * [MenuSource], what a button's menu grows out of instead.
///  * `GlassContextMenu`, the widget that holds the preview.
@immutable
final class const MenuAttachment({
  /// The held view's frame at rest, in the menu's coordinates; the menu
  /// grows out of its center.
  required final Rect held,

  /// The lifted preview's frame before any shift, in the menu's
  /// coordinates.
  required final Rect preview,

  /// The extent above the preview taken by an accessory and its gap, 0 for a
  /// preview without one, which shifts with the preview and must stay inside
  /// the safe area too: the menu then stands below the preview.
  final double accessory = 0,

  /// The space between the preview and the menu.
  final double gap = MenuTuning.contextGap,

  /// The distance the preview and the menu keep from the safe area's edges.
  final double margin = MenuTuning.contextMargin,
}) {
  /// Creates an attachment to the lifted [preview] of the view [held].
  this;

  /// Fits the preferred preview uniformly inside the safe area's margins.
  ///
  /// Measured on the iOS 27 simulator (context-menu passport, "Viewport
  /// fitting").
  static Size fitPreview({
    required Size preferred,
    required Size bounds,
    EdgeInsets padding = EdgeInsets.zero,
    double accessory = 0,
    double margin = MenuTuning.contextMargin,
  }) {
    if (preferred.isEmpty) return preferred;
    final width = math.max<double>(
      0,
      bounds.width - padding.horizontal - margin * 2,
    );
    final height = math.max<double>(
      0,
      bounds.height - padding.vertical - margin * 2 - accessory,
    );
    final scale = math.min<double>(
      1,
      math.min(width / preferred.width, height / preferred.height),
    );
    return preferred * scale;
  }

  /// The scale a context menu's shape grows from, on top of turning from the
  /// held view's size ([originSize]) into its own.
  ///
  /// Measured (context-menu passport, "The morph under the finger").
  static const double originScale = 0.4;

  /// The size a context menu of [menu] size grows out of and retracts into
  /// for a held view of [held] size, before [originScale]: the held view's
  /// own, no wider than the menu's shorter side and no taller than wide.
  ///
  /// Measured with held views from 80 by 80 to 370 by 52 points and menus of
  /// one, three and six rows (context-menu passport, "The morph under the
  /// finger").
  static Size originSize(Size held, Size menu) {
    final width = math.min(held.width, menu.shortestSide);
    return Size(width, math.min(held.height, width));
  }

  @override
  bool operator ==(Object other) =>
      other is MenuAttachment &&
      other.held == held &&
      other.preview == preview &&
      other.accessory == accessory &&
      other.gap == gap &&
      other.margin == margin;

  @override
  int get hashCode => Object.hash(held, preview, accessory, gap, margin);

  @override
  String toString() =>
      'MenuAttachment(held: $held, preview: $preview, accessory: $accessory, '
      'gap: $gap, margin: $margin)';
}

/// One of the two shapes a menu morph is drawn from.
///
/// [rect] is the visible frame, already scaled; [localSize] is the frame
/// before the uniform [scale], which is the size content is laid out in.
///
/// See also:
///
///  * `MenuMotion`, which gives the two of a morph.
@immutable
final class const MenuBlob({
  /// The visible frame.
  required final Rect rect,

  /// The visible corner radius.
  required final double radius,

  /// The uniform scale from [localSize] to [rect].
  required final double scale,

  /// The frame before scaling.
  required final Size localSize,
}) {
  /// Creates a blob.
  this;

  /// The visible shape as a rounded rectangle.
  RRect get rrect => RRect.fromRectAndRadius(rect, Radius.circular(radius));

  /// The frame before scaling, centered on the visible one.
  Rect get localRect => Rect.fromCenter(
    center: rect.center,
    width: localSize.width,
    height: localSize.height,
  );

  @override
  bool operator ==(Object other) =>
      other is MenuBlob &&
      other.rect == rect &&
      other.radius == radius &&
      other.scale == scale &&
      other.localSize == localSize;

  @override
  int get hashCode => Object.hash(rect, radius, scale, localSize);

  @override
  String toString() =>
      'MenuBlob(rect: $rect, radius: $radius, scale: $scale, '
      'localSize: $localSize)';
}

/// Where a point lies on an open menu, as a touch that lands there finds
/// it ([MenuMotion.areaAt]).
enum MenuArea() {
  /// The top card's list: its rows, its headers and the gaps between its
  /// sections, which a finger slides over.
  list,

  /// A free-form row of the top card, whose own content takes the touch.
  widgetRow,

  /// The list showing beside the top submenu card.
  beside,

  /// Off the menu.
  off,
}

/// One card of a menu as drawn at the time the motion was last advanced
/// to: the root list is card 0, each open submenu stacks one more.
///
/// See also:
///
///  * `MenuLayout`, the content of a card.
///  * `MenuMotion`, which moves the cards.
@immutable
final class const MenuCard({
  /// The content of the card.
  required final MenuLayout layout,

  /// The frame of the card in the menu's content coordinates, before
  /// [scale].
  required final Rect rect,

  /// The scale of the card about the top center of the menu content.
  required final double scale,

  /// The opacity of the card's rows; cards under an open card dim.
  required final double rowOpacity,

  /// How far the card has grown out of its row, 1 for the root list.
  required final double progress,

  /// The top of the card's content in the coordinates of [rect]: the
  /// content rides the row the card grew out of, so the header lies on
  /// that row while the card is small and the card hands it back to the
  /// row without a jump.
  final double contentTop = 0,

  /// The opacity of the card's rows other than its header.
  final double rowsOpacity = 1,

  /// The opacity of the card's platter.
  final double platterOpacity = 1,

  /// How bold the header title is, 0 the row's weight and 1 the header's.
  final double headerBold = 1,

  /// How far the header chevron has turned, 0 pointing at the trailing
  /// edge like the row's and 1 pointing down.
  final double chevronTurn = 1,

  /// The opacity of the whole card while the menu closes, 1 otherwise.
  final double closeOpacity = 1,

  /// Whether the card is on its way back into its row.
  final bool backing = false,

  /// The target of the card below that opened this one, null for the root list.
  ///
  /// Its header stands in for that row while the card shows.
  final int? source,
}) {
  /// Creates a card.
  this;

  /// The opacity the card's rows other than its header draw at: theirs,
  /// the card's and the close's together, within 0 and 1 where the
  /// springs overshoot.
  double get shownRowsOpacity =>
      (rowsOpacity * rowOpacity * closeOpacity).clamp(0.0, 1.0);

  /// [rowOpacity] within 0 and 1, as the root list's rows draw at it.
  double get shownRowOpacity => rowOpacity.clamp(0.0, 1.0);

  /// The opacity the card's header draws at: the card's and the close's
  /// together, within 0 and 1.
  double get shownHeaderOpacity => (rowOpacity * closeOpacity).clamp(0.0, 1.0);

  /// [headerBold] within 0 and 1.
  double get shownHeaderBold => headerBold.clamp(0.0, 1.0);

  /// [chevronTurn] within 0 and 1.
  double get shownChevronTurn => chevronTurn.clamp(0.0, 1.0);

  /// [platterOpacity] within 0 and 1.
  double get shownPlatterOpacity => platterOpacity.clamp(0.0, 1.0);

  @override
  bool operator ==(Object other) =>
      other is MenuCard &&
      other.layout == layout &&
      other.rect == rect &&
      other.scale == scale &&
      other.rowOpacity == rowOpacity &&
      other.progress == progress &&
      other.contentTop == contentTop &&
      other.rowsOpacity == rowsOpacity &&
      other.platterOpacity == platterOpacity &&
      other.headerBold == headerBold &&
      other.chevronTurn == chevronTurn &&
      other.closeOpacity == closeOpacity &&
      other.backing == backing &&
      other.source == source;

  @override
  int get hashCode => Object.hash(
    layout,
    rect,
    scale,
    rowOpacity,
    progress,
    contentTop,
    rowsOpacity,
    platterOpacity,
    headerBold,
    chevronTurn,
    closeOpacity,
    backing,
    source,
  );

  @override
  String toString() =>
      'MenuCard(rect: $rect, scale: $scale, rowOpacity: $rowOpacity, '
      'progress: $progress, contentTop: $contentTop, '
      'rowsOpacity: $rowsOpacity, platterOpacity: $platterOpacity, '
      'headerBold: $headerBold, chevronTurn: $chevronTurn, '
      'closeOpacity: $closeOpacity, backing: $backing, source: $source, '
      'layout: $layout)';
}

/// What a menu grows out of, in an overlay's coordinates.
///
/// See also:
///
///  * [MenuCapsuleSource], a whole capsule of a bar as the source.
///  * [MenuAttachment], the lifted preview a context menu grows beside.
final class MenuSource {
  /// A button: [rect] morphs, takes the touches, and places the menu, which
  /// grows from its center.
  ///
  /// [height] is the height the menu's first blob derives from, [rect]'s by
  /// default; [radius] is the corner radius of the shape, a capsule's by
  /// default; [laidOutSize] is the size of a button drawn at another than its
  /// own, [rect]'s by default.
  MenuSource(Rect rect, {double? height, this.radius, Size? laidOutSize})
    : shape = rect,
      body = rect,
      origin = rect.center,
      height = height ?? rect.height,
      laidOutSize = laidOutSize ?? rect.size;

  MenuSource._capsule({
    required this.shape,
    required this.body,
    required this.origin,
    required this.height,
    required this.radius,
    required Size? laidOutSize,
  }) : laidOutSize = laidOutSize ?? shape.size;

  /// The shape that morphs.
  final Rect shape;

  /// What a finger presses: the button, or a capsule's tapped item.
  ///
  /// The menu's [MenuTuning.reach] applies to it.
  final Rect body;

  /// Where the menu grows from and closes into.
  final Offset origin;

  /// The height the menu's first blob derives from.
  final double height;

  /// The corner radius of [shape]; null for a capsule's.
  final double? radius;

  /// The size the source is laid out at, whatever [shape] it is drawn at now,
  /// as while it grows into its place or its page scales.
  ///
  /// A press lifts the source by it, as it does the source's own glass: by the
  /// size of a shape that has only begun to grow, it would lift it several
  /// times too far.
  final Size laidOutSize;
}

/// A capsule of a bar: all of it morphs and shrinks to a square, while the
/// menu grows out of the tapped item and lands where the capsule says, not
/// where the item does.
///
/// Measured on an iPhone 16 Pro (menu-button passport, "What morphs, and
/// where it lands"). In the column of an iPhone Duo the menu lands over the
/// column, up to the capsule's side, its end at the tapped item's: measured on
/// the iOS 27.3 simulator.
final class MenuCapsuleSource({
  required Rect capsule,
  required Rect item,
  required super.height,

  /// The corner radius of [capsule], or null for a capsule's own.
  super.radius,

  /// Whether the tapped item is the only one in the capsule.
  required final bool alone,

  /// The way the capsule's bar runs: along a row, or down the column of an
  /// iPhone Duo.
  final Axis axis = Axis.horizontal,
  super.laidOutSize,
}) extends MenuSource {
  /// The capsule's [capsule] rect with its tapped [item]'s slot in it.
  ///
  /// [alone] says that the item is the only one in the capsule.
  this : super._capsule(shape: capsule, body: item, origin: item.center);
}

/// What a menu does with its source as what shows it moves.
@internal
extension MenuSourceCarried on MenuSource {
  /// This source carried along with what showed it as that moved from
  /// [from] to [to]: its rects moved and scaled as [from] onto [to], and its
  /// height and corners scaled with them.
  MenuSource carried(Rect from, Rect to) {
    if (from == to) return this;
    final sx = from.width == 0 ? 1.0 : to.width / from.width;
    final sy = from.height == 0 ? 1.0 : to.height / from.height;
    Offset point(Offset p) => Offset(
      to.left + (p.dx - from.left) * sx,
      to.top + (p.dy - from.top) * sy,
    );
    Rect rect(Rect r) =>
        Rect.fromPoints(point(r.topLeft), point(r.bottomRight));
    final laidOut = Size(laidOutSize.width * sx, laidOutSize.height * sy);
    final radius = switch (this.radius) {
      final radius? => radius * math.min(sx, sy),
      null => null,
    };
    return switch (this) {
      final MenuCapsuleSource capsule => MenuCapsuleSource(
        capsule: rect(shape),
        item: rect(body),
        height: height * sy,
        radius: radius,
        alone: capsule.alone,
        axis: capsule.axis,
        laidOutSize: laidOut,
      ),
      _ => MenuSource(
        rect(shape),
        height: height * sy,
        radius: radius,
        laidOutSize: laidOut,
      ),
    };
  }

  /// This source on its way to what it is by now, [to]: 0 is this one, 1 that
  /// one.
  MenuSource toward(MenuSource to, double share) {
    if (share >= 1) return to;
    final shape = Rect.lerp(this.shape, to.shape, share)!;
    final height = lerpDouble(this.height, to.height, share)!;
    final laidOut = Size.lerp(laidOutSize, to.laidOutSize, share);
    final radius = this.radius == null && to.radius == null
        ? null
        : lerpDouble(
            this.radius ?? this.shape.shortestSide / 2,
            to.radius ?? to.shape.shortestSide / 2,
            share,
          );
    return switch (to) {
      final MenuCapsuleSource capsule => MenuCapsuleSource(
        capsule: shape,
        item: Rect.lerp(body, to.body, share)!,
        height: height,
        radius: radius,
        alone: capsule.alone,
        axis: capsule.axis,
        laidOutSize: laidOut,
      ),
      _ => MenuSource(
        shape,
        height: height,
        radius: radius,
        laidOutSize: laidOut,
      ),
    };
  }
}

/// How a flex moves a frame: the shift of its center and the growth of its
/// width and height.
///
/// See also:
///
///  * [MenuMotion.cardFlex], the flex of a submenu card.
@immutable
final class const MenuFlexShape({
  /// How far the frame's center moves.
  required final Offset shift,

  /// How much wider the frame grows.
  required final double width,

  /// How much taller the frame grows.
  required final double height,
}) {
  /// Creates a flex.
  this;

  @override
  bool operator ==(Object other) =>
      other is MenuFlexShape &&
      other.shift == shift &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(shift, width, height);

  @override
  String toString() => 'MenuFlexShape($shift, $width, $height)';
}

/// Where a menu stands once open ([MenuMotion.place],
/// [MenuMotion.placeAttached]): its frame, whether it opens downward, and
/// how far a context menu's preview moves with it.
@immutable
final class const MenuPlacement({
  /// The menu's final frame.
  required final Rect rect,

  /// Whether the menu opens downward, below its button's top or its
  /// preview.
  required final bool down,

  /// How far the preview moves with a context menu; zero for a button's
  /// menu.
  final Offset shift = Offset.zero,
}) {
  /// Creates a placement.
  this;

  @override
  bool operator ==(Object other) =>
      other is MenuPlacement &&
      other.rect == rect &&
      other.down == down &&
      other.shift == shift;

  @override
  int get hashCode => Object.hash(rect, down, shift);

  @override
  String toString() => 'MenuPlacement($rect, ${down ? 'down' : 'up'}, $shift)';
}

/// The glass body of the root menu in a frame ([MenuMotion.rootBody]): its
/// rounded rect [shape], and the [outline] the menu and its source draw as
/// one, or null when the shape alone is drawn.
@immutable
final class const MenuBody({
  /// The root menu's rounded rect.
  required final RRect shape,

  /// The outline of the menu and its source as one body, or null.
  final GlassOutline? outline,
}) {
  /// Creates a body.
  this;

  @override
  bool operator ==(Object other) =>
      other is MenuBody && other.shape == shape && other.outline == outline;

  @override
  int get hashCode => Object.hash(shape, outline);

  @override
  String toString() => 'MenuBody($shape, $outline)';
}
