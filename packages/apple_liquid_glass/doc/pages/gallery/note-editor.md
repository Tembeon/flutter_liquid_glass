---
title: Note editor
words: rich text, text editor, markdown, mention, autocomplete, slash menu, suggestions, formatting bar, composing
---

# Note editor

A note with headings, lists and names that complete under the caret, and a bar whose styles take the place of the keyboard.

*Recording: A name is typed after an at sign and picked from a glass bubble under it. A tap on the styles button lowers the keyboard, and a panel with four styles stands in its place under the bar, which stays still. A tap on Heading makes the line larger, and the keyboard comes back over the panel.*

The keyboard is drawn by the demo; on a phone it is the system's.

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/safe_area_bar/_keyboard.dart';

/// What a line of a note is, by the mark it starts with.
enum const LineStyle(final String label, final String mark, final double size) {
  title('Title', '# ', 28),
  heading('Heading', '## ', 21),
  body('Body', '', 17),
  list('List', '- ', 17);

  static LineStyle of(String line) => values.firstWhere(
    (style) => style != body && line.startsWith(style.mark),
    orElse: () => body,
  );
}

/// The text of a note, which draws its lines and the people it names.
class NoteController({super.text}) extends TextEditingController {
  static final _person = RegExp(r'@\w+');
  static final _typed = RegExp(r'(?:^|\s)(@\w*)$');

  int get _caret => selection.isValid ? selection.extentOffset : text.length;

  TextRange get _line {
    final start = _caret == 0 ? 0 : text.lastIndexOf('\n', _caret - 1) + 1;
    final end = text.indexOf('\n', _caret);
    return TextRange(start: start, end: end < 0 ? text.length : end);
  }

  LineStyle get lineStyle => LineStyle.of(_line.textInside(text));

  set lineStyle(LineStyle style) {
    final start = _line.start;
    final mark = TextRange(start: start, end: start + lineStyle.mark.length);
    replace(mark, style.mark);
  }

  /// The at sign and the letters after it that end at the caret.
  TextRange? get mention {
    if (!selection.isValid || !selection.isCollapsed) return null;
    final name = _typed.firstMatch(text.substring(0, _caret))?[1];
    return name == null
        ? null
        : TextRange(start: _caret - name.length, end: _caret);
  }

  void replace(TextRange range, String by) {
    final after = text.replaceRange(range.start, range.end, by);
    final caret = _caret + by.length - (range.end - range.start);
    value = TextEditingValue(
      text: after,
      selection: TextSelection.collapsed(
        offset: caret.clamp(range.start, after.length),
      ),
    );
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    required bool withComposing,
    TextStyle? style,
  }) {
    final colors = GlassTheme.colorsOf(context);
    final spans = <TextSpan>[];
    void add(int start, int end, TextStyle look) {
      // What a keyboard still composes, as Japanese, keeps its underline.
      final open = withComposing && value.isComposingRangeValid
          ? value.composing
          : TextRange.empty;
      final from = open.start.clamp(start, end);
      final to = open.end.clamp(start, end);
      for (final (a, b, under) in [
        (start, from, false),
        (from, to, true),
        (to, end, false),
      ]) {
        if (a == b) continue;
        spans.add(
          TextSpan(
            text: text.substring(a, b),
            style: under
                ? look.copyWith(decoration: TextDecoration.underline)
                : look,
          ),
        );
      }
    }

    var start = 0;
    for (final line in text.split('\n')) {
      final kind = LineStyle.of(line);
      final look = TextStyle(
        fontSize: kind.size,
        fontWeight: kind.size > 17 ? FontWeight.w700 : null,
      );
      final words = start + kind.mark.length;
      final end = start + line.length;
      add(start, words, look.copyWith(color: colors.tertiaryLabel));
      var at = words;
      for (final name in _person.allMatches(text.substring(words, end))) {
        add(at, words + name.start, look);
        at = words + name.end;
        add(
          words + name.start,
          at,
          look.copyWith(color: GlassTheme.tintOf(context)),
        );
      }
      add(at, end, look);
      start = end + 1;
      if (end < text.length) add(end, start, look);
    }
    return TextSpan(style: style, children: spans);
  }
}

