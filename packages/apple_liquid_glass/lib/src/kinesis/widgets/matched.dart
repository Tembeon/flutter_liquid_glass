import 'package:apple_liquid_glass/src/kinesis/motion/animation.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/clock.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/match.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/motion.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/rect.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/source_geometry.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/transaction.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/follow.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/resolve.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/scope.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/transition.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// A space of identities for [Matched]: the same id in two namespaces is
/// two identities.
///
/// SwiftUI: `Namespace`. Flutter: the tag space of `Hero`s, which is one
/// per navigator.
///
/// Make one per group of views that match each other, such as a screen and
/// the pages it pushes, and keep it in a `State`; [global] is the one a
/// [Matched] uses where no [MotionNamespaceScope] gives another.
final class MotionNamespace {
  /// Creates a namespace.
  MotionNamespace({this.debugLabel});

  /// The namespace of every [Matched] outside a [MotionNamespaceScope].
  static final MotionNamespace global = MotionNamespace(debugLabel: 'global');

  /// A name for debugging.
  final String? debugLabel;

  @override
  String toString() => 'MotionNamespace(${debugLabel ?? ''})';
}

/// Gives the [Matched] widgets below it a [namespace] of their own.
class MotionNamespaceScope extends InheritedWidget {
  /// Puts [child] in [namespace].
  const MotionNamespaceScope({
    required this.namespace,
    required super.child,
    super.key,
  });

  /// The namespace.
  final MotionNamespace namespace;

  /// The namespace around [context], [MotionNamespace.global] outside a
  /// scope.
  static MotionNamespace of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<MotionNamespaceScope>()
          ?.namespace ??
      MotionNamespace.global;

  @override
  bool updateShouldNotify(MotionNamespaceScope oldWidget) =>
      !identical(namespace, oldWidget.namespace);
}

/// Answers where an identity no participant held flies in from, given
/// where its new owner is laid out and the springs the flight would take
/// (null for a cut); null shows it in place.
typedef MatchAppear = SourceGeometry? Function(
  SourceGeometry rest,
  RectSprings? springs,
);

/// Hears where an owner was presented as it left, and the springs the
/// change it left in would fly on (null for a cut).
typedef MatchDeparted = void Function(
  SourceGeometry presented,
  RectSprings? springs,
);

/// What a [Matched] does with its identity.
enum MatchRole {
  /// Owns the identity while it is the latest owner attached: a new owner
  /// takes it and flies from where the identity was, and the one it took
  /// it from paints nothing until the identity comes back to it.
  automatic,

  /// Owns the identity ahead of [automatic] participants. Two sources of
  /// one identity attached at once is an error.
  source,

  /// Paints its child at the identity's geometry, wherever its owner is or
  /// flies, and never owns it.
  follower,
}

/// Gives [child] an identity, [id] in [namespace], that its geometry
/// keeps across the tree: when another [Matched] with the same identity
/// appears, it takes the identity and flies from where this one was
/// presented to where it is laid out.
///
/// SwiftUI: `matchedGeometryEffect(id:in:)`. Flutter: `Hero`, inside one
/// screen and across overlays as well as between routes.
///
/// ```dart
/// expanded
///     ? Matched(key: const ValueKey('large'), id: #avatar, child: large)
///     : Matched(key: const ValueKey('small'), id: #avatar, child: small)
/// ```
///
/// A participant is a render object: two [Matched] that take each other's
/// place at one spot of the tree are one participant unless their keys
/// differ, as two children of an `AnimatedSwitcher` are.
///
/// The identity moves in the frame its new owner is laid out, from the
/// geometry the old one was presented at in the frame before, even when
/// the old one left in the same build and was scrolled since its last
/// layout, and keeps its velocity when a third owner takes it mid-flight.
/// The flight moves the child at paint, with no build or layout, and its
/// paint transform with it, so glass under the child and accessibility
/// follow it; hit testing stays at the child's own place, as UIKit
/// hit-tests a view's model layer during an animation. A participant
/// another one displaced paints nothing, takes no touch and is not read by
/// accessibility. A [Matched] costs nothing in a frame it does not fly in.
///
/// The flight stays inside the tree the owner paints in: an owner on a
/// page that slides in flies within that page.
///
/// Under Prefer Cross-Fade Transitions ([MotionTraits.prefersCrossFade],
/// which Reduce Motion brings unless the platform reports it off) the new
/// owner refuses the match, as SwiftUI's matching does: the old owner leaves
/// as one that hands the identity to nobody, and the new one appears as a
/// new identity ([onAppear]), its child fading in at its own place while an
/// old owner that still shows fades out. The fade runs on the change's
/// spring, else the [policy]'s; iOS's timing was not read. Where a route
/// comes or goes with the change, its own transition carries both views
/// instead, each drawn whole on its page. Under Reduce Motion with the
/// setting off, the identity flies on the change's spring in its reduced
/// form, else on the [policy]'s reduced springs, or jumps without them.
class Matched extends SingleChildRenderObjectWidget {
  /// Gives [child] the identity [id].
  const Matched({
    required this.id,
    this.namespace,
    this.role = MatchRole.automatic,
    this.policy = const MatchPolicy(),
    this.borderRadius = BorderRadius.zero,
    this.onAppear,
    this.onPresented,
    this.onDeparted,
    this.onTaken,
    super.child,
    super.key,
  });

