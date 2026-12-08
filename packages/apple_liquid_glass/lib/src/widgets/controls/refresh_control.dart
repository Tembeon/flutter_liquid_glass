import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/controls/refresh_control.style.g.dart';

/// The look of a [GlassSliverRefreshControl]; a null field leaves it to the
/// theme's style, then the default.
///
/// See also:
///
///  * [GlassSliverRefreshControl], the control it styles.
///  * [GlassThemeData.styles], where a theme keeps one.
@immutable
class const GlassRefreshControlStyle({
  /// The ticks' color throughout (UIKit `tintColor`); by default the
  /// label's while pulled and the secondary label's while refreshing.
  final Color? color,

  /// The title's text: by default 12 points, regular, in the theme's label
  /// color, at every text size, as UIKit draws a title without attributes
  /// of its own.
  ///
  /// The control stays [GlassSliverRefreshControl.titledHeight] tall
  /// whatever the title's size; UIKit's grows with it (not reproduced).
  final TextStyle? titleTextStyle,
}) extends GlassStyle<GlassRefreshControlStyle>
    with _$GlassRefreshControlStyle {
  /// Creates a style.
  this;
}

/// An iOS refresh control: pulled down from the top of a scroll view far
/// enough, it spins while the app refreshes the content.
///
/// UIKit: `UIRefreshControl`. SwiftUI: `refreshable(action:)`. Flutter:
/// `CupertinoSliverRefreshControl`.
///
/// ```dart
/// CustomScrollView(
///   physics: const AlwaysScrollableScrollPhysics(
///     parent: BouncingScrollPhysics(),
///   ),
///   slivers: [
///     GlassSliverRefreshControl(onRefresh: mail.fetch),
///     SliverList.builder(itemBuilder: ..., itemCount: ...),
///   ],
/// )
/// ```
///
/// It stands first in a `CustomScrollView` that scrolls past its top, as
/// iOS's scroll views do (`BouncingScrollPhysics`), and keeps the content
/// clear of what covers the top (`MediaQuery.paddingOf(context).top`, the
/// bars), as UIKit's adjusted content inset does, so the slivers after it
/// need no top padding of their own. Its control stands right under that,
/// [height] points tall, pinned to the top of what shows; what the pull
/// reveals of it shows, and the content covers the rest.
///
/// Pulled, its eight ticks come in one by one clockwise from 12 o'clock as the
/// content moves down. A pull of half the scroll view, at most 173.1 points in
/// the 874 point window ([RefreshMotion.triggerPullFor]), the finger still
/// down, starts the refresh with a light impact: [onRefresh] runs, the ticks
/// settle into a tail and spin, a step of 45 degrees every 0.125 s over a
/// wind-up of half a turn, and the control keeps its height of the content's
/// inset, so the content comes to rest under it once the finger lifts
/// ([RefreshMotion]). When the future completes, or [controller] ends the
/// refresh, the spin stops, the ticks turn on to the next half turn, and the
/// content scrolls back over the control in 0.33 s, ease in and out; with the
/// finger still down it gives the control's height back at once. Either way
/// the control hides once 4 points of it or less still show, as UIKit's does.
/// A [controller] also starts a refresh from code, as UIKit's
/// `beginRefreshing()` does: the control spins above what shows until the user
/// scrolls up to it. The ticks are the label's color while pulled and the
/// secondary label's once refreshing, unless the [style] or the theme's says
/// otherwise. A [title] stands under the ticks in 12 point text, one line, and
/// the control is [titledHeight] tall. Its pull, hold and end are
/// [RawGlassSliverRefreshControl]'s.
///
/// Fidelity. Measured on the iOS 27.2 simulator with real drags: the pull, the
/// tail, the spin and the end (refresh control passport, "The pull" and
/// "Wind-up, end, tint, titles and other hosts"). From UIKit's code: the
/// trigger, the reveal, the wind-up and the heights (refresh control passport,
/// "Trigger distance, reveal and wind-up from UIKit's code"). The content's
/// resistance is Flutter's `BouncingScrollPhysics`, not UIKit's (360 points of
/// finger move UIKit's content about 193). Not reproduced: the control hidden
/// inside a large title.
///
/// See also:
///
///  * [GlassRefreshControlStyle], its look.
///  * [GlassRefreshController], which starts and ends a refresh from code.
///  * [RawGlassSliverRefreshControl], its core.
///  * `GlassActivityIndicator`, the spinner of a task with no pull.
///  * [RefreshMotion], how it pulls, spins and ends.
///  * `CupertinoSliverRefreshControl`, Flutter's iOS control.
class const GlassSliverRefreshControl({
  /// Refreshes the content; the control spins until the future completes.
  ///
  /// Null runs nothing: a pull only starts the refresh, which the
  /// [controller] hears and ends.
  final GlassRefreshCallback? onRefresh,

  /// Starts, ends and reads the refresh from code, or null.
  final GlassRefreshController? controller,

  /// The look, over the theme's and the control's defaults.
  final GlassRefreshControlStyle? style,

  /// What stands under the ticks, or null for nothing.
  final Widget? title,
  super.key,
}) extends StatelessWidget {
  /// Creates a refresh control that calls [onRefresh].
  this;

  /// The control's height without a title.
  static const double height = 60;

  /// The control's height with a title.
  static const double titledHeight = 81.33;

  static GlassRefreshControlStyle _defaults(BuildContext context) =>
      GlassRefreshControlStyle(
        titleTextStyle: TextStyle(color: GlassTheme.colorsOf(context).label),
      );

  @override
  Widget build(BuildContext context) {
    final look = GlassTheme.resolveStyle(context, style, _defaults(context));
    final title = this.title;
    return RawGlassSliverRefreshControl(
      onRefresh: onRefresh,
      controller: controller,
      extent: title == null ? height : titledHeight,
      builder: (context, details) =>
          _RefreshLook(details: details, look: look, title: title),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        ObjectFlagProperty<GlassRefreshCallback>.has('onRefresh', onRefresh),
      )
      ..add(
        DiagnosticsProperty<GlassRefreshController>(
          'controller',
          controller,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassRefreshControlStyle>(
          'style',
          style,
          defaultValue: null,
        ),
      )
      ..add(DiagnosticsProperty<Widget>('title', title, defaultValue: null));
  }
}

class const _RefreshLook({
  required final GlassRefreshDetails details,
  required final GlassRefreshControlStyle look,
  required final Widget? title,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final title = this.title;
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: title == null ? 0 : _Metrics.titledTicksTop,
          height: _Metrics.ticksBox,
          child: CustomPaint(
            painter: _Ticks(
              reveal: details.reveal,
              spin: details.spin,
              pulled: GlassDynamicColor.resolve(
                look.color ?? GlassColors.label,
                context,
              ),
              refreshing: GlassDynamicColor.resolve(
                look.color ?? GlassColors.secondaryLabel,
                context,
              ),
            ),
          ),
        ),
        if (title != null)
          Positioned(
            left: _Metrics.titleInset,
            right: _Metrics.titleInset,
            top: _Metrics.titleTop,
            child: ExcludeSemantics(
              child: MotionTransition(
                opacity: details.reveal,
                // UIKit keeps the title 12 at every text size: no text
                // style (refresh control passport, "Geometry").
                child: GlassTextScale.fixed(context).apply(
                  GlassDefaultTextStyle(
                    role: GlassTextRole.caption1,
                    style: look.titleTextStyle,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    child: title,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The refresh control passport's numbers.
abstract final class _Metrics() {
  // The ticks: 3.67 by 10, from 5 to 15 off the center, the center 30
  // under the control's top (40.67 with a title).
  static const Size tick = Size(3.67, 10);
  static const double tickInner = 5;
  static const double ticksBox = 60;
  static const double titledTicksTop = 40.67 - 30;

  // The title: 10 in from each side, its top 59.17 down.
  static const double titleInset = 10;
  static const double titleTop = 59.17;
}

class _Ticks({
  required final MotionSelection<double> reveal,
  required final MotionSelection<GlassRefreshSpin> spin,
  required final Color pulled,
  required final Color refreshing,
}) extends CustomPainter {
  this : super(repaint: Listenable.merge([reveal, spin]));

  @override
  void paint(Canvas canvas, Size size) {
    final opacity = reveal.value;
    if (opacity <= 0) return;
    final now = spin.value;
    final color = now.spinning ? refreshing : pulled;
    final center = size.center(Offset.zero);
    const tick = _Metrics.tick;
    final shape = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        -tick.width / 2,
        -_Metrics.tickInner - tick.height,
        tick.width,
        tick.height,
      ),
      Radius.circular(tick.width / 2),
    );
    final paint = Paint();
    for (var i = 0; i < RefreshMotion.steps; i++) {
      final alpha = color.a * opacity * now.ticks[i];
      if (alpha <= 0) continue;
      paint.color = color.withValues(alpha: alpha);
      final angle = 2 * math.pi * (now.turns + i / RefreshMotion.steps);
      canvas
        ..save()
        ..translate(center.dx, center.dy)
        ..rotate(angle)
        ..drawRRect(shape, paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_Ticks oldDelegate) =>
      !identical(reveal, oldDelegate.reveal) ||
      !identical(spin, oldDelegate.spin) ||
      pulled != oldDelegate.pulled ||
      refreshing != oldDelegate.refreshing;
}
