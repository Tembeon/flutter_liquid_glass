/// Finds the fields a class leaves out where it lists its fields by hand.
library;

import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';

/// The members that list the fields of their class: one that leaves a field
/// out takes two values for equal, or loses what one was given. A `hashCode`
/// that does is still right.
const listingMembers = {'==', 'copyWith', 'lerp', 'merge'};

/// The fields the classes of the Dart files under [directory] leave out of a
/// member of [listingMembers], as `Class.member: field`.
///
/// A field counts as named where the member reads it through another member of
/// the class, such as a getter over it or a method the member compares by. A
/// generated file is its generator's to hold.
List<String> fieldsLeftOut(Directory directory) => [
  for (final file in directory.listSync(recursive: true))
    if (file is File &&
        file.path.endsWith('.dart') &&
        !file.path.endsWith('.g.dart'))
      ...fieldsLeftOutOf(file.readAsStringSync()),
]..sort();

/// The fields the classes of [source] leave out, as [fieldsLeftOut] lists
/// them.
List<String> fieldsLeftOutOf(String source) {
  final unit = parseString(
    content: source,
    featureSet: FeatureSet.latestLanguageVersion(),
    throwIfDiagnostics: false,
  ).unit;
  return [
    for (final declaration in unit.declarations)
      if (declaration is ClassDeclaration) ..._leftOutOf(declaration),
  ];
}

Iterable<String> _leftOutOf(ClassDeclaration declaration) sync* {
  final name = declaration.namePart.typeName.lexeme;
  final fields = _fieldsOf(declaration);
  if (fields.isEmpty) return;
  for (final member in declaration.body.members) {
    if (member is! MethodDeclaration ||
        !listingMembers.contains(member.name.lexeme)) {
      continue;
    }
    final named = _namedBy(member, declaration);
    for (final field in fields) {
      if (!named.contains(field)) yield '$name.${member.name.lexeme}: $field';
    }
  }
}

// The words of [member] and of the members of [declaration] it reads.
Set<String> _namedBy(MethodDeclaration member, ClassDeclaration declaration) {
  final bodies = {
    for (final other in declaration.body.members)
      if (other is MethodDeclaration) other.name.lexeme: other.body,
  };
  final named = <String>{};
  final open = [member.body];
  while (open.isNotEmpty) {
    for (final word in _identifiersOf(open.removeLast())) {
      if (named.add(word)) open.addAll([?bodies.remove(word)]);
    }
  }
  return named;
}

// What an instance of [declaration] is made of: the fields its primary
// constructor declares and those it is given, not what it works out itself.
List<String> _fieldsOf(ClassDeclaration declaration) => [
  if (declaration.namePart case PrimaryConstructorDeclaration(
    :final formalParameters,
  ))
    for (final parameter in formalParameters.parameters)
      if (_declares(parameter)) parameter.name!.lexeme,
  for (final member in declaration.body.members)
    if (member is FieldDeclaration && !member.isStatic)
      for (final variable in member.fields.variables)
        if (variable.initializer == null) variable.name.lexeme,
];

bool _declares(FormalParameter parameter) => _identifiersOf(
  parameter,
  until: parameter.name,
).intersection(const {'final', 'var'}).isNotEmpty;

// The words of [node], up to [until].
Set<String> _identifiersOf(AstNode node, {Token? until}) {
  final words = <String>{};
  for (Token? token = node.beginToken; token != null; token = token.next) {
    if (identical(token, until)) break;
    if (token.type == TokenType.IDENTIFIER || token.isKeyword) {
      words.add(token.lexeme);
    }
    if (identical(token, node.endToken)) break;
  }
  return words;
}