class const NoteEditor({super.key}) extends StatefulWidget {
  @override
  State<NoteEditor> createState() => NoteEditorState();
}

class NoteEditorState() extends State<NoteEditor> {
  static const _people = ['Ada', 'Mira', 'Milo', 'Noa', 'Pim'];

  final note = NoteController(
    text:
        '# Kiln day\n'
        'Load it on Friday, cones on the middle shelf.\n'
        '- celadon bowls\n'
        '- the tall jar\n'
        'Keys are with ',
  );
  final focus = FocusNode();
  final _undo = UndoHistoryController();
  var _styling = false;

  @override
  void initState() {
    super.initState();
    note.addListener(_edited);
  }

  @override
  void dispose() {
    _names?.dismiss(DismissTrigger.programmatic);
    note.dispose();
    focus.dispose();
    _undo.dispose();
    _found.dispose();
    super.dispose();
  }

  final _found = ValueNotifier((names: <String>[], picked: 0));
  PresentationRoute<void>? _names;
  int? _refused;

  /// Shows the names that go on from an at sign beside it, while there are any.
  void _edited() {
    final mention = note.mention;
    if (mention == null) _refused = null;
    final typed = mention?.textInside(note.text).substring(1).toLowerCase();
    final names = typed == null || mention!.start == _refused
        ? const <String>[]
        : [
            for (final name in _people)
              if (name.toLowerCase().startsWith(typed) &&
                  name.toLowerCase() != typed)
                name,
          ];
    if (names.isEmpty) return _hideNames();
    _found.value = (names: names, picked: 0);
    if (_names != null) return;
    // Below the word at the top of the page, and above it near the keyboard.
    final word = GlassAnchor.text(focus, range: mention);
    final route = _names = glassPopoverRoute<void>(
      context: context,
      anchor: word,
      adaptation: GlassPopoverAdaptation.none,
      permittedArrowDirections: {
        if (word.locate()!.bottom < MediaQuery.heightOf(context) / 3)
          GlassPopoverArrowDirection.up
        else
          GlassPopoverArrowDirection.down,
      },
      modal: false,
      takesFocus: false,
      isDismissible: false,
      builder: (context) => _Names(_found, onPicked: _complete),
    );
    showPresentation(context, route).ignore();
  }

  void _hideNames() {
    _names?.dismiss(DismissTrigger.programmatic);
    _names = null;
  }

  void _complete(String name) => note.replace(note.mention!, '@$name ');

  void _pick(int by) {
    final (:names, :picked) = _found.value;
    _found.value = (names: names, picked: (picked + by) % names.length);
  }

