import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _right = GlassBarColumn(
  side: GlassBarColumnSide.right,
  reservedWidth: 84,
);
const _left = GlassBarColumn(
  side: GlassBarColumnSide.left,
  reservedWidth: 84,
);

/// A pose of iPhone Duo as iOS 27.2 has it with its column of bars: where the
/// status cluster is, where a group starts across, and the tops of the first
/// two under the cluster.
typedef DuoPose = ({
  GlassTestWindow window,
  GlassBarColumn column,
  Rect cluster,
  double left,
  List<double> tops,
});

/// The cover display, in portrait.
const DuoPose duoCover = (
  window: GlassTestWindows.duoCover,
  column: _right,
  cluster: Rect.fromLTWH(382, 0, 84, 174),
  left: 394,
  tops: [174, 234],
);

/// The inner display, unfolded flat.
const DuoPose duoInner = (
  window: GlassTestWindows.duoInner,
  column: _right,
  cluster: Rect.fromLTWH(867, 0, 84, 124),
  left: 879,
  tops: [124, 184],
);

/// The cover display in landscape with its camera on the left.
const DuoPose duoCoverCameraLeft = (
  window: GlassTestWindows.duoCoverLandscapeCameraLeft,
  column: _left,
  cluster: Rect.fromLTWH(0, 0, 84, 82),
  left: 24,
  tops: [82, 142],
);

/// An app showing [home] in the window of [pose].
Widget duoApp(
  Widget home,
  DuoPose pose, {
  TextDirection direction = TextDirection.ltr,
}) => WidgetsApp(
  color: const Color(0xFFFFFFFF),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => Directionality(
    textDirection: direction,
    child: GlassTestScope(
      child: GlassEnvironmentOverride(
        barColumn: pose.column,
        occlusions: [pose.cluster],
        child: child!,
      ),
    ),
  ),
  home: home,
);

/// The glass the bars draw, from the top and from the left.
List<Rect> drawnGlassOf(WidgetTester tester) =>
    [
      for (final element in find.byType(GlassSurface).evaluate())
        if (_drawnRect(element) case final rect?) rect,
    ]..sort((a, b) {
      final top = a.top.compareTo(b.top);
      return top != 0 ? top : a.left.compareTo(b.left);
    });

// Where the surface at [element] draws its glass, or null where it draws none:
// a surface whose frame names no rect fills its box.
Rect? _drawnRect(Element element) {
  final frame = (element.widget as GlassSurface).frame?.value;
  final box = element.renderObject! as RenderBox;
  final rect = frame?.rect ?? Offset.zero & box.size;
  return rect.isEmpty || (frame?.opacity ?? 1) <= 0
      ? null
      : MatrixUtils.transformRect(box.getTransformTo(null), rect);
}
