/// The `doctor` command: whether an app has what its glass needs. A missing
/// step fails nowhere, the app draws a simpler glass, so something has to ask.
library;

import 'dart:convert';
import 'dart:io';

import 'package:apple_liquid_glass/src/docs/gpu_platform.dart';

const _usage = '''
Checks that the app in this folder is set up for apple_liquid_glass.

  dart run apple_liquid_glass:doctor [--fix]

  --fix   turns Flutter GPU on in each platform folder that has it off; it
          changes nothing else''';

/// What an answer tells the shell.
const _fine = 0;
const _missing = 1;
const _misused = 64;

/// Checks the [app] and writes what it finds to [out]; returns the exit code.
int runDoctor(
  List<String> arguments, {
  required Directory app,
  required StringSink out,
}) {
  if (arguments.contains('--help') || arguments.contains('-h')) {
    out.writeln(_usage);
    return _fine;
  }
  final fixes = arguments.contains('--fix');
  if (arguments.any((argument) => argument != '--fix')) {
    out.writeln(_usage);
    return _misused;
  }
  if (!_file(app, 'pubspec.yaml').existsSync()) {
    out.writeln('There is no pubspec.yaml here. Run it in the root of an app.');
    return _misused;
  }
  final platforms = [
    for (final platform in GpuPlatform.values)
      if (Directory('${app.path}/${platform.name}').existsSync()) platform,
  ];
  if (platforms.isEmpty && !Directory('${app.path}/lib').existsSync()) {
    out.writeln(
      'There is no app here, only a pubspec.yaml, as in the root of a '
      'workspace. Run it\nin the root of an app.',
    );
    return _misused;
  }

  var problems = 0;
  var isFixable = false;
  void tell(Finding finding) {
    if (!finding.isFine) problems++;
    isFixable |= finding.isFixable;
    out.writeln('[${finding.isFine ? '✓' : '!'}] ${finding.says}');
    if (finding.todo case final todo?) {
      out.writeln('    ${todo.replaceAll('\n', '\n    ')}');
    }
  }

  [
    for (final platform in platforms)
      ..._platformFindings(platform, app, fixes: fixes),
    if (_isModule(app)) _hostFinding,
    ..._sourceFindings(app),
  ].forEach(tell);
  out.writeln(
    problems == 0
        ? '\nNothing is missing. If glass still looks like a plain blur, the '
              'device draws no\nliquid glass: the iOS Simulator, the web, an '
              'iPhone before the A13, or Android\nwithout Vulkan.'
        : '\n$problems missing. '
              '${isFixable ? 'To turn Flutter GPU on: '
                        'dart run apple_liquid_glass:doctor --fix\n' : ''}'
              'Each step in full: '
              'dart run apple_liquid_glass:docs show guide/install',
  );
  return problems == 0 ? _fine : _missing;
}

/// One thing the doctor looked at.
final class const Finding(
  /// What it found.
  final String says, {

  /// How to put it right, or null where it is.
  final String? todo,

  /// Whether `--fix` puts it right.
  final bool isFixable = false,
}) {
  /// Creates a finding; without a [todo] all is well.
  this;

  /// Whether nothing is missing.
  bool get isFine => todo == null;
}

File _file(Directory app, String path) => File('${app.path}/$path');

// Flutter's files are UTF-8; null for one that is not, as a binary Info.plist.
String? _textOf(File file) {
  try {
    return utf8.decode(file.readAsBytesSync());
  } on FormatException {
    return null;
  }
}

/// Whether [app] is a module, which the app of a team's own hosts.
bool _isModule(Directory app) => RegExp(
  r'^\s+module:\s*(?:#.*)?$',
  multiLine: true,
).hasMatch(_pubspecOf(app));

String _pubspecOf(Directory app) => utf8.decode(
  _file(app, 'pubspec.yaml').readAsBytesSync(),
  allowMalformed: true,
);

/// A module's own runners are made anew by Flutter: the switches belong to the
/// app that hosts it, which is not here.
final _hostFinding = Finding(
  'This is a module: Flutter GPU was not checked in the app that hosts it.',
  todo:
      "Add this to the host's Info.plist, ${GpuPlatform.ios.place}:\n"
      '${GpuPlatform.ios.lines}\n'
      'and this to its AndroidManifest.xml, ${GpuPlatform.android.place}:\n'
      '${GpuPlatform.android.lines}',
);

List<Finding> _platformFindings(
  GpuPlatform platform,
  Directory app, {
  required bool fixes,
}) {
  final GpuPlatform(:name, file: path, :lines, :place) = platform;
  final file = _file(app, path);
  final source = file.existsSync() ? _textOf(file) : null;
  if (source == null) {
    return [
      Finding(
        '$name: $path is not ${file.existsSync() ? 'plain text' : 'there'}, so '
        'Flutter GPU was not checked.',
        todo: 'Add this where the runner is set up:\n$lines',
      ),
    ];
  }
  final impellerOff = platform.impellerOffIn(source);
  return [
    _gpuFinding(platform, file, source, fixes: fixes),
    if (impellerOff != null)
      Finding(
        '$name: Impeller is off, and liquid glass draws with nothing else.',
        todo: 'Take $impellerOff out of $path.',
      ),
  ];
}

Finding _gpuFinding(
  GpuPlatform platform,
  File file,
  String source, {
  required bool fixes,
}) {
  final GpuPlatform(:name, file: path, :lines, :place) = platform;
  if (platform.isOnIn(source)) return Finding('$name: Flutter GPU is on.');
  final fixed = platform.turnedOnIn(source);
  if (fixes && fixed != null) {
    file.writeAsStringSync(fixed);
    return Finding(
      '$name: Flutter GPU is on now, in $path. Stop the app and build it '
      'again.',
    );
  }
  return Finding(
    '$name: Flutter GPU is off, so no glass is full glass.',
    todo:
        '${fixes ? 'It could not be added here. ' : ''}'
        'Add this to $path, $place:\n$lines',
    isFixable: fixed != null && !fixes,
  );
}

