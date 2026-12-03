import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// How large a [GlassActivityIndicator] is.
///
/// Fidelity. Measured on the iOS 27.2 simulator: the medium and large sizes and
/// spokes (activity indicator passport, "Recheck").
enum GlassActivityIndicatorSize {
  /// 14 points across: SwiftUI's mini and small `ProgressView`, spokes from 3
  /// to 7 points out, 2 wide.
  ///
  /// Measured on the iOS 27.2 simulator (activity indicator passport, "Caption
  /// and SwiftUI sizes").
  small(14, inner: 3, outer: 7, spoke: 2),

  /// 20 points across (`UIActivityIndicatorView.Style.medium`).
  medium(20, inner: 3.5, outer: 10.17, spoke: 2.5),

  /// 37 points across (`UIActivityIndicatorView.Style.large`).
  large(37, inner: 5.9, outer: 17.4, spoke: 5);

  const GlassActivityIndicatorSize(
    this.extent, {
    required this.inner,
    required this.outer,
    required this.spoke,
  });

  /// The indicator's width and height.
  final double extent;

  /// How far from the center a spoke starts and ends, its rounded ends
  /// included.
  final double inner;

  /// How far from the center a spoke ends.
  final double outer;

  /// The width of a spoke.
  final double spoke;
}

/// An iOS activity indicator: eight spokes whose brightest one turns
/// round while a task runs.
///
/// UIKit: `UIActivityIndicatorView`. SwiftUI: `ProgressView()`. Flutter:
/// `CupertinoActivityIndicator`.
///
/// ```dart
/// GlassActivityIndicator(animating: loading)
/// ```
///
/// It turns once every 0.8 s in 16 steps of half a spoke, the brightest
/// spoke followed by a tail of four that fades to the rest
/// ([ActivityMotion]). Stopped, it keeps the step it stopped on and turns
/// on from it, and with [hidesWhenStopped] draws nothing while stopped,
/// keeping its place; it shows and hides at once, with no fade. Its color
/// is the secondary label's by default, darker with Increase Contrast.
/// Screen readers read it as [semanticLabel] while it shows. A [label]
/// stands centered 6.33 points under it in the body style and a
/// [currentValueLabel] 2 points under the label in the caption style, both
/// in the secondary label color, as SwiftUI lays out a `ProgressView` with
/// labels; they stay while a stopped indicator hides.
///
/// Fidelity. From UIKit's code: the turn of 0.8 s in 16 steps (activity
/// indicator passport, "Spoke cycle from UIKit's code"). Measured on the iOS
/// 27.2 simulator: the sizes, the spokes' geometry and the places of the labels
/// (activity indicator passport, "Recheck" and "Caption and SwiftUI sizes").
/// Measured on an iPhone 16 Pro: the start and stop (activity indicator
/// passport, "Device"). The brightness of a spoke between two steps is this
/// package's reading of UIKit's images.
///
/// See also:
///
///  * `GlassProgressView`, for a task whose progress is known.
///  * `GlassSliverRefreshControl`, which spins while a pulled list refreshes.
///  * [ActivityMotion], the turn of its spokes.
class GlassActivityIndicator extends StatefulWidget {
  /// Creates an activity indicator.
  const GlassActivityIndicator({
    this.animating = true,
    this.size = GlassActivityIndicatorSize.medium,
    this.color,
    this.hidesWhenStopped = true,
    this.semanticLabel,
    this.label,
    this.currentValueLabel,
    super.key,
  });

  /// Whether it turns.
  final bool animating;

  /// How large it is.
  final GlassActivityIndicatorSize size;

  /// The spokes' color, or null for [GlassColors.secondaryLabel].
  final Color? color;

  /// Whether it draws nothing while it does not turn.
  final bool hidesWhenStopped;

  /// What screen readers read for it, or null for the localized loading
  /// label.
  final String? semanticLabel;

  /// What it waits for, shown under it, as SwiftUI's `label`.
  final Widget? label;

