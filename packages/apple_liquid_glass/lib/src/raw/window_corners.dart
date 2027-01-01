import 'package:apple_liquid_glass/src/foundation/environment.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_tuning.dart';
import 'package:apple_liquid_glass/src/motion_laws/window_corner.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart'
    show LiquidRoundedSuperellipse;

/// The corners of the display around [context], which a page away from its
/// place and an indicator beside its edge round themselves by: an iPhone's
/// where the platform does not tell.
@internal
BorderRadius displayCornersOf(BuildContext context) =>
    MediaQuery.maybeDisplayCornerRadiiOf(context) ??
    const BorderRadius.all(Radius.circular(SheetTuning.fallbackDisplayRadius));

/// Tells what is below it how large the window is, where its [MediaQuery] has
/// the size of a part of that alone, as in a pane.
@internal
class const WindowExtent({
  /// The size of the window.
  required final Size size,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Tells the window's [size] to [child].
  this;

  /// The size of the window of [context].
  static Size of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WindowExtent>()?.size ??
      MediaQuery.sizeOf(context);

  @override
  bool updateShouldNotify(WindowExtent oldWidget) => size != oldWidget.size;
}

/// The corners of what fills a window, a page or a sheet: those the window cuts
/// it to where it rests, and those of the card it is away from there
/// ([WindowCorner]).
///
/// The app tells the first ([GlassEnvironmentOverride.windowCornerRadius]), or
/// the system, and the card then has the same. Where nobody does, a card has an
/// iPhone's, and only an iPhone's window has them too: an older Android's, a
/// desktop's and an iPad's may be square, so a page rests square there.
@internal
@immutable
final class const WindowCorners._({
  /// What the window cuts a page that fills it to.
  required final BorderRadius window,

  /// What a page away from its place has.
  required final BorderRadius card,
  required final Size _size,

  /// Whether the window is an iPhone's that nobody tells more of.
  required final bool _isIPhone,

  /// Whether the corners are drawn continuous, as Apple's are on a phone and a
  /// tablet, and not as plain arcs.
  required final bool _isContinuous,
}) {
  /// The corners of the window of [context].
  factory WindowCorners.of(BuildContext context) {
    final environment = GlassEnvironment.of(context);
    final display = MediaQuery.maybeDisplayCornerRadiiOf(context);
    final given = environment.windowCornerRadius;
    final told = given == null || given == display?.topLeft.x
        ? display
        : BorderRadius.all(Radius.circular(given));
    final card = told ?? displayCornersOf(context);
    final isIOS = defaultTargetPlatform == TargetPlatform.iOS;
    final isIPhone =
        told == null &&
        isIOS &&
        environment.formFactor == GlassFormFactor.phone;
    return WindowCorners._(
      window: told ?? (isIPhone ? card : BorderRadius.zero),
      card: card,
      size: WindowExtent.of(context),
      isIPhone: isIPhone,
      isContinuous: isIOS,
    );
  }

  /// What cuts a page of [size] at rest: nothing where it fills a part of the
  /// window alone, as in the column of a split view or in a sheet.
  ///
  /// NEAR: an iPhone's page in a sheet has the display's as it moves, and no
  /// capture shows what it has on iOS.
  BorderRadius restOf(Size size) =>
      _isIPhone ||
          (size.width - _size.width).abs() < 0.5 &&
              (size.height - _size.height).abs() < 0.5
      ? window
      : BorderRadius.zero;

  /// The corners of a page of [size], each as far from its place as [apart]
  /// tells.
  BorderRadius at(Size size, double Function(Alignment corner) apart) {
    final rest = restOf(size);
    if (rest == card) return card;
    Radius turned(Alignment corner, Radius rest, Radius card) =>
        Radius.circular(
          WindowCorner.radius(apart(corner), window: rest.x, display: card.x),
        );
    return BorderRadius.only(
      topLeft: turned(Alignment.topLeft, rest.topLeft, card.topLeft),
      topRight: turned(Alignment.topRight, rest.topRight, card.topRight),
      bottomLeft: turned(
        Alignment.bottomLeft,
        rest.bottomLeft,
        card.bottomLeft,
      ),
      bottomRight: turned(
        Alignment.bottomRight,
        rest.bottomRight,
        card.bottomRight,
      ),
    );
  }

  /// The corners of a page that another covers as it slides in: an iPhone's
  /// own, and none elsewhere, as all to see of them beside the card above would
  /// be what shows through behind the page.
  BorderRadius get covered => _isIPhone ? card : BorderRadius.zero;

  /// Fills [rect] with corners of [radii] on [canvas].
  void fill(Canvas canvas, Rect rect, BorderRadius radii, Paint paint) =>
      _isContinuous
      ? LiquidRoundedSuperellipse.only(
          topLeft: radii.topLeft.x,
          topRight: radii.topRight.x,
          bottomLeft: radii.bottomLeft.x,
          bottomRight: radii.bottomRight.x,
        ).paintInterior(canvas, rect, paint)
      : canvas.drawRRect(radii.toRRect(rect), paint);

  @override
  bool operator ==(Object other) =>
      other is WindowCorners &&
      other.window == window &&
      other.card == card &&
      other._size == _size &&
      other._isIPhone == _isIPhone &&
      other._isContinuous == _isContinuous;

  @override
  int get hashCode =>
      Object.hash(window, card, _size, _isIPhone, _isContinuous);
}

/// The layer that cuts a page to its [WindowCorners].
@internal
final class WindowCornersClip() {
  final _continuous = LayerHandle<ClipRSuperellipseLayer>();
  final _arcs = LayerHandle<ClipRRectLayer>();

  /// Paints [painter] in [box] at [offset], cut to [radii] as [corners] are
  /// drawn.
  void push(
    PaintingContext context,
    Offset offset,
    Rect box,
    WindowCorners corners,
    BorderRadius radii,
    PaintingContextCallback painter, {
    required bool needsCompositing,
  }) {
    if (corners._isContinuous) {
      _arcs.layer = null;
      _continuous.layer = context.pushClipRSuperellipse(
        needsCompositing,
        offset,
        box,
        RSuperellipse.fromRectAndCorners(
          box,
          topLeft: radii.topLeft,
          topRight: radii.topRight,
          bottomLeft: radii.bottomLeft,
          bottomRight: radii.bottomRight,
        ),
        painter,
        oldLayer: _continuous.layer,
      );
    } else {
      _continuous.layer = null;
      _arcs.layer = context.pushClipRRect(
        needsCompositing,
        offset,
        box,
        radii.toRRect(box),
        painter,
        oldLayer: _arcs.layer,
      );
    }
  }

  /// Lets go of the layers, where nothing is cut.
  void clear() {
    _continuous.layer = null;
    _arcs.layer = null;
  }
}
