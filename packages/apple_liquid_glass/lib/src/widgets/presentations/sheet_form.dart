part of 'sheet.dart';

/// How a sheet sizes in a window regular in width and height on a tablet,
/// as an iPad's is; on a phone, the iPhone Duo included, both sizings are
/// the page sheet.
///
/// UIKit: `UIModalPresentationStyle.pageSheet` and `.formSheet`. SwiftUI:
/// `presentationSizing(.page)` and `.form`.
enum GlassSheetSizing {
  /// The sheet with its detents (UIKit's page sheet): across the window on
  /// a phone and in a narrow window, clear of the window's edges and 936
  /// points wide in a tablet's wider window.
  page,

  /// A card centered in the window, sized by the screen, that slides up from
  /// below it (UIKit's form sheet, the style of a view controller UIKit
  /// presents without one set).
  ///
  /// With a detent other than the large one, in a tablet's window regular
  /// across and down, it is a column the card's width that floats on the
  /// window's bottom safe area at its detents, where [GlassSheetPlacement] puts
  /// it.
  form,
}

/// Where a form sheet with detents stands in a tablet's regular window.
///
/// UIKit: `UISheetPresentationController.preferredPlacement`. SwiftUI:
/// `presentationPlacement(_:)`.
///
/// On a phone and in a narrow window every sheet hangs across the bottom and
/// the placement does nothing; in a wide one a form sheet with detents stands
/// 25 points in from the window's leading or trailing side, or in its middle.
///
/// Measured on the iOS 27.2 simulator, on an iPad Pro 11 inch (sheets passport,
/// "Laws from UIKit's code").
enum GlassSheetPlacement {
  /// The system's choice: the middle.
  automatic,

  /// 25 points in from the window's leading side.
  leading,

  /// In the middle of the window.
  center,

  /// 25 points in from the window's trailing side.
  trailing,
}

