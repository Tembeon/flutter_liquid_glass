/// The plugin the analysis server loads.
library;

import 'package:analysis_server_plugin/plugin.dart';
import 'package:analysis_server_plugin/registry.dart';
import 'package:apple_liquid_glass_lints/src/icon_without_label.dart';
import 'package:apple_liquid_glass_lints/src/made_in_build.dart';
import 'package:apple_liquid_glass_lints/src/unresolved_color.dart';

/// What the analysis server takes the rules from.
final plugin = GlassLints();

/// The rules about `apple_liquid_glass`, all on.
class GlassLints extends Plugin {
  @override
  String get name => 'apple_liquid_glass_lints';

  @override
  void register(PluginRegistry registry) {
    registry
      ..registerWarningRule(IconWithoutLabel())
      ..registerFixForRule(IconWithoutLabel.code, AddSemanticLabel.new)
      ..registerWarningRule(MadeInBuild())
      ..registerWarningRule(UnresolvedColor())
      ..registerFixForRule(UnresolvedColor.code, ResolveColor.new);
  }
}
