import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/backdrop.dart';
import 'package:apple_liquid_glass_example/components/component_page.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The software keyboard's page: a conversation whose composer rides on the
/// keyboard, over a list that a finger drags the keyboard down from.
class const KeyboardPage({super.key}) extends StatefulWidget {
  @override
  State<KeyboardPage> createState() => _KeyboardPageState();
}

class _KeyboardPageState() extends State<KeyboardPage> {
  var _dismissal = GlassKeyboardDismissBehavior.interactive;
  double _gap = 8;

  void _open() => unawaited(
    Navigator.of(context, rootNavigator: true).push(
      GlassPageRoute<void>(
        builder: (context) => _Conversation(dismissal: _dismissal, gap: _gap),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ComponentPage(
    name: 'GlassKeyboardBar',
    summary:
        'A bar of your own that rides on the software keyboard, here a '
        'message composer, over a list that a finger drags the keyboard '
        'down from, as in Messages.',
    backdrop: Wallpaper.coast,
    stageHeight: 130,
    stage: GlassButton.prominent(
      onPressed: _open,
      child: const Text('Open the conversation'),
    ),
    knobs: [
      ChoiceKnob<GlassKeyboardDismissBehavior>(
        'A drag on the list',
        value: _dismissal,
        options: const {
          GlassKeyboardDismissBehavior.interactive: 'Pulls it down',
          GlassKeyboardDismissBehavior.onDrag: 'Hides it',
          GlassKeyboardDismissBehavior.manual: 'Leaves it',
        },
        onChanged: (dismissal) => setState(() => _dismissal = dismissal),
      ),
      AmountKnob(
        'Gap',
        value: _gap,
        max: 24,
        onChanged: (gap) => setState(() => _gap = gap.roundToDouble()),
      ),
    ],
  );
}

class const _Conversation({
  required final GlassKeyboardDismissBehavior dismissal,
  required final double gap,
}) extends StatefulWidget {
  @override
  State<_Conversation> createState() => _ConversationState();
}

class _ConversationState() extends State<_Conversation> {
  final _draft = TextEditingController();
  final _messages = <(String, bool)>[
    ('See you at the greenhouse at ten?', false),
    ('Ten works. I will bring the cuttings.', true),
    ('The fern is putting out three new fronds.', false),
    ('Mine dropped a leaf when I moved it.', true),
    ('They do that. Give it a week.', false),
    ('Rain water or tap?', true),
    ('Rain, for the calathea at least.', false),
    ('There is a bucket on the balcony.', true),
    ('Perfect. Bring a jar of it too.', false),
    ('Will do. Anything else?', true),
    ('Soil. The bag by the door.', false),
    ('Got it.', true),
    ('And the blue pot, if it still fits.', false),
    ('It does not. Too big for the jade.', true),
    ('Then for the monstera.', false),
    ('Good idea.', true),
  ];

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  void _send() {
    final text = _draft.text.trim();
    if (text.isEmpty) return;
    setState(() => _messages.add((text, true)));
    _draft.clear();
  }

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    resizeToAvoidBottomInset: false,
    navigationBar: const GlassNavigationBar(
      title: Text('Greenhouse'),
      previousPageTitle: 'Keyboard',
    ),
    child: GlassKeyboardBar(
      gap: widget.gap,
      bar: _Composer(draft: _draft, onSend: _send),
      child: GlassContentScroll(
        keyboardDismissBehavior: widget.dismissal,
        child: ListView.builder(
          reverse: true,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          itemCount: _messages.length,
          itemBuilder: (context, index) {
            final (text, mine) = _messages[_messages.length - 1 - index];
            return _Bubble(text: text, mine: mine);
          },
        ),
      ),
    ),
  );
}

class const _Bubble({
  required final String text,
  required final bool mine,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Align(
    alignment: mine
        ? AlignmentDirectional.centerEnd
        : AlignmentDirectional.centerStart,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: GlassDynamicColor.resolve(
              mine ? GlassColors.systemBlue : GlassColors.systemGray5,
              context,
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 17,
                color: mine
                    ? const Color(0xFFFFFFFF)
                    : GlassDynamicColor.resolve(GlassColors.label, context),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class const _Composer({
  required final TextEditingController draft,
  required final VoidCallback onSend,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: GlassTextField(
            controller: draft,
            placeholder: 'Message',
            style: const GlassTextFieldStyle(
              borderStyle: GlassTextFieldBorderStyle.roundedRect,
            ),
            maxLines: 5,
            minLines: 1,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => onSend(),
          ),
        ),
        const SizedBox(width: 8),
        GlassButton.prominent(
          semanticLabel: 'Send',
          onPressed: onSend,
          child: const Icon(CupertinoIcons.arrow_up),
        ),
      ],
    ),
  );
}
