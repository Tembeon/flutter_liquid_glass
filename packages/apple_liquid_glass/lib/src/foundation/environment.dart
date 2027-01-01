import 'dart:math' as math;
import 'dart:ui' show Display, FlutterView;

import 'package:apple_liquid_glass/src/foundation/platform.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The kind of device an app runs on, which decides where its bars go
/// before any size does: the Duo's inner display and an iPad window of the
/// same size are both regular in width and height, yet the Duo keeps its
/// tabs at the bottom and the iPad puts them at the top.
///
/// UIKit: `UIUserInterfaceIdiom`.
enum GlassFormFactor() {
  /// A phone, the Duo's two displays included.
  phone,

  /// A tablet, in a window or full screen.
  tablet,

  /// A desktop window.
  desktop,
}

/// How much room the window has along one axis.
///
/// UIKit: `UIUserInterfaceSizeClass`.
enum GlassSizeClass() {
  /// Little room: a phone's width, a phone's height in landscape, a narrow
  /// window.
  compact,

  /// Room for more than one column or for the full height of bars.
  regular,
}

/// The physical side of the window a [GlassBarColumn] runs along, the same
/// whatever the reading direction.
enum GlassBarColumnSide() {
  /// Along the left edge.
  left,

  /// Along the right edge.
  right,
}

/// The column iPhone Duo keeps along one side of the window for an app's
/// bars, beside its status cluster.
///
/// `GlassPageScaffold` and `GlassTabScaffold` stand their bars' items and their
/// tabs in it.
///
/// Where the system wants the column and the room it reserved for it are two
/// facts: beside another app in the system's Split View, iOS wants the column
/// on the left but leaves a Flutter view no room for it.
///
/// See also:
///
///  * [GlassEnvironment.barColumn], where a layout reads it.
///  * [GlassBarColumnBehavior], with which an app turns the column off.
@immutable
final class GlassBarColumn {
  /// A column on [side] with [reservedWidth] of the window's padding.
  const GlassBarColumn({
    required GlassBarColumnSide this.side,
    required this.reservedWidth,
  }) : assert(
         reservedWidth >= 0,
         'GlassBarColumn.reservedWidth is a width in points, 0 or more, not '
         '$reservedWidth.',
       );

  const GlassBarColumn._none() : side = null, reservedWidth = 0;

  /// No column: every device but iPhone Duo, and the Duo when the app turned
  /// the column off ([GlassBarColumnBehavior.disabled]).
  static const GlassBarColumn none = GlassBarColumn._none();

  /// The side the system wants the column on; null in [none] alone.
  final GlassBarColumnSide? side;

  /// The room the system reserved for the column in the window's padding,
  /// 84 points on iPhone Duo; 0 where it wants a column and reserved none.
  ///
  /// Measured on the iPhone Duo simulator (fold passport, "Displays").
  final double reservedWidth;

  @override
  bool operator ==(Object other) =>
      other is GlassBarColumn &&
      other.side == side &&
      other.reservedWidth == reservedWidth;

  @override
  int get hashCode => Object.hash(side, reservedWidth);

  @override
  String toString() => side == null
      ? 'GlassBarColumn.none'
      : 'GlassBarColumn(${side!.name}, $reservedWidth)';
}

/// Whether a [GlassBarColumn] stands in the window it is of.
@internal
extension GlassBarColumnRoom on GlassBarColumn {
  /// Whether the system reserved the column room, where bars and tabs stand in
  /// it: a column with a side alone is one it only wants.
  bool get hasRoom => reservedWidth > 0;
}

