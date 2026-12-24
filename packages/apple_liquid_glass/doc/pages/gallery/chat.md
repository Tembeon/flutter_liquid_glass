---
title: Chat
words: messenger, messages, chat bubble, message bubble, speech bubble, reaction, tapback, emoji reaction, typing indicator, typing dots, composer, message input, input accessory view, send button
---

# Chat

A conversation in one file, with a composer that grows, an attachment menu out of the plus and reactions on a held bubble.

*Recording: A finger holds a message, which lifts, and a menu with a row of reactions opens beside it. A heart lands on the bubble. The plus grows into a menu of photos, one of them goes into the conversation, and a typed message grows the field to two lines before it is sent.*

This is the whole app but for its pictures: `Photo` holds this site's, so give
`Message` an `ImageProvider` of your own. Open `ChatPage` as a page of an app that has a `GlassScope`
above its navigator, as in [Your first app](guide/first-app): without one, glass draws flat.

## How it is built

### The composer rides on the keyboard

`GlassKeyboardBar` stands on the keyboard where there is one and on the safe area where there is
none, and moves with it. It also tells the list how much it covers, a field that grew to five lines
included:

`website/demos/lib/demos/apps/chat.dart`

The bar follows the keyboard, so the page must not: that is why `resizeToAvoidBottomInset` is false.

### New messages come in at the bottom

The scroll view is reversed: its start is at the bottom, so a new message needs no scrolling to be
seen. The list in it is a [`SliverMotionList`](motion/layout#animate-a-lazy-list) with the newest
message first. Hand it a new list under `withSpring`, and the bubble comes in from the pose its planner
gives it while the others make room:

`website/demos/lib/demos/apps/chat.dart`

Someone who has scrolled up to read stays where they are while messages arrive. Your own message is worth
the way down, so the page scrolls to it.

Glass shows what lies behind it, so the conversation has a wallpaper. Over a plain white page the
composer would be white on white.

### Send grows out of the field

The field and the send button are two `GlassIsland`s in one `GlassContainer`. The button is in the
tree only while there is something to send. When it comes in, its glass buds from the field's and
the field makes room; when the text is gone, it flows back:

`website/demos/lib/demos/apps/chat.dart`

The plus stands outside the container, because it has a form of its own to take: `GlassMenuAnchor`
turns its glass into the menu.

### The text lies over its glass

While one island grows out of another, the content of the other blurs for about half a second. A
message you are typing has to stay sharp, so the text is no child of the island. It lies over it in a
`Stack`, and the island fills the same box:

`website/demos/lib/demos/apps/chat.dart`

`GlassTextField` grows by itself between `minLines` and `maxLines`, and the island with it. The text is
in its new place at once while the glass springs after it, so for a moment a new line shows above the
glass. The field draws no box of its own: `GlassTextFieldBorderStyle.none` is what it has by default.

### Reactions are menu items

A `GlassMenuSection` with `GlassMenuElementSize.small` lays its items out as icons, four across. That
is the row of reactions, and the rows under it are the same `GlassMenuItem` at its usual size:

`website/demos/lib/demos/apps/chat.dart`

`GlassContextMenu` lifts whatever it wraps, so the reaction on the corner goes in with the bubble and rises
with it, past its edge too. A screen reader finds the items as actions of the message, without a long press.

## Take it further

- Swipe to reply: put a `GlassSwipeActions` around the whole row, so its button comes in at the edge of
  the screen.
- Show that someone is typing: three dots in a bubble, each in a
  [`MotionIdle`](motion/transitions#keep-something-moving) that sets out a little after the one before.
- Open a photo from its bubble with a `GlassZoomSource`, as in [Now playing](gallery/now-playing).

The widgets of this page: [context menu](widgets/context-menu), [menu](widgets/menu),
[text field](widgets/text-field), [containers and islands](glass/containers),
[bars of your own](widgets/safe-area-bar) and [navigation bar](widgets/navigation-bar).
