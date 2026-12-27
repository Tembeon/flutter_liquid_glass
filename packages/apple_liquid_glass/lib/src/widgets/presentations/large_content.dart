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
/// finger that rests on [child] for half a second brings up a card with [icon]
/// over [title], whose text has the size of a title at that setting. The touch
/// stays the child's: a button answers the lift, and a menu that a hold opens
/// waits until the card could be read. In a glass bar the finger slides from
/// button to button and the one it lifts from answers. The card takes no touch
/// and no focus, and a screen reader, which reads the control itself, passes it
/// by. At the other sizes, and with no `Overlay` above, nothing shows.
///
/// Fidelity. Measured on the iOS 27.2 simulator at the largest size: the card's
/// size, corners, place and colors in the light, and the size of its glyph and
/// text (tab bar passport, "Large content viewer and IC platter"). NEAR: the
/// card is filled with the color iOS's frosted material has over a white page,
/// and its dark colors, the half second, the fades, the wrapping of a long
/// title, the wait of a menu and that a disabled button of ours shows no card
/// are not measured.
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
  late final _interactions = [LargeContentPress(stage: _stage, around: true)];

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
        LargeContentScope(shows: _stage.isActive, child: widget.child),
      ),
    );
  }
}

/// The card of a [GlassLargeContentViewer]: [icon] over [title].
@internal
class const LargeContentCard({
  required final String? title,
  required final Widget? icon,
  super.key,
}) extends StatelessWidget {
  /// Draws the card.
  this;

  /// The card of a control that shows [label], which [title] names where a
  /// screen reader reads it otherwise: a text is the card's title, anything
  /// else its glyph.
  factory of(Widget? label, {String? title}) {
    final text = glassLabelTextOf(label);
    final drawsText = text != null && label is! Icon;
    return LargeContentCard(
      title: drawsText ? text : title ?? text,
      icon: drawsText ? null : label,
    );
  }

  static const double _side = 217;
  static const double _margin = 16;
  static const double _padding = 16;
  static const double _iconTop = 21;
  static const double _iconSize = 68;
  static const double _titleBottom = 29;
  static const _shape = RoundedSuperellipseBorder(
    borderRadius: BorderRadius.all(Radius.circular(16)),
  );

  // The glyph's size before it is grown to the card's: a bar's.
  static const double _glyph = 24;

  static const _fill = GlassDynamicColor.withBrightness(
    color: Color(0xFFF5F6F5),
    darkColor: Color(0xFF252525),
  );
  static const _content = GlassDynamicColor.withBrightnessAndContrast(
    color: Color(0xFF6B6D6B),
    darkColor: Color(0xFFB0B0B0),
    highContrastColor: Color(0xFF000000),
    darkHighContrastColor: Color(0xFFFFFFFF),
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
    final color = GlassDynamicColor.resolve(_content, context);
    final style = GlassTheme.textStyleOf(context, role).copyWith(color: color);
    final title = this.title;
    final text = title == null
        ? Size.zero
        : scale
              .measure(
                title,
                style,
                textDirection: Directionality.of(context),
                maxWidth: math.max(0, room.maxWidth - 2 * _padding),
              )
              .size;
    final width = math.max(_side, text.width + 2 * _padding);
    final titled = text.height + _titleBottom;
    final height = math.max(
      width,
      icon == null ? titled : _iconTop + _iconSize + titled,
    );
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
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: GlassDynamicColor.resolve(_fill, context),
          shape: _shape,
        ),
        child: SizedBox(
          width: width,
          height: height,
          child: switch ((glyph, label)) {
            (final glyph?, final label?) => Padding(
              padding: const EdgeInsets.fromLTRB(
                _padding,
                _iconTop,
                _padding,
                _titleBottom,
              ),
              child: Column(
                children: [
                  Expanded(child: Center(child: glyph)),
                  label,
                ],
              ),
            ),
            _ => Center(child: glyph ?? label),
          },
        ),
      ),
    );
  }
}
