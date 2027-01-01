import 'package:apple_liquid_glass/src/motion/widgets/copy.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drawn.dart';
import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:apple_liquid_glass/src/motion/widgets/last_presented.dart';
import 'package:apple_liquid_glass/src/motion/widgets/layout.dart'
    show MotionLayout;
import 'package:apple_liquid_glass/src/motion/widgets/layout_item.dart';
import 'package:apple_liquid_glass/src/motion/widgets/matched_identity.dart';
import 'package:apple_liquid_glass/src/motion/widgets/matched_zoom.dart';
import 'package:apple_liquid_glass/src/motion/widgets/resolve.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:apple_liquid_glass/src/motion/widgets/transformed.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart' show internal, nonVirtual;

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
/// In a page that zooms out of a `GlassZoomSource`, a participant the source's
/// child has too does not fly: the two are one part that goes with the zoom,
/// under a finger as on its springs, forth and back ([MatchedZoom]).
///
/// Under Prefer Cross-Fade Transitions ([MotionTraits.prefersCrossFade],
/// which Reduce Motion brings unless the platform reports it off) the new
/// owner refuses the match, as SwiftUI's matching does: the old owner leaves
/// as one that hands the identity to nobody, and the new one appears as a
/// new identity ([MatchParticipant.appearFrom]), its child fading in at its
/// own place while an old owner that still shows fades out. The fade runs
/// on the center of the animation a flight would take
/// ([MatchParticipant.flightAnimation]); iOS's timing was not measured.
/// Where a route comes or goes with the change, its own transition carries
/// both views instead, each drawn whole on its page. Under Reduce Motion
/// with the setting off, the identity flies as [MatchPolicy] says.
///
/// See also:
///
///  * [MotionNamespace], where identities live.
///  * [MatchedParticipant], to answer how the identity comes in and goes,
///    or to draw its flight.
///  * [MatchedZoomScope], for the parts a source and what zooms out of it
///    share.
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
  ///
  /// The participant itself clips nothing: what draws the flight
  /// ([MatchedParticipant.drawsFlight]) clips by them, and [child] draws its
  /// own at rest.
  final BorderRadiusGeometry borderRadius = BorderRadius.zero,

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
          borderRadius: borderRadius.resolve(Directionality.maybeOf(context)),
          participant: participant,
          onStage: _onStage(context),
          itemLeaving: LayoutItemScope.leavingOf(context),
          route: ModalRoute.of(context),
          traits: MotionTraitsOverride.of(context),
          clock: MotionClockScope.of(context),
        )
        ..zoom = MatchedZoomScope.maybeOf(context)
        ..isCopy = MotionCopy.of(context)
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
      ..borderRadius = borderRadius.resolve(Directionality.maybeOf(context))
      ..participant = participant
      ..onStage = _onStage(context)
      ..itemLeaving = LayoutItemScope.leavingOf(context)
      ..route = ModalRoute.of(context)
      ..traits = MotionTraitsOverride.of(context)
      ..clock = MotionClockScope.of(context)
      ..zoom = MatchedZoomScope.maybeOf(context)
      ..isCopy = MotionCopy.of(context)
      ..hitPolicy = hitPolicy
      ..semanticsPolicy = semanticsPolicy;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<Object>('id', id))
      ..add(
        DiagnosticsProperty<MotionNamespace>(
          'namespace',
          namespace,
          defaultValue: null,
        ),
      )
      ..add(
        EnumProperty<MatchRole>(
          'role',
          role,
          defaultValue: MatchRole.automatic,
        ),
      )
      ..add(
        DiagnosticsProperty<MatchPolicy>(
          'policy',
          policy,
          defaultValue: const MatchPolicy(),
        ),
      )
      ..add(
        DiagnosticsProperty<BorderRadiusGeometry>(
          'borderRadius',
          borderRadius,
          defaultValue: BorderRadius.zero,
        ),
      )
      ..add(
        DiagnosticsProperty<MatchedParticipant>(
          'participant',
          participant,
          defaultValue: null,
        ),
      )
      ..add(
        EnumProperty<MotionHitPolicy>(
          'hitPolicy',
          hitPolicy,
          defaultValue: MotionHitPolicy.model,
        ),
      )
      ..add(
        EnumProperty<MotionSemanticsPolicy>(
          'semanticsPolicy',
          semanticsPolicy,
          defaultValue: MotionSemanticsPolicy.everyFrame,
        ),
      );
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

  /// The motion preferences flights to this participant honor.
  required var MotionTraits traits,

  /// The clock the flights that start here step on: the scope's at the
  /// last build; a running flight or fade keeps its own.
  required var MotionClock clock,
  MatchedParticipant? participant,
  var bool _onStage = true,
  var bool _itemLeaving = false,
  var ModalRoute<Object?>? _route,
}) extends RenderProxyBox
    with MotionResolveHost, RenderMotionDrawnMixin, RenderLastPresented {
  /// Creates the participant [id] in [namespace], taking part as
  /// [participant], or as one that moves its child when it is null.
  this
    : _identity = (namespace, id),
      _participant = participant ?? MatchedParticipant(),
      _ownsParticipant = participant == null;

  MatchedParticipant _participant;
  bool _ownsParticipant;

  /// What this box takes part as.
  MatchedParticipant get participant => _participant;
  set participant(MatchedParticipant? value) {
    if (value == null ? _ownsParticipant : identical(value, _participant)) {
      return;
    }
    _leave();
    _release();
    _participant = value ?? MatchedParticipant();
    _ownsParticipant = value == null;
    _drawnAt(null);
    _reported = null;
    markNeedsPaint();
    if (attached) {
      _bind();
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

  MatchedZoomScope? _zoom;

  /// The zoom the participant is a part of, or null outside one.
  MatchedZoomScope? get zoom => _zoom;
  set zoom(MatchedZoomScope? value) {
    final last = _zoom;
    if (identical(value, last)) return;
    if (value?.source == last?.source &&
        value?.part == last?.part &&
        value?.zoom == last?.zoom) {
      _zoom = value;
      return;
    }
    _rejoin(() => _zoom = value);
  }

  bool _isCopy = false;

  /// Whether the participant is in a [MotionCopy], where it takes no identity.
  bool get isCopy => _isCopy;
  set isCopy(bool value) {
    if (value == _isCopy) return;
    _rejoin(() => _isCopy = value);
  }

  void _rejoin(VoidCallback change) {
    if (!attached) return change();
    _leave();
    change();
    _join();
    scheduleResolve();
  }

  /// The part of its zoom the participant is in, or null outside one.
  MatchedZoomPart? get zoomPart => _zoom?.part;

  // Whether the zoom has the participant at its pair's place.
  bool _paired = false;

  bool get _displaced {
    final membership = _membership;
    return membership != null &&
        membership.hidden &&
        !facesInZoom(_participant, membership.owner);
  }

  bool _routeLeaving = false;

  /// Whether the layout item the participant is in leaves its
  /// [MotionLayout], kept built while it goes: the identity flies from it
  /// to a participant that comes, as from one whose route pops.
  bool get itemLeaving => _itemLeaving;
  set itemLeaving(bool value) {
    if (value == _itemLeaving) return;
    _itemLeaving = value;
    _membership?.stir();
  }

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
    if (!_onStage || _routeLeaving || _itemLeaving || !attached || !hasSize) {
      return false;
    }
    return screenToPlane(this) != null;
  }

  SourceGeometry? _reported;

  (MotionNamespace, Object) _identity;

  /// The identity's namespace and id.
  (MotionNamespace, Object) get identity => _identity;
  set identity((MotionNamespace, Object) value) {
    if (value == _identity) return;
    final joined = _membership != null || (_isCopy && attached);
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
    if (membership == null && !_isCopy || absent || !hasSize) return null;
    final drawn = _drawn;
    if (drawn == null) return null;
    final place = SourceGeometry(
      rect: Offset.zero & size,
      borderRadius: _borderRadius,
    ).transformed(getTransformTo(null)..multiply(drawn));
    return SourceGeometry(
      rect: place.rect,
      borderRadius: membership?.presented?.borderRadius ?? place.borderRadius,
      laidOutSize: place.laidOutSize,
    );
  }

  /// Where this participant is laid out, in global coordinates.
  SourceGeometry restGeometry() => SourceGeometry(
    rect: Offset.zero & size,
    borderRadius: _borderRadius,
  ).transformed(getTransformTo(null));

  void _join() {
    if (_participant._away) return;
    _zoom?.zoom?.join(this);
    if (_isCopy) return;
    _membership = MatchMembership.join(owner!, _participant);
  }

  void _awayChanged() {
    if (_participant._away) {
      _leave();
      _crossFades = false;
      _drawnAt(null);
      if (_reported != null) {
        _reported = null;
        _participant.presentedChanged(null);
      }
    } else {
      _join();
      scheduleResolve();
    }
    markNeedsPaint();
    markNeedsCompositingBitsUpdate();
    markNeedsSemanticsUpdate();
  }

  void _leave() {
    _zoom?.zoom?.leave(this, _identity);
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
      _paired ||
      (_zoom?.zoom?.moves ?? false) ||
      _role == MatchRole.follower ||
      (_membership?.flies ?? false) ||
      (_membership?.crossFades ?? false);

  // While the identity flies or cross-fades here, the child draws on a
  // layer of its own, so a flight frame updates the layer and repaints
  // nothing.
  @override
  bool get isRepaintBoundary => child != null && moving;

  @override
  Matrix4? get drawnTransform => _drawn;

  @override
  double get drawnOpacity => _opacity;

  @override
  bool get moving => _drawn != null || _crossFades;

  @override
  bool get absent => _participant._away || _displaced;

  @override
  Iterable<MotionClock> get drawnClocks => _membership?.drawnClocks ?? const [];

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
    if (!hasSize) return;
    final membership = _membership;
    if (membership == null && !_isCopy) return;
    capturePresented();
    membership?.decide();
    final paired = _zoom?.zoom?.placeOf(this);
    _paired = paired != null;
    _place(membership, paired);
  }

  void _place(MatchMembership? membership, SourceGeometry? paired) {
    final crossFades = membership?.crossFades ?? false;
    if (crossFades != _crossFades) {
      _crossFades = crossFades;
      markNeedsCompositingBitsUpdate();
    }
    if (crossFades) drawnChanged();
    final shown = paired ?? membership?.presented;
    if (_participant.drawsFlight) {
      final local = shown?.inPlaneOf(this);
      if (local == _reported) return;
      _reported = local;
      _participant.presentedChanged(local);
      return;
    }
    Matrix4? drawn;
    if (shown != null) {
      final global = planeToScreen(this);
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
    final identity = Matrix4.identity();
    for (var i = 0; i < 16; i++) {
      if ((m.storage[i] - identity.storage[i]).abs() > samePlaceTolerance) {
        return false;
      }
    }
    return true;
  }

  /// Where this participant was presented in the last frame painted, in
  /// global coordinates, kept so that a departure in the next build knows it
  /// without a frame of its own.
  SourceGeometry? _lastPresented() {
    final drawn = lastDrawn();
    if (drawn == null) return null;
    final (toScreen, size) = drawn;
    return _standing(
      SourceGeometry(
        rect: Offset.zero & size,
        borderRadius: _borderRadius,
      ).transformed(toScreen),
    );
  }

  // Where the participant stands ([MatchedParticipant.standsAt]) in the box
  // that is at [place].
  SourceGeometry _standing(SourceGeometry place) {
    final own = _participant.standsAt;
    if (own == null || size.isEmpty) return place;
    final SourceGeometry(:rect, :borderRadius) = place;
    final SourceGeometry(rect: shown, :velocity) = own.transformed(
      Matrix4.translationValues(rect.left, rect.top, 0)..scaleByDouble(
        rect.width / size.width,
        rect.height / size.height,
        1,
        1,
      ),
    );
    return SourceGeometry(
      rect: shown,
      borderRadius: borderRadius,
      velocity: velocity,
    );
  }

  double get _opacity => _participant._away
      ? 0
      : _membership?.hidden ?? false
      ? (_displaced ? _membership!.opacity : 1)
      : _membership?.opacity ?? 1;

  @override
  bool paintsChild(RenderBox child) => _opacity > 0;

  @override
  void paint(PaintingContext context, Offset offset) {
    // A cross-fade begins at 0 and then updates the layer alone, so its
    // child is in the layer from the first frame.
    if (_opacity > 0 || _crossFades) {
      super.paint(context, offset);
    } else {
      capturePresented();
    }
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    final membership = _membership;
    properties
      ..add(DiagnosticsProperty<MotionNamespace>('namespace', _identity.$1))
      ..add(DiagnosticsProperty<Object>('id', _identity.$2))
      ..add(EnumProperty<MatchRole>('role', _role))
      ..add(FlagProperty('onStage', value: _onStage, ifFalse: 'off stage'))
      ..add(FlagProperty('itemLeaving', value: _itemLeaving, ifTrue: 'leaving'))
      ..add(
        FlagProperty(
          'flies',
          value: membership?.flies ?? false,
          ifTrue: 'flies',
        ),
      )
      ..add(
        FlagProperty(
          'crossFades',
          value: membership?.crossFades ?? false,
          ifTrue: 'cross-fades',
        ),
      )
      ..add(FlagProperty('hidden', value: absent, ifTrue: 'displaced'))
      ..add(DoubleProperty('opacity', _opacity, defaultValue: 1.0));
  }
}

/// Whether [a] and [b] are the two ends of one zoom, the source's and the
/// page's: the zoom carries the identity from one to the other, which then
/// neither flies between them nor leaves one of them hidden.
@internal
bool facesInZoom(MatchParticipant? a, MatchParticipant? b) {
  if (a is! MatchedParticipant || b is! MatchedParticipant) return false;
  final one = a._box?._zoom;
  final other = b._box?._zoom;
  return one != null &&
      other != null &&
      identical(one.source, other.source) &&
      one.part != other.part;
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
    if (box == null) {
      throw FlutterError.fromParts([
        ErrorSummary(
          'A MatchedParticipant was asked about its identity '
          'outside a Matched.',
        ),
        ErrorDescription(
          'A MatchedParticipant answers from the box of the Matched it takes '
          'part through, from the time that box is attached.',
        ),
        ErrorHint(
          'Give the participant to a Matched first, and read it while its '
          'membership is not null.',
        ),
      ]);
    }
    return box;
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

  /// Where it has the identity in its box, in the box's coordinates, with how
  /// fast it moves there, while no flight does: as one that brings the
  /// identity in by a motion of its own, from which a flight to another
  /// participant goes on. Null at the box's own place.
  SourceGeometry? get standsAt => null;

  /// Whether it stands aside while its box stays built: it gives the
  /// identity up as though the box had left the tree, and the box draws
  /// nothing, takes no touch and is not read. Back again, it comes in as a
  /// new participant.
  bool get away => _away;
  bool _away = false;
  set away(bool value) {
    if (value == _away) return;
    _away = value;
    final box = _box;
    if (box != null && box.attached) box._awayChanged();
  }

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
  MotionNamespace get namespace => _taking._identity.$1;

  @nonVirtual
  @override
  Object get id => _taking._identity.$2;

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
  bool get leaves =>
      (_box?._routeLeaving ?? false) || (_box?._itemLeaving ?? false);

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
  SourceGeometry standingGeometry() =>
      _taking._standing(_taking.restGeometry());

  @nonVirtual
  @override
  SourceGeometry? lastPresented() => _box?._lastPresented();

  /// Repaints the box; one that draws the identity elsewhere too hears it
  /// here, after calling this.
  @mustCallSuper
  @override
  void ownerChanged() => _box
    ?..markNeedsPaint()
    ..markNeedsSemanticsUpdate();

  @nonVirtual
  @override
  void scheduleDecision() => _box?.scheduleResolve();
}
