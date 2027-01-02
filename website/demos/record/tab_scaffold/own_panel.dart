import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/tab_scaffold/_window.dart';
import 'package:glass_docs_demos/demos/tab_scaffold/own_panel.dart';
import 'package:glass_docs_demos/script.dart';

final _edge = find.byType(WindowEdge);

final script = Script(
  seconds: 8,
  still: 3.4,
  steps: [
    Drag(0.5, 2.2, _edge, by: const Offset(560, 0)),
    Tap(2.9, find.widgetWithText(Cover, 'Lakes')),
    Tap(4.3, find.widgetWithText(Cover, 'Library')),
    Drag(5.2, 6.9, _edge, by: const Offset(-560, 0)),
  ],
);
