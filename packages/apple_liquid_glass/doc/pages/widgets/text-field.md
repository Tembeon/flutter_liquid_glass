---
title: Text field
words: TextFormField, CupertinoTextField, InputDecoration, input, password, form, validation, validator, amount, money, number pad, numeric keyboard
---

# Text field

Takes a line of text or a few. A finger held on the text raises a glass loupe over the cursor.

*Recording: A name is typed into a white field over a photo of dunes. A finger held on the text raises a glass loupe that follows it, and a tap on the clear button empties the field.*

## Use it

A `GlassTextField` keeps its own text, so you don't pass it back on every change. Read it where you
need it:

- `onChanged` gets the text after every edit by the user, the clear button included. Text you set
  from code doesn't call it.
- `onSubmitted` gets the text when the keyboard's action key is pressed.
- `controller` is a `TextEditingController` of yours, for a field you fill, clear or read from code.
  Dispose it with the state that made it.

A field takes the width it is given. `focusNode`, `autofocus`, `enabled` and `readOnly` work as on
Flutter's own fields. A read-only field still takes the focus, and its text can be selected and
copied, but it raises no keyboard.

## Pick a border

With no style set the field is bare text, as in UIKit and SwiftUI: 22 points tall, no line, no fill.
Most forms want `roundedRect`.

*Recording: Five empty fields, one above the other: no border, a line, a bezel, a rounded rectangle and a filled capsule.*

`filled` is the capsule of an alert's text field. Heights are for one line at the default text size;
a field grows with the reader's text size and with its lines.

Set the border once for a whole form or app in the theme:

```dart {3}
GlassScope(
  theme: GlassThemeData(
    styles: [GlassTextField.styleFrom(borderStyle: GlassTextFieldBorderStyle.roundedRect)],
  ),
  child: app,
)
```

## Say what goes in

*Recording: A price field: a label above, EUR before the number, per night after it and a line of help below.*

`labelText` stands above the field and is the name a screen reader gives it. `helperText` stands
below, and `errorText` takes its place in red. A `placeholder` goes with the first character, so
don't let it carry the only explanation.

`prefix` and `suffix` take any widget. They sit flush against the field's edges and bring their own
padding.

`clearButtonMode` puts a clear button before the suffix. `GlassClearButtonMode.whileEditing` shows it
while the field has the focus, `unlessEditing` while it hasn't, and `always` in both. The default is
`never`. An empty, read-only or disabled field shows none.

## Set the keyboard up

The defaults suit prose: the keyboard starts sentences with a capital and corrects words. Turn that
off for anything that isn't prose, or an email address starts with a capital.

| Input | Set |
| --- | --- |
| Email | `keyboardType: TextInputType.emailAddress`, `textCapitalization: TextCapitalization.none`, `autocorrect: false` |
| Name | `textCapitalization: TextCapitalization.words`, `autocorrect: false`, `autofillHints: [AutofillHints.name]` |
| Number | `keyboardType: TextInputType.number` and a `FilteringTextInputFormatter`: a keyboard type alone keeps nothing out |
| Code from a message | `keyboardType: TextInputType.number`, `autofillHints: [AutofillHints.oneTimeCode]` |
| Password | `obscureText: true`, `autofillHints: [AutofillHints.password]` |

`maxLength` stops typing and pasting at that many characters; text you set through the controller can
be longer. It shows no counter; put one in `helperText`.

Misspelled words are not marked by default. On iOS and Android, where Flutter has a service for it,
pass a `SpellCheckConfiguration`. It needs a `misspelledTextStyle`, or Flutter's assert stops you.

## Format while typing

`inputFormatters` see every edit before the field shows it. This one keeps a booking code in shape,
and places the cursor by counting what stands before it, so an edit in the middle stays there.

*Recording: kx492b typed in lower case appears as KX4-92B, and further letters are ignored.*

## Check a form

Give the field a `validator`, and Flutter's `Form` above checks it with the others. It gets the text and
says what is wrong, or null:

*Recording: A sign-in card. Leaving the email field with half an address shows an error under it, and an eye button reveals the password.*

Then `Form.validate`, `Form.save` with `onSaved`, `Form.reset` and `AutovalidateMode` work as they do for a
`TextFormField`. You need no controller: `initialValue` is the text the field starts with and resets
to, and `onSaved` hands you what was typed. A field with no `validator`, `onSaved` or `initialValue` is no
part of the form.

