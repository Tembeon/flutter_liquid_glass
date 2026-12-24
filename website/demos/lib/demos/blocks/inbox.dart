import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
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
      'Your seats are 14 and 15, by the window',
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

  // #docregion change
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
  // #enddocregion change

  void _toggleUnread(Chat chat) =>
      setState(() => chat.unread = chat.unread > 0 ? 0 : 1);

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: const GlassNavigationBar(largeTitle: Text('Messages')),
    child: GlassContentScroll(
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
    ),
  );

  // #docregion row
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
      detail: Text(chat.time),
      accessories: [
        if (chat.unread > 0)
          GlassListAccessory.custom(GlassBadge.count(chat.unread)),
      ],
      onPressed: () {},
    ),
  );
  // #enddocregion row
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

  // #docregion drag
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
  // #enddocregion drag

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
// #enddocregion

const demo = Demo(child: InboxPage(), frame: DemoFrame.phone);
