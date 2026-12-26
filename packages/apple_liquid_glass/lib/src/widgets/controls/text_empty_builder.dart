import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Builds what stands in a field while its text is empty, or while it is not:
/// again as the text comes to be the one or the other, not at every key.
@internal
class const TextEmptyBuilder({
  /// The field's text.
  required final TextEditingController controller,

  /// Builds for a text that is empty, or one that is not.
  required final Widget Function(BuildContext context, {required bool empty})
  builder,
  super.key,
}) extends StatefulWidget {
  /// Builds [builder] with whether the text of [controller] is empty.
  this;

  @override
  State<TextEmptyBuilder> createState() => _TextEmptyBuilderState();
}

class _TextEmptyBuilderState() extends State<TextEmptyBuilder> {
  late bool _empty = widget.controller.text.isEmpty;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(TextEmptyBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
    _empty = widget.controller.text.isEmpty;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final empty = widget.controller.text.isEmpty;
    if (empty != _empty) setState(() => _empty = empty);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, empty: _empty);
}
