import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion/widgets/copy.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drawn.dart';
import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:apple_liquid_glass/src/motion/widgets/transformed.dart';
import 'package:apple_liquid_glass/src/motion/widgets/veil.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/animation.dart' show PulledOpen;

/// The identity of what a presentation grows out of, held like a
/// `LayerLink`: a [MotionSourceBox] or a zone of an `InputZones` host
/// (`InputZonesController.sourceOf`) shows it, a presentation leases it.
///
/// Of the views that show it, in the order they joined, the latest laid
/// out answers where the source is, and one that leaves hands that over to
/// the others still laid out; one in a [MotionCopy] never does.
/// While a lease is held each box paints
/// nothing, from the frame the presentation commits, and stays
/// hit-testable, as UIKit hides a zoom transition's source view; a control
/// that paints its zones itself paints a zone whose source [isHidden] the
/// same way. A presentation that fades out elsewhere while it still holds the
/// source brings it back by degrees ([Presented.sourceShown]).
///
/// See also:
///
///  * [MotionSourceBox], which shows it around a box.
///  * `InputZonesController.sourceOf`, the source of a zone.
///  * [LayerLink], which is held the same way.
final class MotionSource({
  /// A name for debugging.
  final String? debugLabel,
}) {
  /// Creates a source.
  this;

  final List<MotionSourceView> _views = [];
  final List<MotionSourceLease> _leases = [];
  // While [pullOpen] presents: the way of the pull, and the motion a shell
  // gave the finger to.
  AxisDirection? _pull;
  PulledOpen? _pulled;

  /// Whether a presentation leases the source and nothing of it shows in its
  /// place.
  bool get isHidden => shown == 0;

  /// How much of the source shows in its place, from 0 to 1: all of it while
  /// no presentation leases it, and as much as the one that does lets show
  /// ([Presented.sourceShown]).
  double get shown =>
      _leases.fold(1, (least, lease) => math.min(least, lease.shown));

  /// Where the source is now, or null when nothing laid out shows it.
  SourceGeometry? get geometry {
    for (final view in _views.reversed) {
      if (view.geometry case final geometry?) return geometry;
    }
    return null;
  }

  /// Shows what grows out of the source under a finger that pulls the source
  /// toward [direction]: runs [present], and returns the motion that follows
  /// the finger, or null where what it shows opens by itself.
  ///
  /// [present] shows the presentation before it returns, as a
  /// `showPresentation` or a `Navigator.push` does. The finger then moves the
  /// motion ([PulledOpen.pullMoved]) and, as it lifts, asks it whether it opens
  /// ([PulledOpen.pullOpens]). Then [PulledOpen.pullEnded] lets it go, or a
  /// dismissal takes the presentation back.
  ///
  /// `GlassZoomSource.pullToOpen` does all of it for a page.
  PulledOpen? pullOpen(AxisDirection direction, VoidCallback present) {
    _pull = direction;
    try {
      present();
      return _pulled;
    } finally {
      _pull = null;
      _pulled = null;
    }
  }

  void _leaseChanged() {
    for (final view in [..._views]) {
      view.leaseChanged();
    }
  }

  @override
  String toString() => 'MotionSource(${debugLabel ?? ''})';
}

/// What a presentation does with a [MotionSource].
@internal
extension MotionSourceInternal on MotionSource {
  /// Hides the source until the lease is released.
  MotionSourceLease lease() {
    final lease = MotionSourceLease._(this);
    _leases.add(lease);
    _leaseChanged();
    return lease;
  }

  /// Hears that a presentation grows out of the source from here on, until
  /// [debugPresentationEnded], whether or not it hides the source ([lease]):
  /// for a warning about several widgets that hold it.
  void debugPresentationStarted() {
    if (!kDebugMode) return;
    _debugTellHolders();
    _debugPresentations[this] = (_debugPresentations[this] ?? 0) + 1;
  }

  /// Hears that a presentation that grew out of the source has gone.
  void debugPresentationEnded() {
    if (!kDebugMode) return;
    _debugPresentations[this] = _debugPresentations[this]! - 1;
  }

  /// Gives the finger that pulls the source open, if one does, to [motion],
  /// which a shell commits at [t].
  void givePull(double t, Presented motion) {
    final direction = _pull;
    if (direction == null || _pulled != null || motion is! PulledOpen) return;
    if (motion.pullStarted(t, direction)) _pulled = motion;
  }

  /// How many views show the source: a test's leak check.
  @visibleForTesting
  int get debugViewCount => _views.length;

