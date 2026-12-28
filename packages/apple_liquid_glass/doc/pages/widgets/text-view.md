---
title: Text view
words: undo typing, redo, shake to undo, multiline, TextArea, find in page, find in text, next match, scroll to a match, scrollRangeToVisible
names: GlassTextView, GlassTextViewStyle, revealGlassText
---

# Text view

Text of any length in a box of a fixed height, scrolling inside it.

*Recording: A journal entry on a glass panel over a mountain lake scrolls under a finger. A finger held on the text raises a loupe and moves the cursor.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class const TripJournal({super.key}) extends StatefulWidget {
  @override
  State<TripJournal> createState() => _TripJournalState();
}

class _TripJournalState() extends State<TripJournal> {
  final _entry = TextEditingController(
    text:
        'Day three. We left the car at the last farm and walked in with the '
        'tent.\n\n'
        'The lake was still. Ana counted eleven herons before breakfast, and '
        'by noon the wind had turned the whole shore silver.\n\n'
        'Tomorrow the north path, if the weather holds. ',
  );

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlassSurface(
    role: GlassRole.panel,
    shape: const LiquidRoundedSuperellipse(radius: 28),
    child: SizedBox(
      height: 170,
      child: GlassTextView(
        controller: _entry,
        semanticLabel: 'Journal',
        style: const GlassTextViewStyle(padding: EdgeInsets.all(18)),
      ),
    ),
  );
}
```

## Use it

A `GlassTextView` fills the box you give it, so give it a height: a `SizedBox`, an `Expanded`, a
page. Straight in a column or a list it is as tall as its text and never scrolls.

It draws no border and no fill. The text stands 8 points inside the top and bottom
and 5 inside the sides, and scrolls when there is more of it than fits. A thin indicator shows while
it moves and for a second after, and a finger held on it scrubs the text. It is the
[scroll indicator](widgets/scroll-indicator) of a page, and the only one the view draws, on a
desktop too.

Like a [text field](widgets/text-field), it keeps its own text. `onChanged` gets it after every
edit; pass a `controller` to fill it or read it from code, and a `scrollController` to scroll it.

## Fill a page

For an editor, make it the page's child, in a `SafeArea` that keeps it out from under the bar. The
page ends at the keyboard, so the line being typed stays in view. Return starts a new line, which
leaves no key to close the keyboard: put a button in the bar while the view has the focus.

*Recording: A note fills a page. While it is edited, a Done button stands in the navigation bar.*

```dart
Widget build(BuildContext context) => ListenableBuilder(
  listenable: _focus,
  builder: (context, page) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: const Text('Seedlings'),
      trailing: [
        if (_focus.hasFocus)
          GlassBarItem.prominent(
            label: const Text('Done'),
            onPressed: _focus.unfocus,
          ),
      ],
    ),
    child: page!,
  ),
  child: SafeArea(
    child: GlassTextView(
      controller: _note,
      focusNode: _focus,
      semanticLabel: 'Note',
      style: const GlassTextViewStyle(
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      ),
    ),
  ),
);
```

The whole demo: [`text_view/page.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/text_view/page.dart).

## Ask for a placeholder or a limit

`placeholder` says what goes here until the first letter, in the place that letter will take. It
wraps like the text. `maxLength` stops the typing at a number of characters, and `inputFormatters`
change or refuse what is typed.

The view counts nothing on screen. A counter is a text of your own that listens to the view's
`controller`, so it can stand wherever your design has it:

*Recording: Text typed into a tall card, with the number of characters left counted down below it.*

```dart
Widget build(BuildContext context) => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.end,
  spacing: 6,
  children: [
    DecoratedBox(
      decoration: BoxDecoration(
        color: GlassDynamicColor.resolve(
          GlassColors.tertiarySystemFill,
          context,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: SizedBox(
        height: 110,
        child: GlassTextView(
          controller: _text,
          placeholder: 'Write to Ana...',
          maxLength: _limit,
          style: const GlassTextViewStyle(padding: EdgeInsets.all(14)),
        ),
      ),
    ),
    ValueListenableBuilder(
      valueListenable: _text,
      builder: (context, value, _) => GlassDefaultTextStyle(
        role: GlassTextRole.footnote,
        child: Text('${_limit - value.text.characters.length} left'),
      ),
    ),
  ],
);
```

