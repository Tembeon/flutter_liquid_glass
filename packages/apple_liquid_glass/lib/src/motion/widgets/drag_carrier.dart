import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drawn.dart';
import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:apple_liquid_glass/src/motion/widgets/resolve.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Draws what a [session] carries above everything of its view.
@internal
class const DragCarrier._({
  required final DragSession session,
  required final MotionDragLook look,
  required final Map<CarriedItem, Widget?> previews,
}) extends StatefulWidget {
  /// Builds the overlay entry of [session], in the themes of the place [from]
  /// it was lifted from.
  static WidgetBuilder builder(
    DragSession session, {
    required MotionDragLook look,
    required BuildContext from,
    required BuildContext to,
  }) {
    final themes = InheritedTheme.capture(from: from, to: to);
    final direction = Directionality.maybeOf(from) ?? TextDirection.ltr;
    final previews = {
      for (final item in session.carried.take(DragSession.pile))
        item:
            item.source.preview(from, item.value) ??
            // The one that stays keeps its picture: the hand has another.
            (session.empties ? null : item.home!.widget.child),
    };
    return (context) => Directionality(
      textDirection: direction,
      child: themes.wrap(
        DragCarrier._(session: session, look: look, previews: previews),
      ),
    );
  }

  @override
  State<DragCarrier> createState() => _DragCarrierState();
}

class _DragCarrierState() extends State<DragCarrier> {
  // The app that shows it goes, and the drag with it.
  @override
  void dispose() {
    tellAppThrough(widget.session.abandon);
    super.dispose();
  }