/// The window buttons in the first row of the window: a close, minimize and
/// zoom group on an iPad in a window or on a desktop whose app draws its own
/// title bar.
///
/// They are not part of the padding. Only the first row of bars makes room
/// for them, as UIKit moves a compact iPad window's navigation bar items
/// past the buttons: its first item's glass starts 16 points past them
/// (62 to 78). The content below never moves, and a centered title stays
/// on the window's center.
///
/// Measured on the iPadOS 27.2 simulator (ipad-window passport, "Bars around
/// the window controls").
///
/// See also:
///
///  * [GlassEnvironment.windowControls], where a layout reads them.
///  * [GlassEnvironmentOverride], with which a desktop app gives its own.
@immutable
final class const GlassWindowControls({
  /// From the window's left edge to the far side of the last button at that
  /// edge (macOS, iPadOS), or null.
  final double? left,

  /// From the window's right edge to the far side of the last button at
  /// that edge (Windows), or null.
  final double? right,

  /// The vertical center of the buttons' line, from the window's top, where
  /// the system places them; null where the app places them on the first
  /// row's line, at [rowCenterOf].
  final double? lineCenter,
}) {
  /// Buttons reaching [left] points in from the window's left edge, [right]
  /// from its right edge, or both, on a line [lineCenter] points below the
  /// window's top.
  this
    : assert(
        (left ?? 0) >= 0 && (right ?? 0) >= 0,
        'GlassWindowControls: left and right are the points the window '
        'buttons take, 0 or more, not $left and $right.',
      );

  /// No window buttons: a phone, a tablet full screen, a desktop window
  /// with a title bar of its own.
  static const GlassWindowControls none = GlassWindowControls();

  /// How far below its own top the first row of bars centers its items: under
  /// an iPad window's top padding, where iPadOS centers the window's buttons.
  /// Where the row stands in any window, [rowCenterOf] says.
  ///
  /// Measured on the iPadOS 27.2 simulator, where an iPad window's buttons
  /// stand (ipad-window passport, "The window").
  static const double rowCenter = 22;

  /// The line, from the window's top, on which the first row of bars centers
  /// its items in the window of [context]: where a desktop app that draws its
  /// own title bar centers its window buttons.
  ///
  /// It is [rowCenter] below the window's top padding on an iPad, and on a
  /// desktop, whose bars stand 8 points under the window's edge, 30 points
  /// below that edge without a padding.
  static double rowCenterOf(BuildContext context) =>
      GlassWindowControlsInternal.rowTopOf(context) + rowCenter;

  /// Whether no edge holds buttons.
  bool get isEmpty => left == null && right == null;

  @override
  bool operator ==(Object other) =>
      other is GlassWindowControls &&
      other.left == left &&
      other.right == right &&
      other.lineCenter == lineCenter;

  @override
  int get hashCode => Object.hash(left, right, lineCenter);

  @override
  String toString() =>
      'GlassWindowControls(left: $left, right: $right, '
      'lineCenter: $lineCenter)';
}

/// Package-internal members of [GlassWindowControls].
@internal
extension GlassWindowControlsInternal on GlassWindowControls {
  /// The first row's top in a desktop's window, under its title bar or, in a
  /// window without one, its edge: iOS has no such window, and a capsule flush
  /// with the edge reads as cut off by it.
  ///
  /// Measured on macOS 27.3, where AppKit stands the glass of a window's
  /// toolbar as far under the edge.
  static const double desktopRowTop = 8;

  /// The top of the first row of bars in the window of [context]: under its top
  /// padding, and on a desktop [desktopRowTop] down at least.
  static double rowTopOf(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return GlassEnvironment.of(context).formFactor == GlassFormFactor.desktop
        ? math.max(top, desktopRowTop)
        : top;
  }

  /// The center of the buttons' line in the window of [context]: [lineCenter],
  /// or the first row's.
  double lineIn(BuildContext context) =>
      lineCenter ?? GlassWindowControls.rowCenterOf(context);
}

