import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const PostcardText({super.key}) extends StatefulWidget {
  @override
  State<PostcardText> createState() => _PostcardTextState();
}

class _PostcardTextState() extends State<PostcardText> {
  static const _limit = 90;
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  // #docregion look
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.end,
    spacing: 6,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          color: GlassDynamicColor.resolve(
            GlassColors.tertiarySystemFill,
            context,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: SizedBox(
          height: 110,
          child: GlassTextView(
            controller: _text,
            placeholder: 'Write to Ana...',
            maxLength: _limit,
            style: const GlassTextViewStyle(padding: EdgeInsets.all(14)),
          ),
        ),
      ),
      ValueListenableBuilder(
        valueListenable: _text,
        builder: (context, value, _) => GlassDefaultTextStyle(
          role: GlassTextRole.footnote,
          child: Text('${_limit - value.text.characters.length} left'),
        ),
      ),
    ],
  );
  // #enddocregion look
}
// #enddocregion

const demo = Demo(child: PostcardText(), height: 380, zoom: 2);
