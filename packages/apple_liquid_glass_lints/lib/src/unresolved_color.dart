import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:apple_liquid_glass_lints/src/creation.dart';

/// Names a `GlassDynamicColor` given to a widget of Flutter's own, which
/// cannot resolve it and throws as it paints.
class UnresolvedColor extends AnalysisRule {
  /// Creates the rule.
  UnresolvedColor()
    : super(
        name: code.lowerCaseName,
        description: "Flutter's widgets draw resolved colors only.",
      );

  /// What it reports.
  static const code = LintCode(
    'glass_unresolved_color',
    '{0} cannot resolve a GlassDynamicColor, and throws as it paints.',
    correctionMessage: 'Give it GlassDynamicColor.resolve(color, context).',
  );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) => registry.addInstanceCreationExpression(this, _ColorVisitor(this));
}

class _ColorVisitor extends SimpleAstVisitor<void> {
  _ColorVisitor(this.rule);

  final UnresolvedColor rule;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final name = node.madeName;
    if (name == null || !node.isFrom('flutter')) return;
    final given = switch (name) {
      'Icon' || 'ColoredBox' || 'Container' => node.argument('color'),
      // A style of the package's own resolves the color of a TextStyle, so
      // only one written right into a Text is certain.
      'Text' => switch (node.argument('style')) {
        final InstanceCreationExpression style
            when style.madeName == 'TextStyle' =>
          style.argument('color'),
        _ => null,
      },
      _ => null,
    };
    if (given == null || !_isUnresolved(given)) return;
    rule.reportAtNode(given, arguments: [name]);
  }

  // `resolveFrom` answers a GlassDynamicColor too, one that is resolved, so
  // the type says nothing: only a color named or made on the spot is certain.
  static bool _isUnresolved(Expression color) => switch (color) {
    PrefixedIdentifier(:final prefix, :final staticType) =>
      prefix.name == 'GlassColors' &&
          staticType?.element?.name == 'GlassDynamicColor',
    InstanceCreationExpression() => color.madeName == 'GlassDynamicColor',
    _ => false,
  };
}

/// Wraps the color in `GlassDynamicColor.resolve(..., context)`.
class ResolveColor extends ResolvedCorrectionProducer {
  /// Creates the fix.
  ResolveColor({required super.context});

  @override
  CorrectionApplicability get applicability =>
      CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => const FixKind(
    'apple_liquid_glass.fix.resolveColor',
    DartFixKindPriority.standard,
    'Resolve the color',
  );

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final color = node;
    if (color is! Expression) return;
    await builder.addDartFileEdit(file, (builder) {
      builder.addSimpleInsertion(color.offset, 'GlassDynamicColor.resolve(');
      builder.addSimpleInsertion(color.end, ', context)');
      // What stands in a constant creation is constant.
      for (var at = color.parent; at != null; at = at.parent) {
        if (at is InstanceCreationExpression) {
          final keyword = at.keyword;
          if (keyword != null && keyword.lexeme == 'const') {
            builder.addDeletion(
              SourceRange(
                keyword.offset,
                keyword.next!.offset - keyword.offset,
              ),
            );
          }
        }
        if (at is Statement || at is FunctionBody) break;
      }
    });
  }
}
