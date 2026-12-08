import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:flutter/widgets.dart';

const double _labelGap = 4;

/// How a [GlassProgressView] draws.
///
/// Fidelity. From UIKit's code: the heights of the two bars (progress view
/// passport, "Heights and track from UIKit's code"). Measured on the iOS 27
/// simulator: the narrowest fill of 8 points (progress view passport, "Spec").
enum GlassProgressViewStyle(
  /// The bar's height.
  final double height, {

  /// The narrowest the fill draws, however little the progress.
  required final double minimumFill,
}) {
  /// A capsule 4 points tall over a gray track (`UIProgressView.Style
  /// .default`).
  standard(4, minimumFill: 8),

  /// A line 2.67 points tall with no track, as in a toolbar
  /// (`UIProgressView.Style.bar`).
  bar(2.67, minimumFill: 5.33),
}

/// An iOS progress bar: a fill that covers the bar as far as a task has
/// come.
///
/// UIKit: `UIProgressView`. SwiftUI: `ProgressView(value:)`. Flutter:
/// `LinearProgressIndicator`.
///
/// ```dart
/// GlassProgressView(value: downloaded / size)
/// ```
///
/// It is as wide as it is let be. With [animated] a change of [value]
/// moves at one bar a second, linearly, and at least 0.2 s where the fill
/// appears from 0 or goes to it, fading as it does; changes that overlap
/// add up, as UIKit's do ([ProgressMotion]). Without, it jumps. The fill
/// is never narrower than [GlassProgressViewStyle.minimumFill] and is not
/// drawn at 0; it grows from the leading side, so from the right in a
/// right-to-left app. The fill takes the theme's primary color and the
/// track a gray of its own unless [progressColor] or [trackColor] say
/// otherwise. Screen readers read [semanticLabel] with the progress as a
/// percentage. A [label] stands 4 points above the bar in the body style
/// and a [currentValueLabel] 4 points under it in the caption style and
/// the secondary label color, both at the leading side, as SwiftUI lays
/// out a `ProgressView` with labels.
///
/// Fidelity. Measured on the iOS 27.2 simulator: the colors in light, dark and
/// Increase Contrast and the places of the labels (progress view passport,
/// "Recheck" and "SwiftUI labels, circular determinate and sizes"). Measured on
/// an iPhone 16 Pro: the speed, the fade and the additive changes (progress
/// view passport, "Device"). From UIKit's code: the bars' heights (progress
/// view passport, "Heights and track from UIKit's code"). The dark track under
/// Increase Contrast is not measured and keeps the dark one.
/// [GlassProgressView.timer] runs as SwiftUI's `ProgressView(timerInterval:)`
/// is documented to, not measured. UIKit's track and progress images and
/// `observedProgress` have no counterpart.
///
/// See also:
///
///  * `GlassActivityIndicator`, for a task whose progress is unknown.
///  * [ProgressMotion], how its fill moves.
///  * `LinearProgressIndicator`, Flutter's Material bar.
class GlassProgressView extends StatefulWidget {
  /// Creates a progress bar at [value], from 0 to [total], as SwiftUI's
  /// `ProgressView(value:total:)`.
  const GlassProgressView({
    required this.value,
    this.total = 1,
    this.style = GlassProgressViewStyle.standard,
    this.animated = true,
    this.progressColor,
    this.trackColor,
    this.semanticLabel,
    this.label,
    this.currentValueLabel,
    super.key,
  }) : assert(total > 0, 'A progress has a total above 0.'),
       assert(value >= 0 && value <= total, 'A progress is from 0 to total.'),
       start = null,
       end = null,
       countsDown = false;

  /// Creates a progress bar that runs over the time from [start] to [end] at a
  /// constant speed, as SwiftUI's `ProgressView(timerInterval:countsDown:)`: it
  /// empties as the time passes when [countsDown], and fills otherwise.
  ///
  /// Outside the interval it stands at its end. Screen readers hear the share
  /// it stood at when it was last built.
  const GlassProgressView.timer({
    required DateTime this.start,
    required DateTime this.end,
    this.countsDown = true,
    this.style = GlassProgressViewStyle.standard,
    this.progressColor,
    this.trackColor,
    this.semanticLabel,
    this.label,
    this.currentValueLabel,
    super.key,
  }) : value = 0,
       total = 1,
       animated = true;

  /// How far the task has come, from 0 to [total].
  final double value;

  /// The value of a finished task.
  final double total;

  /// Where a [GlassProgressView.timer] starts, or null for one of [value].
  final DateTime? start;

  /// Where a [GlassProgressView.timer] ends.
  final DateTime? end;

  /// Whether a [GlassProgressView.timer] empties as its time passes.
  final bool countsDown;

  /// How it draws.
  final GlassProgressViewStyle style;

  /// Whether a change of [value] moves there or jumps.
  final bool animated;

  /// The fill's color, or null for the theme's primary color.
  final Color? progressColor;

  /// The track's color, or null for its gray; the bar style draws none.
  final Color? trackColor;

  /// What screen readers read for it, or null for nothing but its value.
  final String? semanticLabel;

