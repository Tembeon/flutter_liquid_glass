import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// What drew a [GlassContainerBody].
enum GlassContainerBodyKind() {
  /// A [GlassIsland] that draws a glass body of its own.
  island,

  /// The one body the islands of a union draw together, which their
  /// container draws over their bounding box.
  union,

  /// The body of an island that is leaving its container, which the
  /// container draws where the island's own body was.
  leaving,
}

/// One glass body a [GlassContainer] draws now: where it is, how present it
/// is and how far it is scaled.
///
/// See also:
///
///  * [GlassContainerProbe], which lists them.
@immutable
final class const GlassContainerBody({
  /// What drew the body.
  required final GlassContainerBodyKind kind,

  /// The frame the body draws, as the surface under it follows it.
  required final GlassFrame frame,

  /// Where the body is drawn, in global coordinates, before [scaleX] and
  /// [scaleY].
  ///
  /// Where the frame has no rect of its own, the box of what drew it: the
  /// island's for an island, the container's for a union or a leaving
  /// body.
  required final Rect rect,

  /// The [GlassIsland.id] of an [GlassContainerBodyKind.island], or null
  /// for a body that has none or of another kind.
  final Object? id,
}) {
  /// Creates a body of [kind] drawn in [frame], globally at [rect].
  this;

  /// How present the body is, 0 gone to 1 fully there.
  double get opacity => frame.opacity;

  /// The horizontal scale of the body about the center of [rect].
  double get scaleX => frame.scaleX;

  /// The vertical scale of the body about the center of [rect].
  double get scaleY => frame.scaleY;

  /// The larger of [scaleX] and [scaleY].
  double get swell => scaleX > scaleY ? scaleX : scaleY;

  @override
  bool operator ==(Object other) =>
      other is GlassContainerBody &&
      other.kind == kind &&
      other.frame == frame &&
      other.rect == rect &&
      other.id == id;

  @override
  int get hashCode => Object.hash(kind, frame, rect, id);

  @override
  String toString() =>
      'GlassContainerBody($kind${id == null ? '' : ' $id'}, $rect, '
      'opacity $opacity, scale $scaleX x $scaleY)';
}

/// What one [GlassContainer] draws now, as a test reads it.
///
/// A container hands its islands' glass to its renderer in three ways: an
/// island draws a body of its own, the islands of a union draw one body
/// together, and an island that left draws its body out where it was. The
/// probe lists them all, so a test asks what is on screen rather than which
/// surfaces the container built.
///
/// A probe is the container as it drew when it was made; make another after
/// a pump.
///
/// ```dart
/// final probe = tester.probeGlassContainer();
/// expect(probe.unions, hasLength(1));
/// expect(probe.island(find.byKey(const ValueKey('back')))?.opacity, 1);
/// ```
///
/// See also:
///
///  * [GlassContainerProbing.probeGlassContainer], which makes one.
final class const GlassContainerProbe._(
  /// Every body the container draws now: islands that draw their own glass,
  /// then unions, then islands leaving, whatever their opacity.
  final List<GlassContainerBody> bodies,
  final Map<Element, GlassContainerBody> _ofIsland,
) {
  /// The bodies of the islands that draw glass of their own.
  List<GlassContainerBody> get islands => _of(GlassContainerBodyKind.island);

  /// The bodies of the unions.
  List<GlassContainerBody> get unions => _of(GlassContainerBodyKind.union);

  /// The bodies of the islands that are leaving.
  List<GlassContainerBody> get leaving => _of(GlassContainerBodyKind.leaving);

  /// The bodies the container draws itself, the unions and the islands
  /// leaving, that show now: [GlassContainerBody.opacity] above 0. The
  /// islands' own bodies are in [islands].
  List<GlassContainerBody> get shownByContainer => [
    for (final body in bodies)
      if (body.kind != GlassContainerBodyKind.island && body.opacity > 0) body,
  ];

  /// The body of the island [finder] finds, or null while it draws none: it
  /// belongs to a union, or has not drawn yet.
  GlassContainerBody? island(Finder finder) =>
      _ofIsland[_single(finder, 'GlassContainerProbe.island')];

  List<GlassContainerBody> _of(GlassContainerBodyKind kind) => [
    for (final body in bodies)
      if (body.kind == kind) body,
  ];
}

/// The probe of a container.
extension GlassContainerProbing on WidgetTester {
  /// What the container [container] finds draws now, or the only
  /// [GlassContainer] there is.
  ///
  /// Islands a union holds draw no body of their own, so they are not in
  /// [GlassContainerProbe.islands]: the union's is in
  /// [GlassContainerProbe.unions]. Bodies are in global coordinates.
  GlassContainerProbe probeGlassContainer([Finder? container]) {
    final element = _single(
      container ?? find.byType(GlassContainer),
      'probeGlassContainer',
    );
    Finder at(Element e) => find.byElementPredicate((it) => it == e);
    final box = getRect(at(element));
    final drawn = GlassContainer.debugDrawn(element);
    final islands = <GlassContainerBody>[];
    final ofIsland = <Element, GlassContainerBody>{};
    final islandElements = find
        .descendant(
          of: at(element),
          matching: find.byType(GlassIsland),
        )
        .evaluate();
    for (final island in islandElements) {
      final frame = drawn.islands[island];
      if (frame == null) continue;
      final own = getRect(at(island));
      final body = GlassContainerBody(
        kind: GlassContainerBodyKind.island,
        id: (island.widget as GlassIsland).id,
        frame: frame,
        rect: frame.rect?.shift(own.topLeft) ?? own,
      );
      islands.add(body);
      ofIsland[island] = body;
    }
    GlassContainerBody drawnBy(GlassContainerBodyKind kind, GlassFrame frame) =>
        GlassContainerBody(
          kind: kind,
          frame: frame,
          rect: frame.rect?.shift(box.topLeft) ?? box,
        );
    return GlassContainerProbe._([
      ...islands,
      for (final frame in drawn.unions)
        drawnBy(GlassContainerBodyKind.union, frame),
      for (final frame in drawn.leaving)
        drawnBy(GlassContainerBodyKind.leaving, frame),
    ], ofIsland);
  }
}

Element _single(Finder finder, String call) {
  final found = finder.evaluate();
  if (found.length != 1) {
    throw FlutterError(
      '$call needs one widget, but ${finder.describeMatch(Plurality.many)} '
      'found ${found.length}: ${finder.toString(describeSelf: true)}.',
    );
  }
  return found.single;
}
