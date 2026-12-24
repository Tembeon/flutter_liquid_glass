---
title: Text view
---

# Text view

Text of any length in a box of a fixed height, scrolling inside it.

*Recording: A journal entry on a glass panel over a mountain lake scrolls under a finger. A finger held on the text raises a loupe and moves the cursor.*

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

## Ask for a placeholder or a limit

`placeholder` says what goes here until the first letter, in the place that letter will take. It
wraps like the text. `maxLength` stops the typing at a number of characters, and `inputFormatters`
change or refuse what is typed.

The view counts nothing on screen. A counter is a text of your own that listens to the view's
`controller`, so it can stand wherever your design has it:

*Recording: Text typed into a tall card, with the number of characters left counted down below it.*

For a border, a label, an error under the text or a place in a `Form`, let a
[text field](widgets/text-field) fill a box instead: `expands: true` with `maxLines: null` scrolls
the same way, without the indicator. Unlike the text view, it fails to lay out where nothing limits
its height.

## Change its edit menu

`contextMenuBuilder` builds the menu over a selection. Leave it out for the platform's own, or add
commands to that one as on the [edit menu](widgets/edit-menu) page.

## Make it yours

`GlassTextViewStyle` holds the text's style, the placeholder's color, the cursor, the padding and the
keyboard's focus ring. The first three are a `WidgetStateProperty` over `focused`, `hovered` and
`disabled`; a state you give null for falls through to the theme, then to iOS: body text in the
label color, a cursor in the tint.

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
