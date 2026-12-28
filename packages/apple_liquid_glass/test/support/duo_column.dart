import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_poses.dart';

export 'duo_poses.dart';

/// Where the bars' column stands in the poses it was measured in.
extension DuoColumn on DuoPose {
  /// Where a group starts across.
  double get left => switch (this) {
    duoCover => 394,
    duoInner => 879,
    duoCoverCameraLeft => 24,
    _ => throw UnsupportedError('Not measured in ${window.name}.'),
  };

  /// The tops of the first two groups under the status cluster.
  List<double> get tops => switch (this) {
    duoCover => [174, 234],
    duoInner => [124, 184],
    duoCoverCameraLeft => [82, 142],
    _ => throw UnsupportedError('Not measured in ${window.name}.'),
  };
}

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
