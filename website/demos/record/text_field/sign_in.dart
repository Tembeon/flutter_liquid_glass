import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:glass_docs_demos/script.dart';

import '_ios.dart';

final _email = find.byType(GlassTextField);
final _password = find.byType(GlassTextField).at(1);
final _eye = find.descendant(
  of: _password,
  matching: find.byType(GlassButton),
);

final script = Script(
  seconds: 6.6,
  still: 3.9,
  fade: 0.4,
  before: asIos,
  steps: onIos([
    Tap(0.4, _email),
    const Type(0.7, 1.2, 'june'),
    Tap(1.6, _password),
    const Type(2, 2.8, 'fernhill'),
    Tap(3.4, _eye),
    Tap(4.4, _email),
    for (final (i, typed) in const [
      'june@',
      'june@fe',
      'june@fern',
      'june@fern.c',
      'june@fern.co',
    ].indexed)
      Type(4.8 + i * 0.12, 4.8 + i * 0.12, typed),
  ], leaves: 5.7),
);
