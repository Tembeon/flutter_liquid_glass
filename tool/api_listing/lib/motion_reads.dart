/// Finds the reads of a motion that a selection asking them cannot follow.
library;

import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:api_listing/src/package.dart';

/// The members of the motions of the package rooted at [root] that answer
/// from state of the motion's own before they read its `now`, as
/// `Class.member: state`, sorted.
///
/// What tracks its reads (a `MotionSelection`, a `MotionDriven`) follows a
/// motion through `Motion.now` alone. A member that can return without having
/// read it, on any path, and has read a field that changes by then, leaves its
/// reader standing when that field changes. State counts as read where the
/// member reads it through others of the package, such as a private helper or
/// an object the motion keeps.
///
/// A member that takes the time it answers at, or that commands (returns
/// nothing), is not asked by what tracks, and neither is a protected one or an
/// override of what the kernel itself asks.
Future<List<String>> unfollowedReads(Directory root) async {
  final (:own, :packages) = resolvedPackage(root);
  final lib = packages[own]!.lib;
  final collection = AnalysisContextCollection(
    includedPaths: [lib],
    sdkPath: dartSdk(packages),
  );
  try {
    final session = collection.contextFor(lib).currentSession;
    final bodies = <Element, FunctionBody>{};
    final motions = <(String, ExecutableElement)>[];
    for (final file in Directory(lib).listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final unit = await session.getResolvedUnit(file.absolute.path);
      if (unit is! ResolvedUnitResult) continue;
      unit.unit.accept(_Members(bodies, motions));
    }
    final reads = _Reads(bodies);
    return [
      for (final (name, member) in motions)
        if (reads.missedBy(member) case final missed when missed.isNotEmpty)
          '$name.${member.name}: ${(missed.toList()..sort()).join(', ')}',
    ]..sort();
  } finally {
    await collection.dispose();
  }
}

bool _isMotion(InterfaceElement? element) =>
    element != null &&
    (element.name == 'Motion' ||
        element.allSupertypes.any((type) => type.element.name == 'Motion'));

InterfaceElement? _of(DartType? type) =>
    type is InterfaceType ? type.element : null;

/// Collects the bodies of the package and which of them a motion is asked by.
class _Members(
  final Map<Element, FunctionBody> bodies,
  final List<(String, ExecutableElement)> motions,
) extends RecursiveAstVisitor<void> {
  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    bodies[node.declaredFragment!.element.baseElement] =
        node.functionExpression.body;
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final element = node.declaredFragment!.element;
    bodies[element.baseElement] = node.body;
    final owner = element.enclosingElement;
    final (name, motion) = switch (owner) {
      ExtensionElement(:final extendedType, :final name) => (
        name,
        _of(switch (extendedType) {
          TypeParameterType(:final bound) => bound,
          final type => type,
        }),
      ),
      InterfaceElement(:final name) => (name, owner),
      _ => (null, null),
    };
    if (_isMotion(motion) &&
        element.isPublic &&
        !element.isStatic &&
        !node.isSetter &&
        !node.isOperator &&
        element.returnType is! VoidType &&
        !element.metadata.hasProtected &&
        !element.formalParameters.any(_isTime) &&
        !_answersKernel(element)) {
      motions.add(('$name', element));
    }
  }

  static bool _isTime(FormalParameterElement parameter) =>
      parameter.name == 't' && parameter.type.isDartCoreDouble;

  // An override of what Motion or its parts declare, which the clock asks.
  static bool _answersKernel(ExecutableElement element) {
    final owner = element.enclosingElement;
    if (owner is! InterfaceElement || owner.name == 'Motion') return false;
    return owner.allSupertypes.any(
      (type) =>
          const {'Motion', 'MotionPart', 'Object'}.contains(
            type.element.name,
          ) &&
          (type.element.getGetter(element.name!) != null ||
              type.element.getMethod(element.name!) != null),
    );
  }
}

/// What a path through a member has read: whether it has read `now`, and the
/// state it answers from.
class _Path({bool? now, Set<String>? state}) {
  this : now = now ?? false, state = state ?? {};

  bool now;
  final Set<String> state;

  _Path copy() => _Path(now: now, state: {...state});

  // After either of two ways.
  void either(_Path a, _Path b) {
    now = a.now && b.now;
    state
      ..addAll(a.state)
      ..addAll(b.state);
  }
}

/// What a member does to the path that calls it.
typedef _Effect = ({bool now, Set<String> state, Set<String> missed});

class _Reads(final Map<Element, FunctionBody> bodies) {
  final Map<Element, _Effect> _effects = {};
  final Set<Element> _open = {};

  static const _Effect _none = (now: false, state: {}, missed: {});

  Set<String> missedBy(ExecutableElement member) =>
      effectOf(member.baseElement).missed;

  _Effect effectOf(Element member) {
    if (_effects[member] case final known?) return known;
    final body = bodies[member];
    if (body == null || !_open.add(member)) return _none;
    final walk = _Walk(this);
    body.accept(walk);
    walk.leave();
    _open.remove(member);
    return _effects[member] = (
      now: walk.returned && walk.nowOnAll,
      state: walk.all,
      missed: walk.missed,
    );
  }
}

/// Walks one body in the order it runs.
class _Walk(final _Reads reads) extends RecursiveAstVisitor<void> {
  _Path path = _Path();
  bool returned = false;
  bool nowOnAll = true;
  final Set<String> missed = {};
  final Set<String> all = {};

