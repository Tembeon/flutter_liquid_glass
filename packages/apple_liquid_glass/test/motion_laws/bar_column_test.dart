import 'package:apple_liquid_glass/src/motion_laws/bar_column.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_frames.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_layout.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

// The window of each pose, the side of its groups and the first top under the
// status cluster.
const _cover = (height: 678.0, left: 394.0, top: 174.0);
const _inner = (height: 669.0, left: 879.0, top: 124.0);
const _coverCameraRight = (height: 466.0, left: 606.0, top: 24.0);
const _coverCameraLeft = (height: 466.0, left: 24.0, top: 82.0);

typedef _Pose = ({double height, double left, double top});

// How tall the platter of [tabs] is.
double _platter(int tabs) => tabs * 50 + 12;

List<GlassBarCapsuleLayout> _lay(
  _Pose pose, {
  List<int> navigation = const [],
  List<int> toolbar = const [],
  double platter = 0,
}) {
  var next = 0;
  List<GlassBarCapsuleSpec> run(List<int> groups) => [
    for (final count in groups)
      GlassBarCapsuleSpec([
        for (var i = 0; i < count; i++)
          GlassBarButtonSpec(next++, 23, GlassBarButtonKind.icon),
      ]),
  ];
  return layoutGlassColumn(
    top: run(navigation),
    bottom: run(toolbar),
    room: GlassColumnRoom(
      left: pose.left,
      top: pose.top,
      bottom:
          pose.height - glassColumnInset - (platter == 0 ? 0 : platter + 12),
    ),
    metrics: GlassBarMetrics.toolbar,
  );
}

List<Rect> _groups(List<GlassBarCapsuleLayout> layout) =>
    [for (final group in layout) group.rect]
      ..sort((a, b) => a.top.compareTo(b.top));

void main() {
  void frames(
    String name,
    _Pose pose,
    List<double> tops, {
    List<int> navigation = const [],
    List<int> toolbar = const [],
    double platter = 0,
    List<double>? heights,
  }) => test(name, () {
    final layout = _lay(
      pose,
      navigation: navigation,
      toolbar: toolbar,
      platter: platter,
    );
    expect(_groups(layout), [
      for (final (i, top) in tops.indexed)
        Rect.fromLTWH(pose.left, top, 48, heights?[i] ?? 48),
    ]);
  });

  group('the groups of a navigation bar stand from the status cluster', () {
    frames(
      'a leading item and a trailing one',
      _cover,
      const [174, 234],
      navigation: const [1, 1],
    );
    frames('inside too', _inner, const [124, 184], navigation: const [1, 1]);
    frames(
      'a trailing item alone takes the first place',
      _cover,
      const [174],
      navigation: const [1],
    );
    frames(
      'two and three items share a group',
      _cover,
      const [174, 286],
      navigation: const [2, 3],
      heights: const [100, 152],
    );
    frames(
      'under no cluster with the camera at the bottom right',
      _coverCameraRight,
      const [24, 84],
      navigation: const [1, 1],
    );
    frames(
      'under it with the camera at the top left',
      _coverCameraLeft,
      const [82, 142],
      navigation: const [1, 1],
    );
  });

  group("a toolbar's groups end above the tabs", () {
    frames(
      'three tabs',
      _cover,
      const [372, 432],
      toolbar: const [1, 1],
      platter: _platter(3),
    );
    frames(
      'three tabs inside',
      _inner,
      const [363, 423],
      toolbar: const [1, 1],
      platter: _platter(3),
    );
    frames(
      'four tabs',
      _cover,
      const [322, 382],
      toolbar: const [1, 1],
      platter: _platter(4),
    );
    frames(
      'four tabs inside',
      _inner,
      const [313, 373],
      toolbar: const [1, 1],
      platter: _platter(4),
    );
    frames('no tabs', _cover, const [546, 606], toolbar: const [1, 1]);
    frames('no tabs inside', _inner, const [537, 597], toolbar: const [1, 1]);
    frames(
      'a navigation bar over it',
      _cover,
      const [174, 234, 372, 432],
      navigation: const [1, 1],
      toolbar: const [1, 1],
      platter: _platter(3),
    );
  });

  test('its buttons are 38 across, 5 in and 52 apart', () {
    final [group] = _lay(_cover, navigation: const [3]);
    expect(
      [for (final item in group.items) item.rect],
      [
        for (final top in const [179.0, 231.0, 283.0])
          Rect.fromLTWH(399, top, 38, 38),
      ],
    );
  });

  test('a back button is as round as the others', () {
    final [back, item] = layoutGlassColumn(
      top: const [
        GlassBarCapsuleSpec([
          GlassBarButtonSpec(#back, 60, GlassBarButtonKind.back),
        ]),
        GlassBarCapsuleSpec([
          GlassBarButtonSpec(#item, 23, GlassBarButtonKind.icon),
        ], spaceBefore: 40),
      ],
      bottom: const [],
      room: const GlassColumnRoom(left: 394, top: 174, bottom: 480),
      metrics: GlassBarMetrics.toolbar,
    );
    expect(back.rect, const Rect.fromLTWH(394, 174, 48, 48));
    expect(item.rect, const Rect.fromLTWH(394, 234, 48, 48));
  });

  test('a group keeps its place from the end its run stands at', () {
    final layout = _lay(
      _cover,
      navigation: const [1, 1],
      toolbar: const [1, 1],
    );
    expect(
      [for (final group in layout) (group.segment, group.anonymous)],
      const [
        (GlassBarSegment.leading, true),
        (GlassBarSegment.leading, true),
        (GlassBarSegment.trailing, true),
        (GlassBarSegment.trailing, true),
      ],
    );
  });
}
