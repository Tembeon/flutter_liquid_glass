import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 3.8,
  still: 1.5,
  fade: 0.4,
  before: (tester) async {
    // A list goes past its start on an iPhone, not on the recorder's Android.
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.binding.buildOwner!.reassemble(tester.binding.rootElement!);
  },
  steps: [
    Drag(
      0.5,
      1.9,
      find.byType(CustomScrollView),
      by: const Offset(0, 260),
      at: const Alignment(0, 0.2),
      curve: Curves.easeOut,
    ),
    Do(3.4, (tester) => debugDefaultTargetPlatformOverride = null),
  ],
);