/// What the system decides about the window and what it takes of it: the
/// kind of device, the size classes, the window buttons and corners, iPhone
/// Duo's bar column and what the hardware covers.
///
/// Layouts read it instead of `Platform` checks, so a window lays out alike
/// on every desktop and in a browser.
///
/// [GlassEnvironment.of] takes what the nearest [GlassEnvironmentOverride]
/// gives, then what the operating system reported to the nearest
/// [GlassPlatformScope] (UIKit on iOS), and derives the rest. The outermost
/// scope derives the device class and the size classes from the window's
/// size, so a [MediaQuery] below it that changes the size changes no class,
/// and an override of the form factor alone keeps the window's classes;
/// where no scope stands, they follow the nearest [MediaQuery]'s size:
/// - [formFactor]: a desktop operating system is a desktop. Elsewhere the
///   display decides, not the window: a shortest side under 700 points is a
///   phone, the Duo's inner display included; from 700 a tablet.
/// - [horizontalSizeClass]: a tablet or desktop window is compact below
///   [regularWidthFrom], as an iPad window is. A phone is regular from
///   [phoneRegularWidthFrom], compact otherwise.
/// - [verticalSizeClass]: a window is regular in height down to its minimum,
///   as an iPad window is; a phone is compact below [phoneCompactHeightBelow].
/// - [barColumn]: on iOS, padding on one side alone with none at the top is
///   the Duo's column (an iPhone in landscape has both sides, an iPad the
///   top); read where the window's padding is whole, as a scaffold does.
///   Never on Android, where a camera cutout gives the same padding.
/// - [windowCornerRadius]: the display's top left corner where Flutter
///   reports it (Android), the window filling the display; elsewhere null,
///   for an app that knows its window's corners to give.
///
/// See also:
///
///  * [GlassEnvironmentOverride], which gives it what the app knows.
///  * [GlassPlatformScope], which reads what the system reports.
///  * `GlassTraits`, the appearance and accessibility settings.
@immutable
final class const GlassEnvironment({
  /// Phone, tablet or desktop.
  final GlassFormFactor formFactor = GlassFormFactor.phone,

  /// The window's size class across.
  final GlassSizeClass horizontalSizeClass = GlassSizeClass.compact,

  /// The window's size class up and down.
  final GlassSizeClass verticalSizeClass = GlassSizeClass.regular,

  /// The window buttons the first row makes room for.
  final GlassWindowControls windowControls = GlassWindowControls.none,

  /// iPhone Duo's bar column, or [GlassBarColumn.none]. In a sheet that stands
  /// over the column it is as much of it as the sheet covers.
  final GlassBarColumn barColumn = GlassBarColumn.none,

  /// What the hardware covers inside the window, such as the Duo's status
  /// cluster and camera, in the window's coordinates.
  ///
  /// They stay out of `MediaQueryData.displayFeatures`, which Flutter's
  /// dialogs and the package's presentations avoid whatever a feature's type:
  /// a sheet keeps the window's center, as UIKit's does.
  final List<Rect> occlusions = const [],

  /// The radius of the window's corners in points, or null where it is not
  /// known.
  ///
  /// Glass that stands in from the window's edges rounds its corners concentric
  /// with them, as a floating tab sidebar does, and a page that slides or zooms
  /// has them as it moves. Where they are not known, a page leaves its place
  /// square and rounds on the way, but on an iPhone, whose display it fits.
  final double? windowCornerRadius,
}) {
  /// Creates an environment; the defaults are a phone in portrait with no
  /// window buttons, column or occlusion.
  this;

  /// The environment at [context].
  factory GlassEnvironment.of(BuildContext context) {
    final given = context
        .dependOnInheritedWidgetOfExactType<_GlassEnvironmentScope>();
    final reported = GlassPlatformScopeInternal.windowOf(context);
    final (formFactor, horizontal, vertical) = switch (reported) {
      GlassPlatformReport(
        :final formFactor?,
        :final horizontalSizeClass?,
        :final verticalSizeClass?,
      ) =>
        (formFactor, horizontalSizeClass, verticalSizeClass),
      _ => glassWindowClasses(
        reported ?? GlassPlatformReport.none,
        MediaQuery.sizeOf(context),
        View.maybeOf(context)?.display,
      ),
    };
    return GlassEnvironment(
      formFactor: given?.formFactor ?? formFactor,
      horizontalSizeClass: given?.horizontalSizeClass ?? horizontal,
      verticalSizeClass: given?.verticalSizeClass ?? vertical,
      windowControls:
          given?.windowControls ??
          reported?.windowControls ??
          GlassWindowControls.none,
      barColumn:
          given?.barColumn ??
          reported?.barColumn ??
          _barColumnOf(MediaQuery.viewPaddingOf(context)),
      occlusions:
          given?.occlusions ??
          reported?.occlusions ??
          _debugOcclusionsOf(context) ??
          const [],
      windowCornerRadius:
          given?.windowCornerRadius ??
          MediaQuery.maybeDisplayCornerRadiiOf(context)?.topLeft.x,
    );
  }

  /// The width from which a tablet's or a desktop's window is regular across,
  /// as an iPad window is, and from which a column of a split view standing
  /// beside another is.
  ///
  /// Measured on the iPadOS 27.2 simulator: an iPad window is compact at 667
  /// and below and regular from 669, with no width read at 668 (ipad-window
  /// passport, "Thresholds by window width").
  static const double regularWidthFrom = 668;

  /// System horizontal layout margin for a phone [width] points wide: 16
  /// points, and 20 from 414 wide.
  static double phoneLayoutMargin(double width) => width >= 414 ? 20 : 16;

  /// The width from which a phone is regular across: the Plus and Pro Max
  /// in landscape and the Duo's inner display in landscape are; the Duo's
  /// inner display in portrait, 669 wide, is not (fold passport).
  ///
  /// Derived from the sizes UIKit documents, not measured; on iOS a
  /// [GlassPlatformScope] reads the real class. A pose of a phone in a window
  /// of another device names its classes from it.
  static const double phoneRegularWidthFrom = 900;

  /// The height below which a phone is compact up and down, that is in
  /// landscape.
  ///
  /// Derived from the sizes UIKit documents, not measured; on iOS a
  /// [GlassPlatformScope] reads the real class.
  static const double phoneCompactHeightBelow = 500;

  static const double _tabletFrom = 700;

  static GlassBarColumn _barColumnOf(EdgeInsets padding) {
    if (defaultTargetPlatform != TargetPlatform.iOS || padding.top > 0) {
      return GlassBarColumn.none;
    }
    return switch ((padding.left, padding.right)) {
      (0, final right) when right > 0 => GlassBarColumn(
        side: GlassBarColumnSide.right,
        reservedWidth: right,
      ),
      (final left, 0) when left > 0 => GlassBarColumn(
        side: GlassBarColumnSide.left,
        reservedWidth: left,
      ),
      _ => GlassBarColumn.none,
    };
  }

  /// Whether the window is regular across.
  bool get isRegularWidth => horizontalSizeClass == GlassSizeClass.regular;

  /// Whether the window is regular up and down.
  bool get isRegularHeight => verticalSizeClass == GlassSizeClass.regular;

  @override
  bool operator ==(Object other) =>
      other is GlassEnvironment &&
      other.formFactor == formFactor &&
      other.horizontalSizeClass == horizontalSizeClass &&
      other.verticalSizeClass == verticalSizeClass &&
      other.windowControls == windowControls &&
      other.barColumn == barColumn &&
      listEquals(other.occlusions, occlusions) &&
      other.windowCornerRadius == windowCornerRadius;

  @override
  int get hashCode => Object.hash(
    formFactor,
    horizontalSizeClass,
    verticalSizeClass,
    windowControls,
    barColumn,
    Object.hashAll(occlusions),
    windowCornerRadius,
  );

  @override
  String toString() =>
      'GlassEnvironment(${formFactor.name}, '
      '${horizontalSizeClass.name} x ${verticalSizeClass.name}, '
      'windowControls: $windowControls, barColumn: $barColumn, '
      'occlusions: $occlusions, '
      'windowCornerRadius: $windowCornerRadius)';
}

