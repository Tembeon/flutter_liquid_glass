import 'dart:convert';
import 'dart:io';

import 'package:api_listing/motion_reads.dart';
import 'package:test/test.dart';

const _kernel = '''
abstract class ReadTracker {
  static void read(Object source) {}
}

class MotionValue {
  double _at = 0;

  double get value {
    ReadTracker.read(this);
    return _at;
  }

  double valueAt(double t) => _at * t;
}

abstract class Motion {
  double _now = 0;

  double get now {
    ReadTracker.read(this);
    return _now;
  }

  bool get isSettled => false;
}
''';

// The members of a motion with [body] that are not followed.
Future<List<String>> _missed(String body) async {
  final root = Directory.systemTemp.createTempSync('motion_reads');
  addTearDown(() => root.deleteSync(recursive: true));
  void write(String path, String text) => File('${root.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(text);
  write(
    '.dart_tool/package_config.json',
    jsonEncode({
      'configVersion': 2,
      'packages': [
        {
          'name': 'app',
          'rootUri': '../',
          'packageUri': 'lib/',
          'languageVersion': '3.13',
        },
      ],
    }),
  );
  write('pubspec.yaml', 'name: app\nenvironment:\n  sdk: ^3.13.0\n');
  write('lib/kernel.dart', _kernel);
  write('lib/card.dart', "import 'kernel.dart';\n$body");
  return [
    for (final read in await unfollowedReads(root))
      if (!read.startsWith('Motion.')) read,
  ];
}

void main() {
  test('names what answers from a flag, a map or a helper over one', () async {
    expect(
      await _missed('''
class CardMotion extends Motion {
  bool _open = false;
  final _items = <String, bool>{};
  final value = MotionValue();

  bool get isOpen => _open;
  bool has(String id) => _items[id] ?? false;
  bool get _shown => _open;
  bool get isShown => _shown;
}

extension CardMotionInternal on CardMotion {
  bool get isShut => !_open;
}
'''),
      [
        'CardMotion.has: CardMotion._items',
        'CardMotion.isOpen: CardMotion._open',
        'CardMotion.isShown: CardMotion._open',
        'CardMotionInternal.isShut: CardMotion._open',
      ],
    );
  });

  test('names what reads the time on some of its ways alone', () async {
    expect(
      await _missed('''
class CardMotion extends Motion {
  bool _open = false;
  final value = MotionValue();

  double get early {
    if (!_open) return 0;
    return value.valueAt(now);
  }
  double get either => _open ? value.valueAt(now) : 0;
  double get part => _open ? value.value : 0;
}
'''),
      [
        'CardMotion.early: CardMotion._open',
        'CardMotion.either: CardMotion._open, MotionValue._at',
        'CardMotion.part: CardMotion._open',
      ],
    );
  });

  test('passes what reads the time on every way, commands, and what is '
      'asked at a time or by the clock', () async {
    expect(
      await _missed('''
T followed<T>(Motion motion, T state) {
  final _ = motion.now;
  return state;
}

class CardMotion extends Motion {
  bool _open = false;
  final int size = 3;
  final value = MotionValue();

  bool get isOpen => followed(this, _open);
  bool get isShown => isOpen && _open;
  double get first {
    final t = now;
    if (!_open) return 0;
    return value.valueAt(t);
  }
  double get drawn => value.value;
  double get now2 => value.valueAt(now);
  int get constant => size;
  bool openAt(double t) => _open;
  void open() => _open = true;
  @override
  bool get isSettled => !_open;
}
'''),
      isEmpty,
    );
  });
}
