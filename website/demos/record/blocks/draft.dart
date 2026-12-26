import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 9.4,
  still: 5.2,
  steps: [
    Tap(0.5, find.byIcon(CupertinoIcons.square_pencil)),
    Tap(1.6, find.byType(GlassTextField).first),
    const Type(1.9, 2.9, 'A new roof'),
    Tap(3.6, find.byIcon(CupertinoIcons.chevron_down)),
    Tap(5.6, find.text('A new roof')),
    Tap(7.4, find.byIcon(CupertinoIcons.arrow_up)),
  ],
);