/// The device class and size classes of a window of [size] on [display],
/// where [reported] leaves them null, as [GlassEnvironment] derives them.
///
/// The outermost [GlassPlatformScope] fills its report with them from the
/// window's size; [GlassEnvironment.of] derives them from the
/// [MediaQuery]'s size only where no scope stands.
@internal
(GlassFormFactor, GlassSizeClass, GlassSizeClass) glassWindowClasses(
  GlassPlatformReport reported,
  Size size,
  Display? display,
) {
  final formFactor =
      reported.formFactor ??
      switch (defaultTargetPlatform) {
        TargetPlatform.macOS ||
        TargetPlatform.windows ||
        TargetPlatform.linux => GlassFormFactor.desktop,
        // A window is never larger than its display; a display that is not
        // reported has no size, and the window stands in for it.
        TargetPlatform.android ||
        TargetPlatform.fuchsia ||
        TargetPlatform.iOS =>
          math.max(_displayShortestSide(display), size.shortestSide) <
                  GlassEnvironment._tabletFrom
              ? GlassFormFactor.phone
              : GlassFormFactor.tablet,
      };
  final regularWidth = switch (formFactor) {
    GlassFormFactor.phone =>
      size.width >= GlassEnvironment.phoneRegularWidthFrom,
    GlassFormFactor.tablet ||
    GlassFormFactor.desktop => size.width >= GlassEnvironment.regularWidthFrom,
  };
  final compactHeight =
      formFactor == GlassFormFactor.phone &&
      size.height < GlassEnvironment.phoneCompactHeightBelow;
  return (
    formFactor,
    reported.horizontalSizeClass ??
        (regularWidth ? GlassSizeClass.regular : GlassSizeClass.compact),
    reported.verticalSizeClass ??
        (compactHeight ? GlassSizeClass.compact : GlassSizeClass.regular),
  );
}

double _displayShortestSide(Display? display) {
  final ratio = display?.devicePixelRatio ?? 0;
  return ratio > 0 ? (display!.size / ratio).shortestSide : 0;
}

