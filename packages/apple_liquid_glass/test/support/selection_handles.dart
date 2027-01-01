import 'package:apple_liquid_glass/src/raw/selection_handles.dart';
import 'package:flutter_test/flutter_test.dart';

/// The handles of a selected range, as its field draws them: where they stand
/// and take their touches.
final Finder selectionHandles = find.byWidgetPredicate(
  (widget) => widget is SelectionHandle && widget.draws,
);
