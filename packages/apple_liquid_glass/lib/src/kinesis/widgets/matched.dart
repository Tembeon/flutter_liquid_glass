import 'package:apple_liquid_glass/src/kinesis/motion/animation.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/clock.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/match.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/rect.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/source_geometry.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/transaction.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/drawn.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/follow.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/matched_registry.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/resolve.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/scope.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/scroll.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/transformed.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart' show nonVirtual;

/// A space of identities for [Matched]: the same id in two namespaces is
/// two identities.
///
/// SwiftUI: `Namespace`. Flutter: the tag space of `Hero`s, which is one
/// per navigator.
///
/// Make one per group of views that match each other, such as a screen and
/// the pages it pushes, and keep it in a `State`; [global] is the one a
/// [Matched] uses where no [MotionNamespaceScope] gives another.
///
/// See also:
///
///  * [Matched], which gives a widget an identity.
///  * [MotionNamespaceScope], which gives a subtree its own namespace.
final class MotionNamespace({
  /// A name for debugging.
  final String? debugLabel,
}) {
  /// Creates a namespace.
  this;

  /// The namespace of every [Matched] outside a [MotionNamespaceScope].
  static final MotionNamespace global = MotionNamespace(debugLabel: 'global');

  @override
  String toString() => 'MotionNamespace(${debugLabel ?? ''})';
}

/// Gives the [Matched] widgets below it a [namespace] of their own.
///
/// A presentation shown from under it (`showPresentation`) is in the same
/// namespace, so an identity flies between it and the content it covers.
///
/// See also:
///
///  * [MotionNamespace], what it gives.
///  * [Matched], which reads it.
class const MotionNamespaceScope({
  /// The namespace.
  required final MotionNamespace namespace,
  required super.child,
  super.key,
}) extends InheritedTheme {
  /// Puts [child] in [namespace].
  this;

  /// The namespace around [context], [MotionNamespace.global] outside a
  /// scope.
  static MotionNamespace of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<MotionNamespaceScope>()
          ?.namespace ??
      MotionNamespace.global;

  @override
  Widget wrap(BuildContext context, Widget child) =>
      MotionNamespaceScope(namespace: namespace, child: child);

  @override
  bool updateShouldNotify(MotionNamespaceScope oldWidget) =>
      !identical(namespace, oldWidget.namespace);
}

/// What a [Matched] does with its identity.
enum MatchRole() {
  /// Owns the identity while it is the latest owner attached: a new owner
  /// takes it and flies from where the identity was, and the one it took
  /// it from paints nothing until the identity comes back to it.
  automatic,