/// Gives the subtree below it what the app knows of the window: a desktop app's
/// window buttons and corners, or a pose to try a layout in.
///
/// It wins over what a [GlassPlatformScope] reads, wherever the two stand. A
/// null field keeps the enclosing value, reported, derived or given;
/// [GlassWindowControls.none] and [GlassBarColumn.none] take one away. It
/// describes the place content shows in, so a sheet or a popover shown from
/// under it reads the environment where it shows, not this one.
///
/// See also:
///
///  * [GlassEnvironment], parts of which it replaces.
///  * [GlassPlatformScope], whose readings it wins over.
///  * `GlassTraitsOverride`, the same for the accessibility settings.
class const GlassEnvironmentOverride({
  /// The subtree the environment applies to.
  required final Widget child,

  /// See [GlassEnvironment.formFactor].
  final GlassFormFactor? formFactor,

  /// See [GlassEnvironment.horizontalSizeClass].
  final GlassSizeClass? horizontalSizeClass,

  /// See [GlassEnvironment.verticalSizeClass].
  final GlassSizeClass? verticalSizeClass,

  /// See [GlassEnvironment.windowControls].
  final GlassWindowControls? windowControls,

  /// See [GlassEnvironment.barColumn].
  final GlassBarColumn? barColumn,

  /// See [GlassEnvironment.occlusions].
  final List<Rect>? occlusions,

  /// See [GlassEnvironment.windowCornerRadius].
  final double? windowCornerRadius,
  super.key,
}) extends StatelessWidget {
  /// Overrides the given parts of the environment for [child].
  this;

  @override
  Widget build(BuildContext context) {
    final outer = context
        .dependOnInheritedWidgetOfExactType<_GlassEnvironmentScope>();
    return _GlassEnvironmentScope(
      formFactor: formFactor ?? outer?.formFactor,
      horizontalSizeClass: horizontalSizeClass ?? outer?.horizontalSizeClass,
      verticalSizeClass: verticalSizeClass ?? outer?.verticalSizeClass,
      windowControls: windowControls ?? outer?.windowControls,
      barColumn: barColumn ?? outer?.barColumn,
      occlusions: occlusions ?? outer?.occlusions,
      windowCornerRadius: windowCornerRadius ?? outer?.windowCornerRadius,
      child: child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        EnumProperty<GlassFormFactor>(
          'formFactor',
          formFactor,
          defaultValue: null,
        ),
      )
      ..add(
        EnumProperty<GlassSizeClass>(
          'horizontalSizeClass',
          horizontalSizeClass,
          defaultValue: null,
        ),
      )
      ..add(
        EnumProperty<GlassSizeClass>(
          'verticalSizeClass',
          verticalSizeClass,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassWindowControls>(
          'windowControls',
          windowControls,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassBarColumn>(
          'barColumn',
          barColumn,
          defaultValue: null,
        ),
      )
      ..add(
        IterableProperty<Rect>('occlusions', occlusions, defaultValue: null),
      )
      ..add(
        DoubleProperty(
          'windowCornerRadius',
          windowCornerRadius,
          defaultValue: null,
        ),
      );
  }
}

class const _GlassEnvironmentScope({
  required final GlassFormFactor? formFactor,
  required final GlassSizeClass? horizontalSizeClass,
  required final GlassSizeClass? verticalSizeClass,
  required final GlassWindowControls? windowControls,
  required final GlassBarColumn? barColumn,
  required final List<Rect>? occlusions,
  required final double? windowCornerRadius,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_GlassEnvironmentScope oldWidget) =>
      formFactor != oldWidget.formFactor ||
      horizontalSizeClass != oldWidget.horizontalSizeClass ||
      verticalSizeClass != oldWidget.verticalSizeClass ||
      windowControls != oldWidget.windowControls ||
      barColumn != oldWidget.barColumn ||
      !listEquals(occlusions, oldWidget.occlusions) ||
      windowCornerRadius != oldWidget.windowCornerRadius;
}

final _debugOcclusions = Expando<List<Rect>>();

List<Rect>? _debugOcclusionsOf(BuildContext context) {
  if (kReleaseMode) return null;
  final view = View.maybeOf(context);
  return view == null ? null : _debugOcclusions[view];
}

/// Covers [view] with [occlusions], in points, as a device's hardware does,
/// where no platform reports any ([GlassEnvironment.occlusions]), or uncovers
/// it with null: how a test lays a window out, as `GlassTestWindow.apply` of
/// `apple_liquid_glass_test` does before the tree is built.
///
/// Does nothing in release builds, as Flutter's members for tests do.
void debugSetGlassOcclusions(FlutterView view, List<Rect>? occlusions) {
  if (kReleaseMode) return;
  _debugOcclusions[view] = occlusions;
}
