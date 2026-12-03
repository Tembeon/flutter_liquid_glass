import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// One frame at 60 Hz.
const scenarioFrame = Duration(milliseconds: 16);

/// What an app puts at its root: a direction, the motion traits and a glass
/// scope, the islands top left.
Widget scenarioApp(
  Widget child, {
  bool reduceMotion = false,
  GlassRenderer renderer = const FlatGlassRenderer(),
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MotionTraitsOverride(
    traits: MotionTraits(reduceMotion: reduceMotion),
    child: GlassScope(
      renderer: renderer,
      child: Align(alignment: Alignment.topLeft, child: child),
    ),
  ),
);

/// Pumps [count] frames of [scenarioFrame].
Future<void> pumpFrames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(scenarioFrame);
  }
}

/// The content box an item draws, keyed `content-<id>`, where it paints
/// now: a flight or a slide moves it at paint.
Rect contentOf(WidgetTester tester, String id) =>
    tester.getRect(find.byKey(ValueKey('content-$id')));

/// Whether the item's content is in the tree.
bool showsContent(String id) =>
    find.byKey(ValueKey('content-$id')).evaluate().isNotEmpty;

/// Whether the item's content, in the tree, is painted: every render object
/// above it paints its child.
bool paintsContent(WidgetTester tester, String id) {
  var child = tester.renderObject(find.byKey(ValueKey('content-$id')));
  for (var parent = child.parent; parent != null; parent = parent.parent) {
    if (!parent.paintsChild(child)) return false;
    child = parent;
  }
  return true;
}

/// The glass frame of island [id]'s own body, keyed by its id, while it
/// draws one; its rect in the island's box, null where it fills the box.
GlassFrame? islandFrame(WidgetTester tester, String id) {
  final surfaces = find.descendant(
    of: find.byKey(ValueKey(id)),
    matching: find.byType(GlassSurface),
  );
  if (surfaces.evaluate().isEmpty) return null;
  return tester.widget<GlassSurface>(surfaces.first).frame?.value;
}

/// Where island [id]'s own body is placed now, globally, however opaque, or
/// null while it has none.
Rect? islandBody(WidgetTester tester, String id) {
  final frame = islandFrame(tester, id);
  if (frame == null) return null;
  final box = tester.getRect(find.byKey(ValueKey(id)));
  return frame.rect?.shift(box.topLeft) ?? box;
}

/// The glass bodies a container draws itself rather than inside one of its
/// islands, which show now: union bodies and islands leaving. Their rects
/// are in the container's coordinates.
///
/// An app cannot ask a container what it draws: this reads the surfaces
/// the container builds, which is the package's own business.
List<GlassFrame> containerBodies(WidgetTester tester) => [
  for (final element
      in find
          .descendant(
            of: find.byType(GlassContainer),
            matching: find.byType(GlassSurface),
          )
          .evaluate())
    if (element.findAncestorWidgetOfExactType<GlassIsland>() == null)
      if ((element.widget as GlassSurface).frame?.value case final frame?
          when frame.opacity > 0)
        frame,
];

/// The rect of a container-drawn [frame], globally.
Rect bodyRect(WidgetTester tester, GlassFrame frame) =>
    frame.rect!.shift(tester.getRect(find.byType(GlassContainer)).topLeft);

/// The larger of a frame's two scales.
double swellOf(GlassFrame frame) =>
    frame.scaleX > frame.scaleY ? frame.scaleX : frame.scaleY;