  /// The identity, equal by `==`.
  final Object id;

  /// The space of [id], or null for the [MotionNamespaceScope]'s.
  final MotionNamespace? namespace;

  /// What this participant does with the identity.
  final MatchRole role;

  /// How the identity flies to this participant when it takes it.
  final MatchPolicy policy;

  /// The corners of this participant, which a flight turns from and to.
  final BorderRadius borderRadius;

  /// Called in the frame's resolve phase when this participant takes an
  /// identity no participant held, with where it is laid out, in global
  /// coordinates, and the springs a flight would take (null for a cut):
  /// answers where the identity flies in from, or null to show it in place.
  /// A glass island grows out of its neighbour this way, or materializes.
  final MatchAppear? onAppear;

  /// Hears where the identity is presented here, in this box's own
  /// coordinates, or null at the box's own place, in the frame's resolve
  /// phase; while it is given the child paints at its own place and the
  /// caller draws the flight, as a glass island moves its glass body.
  final ValueChanged<SourceGeometry?>? onPresented;

  /// Hears, as this participant leaves while it owns the identity, where it
  /// was presented, in global coordinates, and the springs the change it
  /// left in would fly on (null for a cut): a glass island hands its last
  /// shape to its container, which shrinks it into a neighbour. A global
  /// key that moves the participant leaves it for a moment too, so act on
  /// this in the frame's resolve phase, where one that came back is known.
  final MatchDeparted? onDeparted;

  /// Hears, in the frame's resolve phase, that another participant took
  /// the identity this one left owning in the same frame: the identity
  /// flies on from where [onDeparted] said, so what that was told is not
  /// drawn, as a glass island's container then draws no leaving glass.
  final VoidCallback? onTaken;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderMatched(
    id: id,
    namespace: namespace ?? MotionNamespaceScope.of(context),
    role: role,
    policy: policy,
    borderRadius: borderRadius,
    onAppear: onAppear,
    onPresented: onPresented,
    onDeparted: onDeparted,
    onTaken: onTaken,
    onStage: _onStage(context),
    route: ModalRoute.of(context),
    traits: MotionTraitsOverride.of(context),
    clock: MotionClockScope.of(context),
  );

  // Whether the participant shows: not in a hidden child of an
  // IndexedStack, nor in a tab or route whose tickers are muted.
  static bool _onStage(BuildContext context) =>
      Visibility.of(context) && followsMotion(context);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as RenderMatched)
      ..identity = (namespace ?? MotionNamespaceScope.of(context), id)
      ..role = role
      ..policy = policy
      ..borderRadius = borderRadius
      ..onAppear = onAppear
      ..onPresented = onPresented
      ..onDeparted = onDeparted
      ..onTaken = onTaken
      ..onStage = _onStage(context)
      ..route = ModalRoute.of(context)
      ..traits = MotionTraitsOverride.of(context);
  }
}

/// The render object of a [Matched].
class RenderMatched extends RenderProxyBox with MotionResolveHost {
  /// Creates the participant [id] in [namespace].
  RenderMatched({
    required Object id,
    required MotionNamespace namespace,
    required this._role,
    required this.policy,
    required this._borderRadius,
    required this.traits,
    required this.clock,
    this.onAppear,
    this._onPresented,
    this.onDeparted,
    this.onTaken,
    this._onStage = true,
    this._route,
  }) : _identity = (namespace, id);

  bool _onStage;

  /// Whether the participant shows; one off stage never takes the identity
  /// from one on stage.
  bool get onStage => _onStage;
  set onStage(bool value) {
    if (value == _onStage) return;
    _onStage = value;
    _membership?.stir();
  }

  ModalRoute<Object?>? _route;
  bool _routeLeaving = false;

  /// The route the participant shows in: while it pops, the participant is
  /// off stage, and the identity flies from it to the participant the pop
  /// uncovers, as it would from a participant that left.
  ModalRoute<Object?>? get route => _route;
  set route(ModalRoute<Object?>? value) {
    if (identical(value, _route)) return;
    if (attached) _route?.animation?.removeStatusListener(_routeMoved);
    _route = value;
    if (attached) value?.animation?.addStatusListener(_routeMoved);
    _routeMoved(null);
  }

  // A pop leaves the popped page's build alone, so the participant hears it
  // from its route's animation, which reverses as the route is let go: by
  // the navigator, or by a presentation closing under another before the
  // navigator removes it.
  bool get _routeGoes {
    final route = _route;
    if (route == null) return false;
    return !route.isActive ||
        route.animation?.status == AnimationStatus.reverse;
  }

  void _routeMoved(AnimationStatus? _) {
    final leaving = _routeGoes;
    if (leaving == _routeLeaving) return;
    _routeLeaving = leaving;
    _membership?.stir();
  }

  // Whether the participant can own the identity now: on stage, its route
  // not popping, and laid out where it paints, which a list's kept-alive
  // child is not.
  bool get _shows {
    if (!_onStage || _routeLeaving || !attached || !hasSize) return false;
    return Matrix4.tryInvert(getTransformTo(null)) != null;
  }

