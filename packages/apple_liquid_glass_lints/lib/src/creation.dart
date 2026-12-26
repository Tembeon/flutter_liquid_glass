import 'package:analyzer/dart/ast/ast.dart';

/// What the rules read off a constructor call.
extension Creation on InstanceCreationExpression {
  /// The name of the class it makes.
  String? get madeName => constructorName.element?.enclosingElement.name;

  /// Whether that class is one of [package].
  bool isFrom(String package) =>
      constructorName.element?.library.uri.toString().startsWith(
        'package:$package/',
      ) ??
      false;

  /// The value given for the parameter [name], or null.
  Expression? argument(String name) {
    for (final argument in argumentList.arguments) {
      if (argument is NamedArgument && argument.name.lexeme == name) {
        return argument.argumentExpression;
      }
    }
    return null;
  }
}
