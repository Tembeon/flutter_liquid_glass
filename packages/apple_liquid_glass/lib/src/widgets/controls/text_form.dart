import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:flutter/widgets.dart';

/// A text of a [Form]: the form checks it, saves it and resets it with its
/// other fields, as it does Flutter's `TextFormField`.
///
/// It owns the text's controller where the app gives none, and restores it.
class const FormText({
  /// Builds the text field around the controller, with the validator's error
  /// and what to call as the user edits.
  required final Widget Function(
    BuildContext context, {
    required TextEditingController controller,
    required String? errorText,
    required ValueChanged<String> onChanged,
  })
  text,

  /// The text, or null for this field's own, which starts as [initialValue].
  required final TextEditingController? controller,

  /// Called with the text as the user edits it and when the form resets it.
  required final ValueChanged<String>? onChanged,
  super.initialValue,
  super.validator,
  super.onSaved,
  super.autovalidateMode,
  super.enabled,
  super.restorationId,
  super.key,
}) extends FormField<String> {
  /// Makes the text [text] shows a field of the form above.
  this : super(builder: _build);

  static Widget _build(FormFieldState<String> field) {
    final state = field as _FormTextState;
    return state._widget.text(
      field.context,
      controller: state._controller,
      errorText: field.errorText,
      onChanged: state._edited,
    );
  }

  @override
  FormFieldState<String> createState() => _FormTextState();
}

class _FormTextState() extends FormFieldState<String> {
  RestorableTextEditingController? _own;
  late final String _first;

  FormText get _widget => widget as FormText;

  TextEditingController get _controller => _widget.controller ?? _own!.value;

  @override
  String get value => super.value ?? '';

  @override
  void initState() {
    super.initState();
    if (_widget.controller case final given?) {
      given.addListener(_follow);
      setValue(given.text);
    } else {
      _makeOwn(TextEditingValue(text: _widget.initialValue ?? ''));
    }
    _first = value;
  }

  @override
  void didUpdateWidget(FormText oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.controller;
    final now = _widget.controller;
    if (before == now) return;
    before?.removeListener(_follow);
    now?.addListener(_follow);
    if (now == null) {
      _makeOwn(before!.value);
      return;
    }
    setValue(now.text);
    if (_own case final own?) {
      unregisterFromRestoration(own);
      own.dispose();
      _own = null;
    }
  }

  @override
  void dispose() {
    _widget.controller?.removeListener(_follow);
    _own?.dispose();
    super.dispose();
  }

  void _makeOwn(TextEditingValue value) {
    _own = RestorableTextEditingController.fromValue(value);
    if (!restorePending) registerForRestoration(_own!, 'controller');
  }

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    super.restoreState(oldBucket, initialRestore);
    if (_own case final own?) registerForRestoration(own, 'controller');
    setValue(_controller.text);
  }

  void _edited(String text) {
    didChange(text);
    tellApp(() => _widget.onChanged?.call(text));
  }

  /// Takes a text the app wrote into its controller.
  void _follow() {
    if (_controller.text != value) didChange(_controller.text);
  }

  @override
  void reset() {
    super.reset();
    setValue(_first);
    if (_controller.text == _first) return;
    _controller.value = TextEditingValue(text: _first);
    tellApp(() => _widget.onChanged?.call(_first));
  }
}
