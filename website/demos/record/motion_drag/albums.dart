import 'package:glass_docs_demos/demos/motion_drag/albums.dart';
import 'package:glass_docs_demos/script.dart';

Finder _tile(String name) => find.byWidgetPredicate(
  (widget) => widget is PhotoTile && widget.photo.name == name,
);

final script = Script(
  seconds: 6,
  still: 1.6,
  fade: 0.4,
  steps: [
    Drag(0.4, 3.6, _tile('dunes'), to: find.textContaining('Home'), lift: 0.7),
    Tap(4.6, find.textContaining('Home')),
  ],
);
