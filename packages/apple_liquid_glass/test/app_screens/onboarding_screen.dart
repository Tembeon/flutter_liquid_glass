import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class const OnboardingScreen({super.key}) extends StatefulWidget {
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState() extends State<OnboardingScreen> {
  final pages = PageController();
  int page = 0;

  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void next() => page == 2
      ? Navigator.pop(context)
      : pages.nextPage(
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOut,
        );

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    child: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: GlassPageView(
              controller: pages,
              onPageChanged: (i) => setState(() => page = i),
              children: const [
                Center(child: Text('Plan')),
                Center(child: Text('Travel')),
                Center(child: Text('Remember')),
              ],
            ),
          ),
          GlassButton.prominent(
            style: const GlassButtonStyle(controlSize: .large),
            onPressed: next,
            child: Text(page == 2 ? 'Get Started' : 'Continue'),
          ),
        ],
      ),
    ),
  );
}
