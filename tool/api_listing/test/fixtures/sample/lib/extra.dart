import 'package:flutter/widgets.dart';

export 'src/impl.dart' show Mode;

class Extra {
  Extra.named();

  static const int limit = 3;

  set value(int value) {}
}

abstract interface class Port {
  int get size;

  set size(int value);

  void close();
}

class Pair(final int left, {final String? name});

class Panel extends StatefulWidget {}

mixin Paneled<T extends Panel> on State<T> {}

final class Value {}
