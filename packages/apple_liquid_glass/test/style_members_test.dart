import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every style has its merge, lerp, == and hashCode written by '
      'glass_style_generator', () {
    final header = RegExp(
      r'\nclass (\w+)(?:<[^>{]*>)? extends (\w+)(?:<[^>{]*>)?([^{]*)\{',
    );
    final classes = <String, (String, String)>{};
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      for (final match in header.allMatches(file.readAsStringSync())) {
        classes[match.group(1)!] = (match.group(2)!, match.group(3)!);
      }
    }
    bool isStyle(String name) {
      final supertype = classes[name]?.$1;
      return supertype == 'GlassStyle' ||
          (supertype != null && isStyle(supertype));
    }

    final styles = [
      for (final name in classes.keys)
        if (isStyle(name)) name,
    ];
    expect(styles.length, greaterThan(20));
    expect(
      [
        for (final name in styles)
          if (!classes[name]!.$2.contains('_\$$name')) name,
      ],
      isEmpty,
    );
  });
}