  Widget _carried() {
    final DragCarrier(:session, :look, :previews) = widget;
    final MotionDragLook(:scale) = look;
    return ExcludeSemantics(
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          for (final (i, item) in session.carried.indexed.toList().reversed)
            Positioned(
              key: ObjectKey(item),
              left: 0,
              top: 0,
              child: MotionScope(
                motion: item.motion,
                child: _Mover(
                  item: item,
                  scale: scale,
                  child: Builder(
                    builder: (context) => look.carried(
                      context,
                      MotionCarried(
                        lift: item.motion.lift,
                        count: i == 0 ? session.items.length : 1,
                        operation: session.operation,
                        borderRadius: item.corners,
                      ),
                      _Pictures(item: item, child: previews[item]),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    return _Resolver(
      session: session,
      child: Focus(
        focusNode: session.focus,
        onKeyEvent: session.key,
        skipTraversal: true,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            _carried(),
            Positioned(
              left: 0,
              top: 0,
              width: 1,
              height: 1,
              child: _Spoken(session.spoken),
            ),
          ],
        ),
      ),
    );
  }
}

// What a screen reader is told where the system takes no announcement, as
// Android does not: a live region it reads by itself and never goes to.
class const _Spoken(final ValueListenable<String> text)
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: text,
    builder: (context, text, _) => text.isEmpty
        ? const SizedBox.shrink()
        : Semantics(
            container: true,
            liveRegion: true,
            accessibilityFocusBlockType: AccessibilityFocusBlockType.blockNode,
            label: text,
            child: const SizedBox.expand(),
          ),
  );
}

// Sends what is carried on in the resolve phase, when the places it flies to
// are laid out.
class const _Resolver({
  required final DragSession session,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderResolver createRenderObject(BuildContext context) =>
      _RenderResolver(session);
}

class _RenderResolver(final DragSession session)
    extends RenderProxyBox
    with MotionResolveHost {
  @override
  bool get resolvesEveryFrame => true;

  @override
  void resolve() => session.resolve();

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;
}

class const _Mover({
  required final CarriedItem item,
  required final double scale,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderMover createRenderObject(BuildContext context) =>
      _RenderMover(item, scale)..following = followsMotion(context);

  @override
  void updateRenderObject(BuildContext context, _RenderMover renderObject) =>
      renderObject.following = followsMotion(context);
}

class _RenderMover(final CarriedItem item, final double scale)
    extends RenderProxyBox
    with RenderMotionFollowMixin, RenderMotionDrawnMixin {
  this {
    motionFollow.hear([
      (
        item.motion.select(
          (m) => (m.frame.valueAt(m.now), m.lift.value, m.presence.value),
        ),
        drawnChanged,
      ),
    ]);
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  void performLayout() {
    child!.layout(BoxConstraints.tight(item.size));
    size = constraints.constrain(item.size);
  }

  @override
  bool get moving => true;

  @override
  Iterable<MotionClock> get drawnClocks => [item.motion.clock];

  @override
  double get drawnOpacity => item.motion.presence.value;

  @override
  Matrix4? get drawnTransform {
    final motion = item.motion;
    final parent = this.parent;
    if (parent == null || !hasSize || size.isEmpty) return null;
    final inverse = Matrix4.tryInvert(parent.getTransformTo(null));
    if (inverse == null) return null;
    final to = MatrixUtils.transformRect(
      inverse,
      motion.frame.valueAt(motion.now),
    );
    final lifted = MotionPose(
      scale: 1 + (scale - 1) * motion.lift.value,
    ).wornUnder(motion.traits);
    final by = to.width / size.width * lifted.scale;
    return Matrix4.translationValues(to.center.dx, to.center.dy, 0)
      ..scaleByDouble(by, by, 1, 1)
      ..translateByDouble(-size.width / 2, -size.height / 2, 0, 1);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;
}

class const _Pictures({
  required final CarriedItem item,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderCarriedPictures createRenderObject(BuildContext context) =>
      RenderCarriedPictures(item)..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCarriedPictures renderObject,
  ) => renderObject
    ..following = followsMotion(context)
    ..markNeedsPaint();
}

/// Paints a carried thing: itself, from the place it was lifted from, a
/// preview in its stead, and as it lands what stands at its new place.
@internal
class RenderCarriedPictures(final CarriedItem item)
    extends RenderShiftedBox
    with RenderMotionFollowMixin {
  this : super(null) {
    item.carrier = this;
    // Its own picture alone is a layer the mover carries: nothing is painted
    // for it.
    motionFollow.hear([
      (
        item.motion.select(
          (m) => (child == null ? 0.0 : m.lift.value, m.turned.value),
        ),
        markNeedsPaint,
      ),
    ]);
  }

  final List<LayerHandle<MotionTransitionLayer>> _layers = [
    for (var i = 0; i < 3; i++) LayerHandle<MotionTransitionLayer>(),
  ];

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void performLayout() {
    size = constraints.smallest;
    final preview = child;
    if (preview == null) return;
    preview.layout(constraints.loosen(), parentUsesSize: true);
    (preview.parentData! as BoxParentData).offset =
        size.center(Offset.zero) - preview.size.center(Offset.zero);
  }

  /// How a picture of [other] is drawn over this box: as wide, about its
  /// middle.
  Matrix4 fitOf(Size other) {
    final by = other.width == 0 ? 1.0 : size.width / other.width;
    return Matrix4.translationValues(size.width / 2, size.height / 2, 0)
      ..scaleByDouble(by, by, 1, 1)
      ..translateByDouble(-other.width / 2, -other.height / 2, 0, 1);
  }

  static double _comes(double t) => (2 * t).clamp(0, 1);
  static double _goes(double t) => (2 - 2 * t).clamp(0, 1);

  @override
  void paint(PaintingContext context, Offset offset) {
    final motion = item.motion;
    final own = item.home?.box?.lifted;
    final place = identical(item.place, item.home)
        ? null
        : item.place?.box?.lifted;
    final turned = place == null ? 0.0 : motion.turned.value.clamp(0.0, 1.0);
    final stays = _goes(turned);
    final preview = child;
    // A preview takes over as the thing is lifted and gives it back as it
    // lands; for a copy there is no other picture.
    final hasOwn = own != null || item.remains.layer != null;
    final lift = !hasOwn ? 1.0 : motion.lift.value.clamp(0.0, 1.0);
    if (hasOwn) {
      _picture(
        context,
        offset,
        0,
        opacity: stays * (preview == null ? 1 : _goes(lift)),
        size: own?.size ?? size,
        paint: (context, _) {
          if (own != null) return context.paintChild(own, Offset.zero);
          final last = item.remains.layer!..remove();
          context.addLayer(last..offset = Offset.zero);
        },
      );
    }
    if (preview != null) {
      _picture(
        context,
        offset,
        1,
        opacity: stays * _comes(lift),
        size: null,
        paint: (context, _) => context.paintChild(
          preview,
          (preview.parentData! as BoxParentData).offset,
        ),
      );
    }
    if (place != null && turned > 0) {
      _picture(
        context,
        offset,
        2,
        opacity: _comes(turned),
        size: place.size,
        paint: (context, _) => context.paintChild(place, Offset.zero),
      );
    }
  }

  void _picture(
    PaintingContext context,
    Offset offset,
    int at, {
    required double opacity,
    required Size? size,
    required PaintingContextCallback paint,
  }) {
    final fit = size == null || size == this.size ? null : fitOf(size);
    final layer = _layers[at].layer ??= MotionTransitionLayer();
    layer
      ..offset = offset
      ..update(transform: fit, clip: null, opacity: opacity, blur: 0);
    context.pushLayer(
      layer,
      paint,
      Offset.zero,
      childPaintBounds: Offset.zero & (size ?? this.size),
    );
  }

  @override
  void dispose() {
    if (identical(item.carrier, this)) item.carrier = null;
    for (final layer in _layers) {
      layer.layer = null;
    }
    super.dispose();
  }
}
