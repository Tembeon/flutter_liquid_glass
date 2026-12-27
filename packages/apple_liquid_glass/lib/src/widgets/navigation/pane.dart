import 'dart:math' as math;
import 'dart:ui' show DisplayFeature;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar_supplements.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/reading_parts.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A part of the window that its child lays out in as in a window of its
/// own: what the window takes at an edge the pane reaches stays its child's,
/// and an edge it does not reach takes nothing of it.
///
/// UIKit: the view of a child view controller, whose safe area is the part
/// of the window's that its frame overlaps. SwiftUI: none. Flutter:
/// `MediaQuery.removePadding`, which writes the padding alone.
///
/// ```dart
/// Row(
///   children: [
///     SizedBox(width: 320, child: GlassPane(right: false, child: list)),
///     Expanded(child: GlassPane(left: false, child: detail)),
///   ],
/// )
/// ```
///
/// A pane writes everything its child reads of the box it shows in from one
/// value, so the parts cannot disagree:
/// - The safe area: at a side the pane reaches, the padding and view padding
///   of the box around it, at least [covered]; at a side it does not reach,
///   [covered] alone, and no view inset.
/// - The keyboard: a pane that does not reach the bottom gives its child
///   none ([GlassKeyboard.heightOf] and [GlassKeyboard.of] read 0).
/// - The window ([GlassEnvironment]): the window buttons at a side it reaches
///   along a top it reaches, iPhone Duo's bar column at a side it reaches, and
///   nothing that the hardware covers at another side.
/// - Its bars: their rows start past [covered] and the window buttons, and
///   they keep the navigation bar of the window around the pane, as a split
///   view's columns keep the window's whatever their own width: its size, and
///   along a top the pane reaches the line it stands on. A pane that fills the
///   box around it shows the bars of the page it is on. Any other pane has bars
///   of its own, which the pages beside it do not change; of the panes along
///   the top the leading one shows that page's back button, unless the page
///   has a navigation bar itself.
/// - Its place in the reading order: a screen reader and Tab go through all of
///   it, its bars included, before what stands beside it.
///
/// A pane places nothing: its child stands where the layout around it puts
/// it. A pane made with [GlassPane.new] keeps the size of the box around it;
/// one made with [GlassPane.frame] gives its child the frame's size, and the
/// display features and what the hardware covers in its own coordinates.
///
/// See also:
///
///  * [GlassEnvironmentOverride], which gives a subtree other window facts,
///    such as the size class of a pane's own width, given inside the pane.
///  * [GlassKeyboardInsets], the keyboard in a box's own terms.
///  * `SafeArea`, which pads its child by the safe area instead of passing
///    it on.
class GlassPane extends StatelessWidget {
  /// A pane reaching the sides of the box around it that [left], [top],
  /// [right] and [bottom] say, [covered] at its sides.
  const GlassPane({
    required this.child,
    this.left = true,
    this.top = true,
    this.right = true,
    this.bottom = true,
    this.covered = EdgeInsets.zero,
    super.key,
  }) : frame = null,
       within = null;

  /// A pane laid out at [frame] in a box [within] big: it reaches the sides
  /// of that box which [frame] touches.
  GlassPane.frame(
    Rect this.frame, {
    required Size this.within,
    required this.child,
    this.covered = EdgeInsets.zero,
    super.key,
  }) : left = _reachesStart(frame.left),
       top = _reachesStart(frame.top),
       right = _reachesEnd(frame.right, within.width),
       bottom = _reachesEnd(frame.bottom, within.height);

  /// The part of the window the pane holds.
  final Widget child;

  /// Whether the pane reaches the left side of the box around it.
  final bool left;

  /// Whether the pane reaches the top of the box around it.
  final bool top;

  /// Whether the pane reaches the right side of the box around it.
  final bool right;

  /// Whether the pane reaches the bottom of the box around it.
  final bool bottom;

