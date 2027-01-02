import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/toast/raw.dart';
import 'package:glass_docs_demos/script.dart';

final _button = find.text('New order');

Finder _slip(String table) => find.widgetWithText(Slip, table);

final script = Script(
  seconds: 7,
  still: 3.1,
  steps: [
    Tap(0.5, _button),
    Tap(1.2, _button),
    Tap(1.9, _button),
    for (final (at, table) in [
      (3.4, 'Bar'),
      (4.3, 'Table 9'),
      (5.2, 'Table 4'),
    ])
      Drag(at, at + 0.4, _slip(table), by: const Offset(90, 0)),
  ],
);