  /// Answers where an identity no participant held flies in from.
  MatchAppear? onAppear;

  /// Hears where this owner was presented as it left.
  MatchDeparted? onDeparted;

  /// Hears that another participant took the identity this one left
  /// owning, in the frame it left in.
  VoidCallback? onTaken;

  ValueChanged<SourceGeometry?>? _onPresented;
  SourceGeometry? _reported;

  /// Hears where the identity is presented here, in this box's coordinates.
  ValueChanged<SourceGeometry?>? get onPresented => _onPresented;
  set onPresented(ValueChanged<SourceGeometry?>? value) {
    if ((value == null) != (_onPresented == null)) {
      _drawn = null;
      _reported = null;
      markNeedsPaint();
    }
    _onPresented = value;
  }

  /// The clock the flights step on.
  final MotionClock clock;

  /// The motion preferences flights to this participant honor: Reduce
  /// Motion cuts them, and Prefer Cross-Fade Transitions cross-fades
  /// instead.
  MotionTraits traits;

  (MotionNamespace, Object) _identity;

  /// The identity's namespace and id.
  (MotionNamespace, Object) get identity => _identity;
  set identity((MotionNamespace, Object) value) {
    if (value == _identity) return;
    final joined = _membership != null;
    if (joined) _leave();
    _identity = value;
    if (joined) {
      _join();
      scheduleResolve();
    }
  }

  MatchRole _role;

  /// What this participant does with the identity.
  MatchRole get role => _role;
  set role(MatchRole value) {
    if (value == _role) return;
    _role = value;
    _membership?.stir();
  }

  /// How the identity flies to this participant.
  MatchPolicy policy;

  BorderRadius _borderRadius;

  /// The corners of this participant.
  BorderRadius get borderRadius => _borderRadius;
  set borderRadius(BorderRadius value) {
    if (value == _borderRadius) return;
    _borderRadius = value;
    _membership?.stir();
  }

  late final _participant = _MatchedParticipant(this);
  MatchMembership? _membership;

  // The nearest repaint boundary at the last paint and the transform from
  // this box to it: where the box was presented, kept so that a departure
  // in the next build knows it without a frame of its own.
  RenderObject? _boundary;
  Matrix4? _toBoundary;

  // The transform the child paints under while the identity flies or this
  // participant follows: from the box to the identity's geometry.
  Matrix4? _drawn;
  final _drawnLayer = LayerHandle<TransformLayer>();
  final _fadeLayer = LayerHandle<MotionTransitionLayer>();
  bool _crossFades = false;

  /// The geometry the identity is presented at here, in global
  /// coordinates, or null where the child paints at its own place or
  /// does not paint.
  @visibleForTesting
  SourceGeometry? get debugPresented {
    final membership = _membership;
    if (membership == null || membership.hidden || !hasSize) return null;
    final drawn = _drawn;
    if (drawn == null) return null;
    final global = getTransformTo(null)..multiply(drawn);
    return SourceGeometry(
      rect: MatrixUtils.transformRect(global, Offset.zero & size),
      borderRadius: membership.presented?.borderRadius ?? _borderRadius,
    );
  }

  /// How much of the identity this participant draws, 0 to 1.
  @visibleForTesting
  double get debugOpacity => _opacity;

  /// Where this participant is laid out, in global coordinates.
  SourceGeometry restGeometry() => SourceGeometry(
    rect: MatrixUtils.transformRect(getTransformTo(null), Offset.zero & size),
    borderRadius: _borderRadius,
  );

  void _join() => _membership = MatchMembership.join(owner!, _participant);

  void _leave() {
    final membership = _membership;
    if (membership == null) return;
    _membership = null;
    membership.leave();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _route?.animation?.addStatusListener(_routeMoved);
    _routeLeaving = _routeGoes;
    _join();
    scheduleResolve();
  }

  @override
  void detach() {
    _route?.animation?.removeStatusListener(_routeMoved);
    _leave();
    super.detach();
  }

  @override
  void dispose() {
    _drawnLayer.layer = null;
    _fadeLayer.layer = null;
    super.dispose();
  }

  @override
  void performLayout() {
    super.performLayout();
    scheduleResolve();
  }

  @override
  bool get resolvesEveryFrame =>
      _role == MatchRole.follower ||
      (_membership?.flies ?? false) ||
      (_membership?.crossFades ?? false);

  @override
  bool get alwaysNeedsCompositing => _crossFades && child != null;

  /// How many times any participant has resolved: a test's check that
  /// participants at rest cost no frame.
  @visibleForTesting
  static int debugResolves = 0;

  @override
  void resolve() {
    assert(() {
      debugResolves++;
      return true;
    }(), 'counts resolves in debug only');
    final membership = _membership;
    if (membership == null || !hasSize) return;
    membership.decide();
    _place(membership);
  }

