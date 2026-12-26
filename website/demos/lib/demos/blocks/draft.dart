import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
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

  // #docregion fold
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
  // #enddocregion fold

  // #docregion bar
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
  // #enddocregion bar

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

// #docregion sheet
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
// #enddocregion sheet
// #enddocregion

const demo = Demo(child: DraftInbox(), frame: DemoFrame.phone);
