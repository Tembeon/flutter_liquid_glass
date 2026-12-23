/// The `doctor` command: whether an app has what its glass needs. A missing
/// step fails nowhere, the app draws a simpler glass, so something has to ask.
library;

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

  var problems = 0;
  void tell(Finding finding) {
    if (!finding.isFine) problems++;
    out.writeln('[${finding.isFine ? '✓' : '!'}] ${finding.says}');
    if (finding.todo case final todo?) {
      out.writeln('    ${todo.replaceAll('\n', '\n    ')}');
    }
  }

  [
    for (final platform in GpuPlatform.values)
      if (Directory('${app.path}/${platform.name}').existsSync())
        _gpuFinding(platform, app, fixes: fixes),
    ..._sourceFindings(app),
  ].forEach(tell);
  out.writeln(
    problems == 0
        ? '\nNothing is missing. If glass still looks like a plain blur, the '
              'device draws no\nliquid glass: the iOS Simulator, the web, an '
              'iPhone before the A13, or Android\nwithout Vulkan.'
        : '\n$problems missing. Each step in full: '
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
}) {
  /// Creates a finding; without a [todo] all is well.
  this;

  /// Whether nothing is missing.
  bool get isFine => todo == null;
}

File _file(Directory app, String path) => File('${app.path}/$path');

Finding _gpuFinding(
  GpuPlatform platform,
  Directory app, {
  required bool fixes,
}) {
  final GpuPlatform(:name, file: path, :lines, :place) = platform;
  final file = _file(app, path);
  if (!file.existsSync()) {
    return Finding(
      '$name: $path is not there, so Flutter GPU was not checked.',
      todo: 'Add this where the runner is set up:\n$lines',
    );
  }
  final source = file.readAsStringSync();
  if (platform.isOnIn(source)) return Finding('$name: Flutter GPU is on.');
  final fixed = fixes ? platform.turnedOnIn(source) : null;
  if (fixed != null) {
    file.writeAsStringSync(fixed);
    return Finding(
      '$name: Flutter GPU is on now, in $path. Stop the app and build it '
      'again.',
    );
  }
  return Finding(
    '$name: Flutter GPU is off, so every glass is fake glass.',
    todo:
        '${fixes ? 'It could not be added here. ' : ''}'
        'Add this to $path, $place:\n$lines',
  );
}

String _withoutComments(String source) => source
    .replaceAll(RegExp('<!--.*?-->', dotAll: true), '')
    .replaceAll(RegExp('^ *//.*', multiLine: true), '');

/// What the Dart code of [app] says: it is read as text, so what it finds
/// missing may be in a package of the app's own.
List<Finding> _sourceFindings(Directory app) {
  final lib = Directory('${app.path}/lib');
  if (!lib.existsSync()) return const [];
  final code = [
    for (final file in lib.listSync(recursive: true))
      if (file is File && file.path.endsWith('.dart'))
        _withoutComments(file.readAsStringSync()),
  ].join('\n');
  bool has(String pattern) => RegExp(pattern).hasMatch(code);
  final pubspec = _file(app, 'pubspec.yaml').readAsStringSync();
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
    else
      const Finding('A GlassScope is there.'),
    if (hasApp || has(r'\bprecache(?:Liquid)?Glass\('))
      const Finding('The shaders load before the first frame.')
    else
      const Finding(
        'No precacheGlass() in lib/: the first glass is fake for a frame or '
        'two.',
        todo:
            'In main, before runApp:\n'
            'WidgetsFlutterBinding.ensureInitialized();\n'
            'await precacheGlass();',
      ),
    if (has(r'\bshowGlassToast\(') && !hasApp && !has(r'\bGlassToaster\('))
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
  ];
}