  void _place(MatchMembership membership) {
    final crossFades = membership.crossFades;
    if (crossFades || crossFades != _crossFades) markNeedsPaint();
    if (crossFades != _crossFades) {
      _crossFades = crossFades;
      markNeedsCompositingBitsUpdate();
    }
    final shown = membership.presented;
    final report = _onPresented;
    if (report != null) {
      SourceGeometry? local;
      if (shown != null) {
        final inverse = Matrix4.tryInvert(getTransformTo(null));
        if (inverse != null) {
          local = SourceGeometry(
            rect: MatrixUtils.transformRect(inverse, shown.rect),
            borderRadius: shown.borderRadius,
          );
        }
      }
      if (local == _reported) return;
      _reported = local;
      report(local);
      return;
    }
    Matrix4? drawn;
    if (shown != null) {
      final global = getTransformTo(null);
      final inverse = Matrix4.tryInvert(global);
      final rest = MatrixUtils.transformRect(global, Offset.zero & size);
      if (inverse != null && rest.width > 0 && rest.height > 0) {
        final to = shown.rect;
        final move = Matrix4.translationValues(to.left, to.top, 0)
          ..scaleByDouble(to.width / rest.width, to.height / rest.height, 1, 1)
          ..translateByDouble(-rest.left, -rest.top, 0, 1);
        drawn = inverse
          ..multiply(move)
          ..multiply(global);
        if (_isIdentity(drawn)) drawn = null;
      }
    }
    if (drawn == _drawn) return;
    _drawn = drawn;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  static bool _isIdentity(Matrix4 m) {
    const epsilon = 1e-6;
    final identity = Matrix4.identity();
    for (var i = 0; i < 16; i++) {
      if ((m.storage[i] - identity.storage[i]).abs() > epsilon) return false;
    }
    return true;
  }

  void _capture() {
    final path = <RenderObject>[this];
    RenderObject node = this;
    do {
      final parent = node.parent;
      if (parent == null) {
        _boundary = null;
        _toBoundary = null;
        return;
      }
      path.add(parent);
      node = parent;
    } while (!node.isRepaintBoundary);
    final transform = Matrix4.identity();
    for (var i = path.length - 1; i > 0; i--) {
      // The root's own transform takes logical points to the device's, which
      // global geometry leaves out, as getTransformTo(null) does.
      if (path[i].parent == null) continue;
      path[i].applyPaintTransform(path[i - 1], transform);
    }
    _boundary = node;
    _toBoundary = transform;
  }

  /// Where this participant was presented in the last frame painted, in
  /// global coordinates: from its repaint boundary, which is still in the
  /// tree, or from that boundary's layer, which still holds the last frame
  /// when the boundary left with this box.
  SourceGeometry? _lastPresented() {
    final boundary = _boundary;
    final toBoundary = _toBoundary;
    if (boundary == null || toBoundary == null || !hasSize) return null;
    final Matrix4? global;
    if (boundary.attached) {
      global = boundary.getTransformTo(null);
    } else {
      global = _layerTransform(boundary);
    }
    if (global == null) return null;
    global.multiply(toBoundary);
    return SourceGeometry(
      rect: MatrixUtils.transformRect(global, Offset.zero & size),
      borderRadius: _borderRadius,
    );
  }

  Matrix4? _layerTransform(RenderObject boundary) {
    final layer = boundary.layer;
    if (layer == null) return null;
    final pairs = <(ContainerLayer, Layer)>[];
    Layer child = layer;
    for (var parent = layer.parent; parent != null; parent = parent.parent) {
      pairs.add((parent, child));
      child = parent;
    }
    final transform = Matrix4.identity();
    for (final (parent, child) in pairs.reversed) {
      if (parent.parent == null) continue;
      parent.applyTransform(child, transform);
    }
    final content = layer.firstChild;
    if (content == null) return null;
    layer.applyTransform(content, transform);
    return transform;
  }

  bool get _hidden => _membership?.hidden ?? false;

  double get _opacity => _membership?.opacity ?? 1;

  @override
  bool paintsChild(RenderBox child) => _opacity > 0;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      !_hidden && super.hitTestChildren(result, position: position);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (!_hidden) super.visitChildrenForSemantics(visitor);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final drawn = _drawn;
    if (drawn != null) transform.multiply(drawn);
    super.applyPaintTransform(child, transform);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _capture();
    final opacity = _opacity;
    if (opacity <= 0) {
      _drawnLayer.layer = null;
      _fadeLayer.layer = null;
      return;
    }
    if (opacity >= 1 || !needsCompositing) {
      _fadeLayer.layer = null;
      _paintDrawn(context, offset);
      return;
    }
    final layer = _fadeLayer.layer ??= MotionTransitionLayer();
    layer
      ..offset = offset
      ..update(transform: null, clip: null, opacity: opacity, blur: 0);
    context.pushLayer(layer, _paintDrawn, Offset.zero);
  }

  void _paintDrawn(PaintingContext context, Offset offset) {
    final drawn = _drawn;
    if (drawn == null || child == null) {
      _drawnLayer.layer = null;
      super.paint(context, offset);
      return;
    }
    _drawnLayer.layer = context.pushTransform(
      needsCompositing,
      offset,
      drawn,
      super.paint,
      oldLayer: _drawnLayer.layer,
    );
  }
}

/// A participant of a matched identity that a [Matched] does not draw,
/// such as a capsule of a glass bar, which draws its own glass: it says
/// where it is and draws the identity where its [MatchMembership]
/// presents it.
///
/// It joins the registry of its view with [MatchMembership.join] once laid
/// out where it paints, and in each frame's resolve phase in which it is
/// stirred ([scheduleDecision]) it asks its membership to decide and reads
/// [MatchMembership.presented].
abstract class MatchParticipant {
  /// Creates a participant.
  MatchParticipant();

