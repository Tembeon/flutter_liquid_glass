import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/foundation/kept_child.dart';
import 'package:apple_liquid_glass/src/foundation/misuse.dart';
import 'package:apple_liquid_glass/src/foundation/traits.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/raw/toaster.dart'
    show showToast, toastDuration;
import 'package:apple_liquid_glass/src/widgets/controls/button.dart';
import 'package:apple_liquid_glass/src/widgets/controls/button_style.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/motion_style.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/raw.dart' show GlassToastEntry;

part 'package:apple_liquid_glass/src/widgets/presentations/toast.style.g.dart';

/// Shows [toast] on the nearest [GlassToaster] above [context], for
/// [duration] or, when [duration] is null, until it is dismissed.
///
/// ```dart
/// showGlassToast(
///   context: context,
///   toast: GlassToast(
///     title: const Text('Moved to Archive'),
///     action: GlassToastAction(
///       onPressed: unarchive,
///       child: const Text('Undo'),
///     ),
///   ),
/// );
/// ```
///
/// Any context under the toaster works, a page's or its navigator's: the
/// toast belongs to the toaster and outlives the page that showed it. It
/// throws without a toaster.
///
/// [toast] is usually a [GlassToast] and may be any widget. The entry this
/// returns dismisses it from outside, a [GlassToastAction] and
/// [GlassToastEntry.of] from within. A toast that changes while it is up is a
/// widget that rebuilds, such as a [ValueListenableBuilder] or one with a
/// state.
///
/// See also:
///
///  * [GlassToaster], where its toasts show.
///  * [GlassToast], what they usually are.
///  * `ScaffoldMessenger.showSnackBar`, Flutter's way to the same.
GlassToastEntry showGlassToast({
  required BuildContext context,
  required Widget toast,
  Duration? duration = GlassToaster.duration,
}) => showToast(
  context,
  toast,
  duration,
  caller: 'showGlassToast',
  toaster: 'GlassToaster',
  hint:
      'Put a GlassToaster above the navigator, in the builder of the app '
      'under the GlassScope, or make the app a GlassApp, which has one.',
);

/// Where the toasts of [showGlassToast] show: over [child], at the top
/// center of its safe area.
///
/// UIKit has no toast; this is the package's own. Flutter:
/// `ScaffoldMessenger` with its `SnackBar`s.
///
/// Put it above the navigator, under the `GlassScope` and the theme its
/// toasts draw with, as in `WidgetsApp.builder`. It stacks the toasts down
/// from the top, newest first, at most [maxShown]: a newer one dismisses
/// the oldest that leaves on its own, and one that stays until it is
/// dismissed goes, the oldest first, only when all the others stay too; one
/// under a finger or the mouse goes only when all the others are too. Each
/// toast leaves on its own after its duration, unless a mouse rests on it or a
/// finger holds it; a toast with an action ([GlassToastAction]) stays while a
/// screen reader navigates (`MediaQuery.accessibleNavigationOf`), as a
/// `SnackBar` does. A swipe up dismisses a toast. A toast shown or dismissed
/// from a build or a layout, or dismissed from a dispose, counts at once and
/// shows or leaves in the next frame drawn. A State's own context finds no
/// toaster any more in its dispose, so a toast is not shown there.
///
/// The stack stands clear of the bars in sight at its edge: a page's
/// navigation bar (its row, not the large title that scrolls away) or toolbar,
/// a `GlassSafeAreaBar`, a tab bar and a `GlassKeyboardBar`, on a page as in a
/// sheet. As pages, tabs and sheets come and go it moves on its spring; with
/// the window's size and the keyboard it goes along at once. A bar of the app's
/// own counts in a `GlassPageScaffold`, a `GlassSafeAreaBar` or a
/// `GlassFloatingTabBar`.
///
/// The stack keeps the theme's [GlassToastMetrics.margin] from the safe
/// area's edges and the bars, and its [GlassToastMetrics.gap] between two
/// toasts, and a toast grows at most to its [GlassToastMetrics.maxWidth]: the
/// [GlassToastStyle] of the `GlassTheme` above the toaster places them, and
/// a toast's own style does not. On a view a hinge or a fold splits it stands
/// on one part, the left or the lower one, as an alert does.
///
/// The toasts are not modal: they take no focus, and touches beside them
/// reach the app. Tab moves between the root navigator's top page and a
/// toast's action, as if the toasts lay among its routes. Screen readers
/// hear a toast as it shows (a live region) and can dismiss it. With no
/// toast the toaster adds nothing to [child]: no layer, no frame.
///
/// Fidelity. Nothing is measured: iOS shows its own notices, such as a
/// paste's, as glass capsules at the top, and the toast follows that look;
/// the sizes, springs and durations are this package's.
///
/// See also:
///
///  * [showGlassToast], which shows toasts on it.
///  * [GlassToast], the usual toast.
///  * `RawGlassToaster`, the toaster without its look, for toasts at another
///    edge, with their own motion and swipe.
class const GlassToaster({
  /// The app under the toasts.
  required final Widget child,

  /// Where the toast stack aligns inside the padded area.
  final AlignmentGeometry alignment = Alignment.topCenter,

  /// The most toasts shown at once; 3 by default.
  final int maxShown = 3,
  super.key,
}) extends StatelessWidget {
  /// Creates a toaster over [child].
  this
    : assert(maxShown > 0, 'GlassToaster.maxShown is above 0, not $maxShown.');

  /// How long a toast shows by default.
  static const Duration duration = toastDuration;

  @override
  Widget build(BuildContext context) {
    assert(
      debugCheckToasterInApp(context, toaster: 'GlassToaster'),
      'a place for the toasts',
    );
    final style = GlassTheme.styleOf<GlassToastStyle>(context);
    final metrics = style?.metrics ?? const GlassToastMetrics();
    return RawGlassToaster(
      alignment: alignment,
      maxShown: maxShown,
      margin: metrics.margin,
      gap: metrics.gap,
      maxWidth: metrics.maxWidth,
      minHeight: 2 * metrics.cornerRadius,
      planner: switch (style?.motion) {
        final motion? => _ToastPlanner(motion, Directionality.of(context)),
        null => ToastMotion.planner,
      },
      child: child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        DiagnosticsProperty<AlignmentGeometry>(
          'alignment',
          alignment,
          defaultValue: Alignment.topCenter,
        ),
      )
      ..add(IntProperty('maxShown', maxShown, defaultValue: 3));
  }
}

