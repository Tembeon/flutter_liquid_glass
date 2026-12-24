---
title: Assistant
words: ai chat, llm, streaming text, typewriter, prompt
---

# Assistant

A question and an answer that is written as you watch. The words fade in at an even pace, the page follows them, and Send turns into Stop.

*Recording: A tap on a suggested question sends it. A small star breathes, then an answer appears word by word, each fading in, while a round stop button stands beside the field. Another question is typed and sent, and the page moves up to it.*

Give `AssistantPage` an `ask`: a function that takes the question and returns a `Stream` of pieces of
text, as the client of a language model does.

## How it is built

### Words at an even pace

A network brings nothing for half a second and then thirty words at once. `_shown` counts the words on
the page. It is a `MotionValue` that springs after the number that has arrived, so a burst flows in:

`website/demos/lib/demos/blocks/assistant.dart`

Words on their way have a place in the paragraph already and only change their opacity, so nothing jumps
to the next line while you read.

### The page follows, until you scroll

A list that stands at its end stays there as it grows. One that was scrolled up to read again stays
where it is. A `ScrollPhysics` can say that before the frame is painted, so the page never lags:

`website/demos/lib/demos/blocks/assistant.dart`

Away from the end a round button with an arrow buds out of the field and leads back.

### Send turns into Stop

`website/demos/lib/demos/blocks/assistant.dart`

Both buttons are one `GlassIsland` with one `id`, so the glass stays and the icon in it blurs into the
other. Stop cancels the subscription, which closes the connection of a well-made client, and keeps what
has come so far.

## Accessibility

A screen reader hears "Answering", and the whole answer once it is done. Read out as it grows, the
answer would start over with every word:

`website/demos/lib/demos/blocks/assistant.dart`

## Take it further

- Show the reason after an error: `onError` ends the answer here as Stop does.
- Draw Markdown: give each finished paragraph to your Markdown widget and keep `FadingWords` for the
  last one. That also keeps a long answer cheap, as only the last paragraph is laid out again.
- [Chat](gallery/chat) has the bubbles, the attachments and the reactions of a talk between people.

The parts of this page: [containers and islands](glass/containers),
[bars of your own](widgets/safe-area-bar), [MotionValue](motion/values) and
[text, numbers and symbols](motion/text-and-symbols).
