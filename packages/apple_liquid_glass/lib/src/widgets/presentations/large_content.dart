import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/raw/large_content.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Shows what a control says large, in the middle of the window, while a
/// finger holds it at an accessibility text size: for a control that does not
/// grow with the text.
///
/// UIKit: `UILargeContentViewerInteraction`. SwiftUI:
/// `accessibilityShowsLargeContentViewer(_:)`. Flutter: no equivalent.
///
/// The tabs of a `GlassTabBar` with the circle beside them, the segments of a
/// `GlassSegmentedControl` and the buttons of a `GlassNavigationBar` and a
/// `GlassToolbar` do so by themselves, as on iOS, where they stay small at
/// every text size: wrap a control of the app's own that does too, such as one
/// in a `GlassBarCustomItem` or beside the tabs (`GlassTabBarCustomTrailing`).
///
/// ```dart
/// GlassBarCustomItem(
///   child: GlassLargeContentViewer(
///     title: 'Day',
///     icon: const Icon(CupertinoIcons.calendar),
///     child: DayBadge(day: 12, onPressed: openToday),
///   ),
/// )
/// ```
///
/// At the five accessibility sizes ([GlassTextScale.isAccessibilitySize]) a
/// finger that rests on [child] for 0.15 seconds brings up a card with [icon]
/// over [title], whose text has the size of a title at that setting. The touch
/// stays the child's: a button answers the lift, and a menu that a hold opens
/// waits for 1.3 seconds, as the card goes. In a glass bar the finger slides
/// from button to button and the one it lifts from answers; a disabled one
/// shows its card pale. The card takes no touch and no focus, and a screen
/// reader, which reads the control itself, passes it by. At the other sizes,
/// and with no `Overlay` above, nothing shows.
///
/// The card is square while the window has the width, and light in the dark
/// too. What lies under it shows through, blurred, except under Reduce
/// Transparency and on flat glass. A keyboard leaves the card in the middle of
/// the window, but where it would cover some of it: iOS draws the card over the
/// keyboard, which an app cannot, so here it moves up.
///
/// Fidelity. Measured on the iOS 27.3 simulator: when the card comes and goes,
/// its size, place and colors, how far it blurs what lies under it, the place
/// of its glyph and that a disabled button of a bar shows it pale; on 27.2 its
/// corners. NEAR: how a card that is larger than what it holds shares the rest
/// above and below its title.
///
/// See also:
///
///  * `GlassTooltip`, which names a control for a resting mouse.
class const GlassLargeContentViewer({
  /// The control.
  required final Widget child,

  /// What the card says, or null for a glyph alone.
  ///
  /// UIKit: `largeContentTitle`.
  final String? title,

  /// The card's glyph, grown to its size whatever size it has, or null for a
  /// title alone.
  ///
  /// UIKit: `largeContentImage`.
  final Widget? icon,

  /// Whether a finger that holds the control brings the card up, false for one
  /// that is disabled.
  ///
  /// UIKit: `showsLargeContentViewer`.
  final bool enabled = true,

  super.key,
}) extends StatefulWidget {
  /// Shows [icon] and [title] large while [child] is held.
  this
    : assert(
        title != null || icon != null,
        'GlassLargeContentViewer shows a title, an icon or both: give one.',
      );

  @override
  State<GlassLargeContentViewer> createState() =>
      _GlassLargeContentViewerState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(StringProperty('title', title, defaultValue: null))
      ..add(DiagnosticsProperty<Widget>('icon', icon, defaultValue: null))
      ..add(FlagProperty('enabled', value: enabled, ifFalse: 'disabled'));
  }
}

class _GlassLargeContentViewerState() extends State<GlassLargeContentViewer> {
  late final _stage = LargeContentStage<State>(
    this,
    itemAt: (touch) => touch.isInside ? this : null,
    contentOf: (context, _) =>
        LargeContentCard(title: widget.title, icon: widget.icon),
  );
  late final _press = LargeContentPress<State>(stage: _stage, around: true);
  late final _interactions = [_press];

  @override
  void dispose() {
    _stage.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _stage.follow(context, enabled: widget.enabled);
    return InputRegion(
      interactions: _interactions,
      reach: glassButtonReach,
      child: _stage.over(
        LargeContentScope(
          press: _press,
          shows: _stage.isActive,
          child: widget.child,
        ),
      ),
    );
  }
}

