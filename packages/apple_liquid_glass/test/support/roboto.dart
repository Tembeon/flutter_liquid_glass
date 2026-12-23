import 'package:flutter/services.dart';

/// Loads alchemist's Roboto in [weights] as [family]: a font whose letters
/// have widths of their own in each weight, where flutter_tester's has one
/// box for all.
Future<void> loadRoboto(String family, List<String> weights) async {
  final loader = FontLoader(family);
  for (final weight in weights) {
    loader.addFont(
      rootBundle.load(
        'packages/alchemist/assets/fonts/Roboto/Roboto-$weight.ttf',
      ),
    );
  }
  await loader.load();
}
