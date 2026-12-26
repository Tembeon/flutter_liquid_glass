import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const HomeGrid({super.key}) extends StatefulWidget {
  @override
  State<HomeGrid> createState() => _HomeGridState();
}

class _HomeGridState() extends State<HomeGrid> {
  var _apps = [..._App.values];

  // #docregion look
  final _layout = LayoutMotion(
    planner: const LayoutPlanner.flip(animation: Spring.snappy),
  );
  _App? _last;
  var _dragging = false;
  var _from = Rect.zero;

  late final _drags = {
    for (final app in _App.values)
      app: DragInteraction(
        onStart: (drag) => setState(() {
          _last = app;
          _dragging = true;
          _from = _layout.item(ValueKey(app)).rect;
        }),
        onUpdate: (drag) =>
            _move(drag.time, app, _from.shift(drag.translation)),
        onEnd: (drag) => _drop(drag.time, app),
        onCancel: (t) => _drop(t, app),
      ),
  };

  void _move(double t, _App app, Rect rect) {
    _layout.holdItem(t, ValueKey(app), rect);
    final to = _apps.indexWhere(
      (other) => _layout.laidOut(ValueKey(other))!.contains(rect.center),
    );
    if (to < 0 || _apps[to] == app) return;
    setState(
      () => _apps = [..._apps]
        ..remove(app)
        ..insert(to, app),
    );
  }

  void _drop(double t, _App app) {
    _layout.releaseItem(t, ValueKey(app), animation: Spring.snappy);
    setState(() => _dragging = false);
  }

  Widget _grid() => MotionLayout(
    motion: _layout,
    raised: switch (_last) {
      final app? => ValueKey(app),
      null => null,
    },
    layoutBuilder: (context, children) =>
        Wrap(spacing: 14, runSpacing: 14, children: children),
    children: [
      for (final app in _apps)
        InputRegion(
          key: ValueKey(app),
          interactions: [_drags[app]!],
          child: MotionPosed(
            pose: MotionPose(scale: _dragging && _last == app ? 1.15 : 1),
            animation: Spring.snappy,
            child: _Tile(app),
          ),
        ),
    ],
  );
  // #enddocregion look

  @override
  Widget build(BuildContext context) => SizedBox(width: 298, child: _grid());
}
// #enddocregion

enum _App(final IconData icon, final Color color) {
  mail(CupertinoIcons.mail_solid, Color(0xFF0A84FF)),
  music(CupertinoIcons.music_note_2, Color(0xFFFF375F)),
  sun(CupertinoIcons.sun_max_fill, Color(0xFFFF9F0A)),
  book(CupertinoIcons.book_fill, Color(0xFFBF5AF2)),
  camera(CupertinoIcons.camera_fill, Color(0xFF636366)),
  map(CupertinoIcons.map_fill, Color(0xFF30D158)),
  bolt(CupertinoIcons.bolt_fill, Color(0xFFFFD60A)),
  heart(CupertinoIcons.heart_fill, Color(0xFFFF453A)),
}

class const _Tile(final _App app) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    width: 64,
    height: 64,
    decoration: BoxDecoration(
      color: app.color,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Icon(app.icon, size: 32, color: const Color(0xFFFFFFFF)),
  );
}

const demo = Demo(child: HomeGrid(), height: 340, zoom: 1.6);