  void leave() {
    returned = true;
    nowOnAll = nowOnAll && path.now;
    all.addAll(path.state);
    if (!path.now) missed.addAll(path.state);
  }

  // Runs [ways] each from here, and goes on after whichever ran; a way that
  // returned or threw does not go on.
  void _oneOf(List<void Function()?> ways) {
    final from = path;
    _Path? after;
    for (final way in ways) {
      path = from.copy();
      _gone = false;
      way?.call();
      if (_gone) continue;
      after = after == null ? path : (_Path()..either(after, path));
    }
    _gone = after == null;
    path = after ?? _dead(from);
  }

  bool _gone = false;

  // What follows a return on every way never runs.
  _Path _dead(_Path from) => _Path(now: true);

  void _read(Element? element) {
    if (element == null) return;
    final member = element.baseElement;
    if (member is PropertyAccessorElement && member.isOriginVariable) {
      _field(member.variable);
      return;
    }
    if (member is! ExecutableElement) return;
    final owner = member.enclosingElement;
    if (owner is InterfaceElement) {
      if (member.name == 'now' && owner.name == 'Motion') {
        path.now = true;
        return;
      }
      if (_tracks(member)) return;
    }
    final effect = reads.effectOf(member);
    // A callee answers from what it read, whichever way it went.
    path.state.addAll(effect.state);
    if (effect.now) path.now = true;
  }

  // A member that tells the tracker of itself: what reads it follows it.
  bool _tracks(ExecutableElement member) {
    final body = reads.bodies[member];
    return body != null && body.toSource().contains('ReadTracker.read(this)');
  }

  void _field(PropertyInducingElement field) {
    final owner = field.enclosingElement;
    if (owner is! InterfaceElement || field.isStatic) return;
    if (!field.library.identifier.startsWith('package:')) return;
    final type = _of(field.type);
    final changes =
        !field.isFinal ||
        const {'List', 'Map', 'Set', 'Queue'}.contains(type?.name) &&
            field.isPrivate;
    if (!changes || field.isLate && field.isFinal) return;
    path.state.add('${owner.name}.${field.name}');
  }

  @override
  void visitReturnStatement(ReturnStatement node) {
    super.visitReturnStatement(node);
    leave();
    path = _dead(path);
    _gone = true;
  }

  @override
  void visitThrowExpression(ThrowExpression node) {
    super.visitThrowExpression(node);
    path = _dead(path);
    _gone = true;
  }

  @override
  void visitIfStatement(IfStatement node) {
    node.expression.accept(this);
    node.caseClause?.accept(this);
    _oneOf([
      () => node.thenStatement.accept(this),
      () => node.elseStatement?.accept(this),
    ]);
  }

  @override
  void visitIfElement(IfElement node) {
    node.expression.accept(this);
    node.caseClause?.accept(this);
    _oneOf([
      () => node.thenElement.accept(this),
      () => node.elseElement?.accept(this),
    ]);
  }

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    node.condition.accept(this);
    _oneOf([
      () => node.thenExpression.accept(this),
      () => node.elseExpression.accept(this),
    ]);
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    node.leftOperand.accept(this);
    if (const {
      TokenType.AMPERSAND_AMPERSAND,
      TokenType.BAR_BAR,
      TokenType.QUESTION_QUESTION,
    }.contains(node.operator.type)) {
      _oneOf([() => node.rightOperand.accept(this), null]);
    } else {
      node.rightOperand.accept(this);
      _read(node.element);
    }
  }

  @override
  void visitSwitchExpression(SwitchExpression node) {
    node.expression.accept(this);
    _oneOf([for (final each in node.cases) () => each.accept(this)]);
  }

  @override
  void visitSwitchStatement(SwitchStatement node) {
    node.expression.accept(this);
    _oneOf([for (final each in node.members) () => each.accept(this)]);
  }

  @override
  void visitForStatement(ForStatement node) {
    final parts = node.forLoopParts;
    if (parts is ForEachParts) parts.iterable.accept(this);
    _oneOf([
      () {
        if (parts is! ForEachParts) parts.accept(this);
        node.body.accept(this);
      },
      null,
    ]);
  }

  @override
  void visitForElement(ForElement node) {
    final parts = node.forLoopParts;
    if (parts is ForEachParts) parts.iterable.accept(this);
    _oneOf([
      () {
        if (parts is! ForEachParts) parts.accept(this);
        node.body.accept(this);
      },
      null,
    ]);
  }

  @override
  void visitWhileStatement(WhileStatement node) {
    node.condition.accept(this);
    _oneOf([() => node.body.accept(this), null]);
  }

  @override
  void visitAssertStatement(AssertStatement node) {}

  @override
  void visitFunctionExpression(FunctionExpression node) {
    // What a callback returns is not what the member does.
    final inner = _Walk(reads);
    node.body.accept(inner);
    inner.leave();
    _oneOf([() => path.state.addAll(inner.all), null]);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    node.target?.accept(this);
    void call() {
      node.argumentList.accept(this);
      _read(node.methodName.element);
      if (node.target == null) node.methodName.accept(this);
    }

    node.isNullAware ? _oneOf([call, null]) : call();
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    node.target?.accept(this);
    void read() => _read(node.propertyName.element);
    node.isNullAware ? _oneOf([read, null]) : read();
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    node.prefix.accept(this);
    _read(node.identifier.element);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) => _read(node.element);

  @override
  void visitPatternField(PatternField node) {
    _read(node.element);
    super.visitPatternField(node);
  }

  @override
  void visitNamedType(NamedType node) {}
}
