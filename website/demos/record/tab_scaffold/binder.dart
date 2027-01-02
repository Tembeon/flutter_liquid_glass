import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:glass_docs_demos/demos/tab_scaffold/binder.dart';
import 'package:glass_docs_demos/script.dart';

Finder _flag(String title) => find.widgetWithText(Flag, title);

final script = Script(
  seconds: 9,
  still: 3.4,
  steps: [
    Tap(0.5, _flag('Garden')),
    Tap(1.6, _flag('Garden')),
    Tap(2.7, _flag('Birds')),
    Tap(4, _flag('My binder')),
    Tap(5.2, find.byIcon(CupertinoIcons.cloud_rain_fill)),
    Tap(6.4, _flag('My binder')),
    Tap(7.6, _flag('Today')),
  ],
);
