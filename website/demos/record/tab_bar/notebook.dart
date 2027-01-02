import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final _page = find.byType(ListView);

const _circle = Alignment(-0.77, 0.867);

final script = Script(
  seconds: 9,
  still: 2.3,
  steps: [
    Drag(0.5, 1.2, _page, by: const Offset(0, -260), lift: 0.05),
    Tap(2.8, find.byType(ListView), at: _circle),
    Drag(
      3.9,
      5,
      find.byIcon(CupertinoIcons.sun_max_fill),
      to: find.byIcon(CupertinoIcons.book_fill),
      lift: 0.3,
    ),
    Tap(5.9, find.byIcon(CupertinoIcons.sun_max_fill)),
    Drag(6.9, 7.5, _page, by: const Offset(0, 420), lift: 0.05),
  ],
);