  /// The identity, its namespace and id.
  (MotionNamespace, Object) get identity;

  /// What the participant does with the identity.
  MatchRole get role => MatchRole.automatic;

  /// How the identity flies to this participant.
  MatchPolicy get policy => const MatchPolicy();

  /// The clock its flights step on.
  MotionClock get clock;

  /// The motion preferences flights to it honor: Reduce Motion cuts them
  /// unless the [policy] has reduced springs, and Prefer Cross-Fade
  /// Transitions refuses the match.
  MotionTraits get traits => const MotionTraits();

  /// Whether it draws [MatchMembership.opacity], so the identity can
  /// cross-fade into it under Prefer Cross-Fade Transitions; one that does
  /// not shows it at once there.
  bool get fades => false;

  /// Whether it is laid out where it paints.
  bool get isLaidOut;

  /// Whether it can own the identity now; one that does not never takes it
  /// from one that does.
  bool get shows => isLaidOut;

  /// Whether it leaves with a route that is popping, so the identity flies
  /// from it as from one that left.
  bool get leavesWithRoute => false;

  /// Whether it shows in a route that is coming in or going: under Prefer
  /// Cross-Fade Transitions the route's own transition then carries a
  /// refused match, and the identity does not fade of its own.
  bool get changesWithRoute => false;

  /// Participants of one group, when not null, hand the identity over in
  /// place and never fly between themselves, as a bar's capsules move by
  /// the bar's own law.
  Object? get handOverGroup => null;

  /// Where it is laid out, in global coordinates.
  SourceGeometry restGeometry();

  /// Where it was presented in the last frame drawn, in global
  /// coordinates, or null where that is not known.
  SourceGeometry? lastPresented();

  /// Where an identity no participant held flies in from when it takes it,
  /// given where it is laid out and the springs a flight would take; null
  /// shows it in place. Under Prefer Cross-Fade Transitions an identity
  /// taken from another participant is asked here too, as a new one.
  SourceGeometry? appearFrom(SourceGeometry rest, RectSprings? springs) => null;

  /// Hears, as it leaves while it owns the identity, where it was
  /// presented and the springs the change would fly on.
  void departed(SourceGeometry presented, RectSprings? springs) {}

  /// Hears, after it left owning the identity, that another participant
  /// took it in the same frame: what [departed] was told flies on there.
  /// Under the new owner's Prefer Cross-Fade Transitions the match is
  /// refused and this is not called: what [departed] was told leaves.
  void taken() {}

  /// It took or lost the identity, its flight landed, or a presentation
  /// took or let go of the identity: it paints again.
  void ownerChanged();

  /// Asks for this frame's resolve phase, where it decides again.
  void scheduleDecision();

  /// The springs a flight to it takes now, or null for a cut: a change made
  /// inside `withSpring` flies on that spring, one inside `withoutAnimation`
  /// cuts, else the [policy]'s, under Reduce Motion its reduced springs.
  RectSprings? flightSprings() {
    final given = MotionTransaction.layoutSpring;
    if (given != null) {
      final spring = given.resolve(reduceMotion: traits.reduceMotion);
      return spring.isImmediate ? null : RectSprings.all(spring);
    }
    if (traits.reduceMotion) return policy.reducedSprings;
    return policy.springs;
  }

  /// The spring a cross-fade into it takes under Prefer Cross-Fade
  /// Transitions, or null for a cut: that of the change, else the
  /// [policy]'s center, resolved for Reduce Motion. The timing of iOS's
  /// fallback for a refused match was not read; this follows the change's
  /// animation as SwiftUI's does.
  Spring? fadeSpring() {
    final spring = (MotionTransaction.layoutSpring ?? policy.springs.center)
        .resolve(reduceMotion: traits.reduceMotion);
    return spring.isImmediate ? null : spring;
  }
}

/// A [MatchParticipant]'s place in the identity it takes part in, from
/// [MatchMembership.join] to [leave].
final class MatchMembership {
  MatchMembership._(this._entry, this._participant, {required this.rejoined});

  /// Joins [participant] to its identity in the view of [owner]: in the
  /// order participants join, a later one taking the identity from an
  /// earlier one.
  factory MatchMembership.join(
    PipelineOwner owner,
    MatchParticipant participant,
  ) {
    final entry = _MatchRegistry.of(owner).entryOf(participant.identity);
    final rejoined = entry.join(participant);
    return MatchMembership._(entry, participant, rejoined: rejoined);
  }

  final _MatchEntry _entry;
  final MatchParticipant _participant;
  bool _left = false;

  /// Whether the participant came back in the frame it left in, as one a
  /// global key moves does: it keeps its place.
  final bool rejoined;

  /// Leaves the identity; later calls do nothing.
  void leave() {
    if (_left) return;
    _left = true;
    _entry.leave(_participant);
  }

  /// Decides the owner, in the frame's resolve phase.
  void decide() => _entry.decide();

  /// Every participant of the identity decides again this frame.
  void stir() => _entry.stir();