/// The card of a [GlassLargeContentViewer]: [icon] over [title].
@internal
class const LargeContentCard({
  required final String? title,
  required final Widget? icon,

  /// Whether the control answers a lift: one that does not is drawn pale.
  final bool enabled = true,
  super.key,
}) extends StatelessWidget {
  /// Draws the card.
  this;

  /// The card of a control that shows [label], which [title] names where a
  /// screen reader reads it otherwise: a text is the card's title, anything
  /// else its glyph.
  factory of(Widget? label, {String? title, bool enabled = true}) {
    final text = glassLabelTextOf(label);
    final drawsText = text != null && label is! Icon;
    return LargeContentCard(
      title: drawsText ? text : title ?? text,
      icon: drawsText ? null : label,
      enabled: enabled,
    );
  }

  static const double _side = 220;
  static const double _margin = 16;
  static const double _sideMargin = 48;
  static const double _padding = 18;
  static const double _iconTop = 35;
  static const double _iconTopMost = 54;
  static const double _iconSize = 68;
  static const double _titleTop = 18.5;
  static const double _titleBottom = 24.5;
  static const double _spareUnderTitle = 0.37;
  static const _radius = BorderRadius.all(Radius.circular(16));

  // The glyph's size before it is grown to the card's: a bar's.
  static const double _glyph = 24;

  static const double _ownShare = 0.81;
  static const double _ownLevel = 243;
  static const _fill = <double>[
    1 - _ownShare, 0, 0, 0, _ownShare * _ownLevel, //
    0, 1 - _ownShare, 0, 0, _ownShare * _ownLevel, //
    0, 0, 1 - _ownShare, 0, _ownShare * _ownLevel, //
    0, 0, 0, 1, 0, //
  ];
  static const double _blur = 30;
  static const _flatFill = Color(0xFFF5F5F5);
  static const _opaqueFill = Color(0xFFDEDEDE);
  static const _content = Color.from(alpha: 0.57, red: 0, green: 0, blue: 0);
  static const _disabledContent = Color.from(
    alpha: 0.155,
    red: 0,
    green: 0,
    blue: 0,
  );

  @override
  Widget build(BuildContext context) => MotionCopy(
    child: GlassPresentationBoundary(
      level: null,
      child: Padding(
        padding: const EdgeInsets.all(_margin),
        child: LayoutBuilder(builder: _build),
      ),
    ),
  );

  Widget _build(BuildContext context, BoxConstraints room) {
    const role = GlassTextRole.title1;
    final scale = GlassTextScale.of(context, role: role);
    final color = enabled ? _content : _disabledContent;
    final style = GlassTheme.textStyleOf(context, role).copyWith(color: color);
    final widest = math.max(
      _side,
      room.maxWidth - 2 * (_sideMargin - _margin),
    );
    final title = this.title;
    final text = title == null
        ? Size.zero
        : scale
              .measure(
                title,
                style,
                textDirection: Directionality.of(context),
                maxWidth: widest - 2 * _padding,
                textWidthBasis: TextWidthBasis.longestLine,
              )
              .size;
    final tall =
        text.height +
        (icon == null
            ? 2 * _titleBottom
            : _iconTop + _iconSize + _titleTop + _titleBottom);
    final width = math.min(
      widest,
      [_side, text.width + 2 * _padding, tall].reduce(math.max),
    );
    final height = math.max(width, tall);
    final label = title == null
        ? null
        : Text(
            title,
            style: scale.resolve(style),
            textScaler: scale.scaler,
            textAlign: TextAlign.center,
          );
    final glyph = icon == null
        ? null
        : SizedBox.square(
            dimension: _iconSize,
            child: FittedBox(
              child: IconTheme(
                data: IconThemeData(size: _glyph, color: color),
                child: icon!,
              ),
            ),
          );
    final iconTop = math.min(_iconTopMost, _iconTop + height - tall);
    final spare = height - tall - (iconTop - _iconTop);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: ClipRSuperellipse(
        borderRadius: _radius,
        child: SizedBox(
          width: width,
          height: height,
          child: Stack(
            children: [
              Positioned.fill(
                child: GlassBackdropFill(
                  matrix: _fill,
                  blur: _blur,
                  fallback: GlassTraits.of(context).reduceTransparency
                      ? _opaqueFill
                      : _flatFill,
                ),
              ),
              if (glyph != null && label != null) ...[
                Positioned(
                  top: iconTop,
                  left: 0,
                  right: 0,
                  child: Center(child: glyph),
                ),
                Positioned(
                  left: _padding,
                  right: _padding,
                  bottom: _titleBottom + spare * _spareUnderTitle,
                  child: label,
                ),
              ] else
                Positioned.fill(child: Center(child: glyph ?? label)),
            ],
          ),
        ),
      ),
    );
  }
}
