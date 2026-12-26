import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 6.4,
  still: 2.6,
  steps: [
    Tap(0.5, find.text('By the lake')),
    Tap(1.5, find.text('Any price')),
    Tap(2.9, find.text('Up to 150')),
    Tap(4.6, find.byIcon(CupertinoIcons.xmark)),
  ],
);
