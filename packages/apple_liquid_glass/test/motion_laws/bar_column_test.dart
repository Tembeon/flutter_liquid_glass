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
  return _layoutOf(
    fixed: run(navigation),
    toolbar: run(toolbar),
    room: _roomOf(pose, platter),
  ).groups;
}

GlassColumnRoom _roomOf(_Pose pose, double platter) => GlassColumnRoom(
  left: pose.left,
  top: pose.top,
  bottom: pose.height - glassColumnInset - (platter == 0 ? 0 : platter + 12),
);

int _countOf(List<GlassBarCapsuleSpec> run) =>
    run.fold(0, (sum, group) => sum + group.buttons.length);

GlassColumnLayout _layoutOf({
  required GlassColumnRoom room,
  List<GlassBarCapsuleSpec> fixed = const [],
  List<GlassBarCapsuleSpec> leading = const [],
  List<GlassBarCapsuleSpec> trailing = const [],
  List<GlassBarCapsuleSpec> toolbar = const [],
  List<int>? trailingPriorities,
  List<int>? toolbarPriorities,
  Set<Object> apart = const {},
}) => layoutGlassColumn(
  fixed: fixed,
  leading: leading,
  trailing: trailing,
  toolbar: toolbar,
  trailingPriorities: trailingPriorities ?? List.filled(_countOf(trailing), 0),
  toolbarPriorities: toolbarPriorities ?? List.filled(_countOf(toolbar), 0),
  more: const GlassBarButtonSpec(#more, 18, GlassBarButtonKind.icon),
  room: room,
  metrics: GlassBarMetrics.toolbar,
  apart: apart,
);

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
    final [back, item] = _layoutOf(
      fixed: const [
        GlassBarCapsuleSpec([
          GlassBarButtonSpec(#back, 60, GlassBarButtonKind.back),
        ]),
        GlassBarCapsuleSpec([
          GlassBarButtonSpec(#item, 23, GlassBarButtonKind.icon),
        ], spaceBefore: 40),
      ],
      room: const GlassColumnRoom(left: 394, top: 174, bottom: 480),
    ).groups;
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

  group('the ellipsis takes', () {
    // [groups] is the top and the height of each, [more] the top of the group
    // that ends in the ellipsis.
    void frames(
      String name,
      _Pose pose, {
      required List<(double, double)> groups,
      required List<Object> menu,
      double? more,
      List<int> fixed = const [],
      List<int> leading = const [],
      List<int> trailing = const [],
      List<int> toolbar = const [],
      double platter = 0,
      List<int>? priorities,
      List<int>? toolbarPriorities,
      Set<Object> apart = const {},
    }) => test(name, () {
      List<GlassBarCapsuleSpec> run(String name, List<int> groups) {
        var next = 0;
        return [
          for (final count in groups)
            GlassBarCapsuleSpec([
              for (var i = 0; i < count; i++)
                GlassBarButtonSpec(
                  '$name ${next++}',
                  23,
                  GlassBarButtonKind.icon,
                ),
            ]),
        ];
      }

      final layout = _layoutOf(
        fixed: run('back', fixed),
        leading: run('leading', leading),
        trailing: run('trailing', trailing),
        toolbar: run('toolbar', toolbar),
        trailingPriorities: priorities,
        toolbarPriorities: toolbarPriorities,
        room: _roomOf(pose, platter),
        apart: apart,
      );
      expect([
        for (final rect in _groups(layout.groups)) (rect.top, rect.height),
      ], groups);
      expect(layout.overflowed, menu);
      expect(
        [
          for (final group in layout.groups)
            if (group.items.last.id == #more) group.rect.top,
        ],
        [?more],
      );
    });

    frames(
      'what the toolbar has no room for under a trailing item',
      _cover,
      leading: const [1],
      trailing: const [1],
      toolbar: const [4],
      platter: _platter(3),
      groups: const [(174, 48), (234, 100), (380, 100)],
      more: 234,
      menu: const ['toolbar 2', 'toolbar 3'],
    );
    frames(
      'the same inside, where one of three stays',
      _inner,
      leading: const [1],
      trailing: const [3],
      toolbar: const [3],
      platter: _platter(3),
      groups: const [(124, 48), (184, 204), (423, 48)],
      more: 184,
      menu: const ['toolbar 1', 'toolbar 2'],
    );
    frames(
      'nothing where the toolbar has room',
      _inner,
      leading: const [1],
      trailing: const [1],
      toolbar: const [4],
      platter: _platter(3),
      groups: const [(124, 48), (184, 48), (267, 204)],
      menu: const [],
    );
    frames(
      'a place under the toolbar where the column has no trailing side',
      _cover,
      leading: const [1],
      toolbar: const [6],
      platter: _platter(3),
      groups: const [(174, 48), (268, 152), (432, 48)],
      more: 432,
      menu: const ['toolbar 3', 'toolbar 4', 'toolbar 5'],
    );
    frames(
      'it over five tabs inside',
      _inner,
      leading: const [1],
      toolbar: const [6],
      platter: _platter(5),
      groups: const [(124, 48), (211, 100), (323, 48)],
      more: 323,
      menu: const ['toolbar 2', 'toolbar 3', 'toolbar 4', 'toolbar 5'],
    );
    frames(
      'it on a page of a toolbar alone',
      _cover,
      toolbar: const [6],
      platter: _platter(5),
      groups: const [(220, 100), (332, 48)],
      more: 332,
      menu: const ['toolbar 2', 'toolbar 3', 'toolbar 4', 'toolbar 5'],
    );
    frames(
      'the toolbar and two of five trailing items on the cover',
      _cover,
      leading: const [1],
      trailing: const [5],
      toolbar: const [1],
      platter: _platter(3),
      groups: const [(174, 48), (234, 204)],
      more: 234,
      menu: const ['trailing 3', 'trailing 4', 'toolbar 0'],
    );
    frames(
      'the toolbar alone in landscape, under the status cluster',
      _coverCameraLeft,
      leading: const [1],
      trailing: const [1],
      toolbar: const [2],
      platter: _platter(3),
      groups: const [(82, 48), (142, 100)],
      more: 142,
      menu: const ['toolbar 0', 'toolbar 1'],
    );
    frames(
      'the toolbar alone in landscape, over the status cluster',
      (height: 384 + glassColumnInset, left: 606, top: 24),
      leading: const [1],
      trailing: const [1],
      toolbar: const [2],
      platter: _platter(3),
      groups: const [(24, 48), (84, 100)],
      more: 84,
      menu: const ['toolbar 0', 'toolbar 1'],
    );

    const touching = 174.0 + 4 * 48 + 2 * 12 + glassColumnInset;
    frames(
      'nothing where the toolbar comes up to the group over it',
      (height: touching, left: 394, top: 174),
      leading: const [1],
      trailing: const [1],
      toolbar: const [1, 1],
      groups: const [(174, 48), (234, 48), (282, 48), (342, 48)],
      menu: const [],
    );
    frames(
      'one of its groups where a point lacks',
      (height: touching - 1, left: 394, top: 174),
      leading: const [1],
      trailing: const [1],
      toolbar: const [1, 1],
      groups: const [(174, 48), (234, 100), (341, 48)],
      more: 234,
      menu: const ['toolbar 1'],
    );
    frames(
      'the buttons of a toolbar of the least priority',
      _cover,
      leading: const [1],
      toolbar: const [6],
      platter: _platter(3),
      toolbarPriorities: const [0, 0, 0, 0, 0, 1],
      groups: const [(174, 48), (268, 152), (432, 48)],
      more: 432,
      menu: const ['toolbar 2', 'toolbar 3', 'toolbar 4'],
    );

    const twoGroups = 174.0 + 48 + 12 + 48 + glassColumnInset;
    frames(
      'the trailing items of the least priority, the first of them last',
      (height: twoGroups + 2 * 52, left: 394, top: 174),
      leading: const [1],
      trailing: const [4],
      priorities: const [0, 0, 1, 0],
      groups: const [(174, 48), (234, 152)],
      more: 234,
      menu: const ['trailing 1', 'trailing 3'],
    );
    frames(
      'the leading items where it has no room beside them, the back button '
      'never',
      (height: twoGroups, left: 394, top: 174),
      fixed: const [1],
      leading: const [2],
      trailing: const [2],
      groups: const [(174, 48), (234, 48)],
      more: 234,
      menu: const ['leading 0', 'leading 1', 'trailing 0', 'trailing 1'],
    );
    frames(
      'its place alone under an item that shares no glass',
      _coverCameraLeft,
      trailing: const [1],
      toolbar: const [3],
      platter: _platter(3),
      apart: const {'trailing 0'},
      groups: const [(82, 48), (142, 48), (220, 48)],
      more: 142,
      menu: const ['toolbar 1', 'toolbar 2'],
    );
  });
}