  /// How far in from the pane's sides something covers it, such as a
  /// sidebar over its leading side: its child's safe area takes at least
  /// that much there, and the rows of its bars start past it.
  final EdgeInsetsGeometry covered;

  /// Where a [GlassPane.frame] stands in the box around it; null in a pane
  /// given its sides.
  final Rect? frame;

  /// The size of the box [frame] is in; null in a pane given its sides.
  final Size? within;

  @override
  Widget build(BuildContext context) {
    final sides = (left: left, top: top, right: right, bottom: bottom);
    return ReadingPart(
      child: _PaneBars(
        sides: sides,
        child: switch ((frame, within)) {
          (final frame?, final within?) => GlassBandPane(
            frame: frame,
            within: within,
            covered: covered,
            child: child,
          ),
          _ => _writePane(
            context,
            sides: sides,
            covered: covered,
            child: child,
          ),
        },
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(FlagProperty('left', value: left, ifFalse: 'left not reached'))
      ..add(FlagProperty('top', value: top, ifFalse: 'top not reached'))
      ..add(FlagProperty('right', value: right, ifFalse: 'right not reached'))
      ..add(
        FlagProperty('bottom', value: bottom, ifFalse: 'bottom not reached'),
      )
      ..add(
        DiagnosticsProperty<EdgeInsetsGeometry>(
          'covered',
          covered,
          defaultValue: EdgeInsets.zero,
        ),
      )
      ..add(DiagnosticsProperty<Rect>('frame', frame, defaultValue: null))
      ..add(DiagnosticsProperty<Size>('within', within, defaultValue: null));
  }
}

/// Gives the bars of a pane that does not fill the box around it bars of their
/// own, in the row of the page's: the one that leads there has what the page's
/// bar would have, its back button first.
class const _PaneBars({
  required final _Sides sides,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_PaneBars> createState() => _PaneBarsState();
}

class _PaneBarsState() extends State<_PaneBars> {
  GlassBarRow? _row;

  @override
  void dispose() {
    _row?.forget(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A page put under this one gives it a back button.
    ModalRoute.canPopOf(context);
    final around = GlassBarSupplement.maybeOf(context);
    final (:left, :top, :right, :bottom) = widget.sides;
    if (left && top && right && bottom) {
      return GlassOwnBars(
        own: false,
        child: GlassBarSupplement(
          trailing: around?.trailing,
          beforeBack: around?.beforeBack,
          back: around?.back,
          backStays: around?.backStays ?? false,
          places: around?.places ?? const [],
          child: widget.child,
        ),
      );
    }
    final row = GlassPageBarLink.rowOf(context);
    if (!identical(row, _row)) _row?.forget(this);
    _row = row;
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final place = row == null
        ? null
        : GlassBarPlace(
            row,
            at: row.placeOf(this, atLeadingTop: top && (ltr ? left : right)),
            alone: false,
            turn: row.turn,
            stacked: true,
          );
    GlassBarGift<T>? given<T extends Object>(GlassBarGift<T>? gift) =>
        place == null ? gift : gift?.at(place);
    final page = GlassPageBarLink.maybeOf(context);
    final pops = page != null && page.hasPageBelow;
    return GlassOwnBars(
      child: GlassBarSupplement(
        trailing: pops ? null : given(around?.trailing),
        beforeBack: given(around?.beforeBack),
        back: given(pops ? GlassBarGift(GlassWayBack.of(page)) : around?.back),
        backStays: !pops && (around?.backStays ?? false),
        places: [...?around?.places, ?place],
        child: widget.child,
      ),
    );
  }
}

/// A [GlassPane.frame] whose display features leave out the one at [band]:
/// the band a split view's columns stand on either side of, which neither
/// column reads as a display feature of its own.
@internal
class const GlassBandPane({
  /// Where the pane stands in the box around it.
  required final Rect frame,

  /// The size of the box [frame] is in.
  required final Size within,

  /// The part of the window the pane holds.
  required final Widget child,

  /// The bounds of the display feature the pane leaves out, in the
  /// coordinates of the box around it, or null.
  final Rect? band,

  /// See [GlassPane.covered].
  final EdgeInsetsGeometry covered = EdgeInsets.zero,

  /// How much of what the box around the pane has at its leading side the
  /// pane has too, from 0 to 1: a pane that leaves that side, or comes to it,
  /// gives it up or takes it along the way, so its content does not jump.
  /// Null for all of it where [frame] reaches that side, and none elsewhere.
  final double? leading,

  /// Whether the pane starts under the window's column of bars, which has the
  /// items of the pane beside it: this one's bars keep theirs in their rows,
  /// past the part of the leading side [covered] has the column on.
  final bool underColumn = false,
  super.key,
}) extends StatelessWidget {
  /// A pane at [frame] in a box [within] big, without the display feature
  /// at [band].
  this;

  /// Whether the box around [context] has anything at its leading side for a
  /// pane that reaches it: a safe area, bars that start in from it, window
  /// buttons or a column of bars.
  static bool leadsAnything(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final environment = GlassEnvironment.of(context);
    final bars = GlassBarInset.of(context);
    final buttons = environment.windowControls;
    return Directionality.of(context) == TextDirection.ltr
        ? padding.left > 0 || bars.left > 0 || buttons.left != null
        : padding.right > 0 || bars.right > 0 || buttons.right != null;
  }

  @override
  Widget build(BuildContext context) => _writePane(
    context,
    sides: (
      left: _reachesStart(frame.left),
      top: _reachesStart(frame.top),
      right: _reachesEnd(frame.right, within.width),
      bottom: _reachesEnd(frame.bottom, within.height),
    ),
    leading: leading,
    covered: covered,
    frame: frame,
    band: band,
    underColumn: underColumn,
    child: child,
  );
}

const double _tolerance = 0.5;

bool _reachesStart(double edge) => edge <= _tolerance;

bool _reachesEnd(double edge, double extent) => edge >= extent - _tolerance;

typedef _Sides = ({bool left, bool top, bool right, bool bottom});

double? _shareOf(double share, double? reach) =>
    reach == null ? null : reach * share;

// The [share] of [column] a pane has at its side.
GlassBarColumn _columnBy(double share, GlassBarColumn column) => share == 1
    ? column
    : GlassBarColumn(
        side: column.side!,
        reservedWidth: column.reservedWidth * share,
      );

// Where a pane given its sides alone has [occlusion] of a box [width] wide: one
// at a side it does not reach lies past the pane, as one a frame moves does, so
// it takes nothing of the pane's row and still says that the row has its line.
Rect _besidePane(
  Rect occlusion,
  double width, {
  required double left,
  required double right,
}) {
  final leading = occlusion.center.dx < width / 2;
  if ((leading ? left : right) > 0) return occlusion;
  return occlusion.translate(
    leading ? -occlusion.right : width - occlusion.left,
    0,
  );
}

Widget _writePane(
  BuildContext context, {
  required _Sides sides,
  required EdgeInsetsGeometry covered,
  required Widget child,
  double? leading,
  Rect? frame,
  Rect? band,
  bool underColumn = false,
}) {
  final (:top, :bottom, left: _, right: _) = sides;
  final media = MediaQuery.of(context);
  final direction = Directionality.of(context);
  final ltr = direction == TextDirection.ltr;
  final cover = covered.resolve(direction);
  // How much of each side the pane has.
  final left = ltr && leading != null ? leading : (sides.left ? 1.0 : 0.0);
  final right = !ltr && leading != null ? leading : (sides.right ? 1.0 : 0.0);
  EdgeInsets reach(EdgeInsets enclosing) => EdgeInsets.fromLTRB(
    math.max(enclosing.left * left, cover.left),
    top ? math.max(enclosing.top, cover.top) : cover.top,
    math.max(enclosing.right * right, cover.right),
    bottom ? math.max(enclosing.bottom, cover.bottom) : cover.bottom,
  );
  final insets = media.viewInsets;
  var data = media.copyWith(
    padding: reach(media.padding),
    viewPadding: reach(media.viewPadding),
    viewInsets: EdgeInsets.fromLTRB(
      insets.left * left,
      top ? insets.top : 0,
      insets.right * right,
      bottom ? insets.bottom : 0,
    ),
  );
  final environment = GlassEnvironment.of(context);
  List<Rect>? occlusions;
  if (frame != null) {
    final shift = -frame.topLeft;
    final box = Offset.zero & frame.size;
    data = data.copyWith(
      size: frame.size,
      displayFeatures: [
        for (final feature in media.displayFeatures)
          if (feature.bounds != band)
            if (feature.bounds.shift(shift) case final bounds
                when bounds.overlaps(box))
              DisplayFeature(
                bounds: bounds,
                type: feature.type,
                state: feature.state,
              ),
      ],
    );
    occlusions = [
      for (final occlusion in environment.occlusions) occlusion.shift(shift),
    ];
  } else if (left == 0 || right == 0 || !top || !bottom) {
    occlusions = [
      for (final occlusion in environment.occlusions)
        if (occlusion.center.dy < media.size.height / 2 ? top : bottom)
          _besidePane(occlusion, media.size.width, left: left, right: right),
    ];
  }
  final buttons = environment.windowControls;
  final controls = GlassWindowControls(
    left: top && left > 0 ? _shareOf(left, buttons.left) : null,
    right: top && right > 0 ? _shareOf(right, buttons.right) : null,
    lineCenter: buttons.lineCenter,
  );
  final column = environment.barColumn;
  final scope = GlassBarColumnScope.maybeOf(context);
  final reached = switch (scope?.box?.column.side ?? column.side) {
    _ when underColumn => 0.0,
    GlassBarColumnSide.left => left,
    GlassBarColumnSide.right => right,
    null => 0.0,
  };
  final barInset = GlassBarInset.of(context);
  final barLeft = math.max(barInset.left * left, cover.left);
  final barRight = math.max(barInset.right * right, cover.right);
  final window = context
      .dependOnInheritedWidgetOfExactType<NavigationBarWindow>();
  final size = BarRoom.navigationSizeOf(context);
  // A phone with nothing across its top is told by what it has at its sides
  // ([BarRoom.rowTopOf]), which a pane at neither side has nothing of.
  final rowTop = !top && size == NavigationBarSize.tall
      ? NavigationBarWindow.lowerRowTop
      : window?.rowTop ??
            (top && data.padding.top <= 0 ? BarRoom.rowTopOf(context) : null);
  final carriers = NavigationBarWindow(
    size: size,
    rowTop: rowTop,
    sheet: window?.sheet ?? false,
    child: GlassEnvironmentOverride(
      windowControls: controls.isEmpty ? GlassWindowControls.none : controls,
      barColumn: reached > 0 && column.side != null
          ? _columnBy(reached, column)
          : GlassBarColumn.none,
      occlusions: occlusions,
      child: GlassBarColumnScope(
        owner: scope?.owner,
        box: reached > 0 ? scope?.box : null,
        child: GlassBarInset(
          leading: ltr ? barLeft : barRight,
          trailing: ltr ? barRight : barLeft,
          leadingIsColumn: underColumn,
          child: child,
        ),
      ),
    ),
  );
  // One root whichever sides the pane reaches, so its content keeps its
  // state when a change of layout moves the pane off the bottom.
  return GlassKeyboardInsets(
    data: data,
    height: data.viewInsets.bottom,
    restHeight: bottom ? GlassKeyboard.of(context).restHeight : 0,
    child: carriers,
  );
}
