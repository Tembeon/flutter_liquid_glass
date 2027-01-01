import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';

const _right = GlassBarColumn(
  side: GlassBarColumnSide.right,
  reservedWidth: 84,
);
const _left = GlassBarColumn(
  side: GlassBarColumnSide.left,
  reservedWidth: 84,
);

/// A pose of iPhone Duo as UIKit reports it on iOS 27.2: its window, its column
/// of bars, and what its status cluster covers, null where that was not read.
typedef DuoPose = ({
  GlassTestWindow window,
  GlassBarColumn column,
  Rect? cluster,
});

/// The cover display, in portrait.
const DuoPose duoCover = (
  window: GlassTestWindows.duoCover,
  column: _right,
  cluster: Rect.fromLTWH(382, 0, 84, 174),
);

/// The cover display for an app with its bars along the edges.
const DuoPose duoCoverClassic = (
  window: GlassTestWindows.duoCoverClassic,
  column: GlassBarColumn.none,
  cluster: Rect.fromLTWH(266, 0, 200, 82),
);

/// The cover display where the system wants the column and has no room for it.
const DuoPose duoCoverWithoutRoom = (
  window: GlassTestWindows.duoCoverClassic,
  column: GlassBarColumn(side: GlassBarColumnSide.right, reservedWidth: 0),
  cluster: null,
);

/// The cover display in landscape with its camera on the left.
const DuoPose duoCoverCameraLeft = (
  window: GlassTestWindows.duoCoverLandscapeCameraLeft,
  column: _left,
  cluster: null,
);

/// The cover display in landscape with its camera on the right, at the bottom.
const DuoPose duoCoverCameraRight = (
  window: GlassTestWindow(
    'Duo cover landscape, camera on the right',
    size: Size(678, 466),
    padding: EdgeInsets.only(right: 84, bottom: 34),
  ),
  column: _right,
  cluster: Rect.fromLTWH(594, 384, 84, 82),
);

/// The inner display, unfolded flat.
const DuoPose duoInner = (
  window: GlassTestWindows.duoInner,
  column: _right,
  cluster: Rect.fromLTWH(867, 0, 84, 124),
);

/// The inner display for an app with its bars along the edges.
const DuoPose duoInnerClassic = (
  window: GlassTestWindows.duoInnerClassic,
  column: GlassBarColumn.none,
  cluster: Rect.fromLTWH(807, 0, 144, 82),
);

/// The inner display, in portrait.
const DuoPose duoInnerPortrait = (
  window: GlassTestWindows.duoInnerPortrait,
  column: GlassBarColumn.none,
  cluster: Rect.fromLTWH(525, 0, 144, 82),
);

/// The inner display, half open as a book.
const DuoPose duoInnerHalfOpen = (
  window: GlassTestWindows.duoInnerHalfOpen,
  column: _right,
  cluster: Rect.fromLTWH(867, 0, 84, 124),
);
