import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
/// A line of tokens with a text field at its end. A comma or Return turns
/// what was typed into a token, and backspace at the start of the field marks
/// the last token, then deletes it.
class const TokenField({
  required final String label,
  required final List<String> tokens,
  required final ValueChanged<List<String>> onChanged,
  final ValueChanged<String>? onQuery,
  super.key,
}) extends StatefulWidget {
  @override
  State<TokenField> createState() => TokenFieldState();
}

class TokenFieldState() extends State<TokenField> {
  // #docregion backspace
  /// Stands before the text, unseen: a phone's keyboard tells of a backspace
  /// only where there is something to delete.
  static const _mark = '\u200B';

  final _text = TextEditingController(text: _mark);
  final _focus = FocusNode();
  String? _marked;

  TextEditingValue _edit(TextEditingValue old, TextEditingValue now) {
    final typed = now.text.replaceAll(_mark, '');
    if (old.text == _mark && now.text.isEmpty) _backspace();
    if (typed.isNotEmpty && _marked != null) setState(() => _marked = null);
    final cut = now.text.length - typed.length;
    final cursor = now.selection.extentOffset - cut;
    return TextEditingValue(
      text: '$_mark$typed',
      selection: TextSelection.collapsed(
        offset: cursor.clamp(0, typed.length) + 1,
      ),
    );
  }

  void _backspace() {
    if (widget.tokens.isEmpty) return;
    final last = widget.tokens.last;
    if (_marked == last) return remove(last);
    setState(() => _marked = last);
  }
  // #enddocregion backspace

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _typed(String text) {
    final query = text.replaceAll(_mark, '');
    if (!query.endsWith(',')) return widget.onQuery?.call(query);
    add(query.substring(0, query.length - 1));
  }

  // #docregion change
  void add(String token) {
    final name = token.replaceAll(_mark, '').trim();
    _text.value = const TextEditingValue(
      text: _mark,
      selection: TextSelection.collapsed(offset: 1),
    );
    widget.onQuery?.call('');
    if (name.isEmpty || widget.tokens.contains(name)) return;
    _change([...widget.tokens, name]);
  }

  void remove(String token) => _change([
    for (final other in widget.tokens)
      if (other != token) other,
  ]);

  void _change(List<String> tokens) => withSpring(Spring.snappy, () {
    _marked = null;
    widget.onChanged(tokens);
  });
  // #enddocregion change

  // #docregion build
  @override
  Widget build(BuildContext context) {
    final colors = GlassTheme.colorsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _focus.requestFocus,
      child: MotionLayout(
        layoutBuilder: (context, children) => Wrap(
          spacing: 6,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: children,
        ),
        children: [
          Text(
            widget.label,
            key: const ValueKey(0),
            style: TextStyle(color: colors.secondaryLabel),
          ),
          for (final token in widget.tokens)
            Token(
              token,
              key: ValueKey(token),
              isMarked: token == _marked,
              onPressed: () => token == _marked
                  ? remove(token)
                  : setState(() => _marked = token),
              onRemove: () => remove(token),
            ),
          ConstrainedBox(
            key: const ValueKey(1),
            constraints: const BoxConstraints(minWidth: 60),
            child: IntrinsicWidth(
              child: GlassTextField(
                controller: _text,
                focusNode: _focus,
                semanticLabel: widget.label,
                // The cursor beside the tokens shows the focus.
                style: GlassTextField.styleFrom(
                  focusColor: const Color(0x00000000),
                ),
                autocorrect: false,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                inputFormatters: [TextInputFormatter.withFunction(_edit)],
                onChanged: _typed,
                onEditingComplete: () => add(_text.text),
              ),
            ),
          ),
        ],
      ),
    );
  }
  // #enddocregion build
}

// #docregion token
class const Token(
  final String name, {
  required final bool isMarked,
  required final VoidCallback onPressed,
  required final VoidCallback onRemove,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Semantics(
    customSemanticsActions: {
      CustomSemanticsAction(label: 'Remove $name'): onRemove,
    },
    child: GlassButton.tinted(
      isSelected: isMarked,
      onPressed: onPressed,
      style: GlassButton.styleFrom(controlSize: GlassControlSize.small),
      child: Text(name),
    ),
  );
}
// #enddocregion token

class const NewMessage({super.key}) extends StatefulWidget {
  @override
  State<NewMessage> createState() => _NewMessageState();
}

class _NewMessageState() extends State<NewMessage> {
  static const _people = [
    ('Ida Holm', 'ida@example.com', GlassColors.systemPink),
    ('Ines Vidal', 'ines@example.com', GlassColors.systemIndigo),
    ('Noa Levi', 'noa@example.com', GlassColors.systemTeal),
    ('Pim de Wit', 'pim@example.com', GlassColors.systemOrange),
    ('Rana Aziz', 'rana@example.com', GlassColors.systemGreen),
  ];

  final _field = GlobalKey<TokenFieldState>();
  var _to = ['Noa Levi'];
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final found = [
      for (final person in _people)
        if (!_to.contains(person.$1) &&
            person.$1.toLowerCase().contains(_query.toLowerCase()))
          person,
    ];
    return GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: const Text('New message'),
        trailing: [
          GlassBarItem(
            icon: const Icon(CupertinoIcons.arrow_up),
            semanticLabel: 'Send',
            onPressed: _to.isEmpty ? null : () {},
          ),
        ],
      ),
      child: GlassContentScroll(
        child: CustomScrollView(
          slivers: [
            SliverSafeArea(
              bottom: false,
              sliver: SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                sliver: SliverToBoxAdapter(
                  child: TokenField(
                    key: _field,
                    label: 'To',
                    tokens: _to,
                    onChanged: (to) => setState(() => _to = to),
                    onQuery: (query) => setState(() => _query = query),
                  ),
                ),
              ),
            ),
            GlassSliverListSection(
              layout: GlassListLayout.plain,
              ids: [for (final (name, _, _) in found) name],
              itemCount: found.length,
              itemBuilder: (context, i) {
                final (name, address, color) = found[i];
                return GlassListRow(
                  leading: Avatar(name, color),
                  title: Text(name),
                  subtitle: Text(address),
                  onPressed: () => _field.currentState?.add(name),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class const Avatar(final String name, final Color color, {super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: GlassDynamicColor.resolve(color, context),
        shape: BoxShape.circle,
      ),
      child: SizedBox.square(
        dimension: 38,
        child: Center(
          child: Text(
            name.characters.first,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              color: Color(0xFFFFFFFF),
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    ),
  );
}
// #enddocregion

const demo = Demo(child: NewMessage(), frame: DemoFrame.phone);