/// The toasts of a toaster in the app's own motion: [style] over
/// [ToastMotion.planner].
@immutable
final class const _ToastPlanner(
  final GlassPresentationMotionStyle style,
  final TextDirection direction,
) extends LayoutPlanner {
  @override
  MotionAnimation get animation => style.open ?? ToastMotion.planner.animation!;

  @override
  Map<Object, LayoutPlan> plan(LayoutChange change) {
    final plans = ToastMotion.planner.plan(change);
    final away = style.transition?.wornAt(0, direction: direction);
    return {
      for (final MapEntry(:key, :value) in change.entries.entries)
        key: switch (value) {
          LayoutStaying() => LayoutPlan(animation: change.animation),
          LayoutEntering() => LayoutPlan(
            animation: change.animation,
            absent: away ?? plans[key]!.absent,
          ),
          LayoutLeaving() => LayoutPlan(
            // Null jumps, as a change without an animation does.
            animation: change.animation == null
                ? null
                : style.close ?? ToastMotion.planner.animation,
            absent: away ?? plans[key]!.absent,
          ),
        },
    };
  }

  @override
  bool operator ==(Object other) =>
      other is _ToastPlanner &&
      other.style == style &&
      other.direction == direction;

  @override
  int get hashCode => Object.hash(style, direction);
}

/// Draws a [GlassToast] from [GlassToastDetails].
///
/// See also:
///
///  * [GlassToastStyle.builder], which takes one.
typedef GlassToastBuilder = Widget Function(
  BuildContext context,
  GlassToastDetails details,
);

/// What a [GlassToast] gives [GlassToastStyle.builder]: what it says and its
/// look.
///
/// See also:
///
///  * [GlassToastBackground] and [GlassToastContent], the parts of the default
///    look, which a builder may keep.
@immutable
final class const GlassToastDetails({
  /// What the toast says ([GlassToast.title]).
  required final Widget title,

  /// The sizes the toast draws with.
  required final GlassToastMetrics metrics,

  /// The look the toast draws with: its own style over the theme's and the
  /// defaults.
  ///
  /// The parts draw with it unless they are given a style of their own, so a
  /// builder set on the theme keeps each toast's colors.
  required final GlassToastStyle style,

  /// What stands before the text, or null for nothing ([GlassToast.icon]).
  final Widget? icon,

  /// What the toast adds under its title, or null for nothing
  /// ([GlassToast.subtitle]).
  final Widget? subtitle,

  /// The toast's action, marked as one, or null for none
  /// ([GlassToast.action]).
  final Widget? action,
}) {
  /// Details of a toast that says [title].
  this;
}

