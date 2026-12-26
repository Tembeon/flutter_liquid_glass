import 'dart:io';

import 'package:api_listing/listed_fields.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every class of the package names all its fields where it lists them '
      'by hand', () {
    expect(fieldsLeftOut(Directory('lib')), isEmpty);
  });
}
