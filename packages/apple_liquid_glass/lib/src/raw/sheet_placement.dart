part of 'sheet.dart';

/// How a sheet sizes in a window regular in width and height on a tablet,
/// as an iPad's is; on a phone both sizings are the page sheet, and on iPhone
/// Duo the content of a form sheet reads a compact width.
///
/// UIKit: `UIModalPresentationStyle.pageSheet` and `.formSheet`. SwiftUI:
/// `presentationSizing(.page)` and `.form`.
enum GlassSheetSizing() {
  /// The sheet with its detents (UIKit's page sheet): across the window on
  /// a phone and in a narrow window, clear of the window's edges and 936
  /// points wide in a tablet's wider window.
  page,

  /// A card centered in the window, sized by the screen, that slides up from
  /// below it (UIKit's form sheet, the style of a view controller UIKit
  /// presents without one set).
  ///
  /// With [GlassSheetDetent.fitted] alone the card is as tall as its content,
  /// up to the window's safe area, and grows and shrinks with it about its
  /// middle (SwiftUI `presentationSizing(.form.fitted(horizontal: false,
  /// vertical: true))`; UIKit's form sheet of a `preferredContentSize`). Where
  /// it is too tall to clear the keyboard it keeps its height until the
  /// keyboard goes.
  /// NEAR: no such card has been measured, neither as it grows nor over a
  /// keyboard.
  ///
  /// With other detents, or at a [GlassSheetPlacement] the app names, in a
  /// tablet's window regular across and down, it is a column the card's width
  /// that floats on the window's bottom safe area at its detents.
  form,
}

/// Where a form sheet with detents stands in a tablet's regular window.
///
/// UIKit: `UISheetPresentationController.preferredPlacement`. SwiftUI:
/// `presentationPlacement(_:)`.
///
/// On a phone and in a narrow window every sheet hangs from the bottom and
/// the placement does nothing; in a wide one a form sheet with detents stands
/// 25 points in from the window's leading or trailing side, or in its middle.
/// One of the large detent alone is a card, wherever it is placed.
///
/// Measured on the iOS 27.2 simulator, on an iPad Pro 11 inch (sheets passport,
/// "Laws").
enum GlassSheetPlacement() {
  /// The system's choice: the middle, where a sheet of
  /// [GlassSheetDetent.fitted] alone is a card ([GlassSheetSizing.form]). Any
  /// other placement stands it on the window's bottom safe area.
  automatic,

  /// 25 points in from the window's leading side.
  leading,

  /// In the middle of the window.
  center,

  /// 25 points in from the window's trailing side.
  trailing,
}

/// Where a sheet stands in its window and the room its law lays it out in:
/// all the sheet reads of its window, its parameters and the sheet below, as
/// one value.
typedef _SheetPlace = ({
  Size window,
  SheetStance stance,
  // What the law keeps clear of the sheet at the top and the bottom.
  EdgeInsets padding,
  // The height of the keyboard the sheet lays out over.
  double keyboard,
  double topOffset,
  GlassSizeClass horizontalSizeClass,
  GlassSizeClass verticalSizeClass,
  // Whether the sheet leaves a band of a docked sheet below it showing.
  bool banded,
  // Whether the safe area insets the window on both sides.
  bool insetBothSides,
  // The radius the sheet was given for its corners.
  double? cornerRadius,
  // The most room a card that fits its content has for it, or null for any
  // other sheet, whose detents have theirs.
  double? cardRoom,
});

extension on _SheetPlace {
  // The sheet's frame in the window, or null where it takes the window's
  // width.
  Rect? get frame => switch (stance) {
    FloatingSheetStance(:final frame) ||
    FormSheetStance(:final frame) ||
    InsetSheetStance(:final frame) => frame,
    EdgeAttachedSheetStance() || FullScreenSheetStance() => null,
  };

  // How far the sheet's container stands in from the window's sides.
  EdgeInsets get beside => switch (frame) {
    null => EdgeInsets.zero,
    final frame => EdgeInsets.only(
      left: frame.left,
      right: window.width - frame.right,
    ),
  };

  // The size of the container of a sheet laid out across the window.
  Size get room => beside.deflateSize(window);

  // Whether the sheet stands clear of the window's bottom edge too.
  bool get detached => switch (stance) {
    FloatingSheetStance() || FormSheetStance() => true,
    EdgeAttachedSheetStance() ||
    InsetSheetStance() ||
    FullScreenSheetStance() => false,
  };
}

/// The safe area of the window at [context], which a keyboard leaves as it is,
/// as UIKit's: Flutter takes what the keyboard covers out of the padding, and
/// the sheet's detents would shift by it as the keyboard comes and goes.
EdgeInsets _safeAreaOf(BuildContext context) {
  final media = MediaQuery.of(context);
  return media.padding.copyWith(bottom: media.bottomPaddingWithoutKeyboard);
}