/// The geometry of a [GlassToast] and of the stack a [GlassToaster] shows
/// toasts in.
///
/// A toast reads the body's fields from its [GlassToastStyle] over the
/// theme's. The toaster reads [margin], [gap] and [maxWidth] from the
/// theme's style alone, at its own context.
///
/// Fidelity. Nothing is measured: the defaults are this package's, after the
/// glass capsules iOS shows its own notices in.
///
/// See also:
///
///  * [GlassToastStyle.metrics], which holds them.
@immutable
final class const GlassToastMetrics({
  /// The radius of the body's corners, 22 by default: half the least height
  /// of a toast, so a toast of one line is a capsule.
  final double cornerRadius = 22,

  /// The size of the icon at the default text size, 20 by default; it
  /// grows with the text size setting as the title does.
  final double iconSize = 20,

  /// The space between the icon and the text, 10 by default.
  final double iconGap = 10,

  /// The space between the text and the action, 8 by default.
  final double actionGap = 8,

  /// The space before the text of a toast without an icon, 20 by default.
  final double leadingInset = 20,

  /// The space before the icon, 14 by default.
  final double leadingInsetWithIcon = 14,

  /// The space above and below the text of a toast without an action, 12 by
  /// default.
  final double verticalInset = 12,

  /// The space above, after and below the content of a toast with an
  /// action, 4 by default.
  final double actionInset = 4,

  /// The space after the text of a toast without an action, 20 by default.
  final double trailingInset = 20,

  /// The space between the safe area's edges, or the bars there, and the stack,
  /// 8 by default.
  final double margin = 8,

  /// The space between two toasts of the stack, 8 by default.
  final double gap = 8,

  /// The widest a toast of the stack grows, 400 by default.
  final double maxWidth = 400,
}) with Diagnosticable, _$GlassToastMetrics {
  /// Describes a toast's geometry; a field left out takes its default.
  this;

  /// The metrics between [a] and [b] at [t]; a null end jumps to the other
  /// at the middle.
  static GlassToastMetrics? lerp(
    GlassToastMetrics? a,
    GlassToastMetrics? b,
    double t,
  ) => _$lerpGlassToastMetrics(a, b, t);
}

/// The look of a [GlassToast]; a null field leaves it to the theme's style,
/// then the default.
///
/// The theme's style also places the toaster's stack: its [metrics] give
/// the stack's margin, the gap between toasts and the widest a toast grows
/// ([GlassToaster]), and its [motion] how they come and go.
///
/// See also:
///
///  * [GlassToast], the toast it styles.
///  * [GlassToastMetrics], its geometry.
@immutable
final class const GlassToastStyle({
  /// The tint of the toast's glass, or null for untinted glass, the
  /// default.
  ///
  /// Glass of a toast's height blurs little, as every small body on iOS does:
  /// text it comes over, such as the title of a bar, shows through behind its
  /// own. A tint of the page's color covers it.
  final Color? backgroundColor,

  /// The icon and the title; the label of [GlassTheme.colorsOf] by default.
  /// A color in [titleTextStyle] wins over it for the title.
  final Color? foregroundColor,

  /// The subtitle; the secondary label of [GlassTheme.colorsOf] by default.
  /// A color in [subtitleTextStyle] wins over it.
  final Color? subtitleColor,

  /// The title, over the theme's subheadline style, 15 points; semibold by
  /// default.
  ///
  /// It merges before the text size setting resolves the role, so a weight
  /// given here draws on the system font's weight axis.
  final TextStyle? titleTextStyle,

  /// The subtitle, over the theme's footnote style, 13 points regular.
  final TextStyle? subtitleTextStyle,

  /// The geometry of the toast's body and, in the theme's style, of the
  /// toaster's stack; null leaves it to the theme, then the defaults of
  /// [GlassToastMetrics].
  final GlassToastMetrics? metrics,

  /// Draws the whole toast, or null for the default look, a [GlassToastContent]
  /// on a [GlassToastBackground].
  ///
  /// It gets what the [GlassToast] was given and its look. The toaster keeps
  /// the place, the motion, the swipe and the time. Of this style the colors,
  /// the text and the geometry are the two parts', which a builder may keep.
  final GlassToastBuilder? builder,

  /// How toasts come and go, and make room for each other, in place of dropping
  /// in from half their height above; null for that.
  ///
  /// Like the stack's margin it is the theme's to set, above the toaster: a
  /// toast's own style does not change it. A toast runs straight between its
  /// place and the pose its [GlassPresentationMotionStyle.transition] gives
  /// content that has not come in yet.
  final GlassPresentationMotionStyle? motion,
}) extends GlassStyle<GlassToastStyle> with _$GlassToastStyle {
  /// Creates a style.
  this;
}

