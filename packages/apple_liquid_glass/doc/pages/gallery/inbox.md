---
title: Inbox
words: conversations, conversation list, pinned, long press to drag, hold to drag, drag after a long press, reorder grid, ReorderableGridView, LongPressDraggable
---

# Inbox

A list of conversations with swipe actions on both sides, under a grid of pinned ones that a held finger drags into another order.

*Recording: A finger holds a round picture among the pinned chats. It grows, follows the finger two places on, and the others slide into the gap. A row of the list below is swiped to the right, a tap on Pin sends it up into the grid, and the rows below close up.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

class Chat(
  final String name,
  final Color color,
  final String last,
  final String time, {
  var int unread = 0,
}) {}

class const InboxPage({super.key}) extends StatefulWidget {
  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState() extends State<InboxPage> {
  var _pinned = [
    Chat('Ada', const Color(0xFFE8467C), 'And socks. Many socks.', '9:38'),
    Chat('Mum', const Color(0xFF1F8A70), 'Call me when you land', '8:02'),
    Chat(
      'Hut',
      const Color(0xFF3D4FD8),
      'Who has the keys?',
      '7:55',
      unread: 4,
    ),
    Chat('Jo', const Color(0xFF7A3FE0), 'See you there', 'Mon'),
  ];
  var _chats = [
    Chat(
      'Noor Haddad',
      const Color(0xFF1B7FB0),
      'Seats 14 and 15',
      '9:13',
      unread: 1,
    ),
    Chat('Tomas Vik', const Color(0xFFE07A1F), 'Thanks!', '6:41'),
    Chat(
      'Book club',
      const Color(0xFF5D4037),
      'The next one is short, I promise',
      'Tue',
    ),
    Chat(
      'Ines Vale',
      const Color(0xFFB2316B),
      'Rehearsal moved to Thursday',
      'Mon',
    ),
  ];

  void _pin(Chat chat) => withSpring(
    Spring.snappy,
    () => setState(() {
      _chats = [..._chats]..remove(chat);
      _pinned = [..._pinned, chat];
    }),
  );

  void _delete(Chat chat) => withSpring(
    Spring.smooth,
    () => setState(() => _chats = [..._chats]..remove(chat)),
  );

  void _toggleUnread(Chat chat) =>
      setState(() => chat.unread = chat.unread > 0 ? 0 : 1);

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: const GlassNavigationBar(largeTitle: Text('Messages')),
    child: CustomScrollView(
      slivers: [
        SliverSafeArea(
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: PinnedChats(
                  _pinned,
                  onReorder: (chats) => setState(() => _pinned = chats),
                ),
              ),
              GlassSliverListSection(
                layout: GlassListLayout.plain,
                ids: _chats,
                itemCount: _chats.length,
                itemBuilder: (context, i) => _row(_chats[i]),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _row(Chat chat) => GlassSwipeActions(
    leading: [
      GlassSwipeAction(
        title: chat.unread > 0 ? 'Read' : 'Unread',
        icon: Icon(
          chat.unread > 0
              ? CupertinoIcons.envelope_open
              : CupertinoIcons.envelope_badge,
        ),
        backgroundColor: GlassColors.systemBlue,
        onPressed: () => _toggleUnread(chat),
      ),
      GlassSwipeAction(
        title: 'Pin',
        icon: const Icon(CupertinoIcons.pin_fill),
        backgroundColor: GlassColors.systemOrange,
        onPressed: () => _pin(chat),
      ),
    ],
    trailing: [
      GlassSwipeAction(
        title: 'Delete',
        icon: const Icon(CupertinoIcons.trash_fill),
        destructive: true,
        onPressed: () => _delete(chat),
      ),
    ],
    child: GlassListRow(
      leading: Avatar(chat, size: 48),
      title: Text(chat.name),
      subtitle: Text(chat.last, maxLines: 1, overflow: TextOverflow.ellipsis),
      accessories: [
        GlassListAccessory.label(Text(chat.time)),
        if (chat.unread > 0)
          GlassListAccessory.custom(GlassBadge.count(chat.unread)),
      ],
      onPressed: () {},
    ),
  );
}

/// Chats in a grid that a held finger puts in another order.
class const PinnedChats(
  final List<Chat> chats, {
  required final ValueChanged<List<Chat>> onReorder,
  super.key,
}) extends StatefulWidget {
  @override
  State<PinnedChats> createState() => _PinnedChatsState();
}

class _PinnedChatsState() extends State<PinnedChats> {
  final _layout = LayoutMotion(
    planner: const LayoutPlanner.flip(animation: Spring.snappy),
  );
  final _gestures = Expando<List<Interaction>>();
  Chat? _last;
  var _held = false;
  var _from = Rect.zero;

  List<Interaction> _gesturesOf(Chat chat) => _gestures[chat] ??= [
    LongPressInteraction(
      onStart: (t) => _lift(chat),
      onCommit: (t) => _drop(t, chat),
      onCancel: (t) => _drop(t, chat),
    ).sequenced(
      DragInteraction(
        slop: 0,
        onUpdate: (drag) =>
            _move(drag.time, chat, _from.shift(drag.translation)),
        onEnd: (drag) => _drop(drag.time, chat),
        onCancel: (t) => _drop(t, chat),
      ),
    ),
  ];

  void _lift(Chat chat) {
    MotionHaptic.mediumImpact.play(context);
    setState(() {
      _last = chat;
      _held = true;
      _from = _layout.item(ValueKey(chat)).rect;
    });
  }

  void _move(double t, Chat chat, Rect rect) {
    _layout.holdItem(t, ValueKey(chat), rect);
    final to = widget.chats.indexWhere(
      (other) => _layout.laidOut(ValueKey(other))!.contains(rect.center),
    );
    if (to >= 0) _place(chat, to);
  }

  void _drop(double t, Chat chat) {
    if (!_held) return;
    _layout.releaseItem(t, ValueKey(chat), animation: Spring.snappy);
    setState(() => _held = false);
  }

  void _place(Chat chat, int to) {
    if (to < 0 || to >= widget.chats.length) return;
    if (widget.chats[to] == chat) return;
    widget.onReorder(
      [...widget.chats]
        ..remove(chat)
        ..insert(to, chat),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: MotionSize(
      clipBehavior: Clip.none,
      child: MotionLayout(
        motion: _layout,
        raised: switch (_last) {
          final chat? => ValueKey(chat),
          null => null,
        },
        layoutBuilder: (context, tiles) => SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: 20,
            runSpacing: 14,
            alignment: WrapAlignment.center,
            children: tiles,
          ),
        ),
        children: [
          for (final (i, chat) in widget.chats.indexed)
            InputRegion(
              key: ValueKey(chat),
              interactions: _gesturesOf(chat),
              semantics: SemanticsProperties(
                label: chat.name,
                customSemanticsActions: {
                  const CustomSemanticsAction(label: 'Move back'): () =>
                      _place(chat, i - 1),
                  const CustomSemanticsAction(label: 'Move on'): () =>
                      _place(chat, i + 1),
                },
              ),
              child: MotionPosed(
                pose: MotionPose(scale: _held && _last == chat ? 1.12 : 1),
                animation: Spring.snappy,
                child: _tile(chat),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _tile(Chat chat) => SizedBox(
    width: 96,
    child: Column(
      spacing: 4,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Avatar(chat, size: 76),
            PositionedDirectional(
              top: -2,
              end: -4,
              child: GlassBadge.count(chat.unread),
            ),
          ],
        ),
        ExcludeSemantics(
          child: GlassDefaultTextStyle(
            role: GlassTextRole.footnote,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            child: Text(chat.name),
          ),
        ),
      ],
    ),
  );
}

class const Avatar(final Chat chat, {required final double size, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: chat.color, shape: BoxShape.circle),
      child: Text(
        chat.name.characters.first,
        textScaler: TextScaler.noScaling,
        style: TextStyle(color: const Color(0xFFFFFFFF), fontSize: size * 0.42),
      ),
    ),
  );
}
```

`Chat` is the part to replace. `PinnedChats` takes any list and hands back a new one in the new order.

## How it is built

### Hold first, then drag

The grid scrolls with the page, so a finger that moves at once has to scroll. A `LongPressInteraction` waits
for a finger that stays, and `Interaction.sequenced` hands the rest of the same touch to a
`DragInteraction`:

[`blocks/inbox.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/inbox.dart)

```dart
List<Interaction> _gesturesOf(Chat chat) => _gestures[chat] ??= [
  LongPressInteraction(
    onStart: (t) => _lift(chat),
    onCommit: (t) => _drop(t, chat),
    onCancel: (t) => _drop(t, chat),
  ).sequenced(
    DragInteraction(
      slop: 0,
      onUpdate: (drag) =>
          _move(drag.time, chat, _from.shift(drag.translation)),
      onEnd: (drag) => _drop(drag.time, chat),
      onCancel: (t) => _drop(t, chat),
    ),
  ),
];

void _lift(Chat chat) {
  MotionHaptic.mediumImpact.play(context);
  setState(() {
    _last = chat;
    _held = true;
    _from = _layout.item(ValueKey(chat)).rect;
  });
}

void _move(double t, Chat chat, Rect rect) {
  _layout.holdItem(t, ValueKey(chat), rect);
  final to = widget.chats.indexWhere(
    (other) => _layout.laidOut(ValueKey(other))!.contains(rect.center),
  );
  if (to >= 0) _place(chat, to);
}

void _drop(double t, Chat chat) {
  if (!_held) return;
  _layout.releaseItem(t, ValueKey(chat), animation: Spring.snappy);
  setState(() => _held = false);
}
```

- `slop: 0` lets the picture follow from the first point. The hold has settled what the finger wants.
- The drag starts when the finger moves. One that lifts without moving ends the hold alone, so `_drop` runs
  from `onCommit` as well.
- `LayoutMotion` moves the others out of the way. [Let a finger
  reorder](motion/layout#let-a-finger-reorder) says how.

### A change on a spring

[`blocks/inbox.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/inbox.dart)

```dart
void _pin(Chat chat) => withSpring(
  Spring.snappy,
  () => setState(() {
    _chats = [..._chats]..remove(chat);
    _pinned = [..._pinned, chat];
  }),
);

void _delete(Chat chat) => withSpring(
  Spring.smooth,
  () => setState(() => _chats = [..._chats]..remove(chat)),
);
```

One `withSpring` moves all that the change touches: the row that leaves, the rows that close up, and the
grid, which gets a picture more. A `MotionSize` around the grid lets the list below ride along when a
line is added.

### Two sides of a row

[`blocks/inbox.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/inbox.dart)

```dart
Widget _row(Chat chat) => GlassSwipeActions(
  leading: [
    GlassSwipeAction(
      title: chat.unread > 0 ? 'Read' : 'Unread',
      icon: Icon(
        chat.unread > 0
            ? CupertinoIcons.envelope_open
            : CupertinoIcons.envelope_badge,
      ),
      backgroundColor: GlassColors.systemBlue,
      onPressed: () => _toggleUnread(chat),
    ),
    GlassSwipeAction(
      title: 'Pin',
      icon: const Icon(CupertinoIcons.pin_fill),
      backgroundColor: GlassColors.systemOrange,
      onPressed: () => _pin(chat),
    ),
  ],
  trailing: [
    GlassSwipeAction(
      title: 'Delete',
      icon: const Icon(CupertinoIcons.trash_fill),
      destructive: true,
      onPressed: () => _delete(chat),
    ),
  ],
  child: GlassListRow(
    leading: Avatar(chat, size: 48),
    title: Text(chat.name),
    subtitle: Text(chat.last, maxLines: 1, overflow: TextOverflow.ellipsis),
    accessories: [
      GlassListAccessory.label(Text(chat.time)),
      if (chat.unread > 0)
        GlassListAccessory.custom(GlassBadge.count(chat.unread)),
    ],
    onPressed: () {},
  ),
);
```

The first action of a side is the one that a long swipe runs. `leading` and `trailing` follow the reading
direction.

## Accessibility

A screen reader offers "Move back" and "Move on" on each pinned chat, and the swipe actions as actions of
the row. The rows grow with the text size, and the grid cuts long names short.

## Take it further

- Open the conversation from a row or a picture: a `PressInteraction` with
  `role: InteractionRole.content` goes before the hold in the list of gestures. [Chat](gallery/chat) is
  the page to open.
- In a wide window, stand the inbox beside the conversation with a [split view](widgets/split-view).

The widgets of this page: [swipe actions](widgets/swipe-actions), [list](widgets/list),
[badge](widgets/badge), [layouts that animate](motion/layout) and
[presses, drags and holds](motion/gestures).