  /// The keys that belong to the names while they show, and to the text while
  /// they do not.
  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final composing = note.value.isComposingRangeValid;
    if (_names == null || composing || event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    final (:names, :picked) = _found.value;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowDown:
        _pick(1);
      case LogicalKeyboardKey.arrowUp:
        _pick(-1);
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.tab:
        _complete(names[picked]);
      case LogicalKeyboardKey.escape:
        _refused = note.mention?.start;
        _hideNames();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: const GlassNavigationBar(title: Text('Studio')),
    resizeToAvoidBottomInset: false,
    child: GlassKeyboardBar(
      panel: _styling ? _Styles(note) : null,
      onPanelDismissed: () => setState(() => _styling = false),
      bar: _FormatBar(
        undo: _undo,
        styling: _styling,
        onStyles: () => setState(() => _styling = !_styling),
        onMention: () => note.replace(
          TextRange.collapsed(note.selection.extentOffset),
          '@',
        ),
        onDone: () {
          focus.unfocus();
          setState(() => _styling = false);
        },
      ),
      child: SafeArea(
        top: false,
        bottom: false,
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Focus(
                canRequestFocus: false,
                skipTraversal: true,
                onKeyEvent: _key,
                child: GlassTextField(
                  controller: note,
                  focusNode: focus,
                  undoController: _undo,
                  maxLines: null,
                  semanticLabel: 'Note',
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class const _FormatBar({
  required final UndoHistoryController undo,
  required final bool styling,
  required final VoidCallback onStyles,
  required final VoidCallback onMention,
  required final VoidCallback onDone,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: SafeArea(
      top: false,
      bottom: false,
      child: Row(
        spacing: 8,
        children: [
          GlassButton(
            semanticLabel: styling ? 'Keyboard' : 'Styles',
            onPressed: onStyles,
            child: Icon(
              styling ? CupertinoIcons.keyboard : CupertinoIcons.textformat,
            ),
          ),
          GlassButton(
            semanticLabel: 'Mention',
            onPressed: onMention,
            child: const Icon(CupertinoIcons.at),
          ),
          ValueListenableBuilder(
            valueListenable: undo,
            builder: (context, history, _) => GlassButton(
              semanticLabel: 'Undo',
              onPressed: history.canUndo ? undo.undo : null,
              child: const Icon(CupertinoIcons.arrow_uturn_left),
            ),
          ),
          const Spacer(),
          GlassButton.prominent(
            semanticLabel: 'Done',
            onPressed: onDone,
            child: const Icon(CupertinoIcons.checkmark),
          ),
        ],
      ),
    ),
  );
}

/// The styles of the line the caret is in, in the keyboard's place.
class const _Styles(final NoteController note) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: GlassDynamicColor.resolve(
      GlassColors.secondarySystemBackground,
      context,
    ),
    child: ListenableBuilder(
      listenable: note,
      builder: (context, _) => ListView(
        children: [
          GlassListSection(
            children: [
              for (final style in LineStyle.values)
                GlassListRow(
                  title: Text(
                    style.label,
                    style: TextStyle(
                      fontSize: style.size,
                      fontWeight: style.size > 17 ? FontWeight.w700 : null,
                    ),
                  ),
                  accessories: [
                    if (note.lineStyle == style)
                      const GlassListAccessory.checkmark(),
                  ],
                  onPressed: () => note.lineStyle = style,
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class const _Names(
  final ValueNotifier<({List<String> names, int picked})> found, {
  required final ValueChanged<String> onPicked,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 180,
    child: ValueListenableBuilder(
      valueListenable: found,
      builder: (context, found, _) => SingleChildScrollView(
        child: Column(
          children: [
            for (final (i, name) in found.names.indexed)
              GlassListRow(
                title: Text(name),
                isSelected: i == found.picked,
                showsSeparator: false,
                onPressed: () => onPicked(name),
              ),
          ],
        ),
      ),
    ),
  );
}
```

The text of the note is one string with a mark at the start of a line, as in Markdown, so it saves and syncs as
text.

## How it is built

### The controller draws the text

`NoteController` finds the lines and the names, and answers `buildTextSpan` with a span for each. The range a
keyboard still composes is underlined in whatever style its line has, so Japanese in a title stays as large as the
title:

[`safe_area_bar/note.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/safe_area_bar/note.dart)

```dart
/// What a line of a note is, by the mark it starts with.
enum const LineStyle(final String label, final String mark, final double size) {
  title('Title', '# ', 28),
  heading('Heading', '## ', 21),
  body('Body', '', 17),
  list('List', '- ', 17);

  static LineStyle of(String line) => values.firstWhere(
    (style) => style != body && line.startsWith(style.mark),
    orElse: () => body,
  );
}

/// The text of a note, which draws its lines and the people it names.
class NoteController({super.text}) extends TextEditingController {
  static final _person = RegExp(r'@\w+');
  static final _typed = RegExp(r'(?:^|\s)(@\w*)$');

  int get _caret => selection.isValid ? selection.extentOffset : text.length;

  TextRange get _line {
    final start = _caret == 0 ? 0 : text.lastIndexOf('\n', _caret - 1) + 1;
    final end = text.indexOf('\n', _caret);
    return TextRange(start: start, end: end < 0 ? text.length : end);
  }

  LineStyle get lineStyle => LineStyle.of(_line.textInside(text));

  set lineStyle(LineStyle style) {
    final start = _line.start;
    final mark = TextRange(start: start, end: start + lineStyle.mark.length);
    replace(mark, style.mark);
  }

  /// The at sign and the letters after it that end at the caret.
  TextRange? get mention {
    if (!selection.isValid || !selection.isCollapsed) return null;
    final name = _typed.firstMatch(text.substring(0, _caret))?[1];
    return name == null
        ? null
        : TextRange(start: _caret - name.length, end: _caret);
  }

  void replace(TextRange range, String by) {
    final after = text.replaceRange(range.start, range.end, by);
    final caret = _caret + by.length - (range.end - range.start);
    value = TextEditingValue(
      text: after,
      selection: TextSelection.collapsed(
        offset: caret.clamp(range.start, after.length),
      ),
    );
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    required bool withComposing,
    TextStyle? style,
  }) {
    final colors = GlassTheme.colorsOf(context);
    final spans = <TextSpan>[];
    void add(int start, int end, TextStyle look) {
      // What a keyboard still composes, as Japanese, keeps its underline.
      final open = withComposing && value.isComposingRangeValid
          ? value.composing
          : TextRange.empty;
      final from = open.start.clamp(start, end);
      final to = open.end.clamp(start, end);
      for (final (a, b, under) in [
        (start, from, false),
        (from, to, true),
        (to, end, false),
      ]) {
        if (a == b) continue;
        spans.add(
          TextSpan(
            text: text.substring(a, b),
            style: under
                ? look.copyWith(decoration: TextDecoration.underline)
                : look,
          ),
        );
      }
    }

    var start = 0;
    for (final line in text.split('\n')) {
      final kind = LineStyle.of(line);
      final look = TextStyle(
        fontSize: kind.size,
        fontWeight: kind.size > 17 ? FontWeight.w700 : null,
      );
      final words = start + kind.mark.length;
      final end = start + line.length;
      add(start, words, look.copyWith(color: colors.tertiaryLabel));
      var at = words;
      for (final name in _person.allMatches(text.substring(words, end))) {
        add(at, words + name.start, look);
        at = words + name.end;
        add(
          words + name.start,
          at,
          look.copyWith(color: GlassTheme.tintOf(context)),
        );
      }
      add(at, end, look);
      start = end + 1;
      if (end < text.length) add(end, start, look);
    }
    return TextSpan(style: style, children: spans);
  }
}
```

### Names complete under the caret

The popover points at the at sign with `GlassAnchor.text`, so it stands still while the name grows, and
`takesFocus: false` leaves the keyboard up. While it shows, the arrows, Return and Escape go to it and not into the
text. A name that Escape sent away stays away until the next at sign:

[`safe_area_bar/note.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/safe_area_bar/note.dart)

```dart
final _found = ValueNotifier((names: <String>[], picked: 0));
PresentationRoute<void>? _names;
int? _refused;

/// Shows the names that go on from an at sign beside it, while there are any.
void _edited() {
  final mention = note.mention;
  if (mention == null) _refused = null;
  final typed = mention?.textInside(note.text).substring(1).toLowerCase();
  final names = typed == null || mention!.start == _refused
      ? const <String>[]
      : [
          for (final name in _people)
            if (name.toLowerCase().startsWith(typed) &&
                name.toLowerCase() != typed)
              name,
        ];
  if (names.isEmpty) return _hideNames();
  _found.value = (names: names, picked: 0);
  if (_names != null) return;
  // Below the word at the top of the page, and above it near the keyboard.
  final word = GlassAnchor.text(focus, range: mention);
  final route = _names = glassPopoverRoute<void>(
    context: context,
    anchor: word,
    adaptation: GlassPopoverAdaptation.none,
    permittedArrowDirections: {
      if (word.locate()!.bottom < MediaQuery.heightOf(context) / 3)
        GlassPopoverArrowDirection.up
      else
        GlassPopoverArrowDirection.down,
    },
    modal: false,
    takesFocus: false,
    isDismissible: false,
    builder: (context) => _Names(_found, onPicked: _complete),
  );
  showPresentation(context, route).ignore();
}

void _hideNames() {
  _names?.dismiss(DismissTrigger.programmatic);
  _names = null;
}

void _complete(String name) => note.replace(note.mention!, '@$name ');

void _pick(int by) {
  final (:names, :picked) = _found.value;
  _found.value = (names: names, picked: (picked + by) % names.length);
}

/// The keys that belong to the names while they show, and to the text while
/// they do not.
KeyEventResult _key(FocusNode node, KeyEvent event) {
  final composing = note.value.isComposingRangeValid;
  if (_names == null || composing || event is KeyUpEvent) {
    return KeyEventResult.ignored;
  }
  final (:names, :picked) = _found.value;
  switch (event.logicalKey) {
    case LogicalKeyboardKey.arrowDown:
      _pick(1);
    case LogicalKeyboardKey.arrowUp:
      _pick(-1);
    case LogicalKeyboardKey.enter || LogicalKeyboardKey.tab:
      _complete(names[picked]);
    case LogicalKeyboardKey.escape:
      _refused = note.mention?.start;
      _hideNames();
    default:
      return KeyEventResult.ignored;
  }
  return KeyEventResult.handled;
}
```

While a keyboard composes, Return is the keyboard's: it takes the word it offers.

### Styles where the keyboard was

`GlassKeyboardBar.panel` lowers the keyboard and stands in its place. The bar doesn't move, and the text keeps its
caret, so a style lands on the line that has it:

[`safe_area_bar/note.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/safe_area_bar/note.dart)

```dart
@override
Widget build(BuildContext context) => GlassPageScaffold(
  navigationBar: const GlassNavigationBar(title: Text('Studio')),
  resizeToAvoidBottomInset: false,
  child: GlassKeyboardBar(
    panel: _styling ? _Styles(note) : null,
    onPanelDismissed: () => setState(() => _styling = false),
    bar: _FormatBar(
      undo: _undo,
      styling: _styling,
      onStyles: () => setState(() => _styling = !_styling),
      onMention: () => note.replace(
        TextRange.collapsed(note.selection.extentOffset),
        '@',
      ),
      onDone: () {
        focus.unfocus();
        setState(() => _styling = false);
      },
    ),
    child: SafeArea(
      top: false,
      bottom: false,
      child: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onKeyEvent: _key,
              child: GlassTextField(
                controller: note,
                focusNode: focus,
                undoController: _undo,
                maxLines: null,
                semanticLabel: 'Note',
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);
```

### Undo is a listenable

`UndoHistoryController` tells whether there is something to undo. The button listens to it alone, so a letter typed
builds a button and not the page:

[`safe_area_bar/note.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/safe_area_bar/note.dart)

```dart
class const _FormatBar({
  required final UndoHistoryController undo,
  required final bool styling,
  required final VoidCallback onStyles,
  required final VoidCallback onMention,
  required final VoidCallback onDone,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: SafeArea(
      top: false,
      bottom: false,
      child: Row(
        spacing: 8,
        children: [
          GlassButton(
            semanticLabel: styling ? 'Keyboard' : 'Styles',
            onPressed: onStyles,
            child: Icon(
              styling ? CupertinoIcons.keyboard : CupertinoIcons.textformat,
            ),
          ),
          GlassButton(
            semanticLabel: 'Mention',
            onPressed: onMention,
            child: const Icon(CupertinoIcons.at),
          ),
          ValueListenableBuilder(
            valueListenable: undo,
            builder: (context, history, _) => GlassButton(
              semanticLabel: 'Undo',
              onPressed: history.canUndo ? undo.undo : null,
              child: const Icon(CupertinoIcons.arrow_uturn_left),
            ),
          ),
          const Spacer(),
          GlassButton.prominent(
            semanticLabel: 'Done',
            onPressed: onDone,
            child: const Icon(CupertinoIcons.checkmark),
          ),
        ],
      ),
    ),
  );
}
```

## Accessibility

The panel reads after the bar. A name typed whole needs no list: the names go once it is there.

## Take it further

- Put pictures and checklists between two texts: each is a child of the `ListView`.
- Search the note with `revealGlassText`, as [Text view](widgets/text-view#write-an-editor) shows.
- Fold the bar into one button while somebody reads, with two islands of one id:
  [Containers](glass/containers#fly-from-place-to-place).

The widgets of this page: [bars of your own](widgets/safe-area-bar), [popover](widgets/popover),
[text field](widgets/text-field), [list](widgets/list) and [button](widgets/button).
