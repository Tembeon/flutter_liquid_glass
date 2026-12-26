import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final _music = find.byIcon(CupertinoIcons.music_note_2);

final script = Script(
  seconds: 5,
  still: 1.1,
  steps: [
    Drag(0.4, 1.6, _music, by: const Offset(160, 78)),
    Drag(2.8, 3.9, _music, by: const Offset(-160, -78)),
  ],
);
