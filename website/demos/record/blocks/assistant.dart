import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 9,
  still: 3.2,
  fade: 0.5,
  steps: [
    Tap(0.6, find.text('Why are the tips brown?')),
    Tap(5.6, find.byType(GlassTextField)),
    const Type(5.9, 6.6, 'And in winter?'),
    Tap(7, find.byIcon(CupertinoIcons.arrow_up)),
  ],
);
