import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 3.4,
  still: 0.68,
  fade: 0.4,
  steps: [Tap(0.5, find.text('Porto')), Tap(2, find.text('Porto'))],
);