What only a server can tell goes into `errorText`. It stands in place of the validator's answer until you
take it away, and doesn't stop `Form.validate`, so your user can try again.

For a password manager to fill both fields and offer to save them, put them in one `AutofillGroup`,
give each its `autofillHints`, and call `TextInput.finishAutofillContext` once the sign-in worked.

Red text is hard to read on plain glass. The card's glass has a white tint in light and a black one in
dark, so the error stands out in both.

The eye is a `suffix` that flips `obscureText`. An obscured field is one line, and the keyboard's
smart dashes and quotes are off in it.

## Move on, and let the keyboard go

`textInputAction` names the action key. `TextInputAction.next` moves the focus to the next field and
`done`, `go`, `search` and `send` give it up, with nothing to wire.

**Next can stop at a button** Next passes by a field's own clear button and what stands in its `prefix` and `suffix`. Past the
  field it goes to whatever takes the focus next, and the keyboard closes at a button between two
  fields. Before such a button say where to go: `onEditingComplete: passwordFocus.requestFocus`.

On a phone a tap beside the field leaves the keyboard up, as with Flutter's own fields; on a desktop
a click beside it drops the focus. To close the keyboard on any tap outside:

```dart
GlassTextField(
  onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
)
```

In a page that scrolls, let the drag do it: `GlassContentScroll` takes a `keyboardDismissBehavior`.
With `GlassKeyboardDismissBehavior.interactive` the finger pulls the keyboard down on iOS, and any
drag closes it elsewhere. For buttons that ride on top of the keyboard, such as Done over a number
pad, use a [keyboard bar](widgets/safe-area-bar).

## Let it grow

Set `minLines: 1` and a `maxLines` over one, and the field grows with its text from one line up to
that many, then scrolls. Without `minLines` it is `maxLines` tall from the start. `maxLines: null`
grows without end. Return starts a new line in such a field, so give it a button to send.

*Recording: A message grows from one line to three inside a glass capsule. The send button turns blue once there is text.*

A bare field inside a `GlassSurface` is how you put text on glass: the surface draws, the field
types. For long text that scrolls in a box of a fixed height, take a [text view](widgets/text-view).

## Make it yours

`GlassTextField.styleFrom` builds a `GlassTextFieldStyle` from plain values, with a second fill,
border and text color for a disabled field. In the style itself the text style and the colors of the
fill, border, text, placeholder and cursor are a `WidgetStateProperty` each, over `focused`,
`hovered`, `disabled` and `error`. A state you give null for falls through to the theme, then to iOS.

`GlassTextFieldStyle.builder` replaces the whole look and can live in the theme. Label, placeholder,
sides, help, error and clear button are then yours to draw, though a screen reader still hears the
label and the placeholder, and an error still puts `WidgetState.error` into the states.
`RawGlassTextField` has no look to replace and asks you for one. Both call a
`GlassTextFieldBuilder` with a `GlassTextFieldDetails`:

Place `details.text` once, wherever your layout wants it. It is the editable text with its cursor,
selection and handles, and a tap anywhere on your look focuses it. It raises a loupe only if you
pass a `loupeBuilder`; `GlassTextLoupe.builder` is the stock one.

The builder runs again when the field's states change, not on every key. For what follows the text,
listen to `details.controller`, as the tiles do. The code tiles lay an invisible text over
themselves, so paste, autofill and the screen reader find one field, not five.

## Accessibility

- **Screen reader.** The field is named by `semanticLabel`, or by `labelText` without one. The
  placeholder is its hint, and the error is read after it.
- **Keys.** Tab moves in, then to the clear button and the suffix. Focus from a keyboard draws a
  ring in `focusColor`. With `GlassClearButtonMode.whileEditing` Tab passes the clear button by: it
  shows only while the text has the focus. Where people clear a field from a keyboard, use `always`.
- **Mouse.** The pointer turns into a text cursor. Nothing lights up under it unless you set
  `hoverColor`.
- **Text size.** Text, field and clear button grow with it, without a cap.
- **Reduce Motion.** The loupe follows the finger without stretching.

What the selection, the loupe and the edit menu do on each platform is on the page
[Edit menu and loupe](widgets/edit-menu).

## Test it

`enterGlassText` types, `submitGlassText` types and presses the action key, and `clearGlassField`
taps the clear button:

```dart
testWidgets('a short code is refused', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: BookingPage()));
  await tester.submitGlassText(find.byType(GlassTextField), 'KX4');
  expect(find.text('Codes have six characters.'), findsOneWidget);
});
```

## Reference