  /// Owns the identity ahead of [automatic] participants.
  ///
  /// Two sources of one identity attached at once is an error.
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
/// The flight moves the child on a layer of its own, with no build, layout
/// or paint, and its paint transform with it, so glass under the child
/// follows it. It takes touches where [hitPolicy] says, by default at the
/// child's own place, as UIKit hit-tests a view's model layer during an
/// animation, and accessibility reads it as [semanticsPolicy] says, by
/// default where it is drawn in every frame. A participant another one
/// displaced paints nothing, takes no touch and is not read by
/// accessibility. A [Matched] costs nothing in a frame it does not fly in.
///
/// The flight stays inside the tree the owner paints in: an owner on a
/// page that slides in flies within that page. A scroll during the flight
/// carries it as far as it carries the owner, in the scroll views
/// `scrollOffsetOf` counts: with the content of a list, not at all in a
/// header the scroll view pins.
///
/// Under Prefer Cross-Fade Transitions ([MotionTraits.prefersCrossFade],
/// which Reduce Motion brings unless the platform reports it off) the new
/// owner refuses the match, as SwiftUI's matching does: the old owner leaves
/// as one that hands the identity to nobody, and the new one appears as a
/// new identity ([MatchParticipant.appearFrom]), its child fading in at its
/// own place while an old owner that still shows fades out. The fade runs
/// on the change's animation, else the [policy]'s; iOS's timing was not
/// read.
/// Where a route comes or goes with the change, its own transition carries
/// both views instead, each drawn whole on its page. Under Reduce Motion
/// with the setting off, the identity flies on the change's animation in
/// its reduced form, else on the [policy]'s reduced animations, or jumps
/// without them.
///
/// See also:
///
///  * [MotionNamespace], where identities live.
///  * [MatchedParticipant], to answer how the identity comes in and goes,
///    or to draw its flight.
///  * [MatchParticipant], for an identity a box does not draw.
///  * [Hero], the Flutter counterpart between routes.
class const Matched({
  /// The identity, equal by `==`.
  required final Object id,

  /// The space of [id], or null for the [MotionNamespaceScope]'s.
  final MotionNamespace? namespace,

  /// What this participant does with the identity.
  final MatchRole role = MatchRole.automatic,

  /// How the identity flies to this participant when it takes it.
  final MatchPolicy policy = const MatchPolicy(),

  /// The corners of this participant, which a flight turns from and to.
  final BorderRadius borderRadius = BorderRadius.zero,

  /// What this box takes part as, or null for a participant that moves its
  /// child to the identity: one that answers how the identity comes in and
  /// goes, or draws its flight itself ([MatchedParticipant.drawsFlight]).
  ///
  /// Keep it across builds: a different one leaves the identity and joins
  /// it again.
  final MatchedParticipant? participant,

  /// Where the child takes touches while the identity flies or cross-fades
  /// here: by default where layout put it, as UIKit hit-tests a view's
  /// model layer during an animation.
  final MotionHitPolicy hitPolicy = MotionHitPolicy.model,

  /// When accessibility reads the child while the identity flies here: by
  /// default where it is drawn, in every frame.
  final MotionSemanticsPolicy semanticsPolicy =
      MotionSemanticsPolicy.everyFrame,
  super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  /// Gives [child] the identity [id].
  this;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderMatched(
          id: id,
          namespace: namespace ?? MotionNamespaceScope.of(context),
          role: role,
          policy: policy,
          borderRadius: borderRadius,
          participant: participant,
          onStage: _onStage(context),
          route: ModalRoute.of(context),
          traits: MotionTraitsOverride.of(context),
          clock: MotionClockScope.of(context),
        )
        ..hitPolicy = hitPolicy
        ..semanticsPolicy = semanticsPolicy;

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
      ..participant = participant
      ..onStage = _onStage(context)
      ..route = ModalRoute.of(context)
      ..traits = MotionTraitsOverride.of(context)
      ..clock = MotionClockScope.of(context)
      ..hitPolicy = hitPolicy
      ..semanticsPolicy = semanticsPolicy;
  }
}

/// The render object of a [Matched].
class RenderMatched({
  required Object id,
  required MotionNamespace namespace,
  required var MatchRole _role,

  /// How the identity flies to this participant.
  required var MatchPolicy policy,
  required var BorderRadius _borderRadius,

  /// The motion preferences flights to this participant honor: Reduce
  /// Motion cuts them, and Prefer Cross-Fade Transitions cross-fades
  /// instead.
  required var MotionTraits traits,

  /// The clock the flights that start here step on: the scope's at the
  /// last build; a running flight or fade keeps its own.
  required var MotionClock clock,
  MatchedParticipant? participant,
  var bool _onStage = true,
  var ModalRoute<Object?>? _route,
}) extends RenderProxyBox with MotionResolveHost, RenderMotionDrawnMixin {
  /// Creates the participant [id] in [namespace], taking part as
  /// [participant], or as one that moves its child when it is null.
  this
    : _identity = (namespace, id),
      _participant = participant ?? MatchedParticipant(),
      _ownsParticipant = participant == null {
    hitPolicy = MotionHitPolicy.model;
    semanticsPolicy = MotionSemanticsPolicy.everyFrame;
  }

  MatchedParticipant _participant;
  bool _ownsParticipant;

  /// What this box takes part as.
  MatchedParticipant get participant => _participant;
  set participant(MatchedParticipant? value) {
    if (value == null ? _ownsParticipant : identical(value, _participant)) {
      return;
    }
    final joined = _membership != null;
    if (joined) _leave();
    _release();
    _participant = value ?? MatchedParticipant();
    _ownsParticipant = value == null;
    if (attached) _bind();
    _drawnAt(null);
    _reported = null;
    markNeedsPaint();
    if (joined) {
      _join();
      scheduleResolve();
    }
  }

  // The participant answers from this box from the time it is attached:
  // one that a box it left still holds moves on with it, as a participant
  // kept across a rebuild that gives it a box of its own does.
  void _bind() {
    final held = _participant._box;
    assert(
      held == null || identical(held, this) || !held.attached,
      'A MatchedParticipant takes part through one Matched at a time.',
    );
    _participant._box = this;
  }

  void _release() {
    if (identical(_participant._box, this)) _participant._box = null;
  }

  /// Whether the participant shows; one off stage never takes the identity
  /// from one on stage.
  bool get onStage => _onStage;
  set onStage(bool value) {
    if (value == _onStage) return;
    _onStage = value;
    _membership?.stir();
  }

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

  SourceGeometry? _reported;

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

  /// What this participant does with the identity.
  MatchRole get role => _role;
  set role(MatchRole value) {
    if (value == _role) return;
    _role = value;
    _membership?.stir();
  }

  /// The corners of this participant.
  BorderRadius get borderRadius => _borderRadius;
  set borderRadius(BorderRadius value) {
    if (value == _borderRadius) return;
    _borderRadius = value;
    _membership?.stir();
  }

  MatchMembership? _membership;

  // The nearest repaint boundary at the last paint and the transform from
  // this box to it: where the box was presented, kept so that a departure
  // in the next build knows it without a frame of its own; how far the
  // boundary had scrolled its content then, where it is a scroll view, and
  // whether the box moved with that scroll between its last two paints, as
  // one pinned in a header does not.
  RenderObject? _boundary;
  Matrix4? _toBoundary;
  Offset _boundaryScrolled = Offset.zero;
  bool _followsBoundary = true;

  // The transform the child paints under while the identity flies or this
  // participant follows: from the box to the identity's geometry.
  Matrix4? _drawn;
  bool _crossFades = false;

  void _drawnAt(Matrix4? drawn) {
    if ((drawn == null) != (_drawn == null)) markNeedsCompositingBitsUpdate();
    _drawn = drawn;
  }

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
    _bind();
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
    _release();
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

  // While the identity flies or cross-fades here, the child draws on a
  // layer of its own, so a flight frame updates the layer and repaints
  // nothing.
  @override
  bool get isRepaintBoundary =>
      child != null && (_drawn != null || _crossFades);

  @override
  Matrix4? get drawnTransform => _drawn;

  @override
  double get drawnOpacity => _opacity;

  @override
  bool get moving => _drawn != null || _crossFades;

  @override
  bool get absent => _hidden;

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
    _capture();
    membership.decide();
    _place(membership);
  }

