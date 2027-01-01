import 'package:apple_liquid_glass/src/foundation/environment.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// What sets one phone's window apart from another's, where
/// [GlassEnvironment] names only the phone.
@internal
abstract final class PhoneWindow() {
  /// The navigation row's top on a phone without a status bar across its top:
  /// an iPhone in landscape and the iPhone Duo, whose row shares the status row
  /// with the status cluster.
  ///
  /// Measured on the iOS 27.2 simulator (bars passport, "Landscape on the
  /// iPhone"; fold passport, "The vertical bar column").
  static const double statusRowTop = 24;

  static const double _tolerance = 0.5;

  /// Whether the window of [context] is iPhone Duo's, on either display.
  ///
  /// The environment has no Duo of its own: a phone is one where its system
  /// wants the bar column ([GlassBarColumn.side]), where its status cluster
  /// stands in the top row ([clusterInRow]), and where it is regular both
  /// across and up and down, as only the Duo's inner display is. A phone in
  /// landscape is none.
  static bool isDuo(BuildContext context) {
    final environment = GlassEnvironment.of(context);
    return environment.formFactor == GlassFormFactor.phone &&
        (environment.barColumn.side != null ||
            clusterInRow(context) ||
            (environment.isRegularWidth && environment.isRegularHeight));
  }

  /// Whether the window of [context] is iPhone Duo's on its inner display,
  /// whose shorter side is 669 points; the cover display's is 466.
  static bool isInnerDisplay(BuildContext context) =>
      MediaQuery.sizeOf(context).shortestSide >= _innerFrom && isDuo(context);

  static const double _innerFrom = 600;

  /// The radii of the corners of iPhone Duo's display that stand in those of
  /// the window of [context], a window where [isDuo] is true: on the cover
  /// display, whose hinge is at its left, and on the inner one, of which one
  /// half open as a book leaves the sheet the part at the left of the crease.
  /// In landscape the cover display's hinge is at the top or at the bottom,
  /// across from its camera.
  ///
  /// Taken from the corners of sheets on the iOS 27.3 simulator, which stand
  /// concentric with the display's (`SheetLayout.concentricRadius`). NEAR: at
  /// the cover display's hinge, where a sheet's is 8 points at 8 and at 18 from
  /// it, so the display's is 16 at most. NEAR: in landscape with the camera at
  /// the top, where the corners are the other landscape's turned around.
  static BorderRadius displayCornersOf(BuildContext context) {
    const inner = Radius.circular(55);
    if (isInnerDisplay(context)) return const BorderRadius.all(inner);
    const hinge = Radius.circular(16);
    const outer = Radius.circular(59);
    final size = MediaQuery.sizeOf(context);
    final environment = GlassEnvironment.of(context);
    if (size.width > size.height && !environment.isRegularHeight) {
      return environment.occlusions.any((o) => o.top > size.height / 2)
          ? const BorderRadius.vertical(top: hinge, bottom: outer)
          : const BorderRadius.vertical(top: outer, bottom: hinge);
    }
    if (environment.isRegularWidth) {
      return const BorderRadius.horizontal(left: inner);
    }
    return const BorderRadius.horizontal(left: hinge, right: outer);
  }

  /// Whether the crease of the inner display runs across the window of
  /// [context], at half its height: in portrait, folded or flat.
  static bool isCreasedAcross(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.height > size.width && isInnerDisplay(context);
  }

  /// Whether the Duo's status cluster takes the top padding of the box of
  /// [context] beside the row: an occlusion from the top down to the
  /// padding that ends at one side of the box and is short of its width. An
  /// iPhone's status bar band spans the width, and its camera island, which
  /// iOS 27.3 reports beside the band (148 x 62 at 127 of 402 on the 16
  /// Pro), stands clear of both sides.
  static bool clusterInRow(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    if (padding.top <= statusRowTop) return false;
    final width = MediaQuery.sizeOf(context).width;
    for (final occlusion in GlassEnvironment.of(context).occlusions) {
      if (occlusion.top <= _tolerance &&
          occlusion.bottom >= padding.top - _tolerance &&
          occlusion.width < width - _tolerance &&
          (occlusion.left <= _tolerance ||
              occlusion.right >= width - _tolerance)) {
        return true;
      }
    }
    return false;
  }
}