  // Prints, once, that several widgets hold this source in different places
  // as a presentation grows out of it: only the last of them is the one.
  //
  // One inside the source of a presentation that shows is not one more of
  // them: that presentation may draw it again, as a context menu does what it
  // holds.
  void _debugTellHolders() {
    if (_debugTold[this] ?? false) return;
    final places = {
      for (final view in _views)
        if (view is! _BoxView || !view.isInPresentedSource)
          if (view.geometry case final geometry?) geometry.rect,
    };
    if (places.length < 2) return;
    _debugTold[this] = true;
    debugPrint(
      'apple_liquid_glass: ${places.length} widgets hold $this at once, and '
      'what was shown grows out of the last of them. Make a MotionSource for '
      'each, such as one for each card of a list, and show from the one that '
      'was tapped.',
    );
  }

  static final _debugTold = Expando<bool>('sources told of their holders');

  // How many presentations that show grew out of a source.
  static final _debugPresentations = Expando<int>('presentations of a source');
}

/// What hides a [MotionSource] while a presentation stands in for it.
@internal
final class MotionSourceLease._(final MotionSource _source) {
  double _shown = 0;

  /// How much of the source shows in its place meanwhile, from 0 to 1.
  double get shown => _shown;
  set shown(double value) {
    final shown = value.clamp(0.0, 1.0);
    if (shown == _shown) return;
    _shown = shown;
    _source._leaseChanged();
  }

  /// Shows the source again; later calls do nothing.
  void release() {
    if (_source._leases.remove(this)) _source._leaseChanged();
  }
}

/// A view of a [MotionSource]: it shows where the source is and hides
/// while a presentation leases it.
///
/// A [MotionSourceBox] is one around a box, and a zone of an `InputZones`
/// host one at the zone. A control that paints its parts itself makes its
/// own for a part: it answers [geometry] from where it paints the part,
/// paints as much of the part as [MotionSource.shown] says and repaints on
/// [leaseChanged], and joins while the part is shown.
abstract base class MotionSourceView({required var MotionSource _source}) {
  /// A view of [source].
  this;

  bool _joined = false;

  /// The source shown.
  MotionSource get source => _source;
  set source(MotionSource value) {
    if (identical(value, _source)) return;
    final joined = _joined;
    leave();
    _source = value;
    if (joined) join();
  }

  /// Where it is laid out, in global coordinates, or null while it is not
  /// laid out where it paints, and in a [MotionCopy].
  SourceGeometry? get geometry;

  /// A presentation leased the source or released a lease, or lets more or
  /// less of the source show ([MotionSource.shown]).
  void leaseChanged();

  /// Shows the source, after the views that already show it.
  void join() {
    if (_joined) return;
    _joined = true;
    _source._views.add(this);
  }

  /// Stops showing the source.
  void leave() {
    if (!_joined) return;
    _joined = false;
    _source._views.remove(this);
  }
}

/// Shows [source] around [child]: it reports where the source is and paints
/// nothing while a presentation leases it.
///
/// See also:
///
///  * [MotionSource], the identity it shows.
///  * [CompositedTransformTarget], the Flutter widget that marks a place to
///    follow.
class const MotionSourceBox({
  /// The source shown.
  required final MotionSource source,

  /// The source's corners.
  final BorderRadiusGeometry borderRadius = BorderRadius.zero,

  /// Measures the source's corners where only layout tells them, as those of
  /// a capsule in [child]: given the render box of this widget, laid out,
  /// each time a presentation asks where the source is. Where it answers
  /// null, or is null, the corners are [borderRadius].
  final BorderRadius? Function(RenderBox box)? measureBorderRadius,
  super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  /// Shows [source] with [borderRadius] corners around [child].
  this;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderMotionSourceBox(
          source: source,
          borderRadius: borderRadius.resolve(Directionality.maybeOf(context)),
          measureBorderRadius: measureBorderRadius,
        )
        ..isCopy = MotionCopy.of(context)
        ..leasedShown = leasedShownIn(context)
        ..following = _follows(context);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as RenderMotionSourceBox)
      ..source = source
      ..borderRadius = borderRadius.resolve(Directionality.maybeOf(context))
      ..measureBorderRadius = measureBorderRadius
      ..isCopy = MotionCopy.of(context)
      ..leasedShown = leasedShownIn(context)
      ..following = _follows(context);
  }

  // Asked only where there is something to hear, or a tab that comes and goes
  // builds every source in it again.
  static bool _follows(BuildContext context) =>
      leasedShownIn(context) == null || followsMotion(context);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<MotionSource>('source', source))
      ..add(
        DiagnosticsProperty<BorderRadiusGeometry>(
          'borderRadius',
          borderRadius,
          defaultValue: BorderRadius.zero,
        ),
      );
    properties.add(
      ObjectFlagProperty<BorderRadius? Function(RenderBox box)>.has(
        'measureBorderRadius',
        measureBorderRadius,
      ),
    );
  }
}