  void _place(MatchMembership membership) {
    final crossFades = membership.crossFades;
    if (crossFades != _crossFades) {
      _crossFades = crossFades;
      markNeedsCompositingBitsUpdate();
    }
    if (crossFades) drawnChanged();
    final shown = membership.presented;
    if (_participant.drawsFlight) {
      SourceGeometry? local;
      if (shown != null) {
        final inverse = Matrix4.tryInvert(getTransformTo(null));
        if (inverse != null) local = shown.transformed(inverse);
      }
      if (local == _reported) return;
      _reported = local;
      _participant.presentedChanged(local);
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
    _drawnAt(drawn);
    drawnChanged();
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
    final scrolled = _ownScroll(node);
    final was = _toBoundary;
    final by = scrolled - _boundaryScrolled;
    if (identical(node, _boundary) && was != null && by != Offset.zero) {
      final moved =
          MatrixUtils.transformPoint(transform, Offset.zero) -
          MatrixUtils.transformPoint(was, Offset.zero);
      _followsBoundary = (moved + by).distance < 1e-4;
    }
    _boundary = node;
    _toBoundary = transform;
    _boundaryScrolled = scrolled;
  }

  // How far [boundary] scrolls its content, where it is a scroll view, as
  // the transform to it from a box it paints holds it.
  static Offset _ownScroll(RenderObject boundary) =>
      boundary is RenderViewportBase
      ? scrollOffsetOf(boundary, ancestor: boundary.parent)
      : Offset.zero;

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
    // The boundary's transform is current for the scroll views above it,
    // but the transform to it holds its own scroll as the box last painted.
    final scrolled = boundary.attached && _followsBoundary
        ? _ownScroll(boundary) - _boundaryScrolled
        : Offset.zero;
    return SourceGeometry(
      rect: MatrixUtils.transformRect(
        global,
        Offset.zero & size,
      ).shift(-scrolled),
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
  void paint(PaintingContext context, Offset offset) {
    _capture();
    if (_opacity > 0) super.paint(context, offset);
  }
}

/// A participant of a matched identity that is no box of its own, such as
/// one shape among those a render object draws: it says where it is and
/// draws the identity where its [MatchMembership] presents it.
///
/// It joins the registry of its view with [MatchMembership.join] once laid
/// out where it paints, and in each frame's resolve phase in which it is
/// stirred ([scheduleDecision]) it asks its membership to decide and reads
/// [MatchMembership.presented].
///
/// See also:
///
///  * [Matched], the participant that draws its child, and
///    [MatchedParticipant], what a [Matched] takes part as.
///  * [MatchMembership], its place in an identity.
abstract class MatchParticipant() {
  /// Creates a participant.
  this;

  /// The identity, its namespace and id.
  (MotionNamespace, Object) get identity;

  /// What the participant does with the identity.
  MatchRole get role => MatchRole.automatic;

  /// How the identity flies to this participant.
  MatchPolicy get policy => const MatchPolicy();

  /// The clock its flights step on.
  MotionClock get clock;

  /// The motion preferences flights to it honor, the platform's by default:
  /// under Reduce Motion they fly on the reduced form of their animations, and
  /// Prefer Cross-Fade Transitions refuses the match.
  MotionTraits get traits => MotionTraits.platform();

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
  /// place and never fly between themselves, as shapes that one layout
  /// moves by its own law.
  Object? get handOverGroup => null;

  /// The render object a flight to it rides with: a scroll of the innermost
  /// scroll view this is in carries the flight as far as it carries this,
  /// in the frame it scrolls. Null for one whose flights move on screen.
  RenderObject? get carrier => null;

  /// Where it is laid out, in global coordinates.
  SourceGeometry restGeometry();

  /// Where it was presented in the last frame drawn, in global
  /// coordinates, or null where that is not known.
  SourceGeometry? lastPresented();

  /// Where an identity no participant held flies in from when it takes it,
  /// given where it is laid out and the animation a flight would take; null
  /// shows it in place.
  ///
  /// Under Prefer Cross-Fade Transitions an identity taken from another
  /// participant is asked here too, as a new one.
  SourceGeometry? appearFrom(SourceGeometry rest, RectAnimation? animation) =>
      null;

  /// Hears, as it leaves while it owns the identity, where it was
  /// presented and the animation the change would fly on.
  void departed(SourceGeometry presented, RectAnimation? animation) {}

  /// Hears, after it left owning the identity, that another participant took it
  /// in the same frame: what [departed] was told flies on there.
  ///
  /// Under the new owner's Prefer Cross-Fade Transitions the match is refused
  /// and this is not called: what [departed] was told leaves.
  void taken() {}

  /// It took or lost the identity, its flight landed, or a presentation
  /// took or let go of the identity: it paints again.
  void ownerChanged();

  /// Asks for this frame's resolve phase, where it decides again.
  void scheduleDecision();

  /// The animation a flight to it takes now, or null for a cut: a change
  /// made inside `withAnimation` or `withSpring` flies on that animation,
  /// one inside `withoutAnimation` cuts, else the [policy]'s.
  ///
  /// The animation is given as declared, and the flight resolves it for
  /// Reduce Motion in [traits]; a center animation that resolves to an
  /// immediate one cuts.
  RectAnimation? flightAnimation() {
    final animation = switch (MotionTransaction.layoutAnimation) {
      final given? => RectAnimation.all(given),
      null => policy.animation,
    };
    final cuts = animation.center
        .resolve(reduceMotion: traits.reduceMotion)
        .isImmediate;
    return cuts ? null : animation;
  }

  /// The animation a cross-fade into it takes under Prefer Cross-Fade
  /// Transitions, or null for a cut: that of the change, else the
  /// [policy]'s center, resolved for Reduce Motion.
  ///
  /// The timing of iOS's fallback for a refused match was not read; this
  /// follows the change's animation as SwiftUI's does.
  MotionAnimation? fadeAnimation() {
    final animation =
        (MotionTransaction.layoutAnimation ?? policy.animation.center).resolve(
          reduceMotion: traits.reduceMotion,
        );
    return animation.isImmediate ? null : animation;
  }
}

/// A [MatchParticipant]'s place in the identity it takes part in, from
/// [MatchMembership.join] to [leave].
///
/// See also:
///
///  * [MatchParticipant], who joins.
///  * [Matched], the widget that does it for a child.
final class MatchMembership._(
  final MatchEntry _entry,
  final MatchParticipant _participant, {

  /// Whether the participant came back in the frame it left in, as one a
  /// global key moves does: it keeps its place.
  required final bool rejoined,
}) {
  /// Joins [participant] to its identity in the view of [owner]: in the
  /// order participants join, a later one taking the identity from an
  /// earlier one.
  factory MatchMembership.join(
    PipelineOwner owner,
    MatchParticipant participant,
  ) {
    final entry = MatchRegistry.of(owner).entryOf(participant.identity);
    final rejoined = entry.join(participant);
    return MatchMembership._(entry, participant, rejoined: rejoined);
  }

  bool _left = false;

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

/// What a [Matched] takes part in its identity as: its box says where it
/// is laid out, presented and shown, and a subclass answers what
/// [MatchParticipant] leaves open, how the identity comes in and goes.
///
/// One that [drawsFlight] draws the identity's flight itself: the box's
/// child then paints at its own place, and [presentedChanged] hears where
/// the identity is.
///
/// ```dart
/// final class CardParticipant(final CardMotion motion)
///     extends MatchedParticipant {
///   @override
///   bool get drawsFlight => true;
///
///   @override
///   bool get fades => false;
///
///   @override
///   void presentedChanged(SourceGeometry? local) => motion.place(local);
/// }
/// ```
///
/// It takes part through one [Matched] at a time. Keep it across builds,
/// as a [State] keeps it, so the identity stays with it.
///
/// See also:
///
///  * [Matched], which takes it.
///  * [MatchParticipant], for an identity a box does not draw.
base class MatchedParticipant() extends MatchParticipant {
  /// Creates a participant for a [Matched] to take part as.
  this;

  RenderMatched? _box;

  RenderMatched get _taking {
    final box = _box;
    assert(box != null, 'A MatchedParticipant takes part through a Matched.');
    return box!;
  }

  /// Whether it draws the identity's flight itself: the box's child then
  /// paints at its own place, and [presentedChanged] hears where the
  /// identity is. When false the box moves its child to the identity.
  ///
  /// It answers the same while it takes part.
  bool get drawsFlight => false;

  /// Hears, in the frame's resolve phase while it [drawsFlight], where the
  /// identity is presented here, in its box's coordinates, with how fast it
  /// moves there; null at the box's own place.
  void presentedChanged(SourceGeometry? local) {}

  /// Its place in the identity while its box takes part, null otherwise:
  /// where the identity is presented now ([MatchMembership.presented]), in
  /// global coordinates, with how fast it moves there.
  MatchMembership? get membership => _box?._membership;

  /// Its box draws the identity's opacity, so the identity can cross-fade
  /// into it; one that draws its flight itself and not the opacity says
  /// false.
  @override
  bool get fades => true;

  @nonVirtual
  @override
  (MotionNamespace, Object) get identity => _taking._identity;

  @nonVirtual
  @override
  MatchRole get role => _taking._role;

  @nonVirtual
  @override
  MatchPolicy get policy => _taking.policy;

  @nonVirtual
  @override
  MotionClock get clock => _taking.clock;

  @nonVirtual
  @override
  MotionTraits get traits => _taking.traits;

  @nonVirtual
  @override
  bool get isLaidOut {
    final box = _box;
    return box != null && box.attached && box.hasSize;
  }

  @nonVirtual
  @override
  bool get shows => _box?._shows ?? false;

  @nonVirtual
  @override
  bool get leavesWithRoute => _box?._routeLeaving ?? false;

  @nonVirtual
  @override
  bool get changesWithRoute => _box?._route?.animation?.isAnimating ?? false;

  @nonVirtual
  @override
  RenderObject? get carrier => _box;

  @nonVirtual
  @override
  SourceGeometry restGeometry() => _taking.restGeometry();

  @nonVirtual
  @override
  SourceGeometry? lastPresented() => _box?._lastPresented();

  @nonVirtual
  @override
  void ownerChanged() => _box
    ?..markNeedsPaint()
    ..markNeedsSemanticsUpdate();

  @nonVirtual
  @override
  void scheduleDecision() => _box?.scheduleResolve();
}
