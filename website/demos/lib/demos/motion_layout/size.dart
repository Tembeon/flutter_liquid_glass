import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Questions({super.key}) extends StatefulWidget {
  @override
  State<Questions> createState() => _QuestionsState();
}

class _QuestionsState() extends State<Questions> {
  static const _answers = {
    'Can I change my seat?':
        'Yes, until an hour before the doors close. Open the ticket and tap '
        'the seat.',
    'Do I need to print it?': 'No. The code on your phone is enough.',
    'May I bring my bike?':
        'On regional trains, with a ticket for it. Fast trains take folding '
        'bikes alone.',
  };

  String? _open;

  // #docregion look
  void _toggle(String question) => withSpring(
    Spring.smooth,
    () => setState(() => _open = _open == question ? null : question),
  );

  Widget _row(String question) => GestureDetector(
    onTap: () => _toggle(question),
    child: _Card(
      child: MotionSize(
        child: MotionLayout(
          layoutBuilder: (context, children) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: children,
          ),
          children: [
            _Question(question),
            if (_open == question) _Answer(_answers[question]!),
          ],
        ),
      ),
    ),
  );
  // #enddocregion look

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 300,
    child: Column(
      spacing: 8,
      children: [for (final question in _answers.keys) _row(question)],
    ),
  );
}
// #enddocregion

class const _Card({required final Widget child}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      color: GlassDynamicColor.resolve(
        GlassColors.secondarySystemGroupedBackground,
        context,
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: child,
    ),
  );
}

class const _Question(final String text) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      color: GlassDynamicColor.resolve(GlassColors.label, context),
    ),
  );
}

class const _Answer(final String text) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 14,
      height: 1.35,
      color: GlassDynamicColor.resolve(GlassColors.secondaryLabel, context),
    ),
  );
}

const demo = Demo(
  child: Questions(),
  height: 400,
  zoom: 1.4,
  padding: EdgeInsets.all(20),
);
