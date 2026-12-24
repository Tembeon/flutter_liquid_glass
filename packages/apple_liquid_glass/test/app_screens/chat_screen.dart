import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const ChatScreen({super.key}) extends StatefulWidget {
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState() extends State<ChatScreen> {
  final messages = <String>['Hi!', 'Are we still on for tonight?'];
  final draft = TextEditingController();

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  void send() {
    if (draft.text.isEmpty) return;
    setState(() => messages.add(draft.text));
    draft.clear();
  }

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: const Text('Ida'),
      trailing: [
        GlassBarButton(
          icon: const Icon(CupertinoIcons.phone),
          semanticLabel: 'Call',
          onPressed: () {},
        ),
      ],
    ),
    child: GlassKeyboardBar(
      bar: Row(
        children: [
          Expanded(
            child: GlassTextField(
              controller: draft,
              placeholder: 'Message',
              onSubmitted: (_) => send(),
            ),
          ),
          const SizedBox(width: 8),
          GlassButton.prominent(
            semanticLabel: 'Send',
            onPressed: send,
            child: const Icon(CupertinoIcons.arrow_up),
          ),
        ],
      ),
      child: ListView(
        reverse: true,
        children: [
          for (final (i, message) in messages.reversed.indexed)
            GlassContextMenu(
              menuChildren: [
                GlassMenuItem(title: 'Copy', onPressed: () {}),
                GlassMenuItem(
                  title: 'Delete',
                  destructive: true,
                  onPressed: () => setState(
                    () => messages.removeAt(messages.length - 1 - i),
                  ),
                ),
              ],
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Text(message),
              ),
            ),
        ],
      ),
    ),
  );
}