/// The look of a toast: an [icon], a [title] with a [subtitle] under it,
/// and an [action] at its end, on a body of glass.
///
/// The body is a capsule while the toast holds one line and rounds its
/// corners by its metrics' radius ([GlassToastMetrics.cornerRadius]) as its
/// text wraps. An action that would leave the text less than half the room
/// stands under it. The title is subheadline semibold and the subtitle footnote
/// in the secondary label; the icon takes the label color, and an icon of its
/// own color, such as a red mark for a failure, keeps it. Give [action] a
/// [GlassToastAction], or a `GlassButton.plain` of its own look: a glass
/// button on glass reads as a second toast.
/// [style] changes the colors, the text and the geometry.
///
/// A toast with an [action] stays while a screen reader navigates: the
/// toast marks it with a [GlassToastAction].
///
/// See also:
///
///  * [GlassToaster], which stacks toasts.
///  * [showGlassToast], which shows one.
///  * [GlassToastStyle], its look.
class const GlassToast({
  /// What the toast says, usually a [Text].
  required final Widget title,

  /// What stands before the text, such as a symbol, or null for nothing.
  final Widget? icon,

  /// What the toast adds under its title, or null for nothing.
  final Widget? subtitle,

  /// The toast's action, such as an undo, usually a [GlassToastAction], or
  /// null for none.
  final Widget? action,

  /// The look, over the theme's and the toast's defaults.
  final GlassToastStyle? style,
  super.key,
}) extends StatelessWidget {
  /// Creates the look of a toast.
  this;

  static GlassToastStyle _defaults(BuildContext context) {
    final GlassResolvedColorScheme(:label, :secondaryLabel) =
        GlassTheme.colorsOf(context);
    return GlassToastStyle(
      foregroundColor: label,
      subtitleColor: secondaryLabel,
      titleTextStyle: const TextStyle(fontWeight: FontWeight.w600),
      metrics: const GlassToastMetrics(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final look = GlassTheme.resolveStyle(context, style, _defaults(context));
    final details = GlassToastDetails(
      title: title,
      icon: icon,
      subtitle: subtitle,
      action: switch (action) {
        final action? => RawGlassToastAction(child: action),
        null => null,
      },
      metrics: look.metrics!,
      style: look,
    );
    return switch (look.builder) {
      final builder? => Builder(
        builder: (context) => builder(context, details),
      ),
      null => GlassToastBackground(
        details: details,
        child: GlassToastContent(details: details),
      ),
    };
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      DiagnosticsProperty<GlassToastStyle>('style', style, defaultValue: null),
    );
  }
}

/// The body of a [GlassToast], a part a [GlassToastStyle.builder] may keep: the
/// glass [child] stands on.
///
/// See also:
///
///  * [GlassToastContent], what the toast says on it.
class const GlassToastBackground({
  /// The toast, and the look it draws with.
  required final GlassToastDetails details,

  /// What stands on the glass.
  required final Widget child,

  /// The look in place of the toast's ([GlassToastDetails.style]), over the
  /// theme's toast style and the defaults; null draws the toast's.
  final GlassToastStyle? style,
  super.key,
}) extends StatelessWidget {
  /// Puts [child] on the glass of a toast.
  this;

  @override
  Widget build(BuildContext context) {
    final look = GlassTheme.resolveStyle(
      context,
      style ?? details.style,
      GlassToast._defaults(context),
    );
    return GlassSurface(
      shape: LiquidRoundedSuperellipse(radius: look.metrics!.cornerRadius),
      glass: Glass.regular(tint: look.backgroundColor),
      child: child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      DiagnosticsProperty<GlassToastStyle>('style', style, defaultValue: null),
    );
  }
}

/// What a [GlassToast] says, a part a [GlassToastStyle.builder] may keep: the
/// icon, the title with the subtitle under it, and the action beside them or,
/// where the text needs the room, under them.
///
/// A builder keeps it on a ground of its own:
///
/// ```dart
/// GlassToastStyle(
///   builder: (context, details) => ColoredBox(
///     color: const Color(0xFFFFE08A),
///     child: GlassToastContent(details: details),
///   ),
/// )
/// ```
///
/// See also:
///
///  * [GlassToastBackground], the glass it stands on by default.
class const GlassToastContent({
  /// What the toast says, and the look it draws with.
  required final GlassToastDetails details,

  /// The look in place of the toast's ([GlassToastDetails.style]), over the
  /// theme's toast style and the defaults; null draws the toast's.
  final GlassToastStyle? style,
  super.key,
}) extends StatelessWidget {
  /// Draws what a toast says.
  this;

  @override
  Widget build(BuildContext context) {
    final look = GlassTheme.resolveStyle(
      context,
      style ?? details.style,
      GlassToast._defaults(context),
    );
    final metrics = look.metrics!;
    final GlassToastDetails(:title, :icon, :subtitle, :action) = details;
    final edge = action == null ? metrics.verticalInset : metrics.actionInset;
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GlassDefaultTextStyle(
          role: GlassTextRole.subheadline,
          style: TextStyle(
            color: look.foregroundColor,
          ).merge(look.titleTextStyle),
          child: title,
        ),
        if (subtitle != null)
          GlassDefaultTextStyle(
            role: GlassTextRole.footnote,
            style: TextStyle(
              color: look.subtitleColor,
            ).merge(look.subtitleTextStyle),
            child: subtitle,
          ),
      ],
    );
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: 2 * metrics.cornerRadius),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          icon == null ? metrics.leadingInset : metrics.leadingInsetWithIcon,
          edge,
          action == null ? metrics.trailingInset : metrics.actionInset,
          edge,
        ),
        child: IconTheme.merge(
          data: IconThemeData(
            color: GlassDynamicColor.maybeResolve(
              look.foregroundColor,
              context,
            ),
            size: GlassTextScale.of(
              context,
              role: GlassTextRole.subheadline,
            ).scaler.scale(metrics.iconSize),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[icon, SizedBox(width: metrics.iconGap)],
              Flexible(
                // The action comes and goes beside the text.
                child: KeptChild(
                  around: (text) => action == null
                      ? text
                      : _TextAndAction(
                          gap: metrics.actionGap,
                          textDirection: Directionality.of(context),
                          children: [
                            text,
                            action,
                          ],
                        ),
                  child: text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      DiagnosticsProperty<GlassToastStyle>('style', style, defaultValue: null),
    );
  }
}

/// A toast's text and its action: beside each other, [gap] apart and centred
/// on each other, while the text has its own width there or half the room;
/// else the action under the text, at its end, in the width there is.
class const _TextAndAction({
  required final double gap,
  required final TextDirection textDirection,
  required super.children,
}) extends MultiChildRenderObjectWidget {
  this : assert(children.length == 2, 'A text and an action.');

  @override
  _RenderTextAndAction createRenderObject(BuildContext context) =>
      _RenderTextAndAction(gap, textDirection);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTextAndAction renderObject,
  ) {
    renderObject
      ..gap = gap
      ..textDirection = textDirection;
  }
}

