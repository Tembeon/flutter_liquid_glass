import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// What drew a [GlassBody].
enum GlassBodyKind {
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
final class GlassBody {
  /// Creates a body of [kind] drawn in [frame], globally at [rect].
  const GlassBody({
    required this.kind,
    required this.frame,
    required this.rect,
    this.id,
  });

  /// What drew the body.
  final GlassBodyKind kind;

  /// The [GlassIsland.id] of an [GlassBodyKind.island], or null for a body
  /// that has none or of another kind.
  final Object? id;

  /// The frame the body draws, as the surface under it follows it.
  final GlassFrame frame;

  /// Where the body is drawn, in global coordinates, before [scaleX] and
  /// [scaleY].
  ///
  /// The box of the island where its frame has no rect of its own.
  final Rect rect;

  /// How present the body is, 0 gone to 1 fully there.
  double get opacity => frame.opacity;

  /// The horizontal scale of the body about the center of [rect].
  double get scaleX => frame.scaleX;

  /// The vertical scale of the body about the center of [rect].
  double get scaleY => frame.scaleY;

  /// The larger of [scaleX] and [scaleY].
  double get swell => scaleX > scaleY ? scaleX : scaleY;

  @override
  String toString() =>
      'GlassBody($kind${id == null ? '' : ' $id'}, $rect, opacity $opacity, '
      'scale $scaleX x $scaleY)';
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
final class GlassContainerProbe {
  const GlassContainerProbe._(this.bodies, this._ofIsland);

  /// Every body the container draws now: islands that draw their own glass,
  /// then unions, then islands leaving, whatever their opacity.
  final List<GlassBody> bodies;

  final Map<Element, GlassBody> _ofIsland;

  /// The bodies of the islands that draw glass of their own.
  List<GlassBody> get islands => _of(GlassBodyKind.island);

  /// The bodies of the unions.
  List<GlassBody> get unions => _of(GlassBodyKind.union);

  /// The bodies of the islands that are leaving.
  List<GlassBody> get leaving => _of(GlassBodyKind.leaving);

  /// The bodies the container draws itself, the unions and the islands
  /// leaving, that show now: [GlassBody.opacity] above 0.
  List<GlassBody> get shown => [
    for (final body in bodies)
      if (body.kind != GlassBodyKind.island && body.opacity > 0) body,
  ];

  /// The body of the island [finder] finds, or null while it draws none: it
  /// belongs to a union, or has not drawn yet.
  GlassBody? island(Finder finder) => _ofIsland[finder.evaluate().single];

  List<GlassBody> _of(GlassBodyKind kind) => [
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
    final element = (container ?? find.byType(GlassContainer))
        .evaluate()
        .single;
    Finder at(Element e) => find.byElementPredicate((it) => it == e);
    final box = getRect(at(element));
    final islands = <GlassBody>[];
    final ofIsland = <Element, GlassBody>{};
    final islandElements = find
        .descendant(
          of: at(element),
          matching: find.byType(GlassIsland),
        )
        .evaluate();
    for (final island in islandElements) {
      final surfaces = find
          .descendant(
            of: at(island),
            matching: find.byType(GlassSurface),
          )
          .evaluate();
      final frame = surfaces.isEmpty
          ? null
          : (surfaces.first.widget as GlassSurface).frame?.value;
      if (frame == null) continue;
      final own = getRect(at(island));
      final body = GlassBody(
        kind: GlassBodyKind.island,
        id: (island.widget as GlassIsland).id,
        frame: frame,
        rect: frame.rect?.shift(own.topLeft) ?? own,
      );
      islands.add(body);
      ofIsland[island] = body;
    }
    final drawn = GlassContainer.debugDrawn(element);
    GlassBody drawnBy(GlassBodyKind kind, GlassFrame frame) => GlassBody(
      kind: kind,
      frame: frame,
      rect: frame.rect?.shift(box.topLeft) ?? box,
    );
    return GlassContainerProbe._([
      ...islands,
      for (final frame in drawn.unions) drawnBy(GlassBodyKind.union, frame),
      for (final frame in drawn.leaving) drawnBy(GlassBodyKind.leaving, frame),
    ], ofIsland);
  }
}