/// The package whose delegates Flutter's gen-l10n writes into the app's
/// localizations while its `MaterialApp` or `CupertinoApp` is still that of
/// `package:flutter`, which knows no delegate of the package; null where the
/// two agree. The generator goes by the names in pubspec.yaml alone.
String? _strayUiPackage(
  Directory app, {
  required String code,
  required String pubspec,
}) {
  bool names(String pattern) =>
      RegExp(pattern, multiLine: true).hasMatch(pubspec);
  final generates =
      _file(app, 'l10n.yaml').existsSync() || names(r'^\s+generate:\s*true\b');
  final isOnFlutters =
      RegExp(r'\b(?:Material|Cupertino)App(?:\.router)?\(').hasMatch(code) &&
      RegExp(
        r'''import\s+['"]package:flutter/(?:material|cupertino)\.dart''',
      ).hasMatch(code);
  if (!generates || !isOnFlutters) return null;
  // The generator's own order.
  for (final package in const ['material_ui', 'cupertino_ui']) {
    if (names('^\\s+$package:')) return package;
  }
  return null;
}

String _withoutComments(String source) => source
    .replaceAll(RegExp('<!--.*?-->', dotAll: true), '')
    .replaceAll(RegExp('^ *//.*', multiLine: true), '');

// A scope given to runApp, or right around an app.
const _scopeAboveApp =
    r'\brunApp\(\s*(?:const\s+)?GlassScope\('
    r'|\bGlassScope\(\s*child:\s*(?:const\s+)?'
    r'(?:GlassToaster\(\s*child:\s*)?(?:Material|Cupertino|Widgets)App\b';

const _scopeInBuilder =
    r'\bbuilder:\s*\([^)]*\)\s*=>\s*(?:const\s+)?GlassScope\(';

/// What the Dart code of [app] says: it is read as text, so what it finds
/// missing may be in a package of the app's own.
List<Finding> _sourceFindings(Directory app) {
  final lib = Directory('${app.path}/lib');
  if (!lib.existsSync()) return const [];
  final code = [
    for (final file in lib.listSync(recursive: true))
      if (file is File && file.path.endsWith('.dart'))
        _withoutComments(
          utf8.decode(file.readAsBytesSync(), allowMalformed: true),
        ),
  ].join('\n');
  bool has(String pattern) => RegExp(pattern).hasMatch(code);
  final pubspec = _pubspecOf(app);
  // A GlassApp has the scope and the toaster and waits for the shaders.
  final hasApp = has(r'\bGlassApp(?:\.router)?\(');
  return [
    if (hasApp)
      const Finding('A GlassApp is there, with its scope.')
    else if (!has(r'\bGlassScope\('))
      const Finding(
        'No GlassScope in lib/: glass draws flat, a plain fill.',
        todo:
            'Make the app a GlassApp, which has one, or put one above the '
            'navigator, in the\nbuilder of a MaterialApp or a CupertinoApp:\n'
            'builder: (context, child) => GlassScope(child: child!),',
      )
    else if (has(r'\bhome:\s*(?:const\s+)?GlassScope\('))
      const Finding(
        'The GlassScope is around home: pages pushed after it draw flat.',
        todo:
            'Move it into the builder of the app, above the navigator:\n'
            'builder: (context, child) => GlassScope(child: child!),',
      )
    else if (has(_scopeAboveApp) && !has(_scopeInBuilder))
      const Finding(
        'The GlassScope looks to be around the app: what the app sets for its '
        'pages comes\n    after it, under a MaterialApp red plain text on '
        'glass pages.',
        todo:
            'Move it into the builder of the app, above the navigator:\n'
            'builder: (context, child) => GlassScope(child: child!),',
      )
    else
      const Finding('A GlassScope is there.'),
    if (hasApp || has(r'\bprecache(?:Liquid)?Glass\('))
      const Finding('The shaders load before the first frame.')
    else
      const Finding(
        'No precacheGlass() in lib/: the first glass is flat for a frame or '
        'two.',
        todo:
            'A GlassApp does it by itself. Another app does it in main, before '
            'runApp:\n'
            'WidgetsFlutterBinding.ensureInitialized();\n'
            'await precacheGlass();',
      ),
    if (has(r'\bshowGlassToast\(') &&
        !hasApp &&
        !has(r'\b(?:Raw)?GlassToaster\('))
      const Finding(
        'showGlassToast is called and no GlassToaster is in lib/: it throws.',
        todo:
            'Put one right under the scope:\n'
            'GlassScope(child: GlassToaster(child: child!))',
      ),
    if (has(r'\bCupertinoIcons\.') &&
        !RegExp(r'^\s+cupertino_icons:', multiLine: true).hasMatch(pubspec))
      const Finding(
        'CupertinoIcons are used without their font: they draw as boxes.',
        todo: 'flutter pub add cupertino_icons',
      ),
    if (_strayUiPackage(app, code: code, pubspec: pubspec) case final package?)
      Finding(
        'pubspec.yaml names $package, and the app is on '
        "Flutter's own library: gen-l10n takes\n    the delegates of $package, "
        'and in a language other than English the app throws.',
        todo:
            'Take $package out, and CupertinoIcons from '
            'package:flutter/cupertino.dart.\n'
            'Or move every import of the app to material_ui and cupertino_ui.',
      ),
  ];
}
