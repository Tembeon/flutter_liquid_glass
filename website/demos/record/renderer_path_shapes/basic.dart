import 'package:glass_docs_demos/demos/renderer_path_shapes/basic.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 4,
  still: 0,
  steps: [
    Tap(0.6, find.byType(Message)),
    Tap(2.4, find.byType(Message)),
  ],
);
