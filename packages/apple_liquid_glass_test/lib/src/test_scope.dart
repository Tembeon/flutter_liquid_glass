import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/src/tester.dart';
import 'package:flutter/widgets.dart';

/// A `GlassScope` whose glass draws the same on every machine, for goldens
/// and pixel tests: the flat renderer, which reads nothing of the GPU.
///
/// The widgets' layout, motion and colors are those of any scope; only
/// liquid glass, whose pixels depend on the GPU, is drawn flat.
///
/// See also:
///
///  * [GlassScope], the app scope it stands in for.
///  * [FlatGlassRenderer], the renderer it draws with.
///  * [GlassTester], the actions a test takes on what it draws.
class const GlassTestScope({
  /// The subtree under test.
  required final Widget child,

  /// The theme.
  final GlassThemeData data = const GlassThemeData(),
  super.key,
}) extends StatelessWidget {
  /// Puts [child] under a scope of [data].
  this;

  @override
  Widget build(BuildContext context) =>
      GlassScope(renderer: const FlatGlassRenderer(), data: data, child: child);
}