  /// Where the identity is presented in this participant, in global
  /// coordinates, or null at its own place.
  SourceGeometry? get presented => _entry.presented(_participant);

  /// Whether another participant displaced this one: it draws nothing of
  /// the identity.
  bool get hidden => _entry.hides(_participant);

  /// Whether the identity flies to this participant now.
  bool get flies => _entry.fliesTo(_participant);

  /// Whether the identity cross-fades into or out of this participant now.
  bool get crossFades => _entry.crossFades(_participant);

  /// How much of the identity this participant draws, 0 to 1: 1 for its
  /// owner and a follower, 0 for one displaced, and in between while a
  /// cross-fade runs into the owner or out of the participant it left.
  double get opacity => _entry.opacityOf(_participant);
}

/// A [Matched]'s render object as a participant.
final class _MatchedParticipant extends MatchParticipant {
  _MatchedParticipant(this.box);

  final RenderMatched box;

  @override
  (MotionNamespace, Object) get identity => box._identity;

  @override
  MatchRole get role => box._role;

  @override
  MatchPolicy get policy => box.policy;

  @override
  MotionClock get clock => box.clock;

  @override
  MotionTraits get traits => box.traits;

  @override
  bool get fades => box.onPresented == null;

  @override
  bool get isLaidOut => box.attached && box.hasSize;

  @override
  bool get shows => box._shows;

  @override
  bool get leavesWithRoute => box._routeLeaving;

  @override
  bool get changesWithRoute => box._route?.animation?.isAnimating ?? false;

  @override
  SourceGeometry restGeometry() => box.restGeometry();

  @override
  SourceGeometry? lastPresented() => box._lastPresented();

  @override
  SourceGeometry? appearFrom(SourceGeometry rest, RectSprings? springs) =>
      box.onAppear?.call(rest, springs);

  @override
  void departed(SourceGeometry presented, RectSprings? springs) =>
      box.onDeparted?.call(presented, springs);

  @override
  void taken() => box.onTaken?.call();

  @override
  void ownerChanged() => box
    ..markNeedsPaint()
    ..markNeedsSemanticsUpdate();

  @override
  void scheduleDecision() => box.scheduleResolve();
}

/// One identity of one view: its participants in the order they joined,
/// its owner and its flight.
final class _MatchEntry {
  _MatchEntry(this.registry, this.identity);

  final _MatchRegistry registry;
  final (MotionNamespace, Object) identity;

  // In the order they joined; one that left stays in its place, away, until
  // the frame ends, so one that joins again in the same build, as one moved
  // with a global key does, keeps it.
  final List<MatchParticipant> _members = [];
  final Set<MatchParticipant> _away = {};

  // The participants that joined since the last decision: a flight starts
  // only for a participant that arrives or an owner that leaves, never for a
  // change of stage.
  final Set<MatchParticipant> _arrivals = {};

  Iterable<MatchParticipant> get participants =>
      _members.where((participant) => !_away.contains(participant));

  /// The participant that owns the identity, as last decided.
  MatchParticipant? owner;

  /// Where the owner was presented when it left, until the frame ends.
  SourceGeometry? departed;

  MatchFlight? _flight;

  // The flight of an owner that left with no participant behind it, off the
  // clock until the frame ends: an owner arriving in the same build takes
  // it on with its velocity.
  MatchFlight? _parked;

  // Under Prefer Cross-Fade Transitions: the fade into the owner, and the
  // participant the identity was refused from, which still draws it at its
  // own place, fading out with the fade or carried by its route's transition.
  MatchFade? _fade;
  MatchParticipant? _outgoing;

  bool get isEmpty => _members.isEmpty && _flight == null && _fade == null;

  // Participants under different clocks read a flight on its own one.
  double _timeFor(MatchParticipant participant) =>
      _flight?.clock.now ?? participant.clock.now;

  /// Joins [participant], and says whether it comes back from leaving in
  /// this frame.
  bool join(MatchParticipant participant) {
    if (_away.remove(participant)) return true;
    _members.add(participant);
    _arrivals.add(participant);
    return false;
  }

  MatchParticipant? _ownerNow() {
    final shown = participants.where((participant) => participant.shows);
    return _ownerAmong(shown) ?? _ownerAmong(participants);
  }

  MatchParticipant? _ownerAmong(Iterable<MatchParticipant> candidates) {
    MatchParticipant? source;
    MatchParticipant? latest;
    for (final participant in candidates) {
      switch (participant.role) {
        case MatchRole.source:
          assert(
            source == null,
            'Two sources of ${identity.$2} in ${identity.$1} are attached.',
          );
          source = participant;
        case MatchRole.automatic:
          latest = participant;
        case MatchRole.follower:
          break;
      }
    }
    return source ?? latest;
  }

  /// Whether [participant] paints nothing, takes no touch and is not read:
  /// an owner displaced by another.
  bool hides(MatchParticipant participant) =>
      participant.role != MatchRole.follower && !identical(participant, owner);

  /// Whether the identity flies to [participant] now.
  bool fliesTo(MatchParticipant participant) =>
      _flight != null && identical(participant, owner);

  /// Whether the identity cross-fades into or out of [participant] now.
  bool crossFades(MatchParticipant participant) =>
      _fade != null &&
      (identical(participant, owner) || identical(participant, _outgoing));

