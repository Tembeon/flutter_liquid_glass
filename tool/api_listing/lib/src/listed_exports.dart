import 'package:api_listing/src/listed.dart';

/// What each public library of a listing exports, and which types its
/// signatures name that it does not.
final class ListedExports {
  /// Reads [listing], the declarations of a package's API, whose signatures
  /// also name what [dependency], another package's, declares.
  factory ListedExports(
    List<ListedDeclaration> listing, {
    List<ListedDeclaration> dependency = const [],
  }) {
    final declared = <String, ListedDeclaration>{};
    final types = <String>{};
    final closed = <String>{};
    final subtypes = <String, Set<String>>{};
    for (final declaration in [...dependency, ...listing]) {
      final name = declaration.name;
      if (declaration.byReference || name == null) continue;
      if (_typeKinds.contains(declaration.kind)) types.add(name);
      if (_closedHeader.hasMatch(declaration.header)) closed.add(name);
      for (final supertype in [
        ?declaration.superclass,
        ...?_implements
            .firstMatch(declaration.header)
            ?.group(1)
            ?.split(',')
            .map((type) => type.trim().split('<').first),
      ]) {
        (subtypes[supertype] ??= {}).add(name);
      }
    }
    final exported = <String, Set<String>>{};
    for (final declaration in listing) {
      final names = exported[declaration.library] ??= {};
      if (declaration.header.startsWith('re-exported from')) {
        names.addAll(declaration.lines.map((line) => line.trim()));
      } else if (declaration.declares case final name?) {
        names.add(name);
        if (!declaration.byReference) declared[name] = declaration;
      }
    }
    return ListedExports._(exported, declared, types, closed, subtypes);
  }

  const ListedExports._(
    this.byLibrary,
    this._declared,
    this._types,
    this._closed,
    this._subtypes,
  );

  /// The names each library exports, by the library.
  final Map<String, Set<String>> byLibrary;

  final Map<String, ListedDeclaration> _declared;
  final Set<String> _types;
  final Set<String> _closed;
  final Map<String, Set<String>> _subtypes;

  /// The library that lists [name] in full, or null for a name of the
  /// dependency.
  String? libraryOf(String name) => _declared[name]?.library;

  /// The types that the signatures of [owners] name and [names] lacks, each
  /// with who names it, and the subtypes of a type that only its package
  /// extends, but for what [but] says of a name.
  Map<String, Set<String>> missingFrom(
    Set<String> names, {
    required Set<String> owners,
    bool Function(String subtype)? but,
  }) {
    final namedBy = <String, Set<String>>{};
    for (final name in owners) {
      final declaration = _declared[name];
      if (declaration == null) continue;
      for (final line in [declaration.header, ...declaration.lines]) {
        if (line.trimLeft().startsWith('overrides:')) continue;
        for (final match in _word.allMatches(line)) {
          final type = match.group(0)!;
          if (_types.contains(type) && !names.contains(type)) {
            (namedBy[type] ??= {}).add(name);
          }
        }
      }
    }
    final pending = [...names, ...namedBy.keys];
    while (pending.isNotEmpty) {
      final type = pending.removeLast();
      if (!_closed.contains(type)) continue;
      for (final subtype in _subtypes[type] ?? const <String>{}) {
        if (names.contains(subtype) ||
            namedBy.containsKey(subtype) ||
            (but?.call(subtype) ?? false)) {
          continue;
        }
        namedBy[subtype] = {'$type, which nobody else extends'};
        pending.add(subtype);
      }
    }
    return namedBy;
  }
}

const _typeKinds = {'class', 'mixin', 'enum', 'extension type', 'typedef'};

final _closedHeader = RegExp('^(?:sealed|abstract final) ');

final _implements = RegExp(r'\bimplements ([^{]+)');

final _word = RegExp(r'\b[A-Z]\w*');