The whole demo: [`text_view/limit.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/text_view/limit.dart).

For a border, a label, an error under the text or a place in a `Form`, let a
[text field](widgets/text-field) fill a box instead: `expands: true` with `maxLines: null` scrolls
the same way, without the indicator. Unlike the text view, it fails to lay out where nothing limits
its height.

## Set the keyboard up

It takes what a [text field](widgets/text-field#set-the-keyboard-up) takes of the keyboard. Return
starts a new line until you give the key another job: with a `textInputAction` it submits, and
`onSubmitted` gets the text. `TextInputAction` and `TextCapitalization` come from
`package:flutter/services.dart`.

```dart
GlassTextView(
  placeholder: 'Message',
  textInputAction: TextInputAction.send,
  onSubmitted: (text) => debugPrint('Send $text'),
)
```

In code or in a command, curly quotes are wrong. Turn off what helps in prose:

```dart
GlassTextView(
  textCapitalization: TextCapitalization.none,
  autocorrect: false,
  enableSuggestions: false,
  smartQuotesType: SmartQuotesType.disabled,
  smartDashesType: SmartDashesType.disabled,
)
```

## Write an editor

What a note, a mail or a code field needs beyond typing is Flutter's own, and the view takes all of it:

- **Bold, headings, lists.** Extend `TextEditingController` and return your spans from `buildTextSpan`. Draw the
  range in `value.composing` underlined while `withComposing` is true, or somebody who writes Japanese doesn't see
  what the keyboard still converts.
- **Undo and redo.** Give the view an `UndoHistoryController`. It is a `ValueListenable` of `canUndo` and `canRedo`
  for two buttons, and its `undo` and `redo` do what the keys do. They bring back what the view had as it was, whatever
  your `inputFormatters` would make of it. Typing within half a second is one step. On iOS
  the system's undo gestures, such as a three-finger swipe, reach it too.
- **Find.** Color the matches in `buildTextSpan` and call `notifyListeners` when the current one changes. Then bring
  it into view:

```dart
void step(TextRange match) => revealGlassText(noteFocus, match);
```

`revealGlassText` takes the focus node of the field, which needs no focus for it, so it can stay in the search
field. It scrolls the text, and the page the text is in, until the range stands clear of the bars. What is in view
already stays.

- **Styles and commands.** A [keyboard bar](widgets/safe-area-bar#put-a-panel-in-the-keyboards-place) holds the
  buttons, with a panel in the keyboard's place, and a
  [popover](widgets/popover#let-people-type-on) under the caret completes names.

A text that shares its page with pictures and checklists is a [text field](widgets/text-field) with
`maxLines: null` in the page's list: the large title folds over it, and the caret keeps clear of the bars as you type.
Past some thousand characters let a text view fill the page instead. For the Apple Pencil, Flutter tells iOS where
every character in the field's box stands, after each key: for a field as tall as its text that is all of it, for a
view the part that shows.
The [note editor](gallery/note-editor) puts these together.

## Change its edit menu

`contextMenuBuilder` builds the menu over a selection. Leave it out for the platform's own, or add
commands to that one as on the [edit menu](widgets/edit-menu) page.

## Make it yours

As iOS draws it:

```dart
Widget build(BuildContext context) => GlassSurface(
  role: GlassRole.panel,
  shape: const LiquidRoundedSuperellipse(radius: 28),
  child: SizedBox(
    height: 170,
    child: GlassTextView(
      controller: _entry,
      semanticLabel: 'Journal',
      style: const GlassTextViewStyle(padding: EdgeInsets.all(18)),
    ),
  ),
);
```

Style:

```dart
Widget build(BuildContext context) => DecoratedBox(
  decoration: BoxDecoration(
    color: const Color(0xFF17132B),
    borderRadius: BorderRadius.circular(22),
  ),
  child: SizedBox(
    height: 150,
    child: GlassTextView(
      controller: _lyrics,
      style: GlassTextView.styleFrom(
        foregroundColor: const Color(0xFFFFC7E3),
        textStyle: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          height: 1.5,
        ),
        cursorColor: const Color(0xFFFF5CA8),
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
      ),
    ),
  ),
);
```

Raw:

```dart
Widget build(BuildContext context) {
  final scale = GlassTextScale.of(context);
  const style = TextStyle(
    fontSize: 18,
    height: 1.6,
    color: Color(0xFF26324A),
  );
  return SizedBox(
    height: 172,
    child: RawGlassTextField(
      controller: _text,
      scrollController: _scroll,
      maxLines: null,
      expands: true,
      semanticLabel: 'Recipe',
      builder: (context, details) => CustomPaint(
        painter: RuledPainter(_scroll, scale.scaler.scale(18) * 1.6),
        child: Padding(
          padding: const EdgeInsets.only(left: 52, right: 16),
          child: details.text(
            style: scale.resolve(style),
            scale: scale,
            cursorColor: RuledPainter.margin,
            loupeBuilder: GlassTextLoupe.builder,
          ),
        ),
      ),
    ),
  );
}
```

`GlassTextView.styleFrom` builds a `GlassTextViewStyle` from plain values: the colors of the text, the
placeholder and the cursor, the text's style, the padding and the keyboard's focus ring. In the style
itself the first four are a `WidgetStateProperty` over `focused`, `hovered` and `disabled`; a state you give
null for falls through to the theme, then to iOS: body text in the label color, a cursor in the tint.

Parameters of `GlassTextViewStyle`:

- `foregroundColor`: `WidgetStateProperty<Color?>?`. The color of the text; the label of `GlassTheme.colorsOf` by default.
- `placeholderColor`: `WidgetStateProperty<Color?>?`. The color of `GlassTextView.placeholder`; by default UIKit's placeholderText at standard contrast, whatever the contrast, as a text field's.
- `cursorColor`: `WidgetStateProperty<Color?>?`. The color of the text cursor, of the selection's grabbers, and at a fifth of its alpha (0.35 in dark) of the selection; by default the tint's, UIKit's legacy blues with the default system tint (`GlassTheme.caretColorOf`).
- `textStyle`: `WidgetStateProperty<TextStyle?>?`. The text style of the text and the placeholder: the theme's body style, 17 points regular, by default.
- `padding`: `EdgeInsetsGeometry?`. The space between the view's edges and its text; by default 8 at the top and the bottom and 5 at the sides.
- `focusColor`: `Color?`. The ring around the view focused from the keyboard; null derives it from systemBlue as every control's, and a transparent color draws none.

There is no builder, because there is no look to replace. Whatever you put behind the view shows
through it. To draw along with the text, as the ruled paper does, build on `RawGlassTextField` with
`expands: true` and hand its `scrollController` to your painter.

## Accessibility

- **Screen reader.** It reads as an editable text of several lines, with the placeholder as its
  hint. Nothing on it says what it is for, so give a `semanticLabel`.
- **Text size.** The text grows with the reader's setting, without a cap, and the box stays as you
  sized it.
- **Keys.** Tab moves in and out; it types no tab. Focus from a keyboard draws a ring around the
  box.

## Test it

```dart
testWidgets('a note is kept', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: NotePage()));
  await tester.enterGlassText(find.byType(GlassTextView), 'Water at dusk');
  await tester.tap(find.text('Done'));
  await tester.settleMotion();
  expect(find.text('Saved'), findsOneWidget);
});
```

## Reference

Parameters of `GlassTextView`:

- `controller`: `TextEditingController?`. The text, or null for the view's own.
- `focusNode`: `FocusNode?`. The view's focus node, or null for its own.
- `scrollController`: `ScrollController?`. The controller of the text's scroll, which the scroll indicator follows, or null for the view's own.
- `placeholder`: `String?`. What the empty view shows, and what accessibility reads after its value; null for nothing.
- `maxLength`: `int?`. The most characters the user can type, or null for any number.
- `textAlign`: `TextAlign`, by default `TextAlign.start`. How the text and the placeholder align in the view.
- `inputFormatters`: `List<TextInputFormatter>?`. What the view passes its text through as the user edits it.
- `contextMenuBuilder`: `EditableTextContextMenuBuilder?`. Builds the edit menu of the view's selection: by default `GlassEditMenu.editableText`, the platform's own menu.
- `onChanged`: `ValueChanged<String>?`. Called with the text as the user edits it.
- `onEditingComplete`: `VoidCallback?`. Called when the user finishes editing with the keyboard's action key, where `textInputAction` gives the keyboard one, before `onSubmitted`; null lets the view submit and give up the focus.
- `onSubmitted`: `ValueChanged<String>?`. Called with the text when the user submits it from the keyboard, where `textInputAction` gives it a key for that.
- `onTapOutside`: `TapRegionCallback?`. Called for a pointer down outside the view while it has the focus; null gives up the focus where the platform does.
- `onTap`: `VoidCallback?`. Called for a tap on the view while it takes input, focused or not: the first tap of a series on the text; null for nothing.
- `keyboardType`: `TextInputType`, by default `TextInputType.multiline`. The keyboard the view raises: multiline by default.
- `textCapitalization`: `TextCapitalization`, by default `TextCapitalization.sentences`. What the keyboard capitalizes: sentences by default.
- `autocorrect`: `bool`, by default `true`. Whether the keyboard corrects spelling.
- `enableSuggestions`: `bool`, by default `true`. Whether the keyboard suggests words.
- `autofillHints`: `Iterable<String>?`. What the platform's autofill may fill the view with, such as `AutofillHints.fullStreetAddress`, or null for nothing.
- `textInputAction`: `TextInputAction?`. The keyboard's action key, or null for the one that starts a new line.
- `keyboardAppearance`: `Brightness?`. The keyboard's brightness, or null for the traits'; the view keeps its own look.
- `smartDashesType`: `SmartDashesType?`. Whether the keyboard turns two hyphens into a dash, or null for yes; a view for code turns it off.
- `smartQuotesType`: `SmartQuotesType?`. Whether the keyboard turns straight quotes into curly ones, or null for yes; a view for code turns it off.
- `spellCheckConfiguration`: `SpellCheckConfiguration?`. How the view checks its spelling, or null for none.
- `undoController`: `UndoHistoryController?`. The undo and redo history of the text, or null for the view's own.
- `maxLengthEnforcement`: `MaxLengthEnforcement?`. How `maxLength` holds what an input method composes, or null for the platform's way: most let the composing run over and cut it as it ends.
- `contentInsertionConfiguration`: `ContentInsertionConfiguration?`. Takes the pictures the user puts in from the keyboard on Android, as a chat does, or null for a view of text alone.
- `enableIMEPersonalizedLearning`: `bool`, by default `true`. Whether the keyboard may learn from what is typed; false for what it should not suggest later, on Android.
- `hintLocales`: `List<Locale>?`. The languages the keyboard should offer first, or null for the user's.
- `enableInteractiveSelection`: `bool`, by default `true`. Whether a gesture or a key selects text and an edit menu shows for it; false leaves the caret and typing.
- `showCursor`: `bool?`. Whether the caret shows while the view has the focus, or null for yes unless it is `readOnly`: an app with a keypad of its own shows it in a read-only view.
- `scrollPadding`: `EdgeInsets`, by default `const EdgeInsets.all(20)`. The room around the caret that a scroll view brings into view with it.
- `selectionControls`: `TextSelectionControls?`. The handles of a selection, or null for UIKit's on a touch platform and none elsewhere.
- `cursorWidth`: `double`, by default `2`. The width of the cursor.
- `cursorRadius`: `Radius?`. The radius of the cursor's corners, or null for iOS's 1 point; [`Radius.zero`](https://api.flutter.dev/flutter/dart-ui/Radius/zero-constant.html) squares them.
- `mouseCursor`: `MouseCursor?`. The cursor over the view, or null for the text cursor, and the arrow while it is disabled.
- `scrollPhysics`: `ScrollPhysics?`. How the text scrolls, or null for the platform's.
- `enabled`: `bool`, by default `true`. Whether the view takes input.
- `readOnly`: `bool`, by default `false`. Whether the text can be selected and copied but not edited.
- `autofocus`: `bool`, by default `false`. Whether the view takes focus when it first appears.
- `style`: `GlassTextViewStyle?`. The look, over the theme's and the view's defaults.
- `semanticLabel`: `String?`. What accessibility reads for the view, or null for nothing.
- `restorationId`: `String?`. Restores the view's own text, with no `controller`, under this id; null restores nothing.
- `statesController`: `WidgetStatesController?`. The view's states, or null for its own: the view writes focused, hovered and disabled to it.

- GlassTextView: An iOS text view: text of any length that fills its box with no border and scrolls within it, its scroll indicator showing while it scrolls.
- GlassTextViewStyle: The look of a `GlassTextView`, like Flutter's `ButtonStyle`.
- revealGlassText: Scrolls `range` of a text field into view, clear of the bars and the keyboard: the match a search steps to, or the word a mistake is in.
