import 'dart:math' as math;

import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/src/motions/menu_layout.dart';
import 'package:apple_liquid_glass/src/motions/menu_motion.dart';
import 'package:apple_liquid_glass/src/motions/menu_tuning.dart';
import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

/// How the page under an open menu dims: black, alpha only, on a spring
/// of its own that starts a delay after the menu's open or close.
///
/// The dim's springs are the menu's presentation: a context menu's content
/// moves on them too, between its dismissed layout and its frame.
@immutable
class MenuDim {
  /// Creates a dim from explicit values.
  const MenuDim({
    required this.openSpring,
    required this.openDelay,
    required this.closeSpring,
    required this.closeDelay,
  });

  /// The spring the dim comes in on.
  final Spring openSpring;

  /// Seconds from the menu's open to the dim's.
  final double openDelay;

  /// The spring the dim goes on; the menu's glass fades on it too as the
  /// menu closes.
  final Spring closeSpring;

  /// Seconds from the menu's close to the dim's.
  final double closeDelay;

  /// The dim of an iOS 27 context menu: in on a response of 0.32 s at damping
  /// 0.8, out on 0.35 s at 0.85.
  ///
  /// From UIKit's code: the springs, which UIKit presents and dismisses a
  /// menu on (context-menu passport, "Dismiss without Reduce Motion, preview
  /// tap, accessory"). Measured on an iPhone 16 Pro: the delays
  /// (context-menu passport, "Spec").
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
class MenuReducedMotion {
  /// Creates a reduced motion from explicit values.
  const MenuReducedMotion({
    required this.close,
    this.open,
    this.closeSlide = 0,
  });

  /// The spring the menu fades in on in place, or null for a menu whose
  /// open keeps its morph under Reduce Motion.
  final Spring? open;

  /// The spring the menu fades out on in place.
  final Spring close;

  /// How far, in points, the fading menu slides toward its source as it
  /// closes: its frame moves by this times how far it has faded.
  final double closeSlide;

  /// A menu out of a bar item or a button: the menu and its source
  /// cross-fade in place, no frame moving, both ways on one critically
  /// damped spring of response 0.4 s, which the source fades on too.
  ///
  /// From UIKit's code, which gives every menu presentation this spring
  /// under Reduce Motion (context-menu passport, "Dismiss without Reduce
  /// Motion, preview tap, accessory"). NEAR: the iOS 27.2 simulator's open
  /// fits a critically damped 0.49 s spring starting about 0.15 s after the
  /// call, and its close 0.43 s at damping 0.96.
  static const tap = MenuReducedMotion(
    open: Spring.response(0.4),
    close: Spring.response(0.4),
  );

  /// A context menu: its open keeps the morph out of the held view, and its
  /// close fades the menu and slides it 23.4 points toward its preview on one
  /// critically damped spring of response 0.35 s, with no scale.
  ///
  /// Fitted to the iOS 27.2 simulator. NEAR: the slide was read on one
  /// 188 point menu above its preview, where toward the preview is also
  /// down; whether it follows the menu's height is unknown.
  static const context = MenuReducedMotion(
    close: Spring.response(0.35),
    closeSlide: 23.4,
  );
}

/// The fusion of a liquid morph's two shapes over its turns.
///
/// UIKit's menu out of a button and its zoom out of a glass view run the
/// same liquid morph: every open and every close starts its own envelope
/// ([MenuTuning.fusionEnvelope]), and the fusion radius is the
/// largest envelope still running, limited to
/// [MenuTuning.fusionRadius], so a reversal never makes it jump.
class FusionTurns {
  /// Fuses with [tuning]'s envelope.
  FusionTurns(this.tuning);

  /// The envelope every turn follows.
  final MenuTuning tuning;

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
/// menu attaches to the lifted preview of the held view and grows out of a
/// blob at the held view's center, on glass of its own.
///
/// [MenuMotion.placeAttached] places the menu beside [preview], and
/// [MenuMotion.previewShift] is how far the preview moves to fit.
///
/// See also:
///
///  * [MenuSource], what a button's menu grows out of instead.
///  * `GlassContextMenu`, the widget that holds the preview.
@immutable
class MenuAttachment {
  /// Creates an attachment to the lifted [preview] of the view [held].
  const MenuAttachment({
    required this.held,
    required this.preview,
    this.accessory = 0,
    this.gap = measuredGap,
    this.margin = MenuTuning.contextMargin,
  });

  /// The held view's frame at rest, in the menu's coordinates; the menu
  /// grows out of its center.
  final Rect held;

  /// The lifted preview's frame before any shift, in the menu's
  /// coordinates.
  final Rect preview;

  /// The extent above the preview taken by an accessory and its gap, which
  /// shifts with the preview and must stay inside the safe area too.
  final double accessory;

  /// The space between the preview and the menu.
  final double gap;

  /// The distance the preview and the menu keep from the safe area's edges.
  final double margin;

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

  /// The space UIKit leaves between an open preview and its menu, in points.
  ///
  /// Measured on an iPhone 16 Pro (context-menu passport, "Spec").
  static const double measuredGap = 16;