/// Where a sheet shown at [context] stands, asking for [sizing], over a
/// keyboard [keyboard] tall; a sheet [detented] below the large detent
/// asking for the form sizing stands at [placement] in a tablet's regular
/// window, as wide as [formSize] or UIKit's form sheet.
SheetPlacement _placementAt(
  BuildContext context, {
  GlassSheetSizing sizing = GlassSheetSizing.page,
  GlassSheetPlacement placement = GlassSheetPlacement.automatic,
  bool detented = false,
  double keyboard = 0,
  Size? formSize,
}) {
  final window = MediaQuery.sizeOf(context);
  final padding = MediaQuery.paddingOf(context);
  final environment = GlassEnvironment.of(context);
  if (detented &&
      sizing == GlassSheetSizing.form &&
      environment.formFactor != GlassFormFactor.phone &&
      environment.isRegularWidth &&
      environment.isRegularHeight) {
    final width = math.min(
      (formSize ?? SheetPlacement.formSize(_screenOf(context))).width,
      window.width - padding.horizontal,
    );
    const margin = SheetLayout.detachedWindowMargin;
    final leading = padding.left + margin;
    final trailing = window.width - padding.right - margin - width;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final left = switch (placement) {
      GlassSheetPlacement.leading => rtl ? trailing : leading,
      GlassSheetPlacement.trailing => rtl ? leading : trailing,
      GlassSheetPlacement.automatic ||
      GlassSheetPlacement.center => (window.width - width) / 2,
    };
    return SheetPlacement.at(
      Rect.fromLTRB(
        left,
        padding.top,
        left + width,
        window.height - padding.bottom,
      ),
    );
  }
  return SheetPlacement.of(
    window: window,
    padding: padding,
    viewPadding: MediaQuery.viewPaddingOf(context),
    regularWidth: environment.isRegularWidth,
    regularHeight: environment.isRegularHeight,
    phone: environment.formFactor == GlassFormFactor.phone,
    form: sizing == GlassSheetSizing.form,
    screen: _screenOf(context),
    keyboard: keyboard,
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

/// A form sheet: the card at its place, slid down by the motion's progress
/// from below the window, glass with corners of 32, its content in a
/// compact width. It does not follow a finger; a fast or long drag down
/// dismisses it at the lift ([SheetLayout.formReleaseDismisses], iOS 27.2
/// simulator).
class _FormSheetView extends StatefulWidget {
  const _FormSheetView({required this.motion, required this.spec});

  final FullScreenMotion motion;
  final _SheetSpec spec;

  @override
  State<_FormSheetView> createState() => _FormSheetViewState();
}

class _FormSheetViewState extends State<_FormSheetView> implements _SheetHost {
  @override
  final ScrollController _scroll = ScrollController();
  @override
  final ValueNotifier<int> _detent = ValueNotifier<int>(0);
  late final List<Interaction> _interactions = [
    DragInteraction(axis: Axis.vertical, onEnd: _released),
  ];
  double _travel = 0;
  late MotionSelection<double> _drop = _dropOf();

  _SheetSpec get _spec => widget.spec;

  MotionSelection<double> _dropOf() {
    final travel = _travel;
    return widget.motion.select((m) => (1 - m.progress) * travel);
  }

  @override
  List<GlassSheetDetent> get detents => _spec.detents;

  @override
  GlassSheetDetent get detent => detents[_detent.value];

  @override
  void animateTo(GlassSheetDetent detent) {}

  @override
  void invalidateDetents() {}

  @override
  void initState() {
    super.initState();
    _detent.value = math.max(
      0,
      detents.indexOf(_spec.initialDetent ?? detents[0]),
    );
    _spec.controller?._attach(this);
  }

  @override
  void dispose() {
    _spec.controller?._detach(this);
    _scroll.dispose();
    _detent.dispose();
    super.dispose();
  }

  void _released(DragInteractionDetails details) {
    if (!SheetLayout.formReleaseDismisses(
      travel: details.translation.dy,
      velocity: details.velocity.dy,
    )) {
      return;
    }
    final handle = PresentationHandle.of(context);
    if (!handle.isDismissing) handle.dismiss(DismissTrigger.interaction);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboard = GlassKeyboard.heightOf(context);
    final size =
        _spec.lookOf(context).formSize ??
        SheetPlacement.formSize(_screenOf(context));
    final rect = SheetPlacement.formFrame(
      media.size,
      media.padding,
      size,
      keyboard: keyboard,
    );
    final travel = media.size.height - rect.top;
    if (travel != _travel) {
      _travel = travel;
      _drop = _dropOf();
    }
    final text = TextStyle(
      fontSize: 17,
      color: GlassTheme.labelColorOf(context),
    ).merge(_spec.lookOf(context).textStyle);
    double coveredBy(double keyboard, Rect rect) =>
        math.max(0, rect.bottom - (media.size.height - keyboard));
    final covered = coveredBy(keyboard, rect);
    final rest = GlassKeyboard.of(context).restHeight;
    final content = _sheetMedia(
      context,
      media,
      size: rect.size,
      padding: EdgeInsets.zero,
      keyboard: covered,
      restKeyboard: coveredBy(
        rest,
        SheetPlacement.formFrame(
          media.size,
          media.padding,
          size,
          keyboard: rest,
        ),
      ),
      compactWidth: true,
      child: DefaultTextStyle(
        style: GlassTextScale.of(context).resolve(
          text.copyWith(
            color: GlassDynamicColor.resolve(text.color!, context),
          ),
        ),
        child: GlassOwnBars(child: Builder(builder: _spec.builder)),
      ),
    );
    const shape = LiquidRoundedSuperellipse(radius: SheetLayout.detachedRadius);
    return _SheetScope(
      state: this,
      child: _DetentScope(
        state: this,
        detent: _detent,
        child: Stack(
          children: [
            Positioned.fromRect(
              rect: rect,
              child: MotionTransition(
                translateY: _drop,
                child: InputRegion(
                  interactions: _interactions,
                  child: GlassSurface(
                    shape: shape,
                    role: GlassRole.panel,
                    child: ClipRSuperellipse(
                      borderRadius: const BorderRadius.all(
                        Radius.circular(SheetLayout.detachedRadius),
                      ),
                      child: GlassMaterialScope(
                        glass: const AlwaysStoppedAnimation<double>(1),
                        child: content,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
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
/// A sheet is no part of the window's first row or of the Duo's column:
/// its bars lie flat, as UIKit's do.
Widget _sheetMedia(
  BuildContext context,
  MediaQueryData media, {
  required EdgeInsets padding,
  required double keyboard,
  required double restKeyboard,
  required Widget child,
  Size? size,
  EdgeInsets viewPadding = EdgeInsets.zero,
  bool compactWidth = false,
}) => MediaQuery(
  data: media.copyWith(
    size: size ?? media.size,
    padding: padding,
    viewPadding: viewPadding,
    viewInsets: EdgeInsets.only(bottom: keyboard),
  ),
  child: GlassKeyboardInternal.restingIn(
    context,
    restHeight: restKeyboard,
    child: NavigationBarWindow(
      size: BarRoom.presentedSizeOf(context),
      rowTop: NavigationBarWindow.sheetRowTop,
      child: GlassEnvironmentOverride(
        horizontalSizeClass: compactWidth ? GlassSizeClass.compact : null,
        windowControls: GlassWindowControls.none,
        barColumn: GlassBarColumn.none,
        occlusions: const [],
        child: child,
      ),
    ),
  ),
);