class _TextAndActionParentData() extends ContainerBoxParentData<RenderBox> {}

class _RenderTextAndAction(var double _gap, var TextDirection _textDirection)
    extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TextAndActionParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TextAndActionParentData> {
  double get gap => _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  RenderBox get _text => firstChild!;
  RenderBox get _action => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TextAndActionParentData) {
      child.parentData = _TextAndActionParentData();
    }
  }

  // By the sizes the two take, not by their intrinsic ones, which a
  // LayoutBuilder in the toast has not.
  (Size, {bool beside}) _layOut(
    BoxConstraints constraints,
    ChildLayouter layoutChild,
  ) {
    final room = constraints.loosen();
    final action = layoutChild(_action, room);
    final left = constraints.maxWidth - _gap - action.width;
    if (left < constraints.maxWidth / 2) {
      final text = layoutChild(_text, room);
      if (text.width > left) {
        return (
          Size(math.max(text.width, action.width), text.height + action.height),
          beside: false,
        );
      }
    }
    final text = layoutChild(_text, room.copyWith(maxWidth: left));
    return (
      Size(
        text.width + _gap + action.width,
        math.max(text.height, action.height),
      ),
      beside: true,
    );
  }

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _text.getMinIntrinsicWidth(height),
    _action.getMinIntrinsicWidth(height),
  );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _text.getMaxIntrinsicWidth(height) +
      _gap +
      _action.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    _layOut(constraints, ChildLayoutHelper.dryLayoutChild).$1,
  );

  @override
  void performLayout() {
    final (own, :beside) = _layOut(constraints, ChildLayoutHelper.layoutChild);
    size = constraints.constrain(own);
    final text = _text.size;
    final action = _action.size;
    final rtl = _textDirection == TextDirection.rtl;
    void place(RenderBox child, double start, double top) =>
        (child.parentData! as _TextAndActionParentData).offset = Offset(
          rtl ? size.width - start - child.size.width : start,
          top,
        );
    place(_text, 0, beside ? (size.height - text.height) / 2 : 0);
    place(
      _action,
      size.width - action.width,
      beside ? (size.height - action.height) / 2 : text.height,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

/// The action of the toast it stands in, such as an undo.
///
/// Flutter: `SnackBarAction`. With an [onPressed] it is a plain button labeled
/// [child], which dismisses the toast and then calls [onPressed]:
///
/// ```dart
/// GlassToast(
///   title: const Text('Moved to Archive'),
///   action: GlassToastAction(
///     onPressed: unarchive,
///     child: const Text('Undo'),
///   ),
/// )
/// ```
///
/// A toast with an action stays while a screen reader navigates
/// (`MediaQuery.accessibleNavigationOf`), so the reader's user can reach
/// it, as a `SnackBar` with an action does. Without an [onPressed] it marks
/// [child] as one and nothing more, for a control of the app's own that
/// dismisses the toast itself. [GlassToast] marks its `action`; a toast body
/// of the app's own marks its action the same way. The toast holds while any of
/// its marks stands, and lets go when the last one leaves. Outside a toast it
/// marks nothing.
///
/// ```dart
/// class MyNotice extends StatelessWidget {
///   const MyNotice({super.key});
///
///   @override
///   Widget build(BuildContext context) => GlassSurface(
///     child: GlassToastAction(
///       child: GlassButton.plain(
///         onPressed: () => GlassToastEntry.of(context).dismiss(),
///         child: const Text('Close'),
///       ),
///     ),
///   );
/// }
/// ```
///
/// See also:
///
///  * [GlassToastEntry.hasAction], which tells whether a toast has one.
///  * [GlassToaster], which holds the toast.
class const GlassToastAction({
  /// The button's label, or the whole action without an [onPressed].
  ///
  /// The label takes the theme's tint, and the label color under Increase
  /// Contrast.
  required final Widget child,

  /// Called once the button was pressed and the toast is dismissed; null for
  /// a [child] that acts itself.
  final VoidCallback? onPressed,
  super.key,
}) extends StatelessWidget {
  /// Makes [child] the action of the toast it stands in.
  this;

  @override
  Widget build(BuildContext context) {
    final onPressed = this.onPressed;
    if (onPressed == null) return RawGlassToastAction(child: child);
    final entry = GlassToastEntry.maybeOf(context);
    // NEAR, ours: a toast's glass lets through what lies under it, and a tint
    // over that keeps too little contrast for who asked for more. A look the
    // theme gives its buttons stays.
    final plain =
        !GlassTraitsInternal.appearanceAt(context).highContrast ||
        GlassTheme.styleOf<GlassButtonStyle>(context)?.foregroundColor != null;
    return RawGlassToastAction(
      child: GlassButton.plain(
        onPressed: () {
          // A toast on its way out has been answered.
          if (!(entry?.isShown ?? true)) return;
          entry?.dismiss();
          tellApp(onPressed);
        },
        style: plain
            ? null
            : GlassButton.styleFrom(
                foregroundColor: GlassTheme.colorsOf(context).label,
              ),
        child: child,
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      ObjectFlagProperty<VoidCallback>.has('onPressed', onPressed),
    );
  }
}