  /// The share of the held view a context menu grows out of.
  ///
  /// Fitted to the menu morph on an iPhone 16 Pro (context-menu passport,
  /// "Spec").
  static const double measuredBlobScale = 0.4;

  /// The blob a context menu of [menuHeight] grows out of and retracts into
  /// for a held view of [held] size, centered on the held view:
  /// [measuredBlobScale] of the held view's shorter side tall and of its
  /// width, at most that share of the menu's height, wide.
  ///
  /// Fitted to an iPhone 16 Pro's menu morph at its smallest (context-menu
  /// passport, "Spec"); the width cap was measured under a 208 point menu,
  /// the only menu height recorded.
  static Size blobSize(Size held, double menuHeight) => Size(
    measuredBlobScale * math.min(held.width, menuHeight),
    measuredBlobScale * held.shortestSide,
  );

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
}

/// One of the two shapes a menu morph is drawn from.
///
/// [rect] is the visible frame, already scaled; [localSize] is the frame
/// before the uniform [scale], which is the size content is laid out in.
///
/// See also:
///
///  * `MenuMotion`, which gives the two of a morph.
class MenuBlob {
  /// Creates a blob.
  const MenuBlob({
    required this.rect,
    required this.radius,
    required this.scale,
    required this.localSize,
  });

  /// The visible frame.
  final Rect rect;

  /// The visible corner radius.
  final double radius;

  /// The uniform scale from [localSize] to [rect].
  final double scale;

  /// The frame before scaling.
  final Size localSize;

  /// The visible shape as a rounded rectangle.
  RRect get rrect => RRect.fromRectAndRadius(rect, Radius.circular(radius));

  /// The frame before scaling, centered on the visible one.
  Rect get localRect => Rect.fromCenter(
    center: rect.center,
    width: localSize.width,
    height: localSize.height,
  );
}

/// Where a point lies on an open menu, as a touch that lands there finds
/// it ([MenuMotion.areaAt]).
enum MenuArea {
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
class MenuCard {
  /// Creates a card.
  const MenuCard({
    required this.layout,
    required this.rect,
    required this.scale,
    required this.rowOpacity,
    required this.progress,
    this.contentTop = 0,
    this.rowsOpacity = 1,
    this.platterOpacity = 1,
    this.headerBold = 1,
    this.chevronTurn = 1,
    this.closeOpacity = 1,
    this.backing = false,
    this.source,
  });

  /// The content of the card.
  final MenuLayout layout;

  /// The frame of the card in the menu's content coordinates, before
  /// [scale].
  final Rect rect;

  /// The scale of the card about the top center of the menu content.
  final double scale;

  /// The opacity of the card's rows; cards under an open card dim.
  final double rowOpacity;

  /// How far the card has grown out of its row, 1 for the root list.
  final double progress;

  /// The top of the card's content in the coordinates of [rect]: the
  /// content rides the row the card grew out of, so the header lies on
  /// that row while the card is small and the card hands it back to the
  /// row without a jump.
  final double contentTop;

  /// The opacity of the card's rows other than its header.
  final double rowsOpacity;

  /// The opacity of the card's platter.
  final double platterOpacity;

  /// How bold the header title is, 0 the row's weight and 1 the header's.
  final double headerBold;

  /// How far the header chevron has turned, 0 pointing at the trailing
  /// edge like the row's and 1 pointing down.
  final double chevronTurn;

  /// The opacity of the whole card while the menu closes, 1 otherwise.
  final double closeOpacity;

  /// Whether the card is on its way back into its row.
  final bool backing;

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

  /// The target of the card below that opened this one, null for the root list.
  ///
  /// Its header stands in for that row while the card shows.
  final int? source;
}

/// What a menu grows out of, in an overlay's coordinates.
///
/// See also:
///
///  * [MenuCapsuleSource], a whole capsule of a bar as the source.
///  * [MenuAttachment], the lifted preview a context menu grows beside.
class MenuSource {
  /// A button: [rect] morphs, takes the touches, and places the menu, which
  /// grows from its center.
  ///
  /// [height] is the height the menu's first blob derives from, [rect]'s by
  /// default; [radius] is the corner radius of the shape, a capsule's by
  /// default.
  MenuSource(Rect rect, {double? height, this.radius})
    : shape = rect,
      body = rect,
      origin = rect.center,
      height = height ?? rect.height;

  MenuSource._capsule({
    required this.shape,
    required this.body,
    required this.origin,
    required this.height,
  }) : radius = null;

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
}

/// A capsule of a bar: all of it morphs and shrinks to a square, while the
/// menu grows out of the tapped item and lands where the capsule says, not
/// where the item does.
///
/// Measured on an iPhone 16 Pro (menu-button passport, "What morphs, and
/// where it lands").
final class MenuCapsuleSource extends MenuSource {
  /// The capsule's [capsule] rect with its tapped [item]'s slot in it.
  ///
  /// [alone] says that the item is the only one in the capsule.
  MenuCapsuleSource({
    required Rect capsule,
    required Rect item,
    required super.height,
    required this.alone,
  }) : super._capsule(shape: capsule, body: item, origin: item.center);

  /// Whether the tapped item is the only one in the capsule.
  final bool alone;
}
