import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';
import 'package:apple_liquid_glass_lints/src/creation.dart';

/// Names a controller, a source or a motion value made in a `build`: the next
/// build makes another, and what the first one held is lost.
class MadeInBuild extends AnalysisRule {
  /// Creates the rule.
  MadeInBuild()
    : super(
        name: code.lowerCaseName,
        description: 'What a widget keeps is made once, outside build.',
      );

  /// What it reports.
  static const code = LintCode(
    'glass_made_in_build',
    'Every build makes a new {0}, and what the last one held is lost.',
    correctionMessage: 'Keep it in a field of a State.',
  );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) => registry.addInstanceCreationExpression(this, _KeptVisitor(this));
}

class _KeptVisitor extends SimpleAstVisitor<void> {
  _KeptVisitor(this.rule);

  final MadeInBuild rule;

  static final _kept = RegExp(
    r'^(Glass\w+Controller|MotionSource|MotionNamespace|MotionValue)$',
  );

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final name = node.madeName;
    if (name == null ||
        !_kept.hasMatch(name) ||
        !node.isFrom('apple_liquid_glass') ||
        !_inBuild(node)) {
      return;
    }
    rule.reportAtNode(node.constructorName, arguments: [name]);
  }

  // A closure in a build runs when it is called, which may be once, as the
  // one of an onPressed is.
  static bool _inBuild(AstNode node) {
    for (var at = node.parent; at != null; at = at.parent) {
      if (at is FunctionExpression) return false;
      if (at is MethodDeclaration) return at.name.lexeme == 'build';
    }
    return false;
  }
}
