import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:apple_liquid_glass_lints/src/creation.dart';

/// Names a button or a bar item that shows only an icon and says nothing to a
/// screen reader.
class IconWithoutLabel extends AnalysisRule {
  /// Creates the rule.
  IconWithoutLabel() : super(name: code.lowerCaseName, description: _why);

  static const _why = 'A control that shows only an icon needs a label.';

  /// What it reports.
  static const code = LintCode(
    'glass_icon_without_label',
    'This {0} shows only an icon, and a screen reader finds no name for it.',
    correctionMessage: 'Give it a semanticLabel that says what it does.',
  );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) => registry.addInstanceCreationExpression(this, _LabelVisitor(this));
}

class _LabelVisitor extends SimpleAstVisitor<void> {
  _LabelVisitor(this.rule);

  final IconWithoutLabel rule;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final name = node.madeName;
    final shown = switch (name) {
      'GlassButton' => 'child',
      'GlassBarItem' || 'GlassBarButton' => 'icon',
      _ => null,
    };
    if (shown == null || !node.isFrom('apple_liquid_glass')) return;
    if (node.argument('semanticLabel') != null ||
        node.argument('label') != null) {
      return;
    }
    final icon = node.argument(shown);
    if (icon is! InstanceCreationExpression ||
        icon.madeName != 'Icon' ||
        icon.argument('semanticLabel') != null ||
        _named(node)) {
      return;
    }
    rule.reportAtNode(node.constructorName, arguments: [name!]);
  }

  // A tooltip names what it wraps.
  static bool _named(AstNode node) {
    final around = node.parent
        ?.thisOrAncestorOfType<InstanceCreationExpression>();
    return around != null &&
        const {'GlassTooltip', 'RawGlassTooltip'}.contains(around.madeName);
  }
}

/// Adds an empty `semanticLabel` for the author to fill in.
class AddSemanticLabel extends ResolvedCorrectionProducer {
  /// Creates the fix.
  AddSemanticLabel({required super.context});

  @override
  CorrectionApplicability get applicability =>
      CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => const FixKind(
    'apple_liquid_glass.fix.addSemanticLabel',
    DartFixKindPriority.standard,
    'Add a semanticLabel',
  );

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final made = node.thisOrAncestorOfType<InstanceCreationExpression>();
    if (made == null) return;
    await builder.addDartFileEdit(file, (builder) {
      builder.addInsertion(made.argumentList.leftParenthesis.end, (builder) {
        builder.write("semanticLabel: '");
        builder.selectHere();
        builder.write("', ");
      });
    });
  }
}