  /// How much of the identity [participant] draws, 0 to 1.
  double opacityOf(MatchParticipant participant) {
    if (participant.role == MatchRole.follower) return 1;
    final fade = _fade;
    final p = fade?.progressAt(fade.clock.now);
    if (identical(participant, owner)) return p ?? 1;
    if (identical(participant, _outgoing)) return 1 - (p ?? 0);
    return 0;
  }

  /// Where the participant that would own the identity now is laid out, in
  /// global coordinates, or null when none is: read at any time, not only
  /// in the resolve phase.
  SourceGeometry? holderGeometry() {
    final holder = _ownerNow();
    return holder != null && holder.isLaidOut ? holder.restGeometry() : null;
  }

  /// The geometry the identity shows at in [participant], or null for its
  /// own place: the flight for its owner, the owner's geometry for a
  /// follower.
  SourceGeometry? presented(MatchParticipant participant) {
    final t = _timeFor(participant);
    if (participant.role == MatchRole.follower) {
      final owner = this.owner;
      if (owner == null || !owner.isLaidOut) return null;
      return _flight?.geometryAt(t) ?? owner.restGeometry();
    }
    if (!identical(participant, owner)) return null;
    return _flight?.geometryAt(t);
  }

  /// Something about the participants changed: each resolves this frame.
  void stir() {
    for (final participant in participants) {
      participant.scheduleDecision();
    }
  }

  /// Decides the owner from the participants laid out this frame and, on a
  /// change, flies from where the identity was presented; keeps a flight
  /// headed for where its owner is now.
  void decide() {
    final next = _ownerNow();
    if (next != null && !next.isLaidOut) return;
    final previous = owner;
    final arrived = next != null && _arrivals.contains(next);
    _arrivals.clear();
    if (!identical(next, previous)) {
      // An owner that went off stage hands the identity over in place; one
      // that left, popped with its route or took another id flies from
      // where it was. Participants of one hand-over group never fly
      // between themselves.
      final group = previous?.handOverGroup;
      final handedOver =
          previous != null &&
          ((group != null && identical(group, next?.handOverGroup)) ||
              (!_away.contains(previous) &&
                  !previous.leavesWithRoute &&
                  !arrived));
      final t = _timeFor(next ?? previous!);
      final from = handedOver ? null : _presentedOf(previous, t) ?? departed;
      departed = null;
      _endRefusal();
      owner = next;
      for (final changed in [?previous, ?next]) {
        changed.ownerChanged();
      }
      // SwiftUI's matching refuses a match under Prefer Cross-Fade
      // Transitions.
      final refuses =
          next != null &&
          previous != null &&
          !handedOver &&
          next.traits.prefersCrossFade;
      if (next != null &&
          previous != null &&
          _away.contains(previous) &&
          !refuses) {
        previous.taken();
      }
      if (next == null) {
        _land();
        return;
      }
      if (refuses) {
        _land();
        _crossFade(previous, next, t);
        return;
      }
      final springs = next.flightSprings();
      final start = handedOver ? null : from ?? _appearing(previous, next);
      if (start == null || springs == null) {
        _land();
        return;
      }
      final flight = _flight ??= _resume() ?? _start(start, next);
      flight
        ..traits = next.traits
        ..fly(t, next.restGeometry(), springs);
      return;
    }
    departed = null;
    final fade = _fade;
    if (fade != null && fade.restsAt(fade.clock.now)) _endRefusal();
    final flight = _flight ??= _resume();
    if (flight == null || next == null) return;
    final t = _timeFor(next);
    final to = next.restGeometry();
    if (flight.target != to.rect) {
      flight.fly(t, to, next.flightSprings() ?? next.policy.springs);
    }
    if (flight.restsAt(t)) _land();
  }

  void _crossFade(
    MatchParticipant previous,
    MatchParticipant next,
    double t,
  ) {
    final rest = next.restGeometry();
    final springs = next.flightSprings();
    final start = next.appearFrom(rest, springs);
    if (start != null && springs != null) {
      _flight = _start(start, next)..fly(t, rest, springs);
      return;
    }
    final stays =
        !_away.contains(previous) && previous.isLaidOut && previous.fades;
    // A page that comes or goes carries both views on its own transition.
    if (next.changesWithRoute ||
        previous.changesWithRoute ||
        previous.leavesWithRoute) {
      _outgoing = stays ? previous : null;
      return;
    }
    final spring = next.fadeSpring();
    if (!next.fades || spring == null) return;
    _outgoing = stays && previous.shows ? previous : null;
    _fade = MatchFade(clock: next.clock)
      ..traits = next.traits
      ..retain()
      ..start(t, spring);
    _outgoing?.scheduleDecision();
    next.scheduleDecision();
  }

  void _endRefusal() {
    final fade = _fade;
    final out = _outgoing;
    if (fade == null && out == null) return;
    _fade = null;
    _outgoing = null;
    fade?.unretain();
    for (final participant in [?out, ?owner]) {
      participant
        ..ownerChanged()
        ..scheduleDecision();
    }
    registry.sweepAfterFrame();
  }