  /// The progress in words, shown under the [label], as SwiftUI's
  /// `currentValueLabel`.
  final Widget? currentValueLabel;

  @override
  State<GlassActivityIndicator> createState() => _GlassActivityIndicatorState();
}

class _GlassActivityIndicatorState extends State<GlassActivityIndicator> {
  late final _spin = ActivityMotion(clock: MotionClockScope.of(context));
  late final _image = _spin.select((spin) => spin.image);

  @override
  void initState() {
    super.initState();
    if (widget.animating) _spin.start(_spin.clock.now);
  }

  @override
  void didUpdateWidget(GlassActivityIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animating == oldWidget.animating) return;
    if (widget.animating) {
      _spin.start(_spin.clock.now);
    } else {
      _spin.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = widget.animating || !widget.hidesWhenStopped;
    final spokes = _Spokes(
      image: _image,
      size: widget.size,
      color: GlassDynamicColor.resolve(
        widget.color ?? GlassColors.secondaryLabel,
        context,
      ),
      shown: shown,
    );
    final indicator = shown
        ? Semantics(
            label:
                widget.semanticLabel ??
                GlassLocalizations.of(context).loadingLabel,
            child: spokes,
          )
        : spokes;
    final label = widget.label;
    final value = widget.currentValueLabel;
    if (label == null && value == null) return indicator;
    final secondary = GlassDynamicColor.resolve(
      GlassColors.secondaryLabel,
      context,
    );
    Widget text(GlassTextRole role, Widget child) => GlassDefaultTextStyle(
      role: role,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: secondary),
        textAlign: TextAlign.center,
        child: child,
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        indicator,
        if (label != null) ...[
          const SizedBox(height: _labelGap),
          text(GlassTextRole.body, label),
        ],
        if (value != null) ...[
          SizedBox(height: label == null ? _labelGap : _valueGap),
          text(GlassTextRole.caption1, value),
        ],
      ],
    );
  }
}

const double _labelGap = 6.33;
const double _valueGap = 2;

class _Spokes extends LeafRenderObjectWidget {
  const _Spokes({
    required this.image,
    required this.size,
    required this.color,
    required this.shown,
  });

  final ValueListenable<int> image;
  final GlassActivityIndicatorSize size;
  final Color color;
  final bool shown;

  @override
  _RenderSpokes createRenderObject(BuildContext context) => _RenderSpokes(
    image: image,
    size: size,
    color: color,
    shown: shown,
    following: followsMotion(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderSpokes renderObject) {
    renderObject
      ..indicatorSize = size
      ..color = color
      ..shown = shown
      ..following = followsMotion(context);
  }
}

class _RenderSpokes extends RenderBox with RenderMotionFollowMixin {
  _RenderSpokes({
    required ValueListenable<int> image,
    required this._size,
    required this._color,
    required this._shown,
    required bool following,
  }) : _image = image {
    this.following = following;
    motionFollow.hear([(image, markNeedsPaint)]);
  }

  final ValueListenable<int> _image;
  GlassActivityIndicatorSize _size;
  GlassActivityIndicatorSize get indicatorSize => _size;
  set indicatorSize(GlassActivityIndicatorSize value) {
    if (value == _size) return;
    _size = value;
    markNeedsLayoutForSizedByParentChange();
  }

  Color _color;
  Color get color => _color;
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  bool _shown;
  bool get shown => _shown;
  set shown(bool value) {
    if (value == _shown) return;
    _shown = value;
    markNeedsPaint();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(Size.square(_size.extent));

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_shown) return;
    final canvas = context.canvas;
    final image = _image.value;
    final center = size.center(offset);
    final width = _size.spoke;
    final paint = Paint()
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < ActivityMotion.spokes; i++) {
      paint.color = _color.withValues(
        alpha: _color.a * ActivityMotion.brightness(i, image),
      );
      final angle = 2 * math.pi * i / ActivityMotion.spokes - math.pi / 2;
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + direction * (_size.inner + width / 2),
        center + direction * (_size.outer - width / 2),
        paint,
      );
    }
  }
}
