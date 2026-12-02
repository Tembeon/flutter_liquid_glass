/// The names the motion engine's libraries export, read from the API
/// listing: every declaration shown under a
/// `package:apple_liquid_glass/kinesis` library, in full or by reference.
///
/// The rules about the glass library's own API leave them out: the engine's
/// API is springs and input, by design.
Set<String> kinesisNames(Iterable<String> lines) {
  final names = <String>{};
  var inKinesis = false;
  for (final line in lines) {
    if (line.startsWith('# package:')) {
      inKinesis = line.startsWith('# package:apple_liquid_glass/kinesis');
      continue;
    }
    if (!inKinesis || line.startsWith(' ')) continue;
    final declared = _declaration.firstMatch(line);
    if (declared != null) names.add(declared.group(1)!);
  }
  return names;
}

final _declaration = RegExp(
  r'^(?:(?:abstract|final|sealed|base|interface|mixin)\s+)*'
  r'(?:class|mixin|enum|extension type|extension|typedef|function)\s+(\w+)',
);