  /// What the progress is of, shown above the bar, as SwiftUI's `label`.
  final Widget? label;

  /// The progress in words, shown under the bar, as SwiftUI's
  /// `currentValueLabel`.
  final Widget? currentValueLabel;

  /// The track: 120, 120, 128 at 0.2 in light, 0.36 in dark and about
  /// 0.28 with Increase Contrast.
  static const track = GlassDynamicColor.withBrightnessAndContrast(
    color: Color(0x33787880),
    darkColor: Color(0x5C787880),
    highContrastColor: Color(0x47787880),
    darkHighContrastColor: Color(0x5C787880),
  );

  @override
  State<GlassProgressView> createState() => _GlassProgressViewState();
}

class _GlassProgressViewState() extends State<GlassProgressView> {
  late final MotionClock _clock = MotionClockScope.of(context);
  late final _motion = _start();

  // The wall time and the motion time when it was made: a timer's now is
  // that wall time moved on by the motion clock, so a driven clock moves it.
  late final (DateTime, double) _made = (DateTime.now(), _clock.now);

  DateTime get _now {
    final (wall, time) = _made;
    final passed = (_clock.now - time) * Duration.microsecondsPerSecond;
    return wall.add(Duration(microseconds: passed.round()));
  }

  ProgressMotion _start() {
    final motion = ProgressMotion(progress: _fraction, clock: _clock);
    _runTimer(motion);
    return motion;
  }

  // The fraction the bar stands at now: of the value, or of the time.
  double get _fraction {
    final start = widget.start;
    final end = widget.end;
    if (start == null || end == null) return widget.value / widget.total;
    final span = end.difference(start).inMicroseconds;
    final passed = _now.difference(start).inMicroseconds;
    final share = span <= 0 ? 1.0 : (passed / span).clamp(0.0, 1.0);
    return widget.countsDown ? 1 - share : share;
  }

  void _runTimer(ProgressMotion motion) {
    final end = widget.end;
    if (widget.start == null || end == null) return;
    final left =
        end.difference(_now).inMicroseconds / Duration.microsecondsPerSecond;
    motion.run(
      _clock.now,
      _fraction,
      widget.countsDown ? 0 : 1,
      left.clamp(0, double.infinity),
    );
  }

  @override
  void didUpdateWidget(GlassProgressView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.start != null) {
      if (widget.start != oldWidget.start ||
          widget.end != oldWidget.end ||
          widget.countsDown != oldWidget.countsDown) {
        _runTimer(_motion);
      }
      return;
    }
    _motion.set(_fraction, animated: widget.animated);
  }

  @override
  Widget build(BuildContext context) {
    final bar = _bar(context);
    final label = widget.label;
    final value = widget.currentValueLabel;
    if (label == null && value == null) return bar;
    final colors = GlassTheme.colorsOf(context);
    Widget text(GlassTextRole role, Color color, Widget child) =>
        GlassDefaultTextStyle(
          role: role,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: color),
            child: child,
          ),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          text(GlassTextRole.body, colors.label, label),
          const SizedBox(height: _labelGap),
        ],
        bar,
        if (value != null) ...[
          const SizedBox(height: _labelGap),
          text(GlassTextRole.caption1, colors.secondaryLabel, value),
        ],
      ],
    );
  }

  Widget _bar(BuildContext context) {
    final style = widget.style;
    return Semantics(
      label: widget.semanticLabel,
      value: GlassLocalizations.of(context).percentValue(_fraction),
      child: SizedBox(
        width: double.infinity,
        height: style.height,
        child: CustomPaint(
          painter: _ProgressPainter(
            fraction: _motion.fraction,
            opacity: _motion.opacity,
            style: style,
            fill: GlassTheme.tintOf(context, widget.progressColor),
            track: style == GlassProgressViewStyle.bar
                ? null
                : GlassDynamicColor.resolve(
                    widget.trackColor ?? GlassProgressView.track,
                    context,
                  ),
            direction: Directionality.of(context),
          ),
        ),
      ),
    );
  }
}

class _ProgressPainter({
  required final MotionValue<double> fraction,
  required final MotionValue<double> opacity,
  required final GlassProgressViewStyle style,
  required final Color fill,
  required final Color? track,
  required final TextDirection direction,
}) extends CustomPainter {
  this : super(repaint: Listenable.merge([fraction, opacity]));

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    final track = this.track;
    if (track != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, radius),
        Paint()..color = track,
      );
    }
    final shown = opacity.value.clamp(0.0, 1.0);
    if (shown <= 0) return;
    final width = math.min(
      size.width,
      math.max(style.minimumFill, fraction.value * size.width),
    );
    final left = direction == TextDirection.rtl ? size.width - width : 0.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 0, width, size.height),
        radius,
      ),
      Paint()..color = fill.withValues(alpha: fill.a * shown),
    );
  }

  @override
  bool shouldRepaint(_ProgressPainter oldDelegate) =>
      !identical(fraction, oldDelegate.fraction) ||
      style != oldDelegate.style ||
      fill != oldDelegate.fill ||
      track != oldDelegate.track ||
      direction != oldDelegate.direction;
}
