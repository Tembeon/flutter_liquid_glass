---
title: A draft that folds
words: compose, composer, minimize a sheet, minimized sheet, fold a sheet, new message, keep a draft
---

# A draft that folds

A sheet to write in that folds into a pill of the toolbar and opens out of it again with all that was written.

*Recording: A pencil in the toolbar of an inbox grows into a sheet, and A new roof is typed as the subject. A tap on the chevron pours the sheet into a pill at the other end of the toolbar that says A new roof. A tap on the pill opens the letter again with its subject, and Send shrinks it into the pencil.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

/// An inbox whose new letter folds into a pill of the toolbar and opens out of
/// it again, with all that was written.
class const DraftInbox({super.key}) extends StatefulWidget {
  @override
  State<DraftInbox> createState() => _DraftInboxState();
}

class _DraftInboxState() extends State<DraftInbox> {
  static const _letters = [
    ('Ada Holm', 'The greenhouse roof leaks again'),
    ('Bo Lind', 'Seeds for March'),
    ('Cleo Marsh', 'Two photos of the fig'),
    ('Dag Berg', 'Lunch on Friday?'),
    ('Ewa Nowak', 'Minutes of the yard meeting'),
    ('Finn Oak', 'The key is under the pot'),
    ('Gia Rossi', 'Invoice 204'),
    ('Hugo Stein', 'Rain tomorrow, bring the chairs in'),
    ('Ines Costa', 'A bench for the yard'),
  ];

  final _draft = MotionSource(debugLabel: 'the draft');
  final _subject = TextEditingController();
  final _text = TextEditingController();
  var _folded = false;

  Future<void> _write() async {
    final sent = await showGlassSheet<bool>(
      context: context,
      source: _draft,
      semanticLabel: 'New letter',
      style: const GlassSheetStyle(
        backgroundColor: GlassColors.systemGroupedBackground,
      ),
      builder: (context) => DraftSheet(subject: _subject, text: _text),
    );
    if (!mounted) return;
    if (sent ?? false) {
      _subject.clear();
      _text.clear();
    }
    // The sheet has just let go. It lands where the source stands now.
    setState(() => _folded = _subject.text.isNotEmpty || _text.text.isNotEmpty);
  }

  GlassToolbar get _toolbar => GlassToolbar(
    items: [
      if (_folded)
        GlassBarItem(
          key: const ValueKey('draft'),
          label: Text(
            _subject.text.isEmpty ? 'New letter' : _subject.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          zoomSource: _draft,
          onPressed: _write,
        ),
      const GlassBarSpacer.flexible(),
      GlassBarItem(
        icon: const Icon(CupertinoIcons.square_pencil),
        semanticLabel: 'New letter',
        zoomSource: _folded ? null : _draft,
        onPressed: _folded ? null : _write,
      ),
    ],
  );

  @override
  void dispose() {
    _subject.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: const GlassNavigationBar(largeTitle: Text('Inbox')),
    toolbar: _toolbar,
    child: ListView(
      children: [
        GlassListSection(
          layout: GlassListLayout.plain,
          children: [
            for (final (from, subject) in _letters)
              GlassListRow(title: Text(from), subtitle: Text(subject)),
          ],
        ),
      ],
    ),
  );
}

class const DraftSheet({
  required final TextEditingController subject,
  required final TextEditingController text,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: GlassNavigationBar(
      title: const Text('New letter'),
      leading: [
        GlassBarItem(
          icon: const Icon(CupertinoIcons.chevron_down),
          semanticLabel: 'Fold',
          onPressed: () => Navigator.pop(context),
        ),
      ],
      trailing: [
        GlassBarItem.prominent(
          icon: const Icon(CupertinoIcons.arrow_up),
          semanticLabel: 'Send',
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    ),
    child: ListView(
      children: [
        GlassListSection(
          children: [
            GlassTextFieldRow(
              field: GlassTextField(
                controller: subject,
                placeholder: 'Subject',
              ),
            ),
            GlassTextFieldRow(
              field: GlassTextField(
                controller: text,
                placeholder: 'Write something',
                minLines: 6,
                maxLines: null,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
```

People leave a letter to look something up. `DraftInbox` keeps it in sight, and the pill is a plain item of the
toolbar. Put your own fields into `DraftSheet`.

## How it is built

### One source that changes places

A sheet that grows out of a `MotionSource` goes back to where the source stands as it leaves, and that may be
elsewhere. Here one source is the pencil's while no draft waits, and the pill's once one does:

[`blocks/draft.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/draft.dart)

```dart
GlassToolbar get _toolbar => GlassToolbar(
  items: [
    if (_folded)
      GlassBarItem(
        key: const ValueKey('draft'),
        label: Text(
          _subject.text.isEmpty ? 'New letter' : _subject.text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        zoomSource: _draft,
        onPressed: _write,
      ),
    const GlassBarSpacer.flexible(),
    GlassBarItem(
      icon: const Icon(CupertinoIcons.square_pencil),
      semanticLabel: 'New letter',
      zoomSource: _folded ? null : _draft,
      onPressed: _folded ? null : _write,
    ),
  ],
);
```

- The pill comes into the toolbar as any [item](widgets/bar-items#keep-an-item-through-a-change) does, and the glass
  of the sheet turns into its capsule.
- Give the source to one of the two at a time.

### The moment to hand it over

The future of `showGlassSheet` completes as the sheet starts to leave, whoever sent it: the chevron, a drag down,
Escape. The next build moves the source, and the sheet turns toward the pill on its way:

[`blocks/draft.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/draft.dart)

```dart
final _draft = MotionSource(debugLabel: 'the draft');
final _subject = TextEditingController();
final _text = TextEditingController();
var _folded = false;

Future<void> _write() async {
  final sent = await showGlassSheet<bool>(
    context: context,
    source: _draft,
    semanticLabel: 'New letter',
    style: const GlassSheetStyle(
      backgroundColor: GlassColors.systemGroupedBackground,
    ),
    builder: (context) => DraftSheet(subject: _subject, text: _text),
  );
  if (!mounted) return;
  if (sent ?? false) {
    _subject.clear();
    _text.clear();
  }
  // The sheet has just let go. It lands where the source stands now.
  setState(() => _folded = _subject.text.isNotEmpty || _text.text.isNotEmpty);
}
```

The two controllers belong to the page and not to the sheet, so what was typed outlives it. The sheet returns true
when the letter was sent. Then nothing is left to fold, and it goes back into the pencil.

## Accessibility

- The pill is a button that reads the subject, in the same bar as the pencil.
- Under Reduce Motion the sheet slides away, and the pill is in the toolbar.

## Take it further

- Keep the draft in your own store, and the pill is there again after a restart.
- For a pill over every page of an app with tabs, make it the `bottomAccessory` of a
  [`GlassTabScaffold`](widgets/tab-scaffold) and put a `GlassZoomSource` around what it shows.
- Offer Undo for some seconds after Send, in a [toast that drains](gallery/draining-toast), and hand the text back.
- Names that turn into tokens in the To line are in [Token field](gallery/token-field).

The parts of this page: [a sheet out of what was tapped](widgets/sheet#grow-it-out-of-what-was-tapped),
[bar items](widgets/bar-items) and [toolbar](widgets/toolbar).