/// The place of [sheet] at [context]: with a detent other than the large one
/// when [detented], over a keyboard [keyboard] tall, on a docked sheet when
/// [overDocked]. A form sheet's card is [cardHeight] tall where it fits its
/// content.
_SheetPlace _placeOf(
  BuildContext context,
  RawGlassSheet sheet, {
  required bool detented,
  required double keyboard,
  required bool overDocked,
  required double? cardHeight,
}) {
  final padding = _safeAreaOf(context);
  final environment = GlassEnvironment.of(context);
  final topOffset = SheetLayout.topOffsetFor(
    phone: environment.formFactor == GlassFormFactor.phone,
    homeIndicator: MediaQuery.viewPaddingOf(context).bottom > 0,
    compactWidth: environment.horizontalSizeClass == GlassSizeClass.compact,
    compactHeight: environment.verticalSizeClass == GlassSizeClass.compact,
  );
  // Over a docked sheet, a stacked one leaves a band of it showing above.
  final band = overDocked ? topOffset : 0.0;
  final size = sheet.formSize ?? SheetStance.formSize(_screenOf(context));
  final stance = _stanceAt(
    context,
    sizing: sheet.sizing,
    placement: sheet.placement,
    detented: detented,
    keyboard: keyboard,
    formSize: Size(size.width, cardHeight ?? size.height),
  );
  final window = MediaQuery.sizeOf(context);
  return (
    window: window,
    stance: stance,
    padding: switch (stance) {
      FloatingSheetStance(:final frame) ||
      FormSheetStance(:final frame) => EdgeInsets.only(
        top: frame.top,
        bottom: window.height - frame.bottom,
      ),
      FullScreenSheetStance() => EdgeInsets.only(bottom: padding.bottom),
      InsetSheetStance(:final frame) => EdgeInsets.only(
        top: frame.top + band,
        bottom: padding.bottom,
      ),
      EdgeAttachedSheetStance() => EdgeInsets.only(
        top: padding.top + band,
        bottom: padding.bottom,
      ),
    },
    keyboard: keyboard,
    topOffset: topOffset,
    horizontalSizeClass: environment.horizontalSizeClass,
    verticalSizeClass: environment.verticalSizeClass,
    banded: band > 0,
    insetBothSides: padding.left > 0 && padding.right > 0,
    cornerRadius: sheet.cornerRadius,
    cardRoom: cardHeight != null && stance is FormSheetStance
        ? SheetStance.formFrame(
            MediaQuery.sizeOf(context),
            padding,
            Size(size.width, double.infinity),
          ).height
        : null,
  );
}

/// Where a sheet shown at [context] stands, asking for [sizing], over a
/// keyboard [keyboard] tall; a sheet [detented] below the large detent
/// asking for the form sizing stands at [placement] in a tablet's regular
/// window, as wide as [formSize], the size of a form sheet's card.
SheetStance _stanceAt(
  BuildContext context, {
  required GlassSheetSizing sizing,
  required GlassSheetPlacement placement,
  required bool detented,
  required double keyboard,
  required Size formSize,
}) {
  final window = MediaQuery.sizeOf(context);
  final padding = _safeAreaOf(context);
  final environment = GlassEnvironment.of(context);
  if (detented &&
      sizing == GlassSheetSizing.form &&
      environment.formFactor != GlassFormFactor.phone &&
      environment.isRegularWidth &&
      environment.isRegularHeight) {
    final room = window.width - padding.horizontal;
    final width = math.min(formSize.width, room);
    // A card that fills its room, as on one half of a foldable, has less to
    // stand off the side.
    final margin = math.min(SheetLayout.detachedWindowMargin, room - width);
    final leading = padding.left + margin;
    final trailing = window.width - padding.right - margin - width;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final left = switch (placement) {
      GlassSheetPlacement.leading => rtl ? trailing : leading,
      GlassSheetPlacement.trailing => rtl ? leading : trailing,
      GlassSheetPlacement.automatic ||
      GlassSheetPlacement.center => (window.width - width) / 2,
    };
    return FloatingSheetStance(
      Rect.fromLTRB(
        left,
        padding.top,
        left + width,
        window.height - padding.bottom,
      ),
    );
  }
  return SheetStance.of(
    window: window,
    padding: padding,
    viewPadding: MediaQuery.viewPaddingOf(context),
    regularWidth: environment.isRegularWidth,
    regularHeight: environment.isRegularHeight,
    phone: environment.formFactor == GlassFormFactor.phone,
    duo: PhoneWindow.isDuo(context),
    form: sizing == GlassSheetSizing.form,
    keyboard: keyboard,
    cardSize: formSize,
  );
}

// The screen's longer side in points: the display's, else the window's.
double _screenOf(BuildContext context) {
  final display = View.maybeOf(context)?.display;
  final ratio = display?.devicePixelRatio ?? 0;
  return ratio > 0
      ? (display!.size / ratio).longestSide
      : MediaQuery.sizeOf(context).longestSide;
}

/// The media a sheet's content lays out in: the sheet's [size] where it
/// stands apart from the window's width (null keeps the window's), the safe
/// area [padding] and [viewPadding] the sheet leaves its content, and a
/// compact width where [compactWidth] says so, as a form sheet's content
/// has. Of the window's insets the content sees the part [keyboard] of the
/// keyboard that covers the sheet's bottom, in the sheet's own points, as
/// its bottom view inset ([GlassKeyboard.heightOf]), so content that
/// resizes by the view insets ends above it, and the keyboard the platform
/// reports coming to rest [restKeyboard] over it ([GlassKeyboard.of]).
Widget _sheetMedia(
  MediaQueryData media, {
  required EdgeInsets padding,
  required double keyboard,
  required double restKeyboard,
  required Widget child,
  Size? size,
  EdgeInsets viewPadding = EdgeInsets.zero,
  bool compactWidth = false,
}) => GlassKeyboardInsets(
  data: media.copyWith(
    size: size ?? media.size,
    padding: padding,
    viewPadding: viewPadding,
    viewInsets: EdgeInsets.zero,
  ),
  height: keyboard,
  restHeight: restKeyboard,
  child: GlassEnvironmentOverride(
    horizontalSizeClass: compactWidth ? GlassSizeClass.compact : null,
    child: child,
  ),
);