  SourceGeometry? _appearing(
    MatchParticipant? previous,
    MatchParticipant next,
  ) {
    if (previous != null) return null;
    return next.appearFrom(next.restGeometry(), next.flightSprings());
  }

  SourceGeometry? _presentedOf(MatchParticipant? participant, double t) {
    if (participant == null) return null;
    final flight = _flight;
    if (flight != null) return flight.geometryAt(t);
    if (_away.contains(participant) || !participant.isLaidOut) return null;
    return participant.restGeometry();
  }

  MatchFlight _start(SourceGeometry from, MatchParticipant to) =>
      MatchFlight(from, clock: to.clock)
        ..traits = to.traits
        ..retain();

  MatchFlight? _resume() {
    final parked = _parked;
    _parked = null;
    return parked?..retain();
  }

  void _land() {
    final flight = _flight;
    if (flight == null) return;
    _flight = null;
    flight.unretain();
    owner?.ownerChanged();
    registry.sweepAfterFrame();
  }

  void leave(MatchParticipant participant) {
    if (identical(participant, owner)) {
      final presented =
          _flight?.geometryAt(_timeFor(participant)) ??
          participant.lastPresented();
      departed = presented;
      if (presented != null) {
        participant.departed(presented, participant.flightSprings());
      }
    }
    if (identical(participant, owner)) _endRefusal();
    if (identical(participant, _outgoing)) _outgoing = null;
    _arrivals.remove(participant);
    _away.add(participant);
    final flight = _flight;
    if (participants.isEmpty && flight != null) {
      _flight = null;
      _parked = flight..unretain();
    }
    stir();
    registry.sweepAfterFrame();
  }

  // At the frame's end: the participants still away have left.
  void sweep() {
    departed = null;
    _parked = null;
    _members.removeWhere(_away.contains);
    _away.clear();
    if (owner != null && !_members.contains(owner)) owner = null;
  }
}

/// The identities of one view, which every route and overlay in it shares.
final class _MatchRegistry {
  factory _MatchRegistry.of(PipelineOwner owner) =>
      _registries[owner] ??= _MatchRegistry._();

  _MatchRegistry._();

  static final Expando<_MatchRegistry> _registries = Expando();

  // The entries of each identity in every view, and how many presentations
  // hold each identity: a hold is the identity's, in whatever view its
  // participants show, and outlasts them.
  static final Map<(MotionNamespace, Object), Set<_MatchEntry>> _live = {};
  static final Map<(MotionNamespace, Object), int> _holds = {};

  final Map<(MotionNamespace, Object), _MatchEntry> _entries = {};
  bool _sweeping = false;

  _MatchEntry entryOf((MotionNamespace, Object) identity) {
    final entry = _entries[identity];
    if (entry != null) return entry;
    final made = _entries[identity] = _MatchEntry(this, identity);
    (_live[identity] ??= {}).add(made);
    return made;
  }

  static void _heldChanged((MotionNamespace, Object) identity) {
    for (final entry in [...?_live[identity]]) {
      for (final participant in [...entry.participants]) {
        participant.ownerChanged();
      }
    }
  }

  void sweepAfterFrame() {
    if (_sweeping) return;
    _sweeping = true;
    // After the frame: a departed owner's place serves only the build it
    // left in, and an identity nothing holds is disposal.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _sweeping = false;
      _entries.removeWhere((identity, entry) {
        entry.sweep();
        if (!entry.isEmpty) return false;
        final live = _live[identity];
        if (live != null && live.remove(entry) && live.isEmpty) {
          _live.remove(identity);
        }
        return true;
      });
    }, debugLabel: 'Matched.sweep');
  }
}

/// Holds [identity] for a presentation until the returned callback
/// releases it; later calls of the callback do nothing. Every participant
/// of it, in every view, hears the change through
/// [MatchParticipant.ownerChanged], and one that joins while a hold lasts
/// is held too: a participant that hides for a presentation reads
/// [isMatchHeld].
@internal
VoidCallback holdMatch((MotionNamespace, Object) identity) {
  final holds = _MatchRegistry._holds;
  holds[identity] = (holds[identity] ?? 0) + 1;
  _MatchRegistry._heldChanged(identity);
  var held = true;
  return () {
    if (!held) return;
    held = false;
    final left = holds[identity]! - 1;
    if (left == 0) {
      holds.remove(identity);
    } else {
      holds[identity] = left;
    }
    _MatchRegistry._heldChanged(identity);
  };
}

/// Whether a presentation holds [identity] ([holdMatch]).
@internal
bool isMatchHeld((MotionNamespace, Object) identity) =>
    _MatchRegistry._holds.containsKey(identity);

/// Where the participant of [identity] that would own it now is laid out,
/// in global coordinates, in the first view that has one; null when none
/// is.
@internal
SourceGeometry? matchGeometry((MotionNamespace, Object) identity) {
  for (final entry in _MatchRegistry._live[identity] ?? const <_MatchEntry>{}) {
    final geometry = entry.holderGeometry();
    if (geometry != null) return geometry;
  }
  return null;
}

/// How many identities the view of [owner] holds: a test's leak check.
@visibleForTesting
int debugMatchedIdentities(PipelineOwner owner) =>
    _MatchRegistry._registries[owner]?._entries.length ?? 0;