/// The render object of a [MotionSourceBox].
@internal
class RenderMotionSourceBox({
  required MotionSource source,

  /// The source's corners.
  required var BorderRadius borderRadius,

  /// Measures the corners ([MotionSourceBox.measureBorderRadius]).
  var BorderRadius? Function(RenderBox box)? measureBorderRadius,
}) extends RenderProxyBox with RenderMotionFollowMixin {
  /// Creates the box of [source].
  this {
    _view = _BoxView(this, source: source);
  }

  late final _BoxView _view;

  /// Whether the box is in a [MotionCopy], which says nothing of where the
  /// source is.
  bool isCopy = false;

  /// How much of a leased source shows here at least
  /// ([MotionCopy.leasedShown]).
  ValueListenable<double>? get leasedShown => _leasedShown;
  ValueListenable<double>? _leasedShown;
  set leasedShown(ValueListenable<double>? value) {
    if (identical(value, _leasedShown)) return;
    _leasedShown = value;
    motionFollow.hear([if (value != null) (value, _shownChanged)]);
    _shownChanged();
  }

  /// The source shown.
  MotionSource get source => _view.source;
  set source(MotionSource value) {
    if (identical(value, _view.source)) return;
    _view.source = value;
    _shownChanged();
  }

  // How much of the child is drawn.
  double _shown = 1;

  double get _shownNow => math.max(
    source.shown,
    (leasedShown?.value ?? 0).clamp(0.0, 1.0),
  );

  void _shownChanged() {
    final shown = _shownNow;
    if (shown == _shown) return;
    final composited = alwaysNeedsCompositing;
    _shown = shown;
    if (alwaysNeedsCompositing != composited) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _shown > 0 && _shown < 1;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _view.join();
    _shownChanged();
  }

  @override
  void detach() {
    _view.leave();
    super.detach();
  }

  @override
  bool paintsChild(RenderBox child) => _shownNow > 0;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!alwaysNeedsCompositing) {
      layer = null;
      if (_shown > 0) super.paint(context, offset);
      return;
    }
    final fade = switch (layer) {
      final MotionTransitionLayer held => held,
      _ => MotionTransitionLayer(),
    }..update(transform: null, clip: null, opacity: _shown, blur: 0);
    layer = fade;
    context.pushLayer(fade, super.paint, offset);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<MotionSource>('source', source))
      ..add(
        DiagnosticsProperty<BorderRadius>(
          'borderRadius',
          borderRadius,
          defaultValue: BorderRadius.zero,
        ),
      )
      ..add(FlagProperty('hidden', value: source.isHidden, ifTrue: 'leased'))
      ..add(
        DoubleProperty(
          'shown',
          source.shown,
          defaultValue: source.isHidden ? 0.0 : 1.0,
        ),
      );
  }
}

final class _BoxView(final RenderMotionSourceBox box, {required super.source})
    extends MotionSourceView {
  @override
  SourceGeometry? get geometry => box.attached && box.hasSize && !box.isCopy
      ? sourceGeometryOf(
          box,
          Offset.zero & box.size,
          box.measureBorderRadius?.call(box) ?? box.borderRadius,
        )
      : null;

  // Whether the box lies in another source a presentation grew out of.
  bool get isInPresentedSource {
    for (var at = box.parent; at != null; at = at.parent) {
      if (at is! RenderMotionSourceBox) continue;
      final shown = MotionSourceInternal._debugPresentations[at.source];
      if (shown != null && shown > 0) return true;
    }
    return false;
  }

  @override
  void leaseChanged() => box._shownChanged();
}

/// The source drawn at [rect] in [box]'s coordinates with [borderRadius], in
/// global coordinates, and as faint as what [box] stands in.
@internal
SourceGeometry sourceGeometryOf(
  RenderBox box,
  Rect rect,
  BorderRadius borderRadius,
) => SourceGeometry(
  rect: rect,
  borderRadius: _drawnIn(rect, borderRadius),
  opacity: _shownIn(box),
).transformed(box.getTransformTo(null));

// [corners] as a box of [rect] draws them: two that share a side have no more
// than all of it, so a radius past any size is a capsule's.
BorderRadius _drawnIn(Rect rect, BorderRadius corners) {
  final drawn = corners.toRRect(rect).scaleRadii();
  return BorderRadius.only(
    topLeft: drawn.tlRadius,
    topRight: drawn.trRadius,
    bottomLeft: drawn.blRadius,
    bottomRight: drawn.brRadius,
  );
}

double _shownIn(RenderObject box) {
  var shown = 1.0;
  var child = box;
  for (var at = box.parent; at != null; at = at.parent) {
    shown *= MotionVeil.fadeBy(at, child);
    child = at;
  }
  return shown;
}
