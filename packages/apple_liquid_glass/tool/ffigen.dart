import 'dart:io';

import 'package:ffigen/ffigen.dart';
import 'package:logging/logging.dart';

const _members = <String, Set<String>>{
  'UIViewController': {'view'},
  'UIView': {
    'bounds',
    'safeAreaInsets',
    'traitCollection',
    'effectiveUserInterfaceLayoutDirection',
    'reservedRegionsOfKind:options:',
  },
  'UITraitCollection': {
    'userInterfaceIdiom',
    'horizontalSizeClass',
    'verticalSizeClass',
    'verticalBarEdge',
  },
  'UIHingeInteraction': {'alloc', 'initWithUpdateHandler:'},
  'UIHingeInteractionUpdate': {'hinge'},
  'UIHinge': {'status'},
  'UIViewReservedRegion': {'frame', 'isActive'},
  'UIViewReservedRegionKind': {'occlusionRegionKind', 'divisionRegionKind'},
};

/// The library hook/build.dart compiles from src/ for iOS and macOS.
const _appleAsset = 'apple_liquid_glass.dylib';

/// The Win32 functions each system library gives the Windows reader, and the
/// constants they take.
const _windows = <String, Set<String>>{
  'user32': {'SystemParametersInfoW', 'SPI_GETCLIENTAREAANIMATION'},
  'advapi32': {
    'RegGetValueW',
    'RRF_RT_REG_DWORD',
    'ERROR_SUCCESS',
    'ERROR_FILE_NOT_FOUND',
  },
};

String? _classOf(Object parent) => switch (parent) {
  ObjCInterface(:final name) => name,
  ObjCCategory(:final interface) => interface.name,
  _ => null,
};

Future<void> main() async {
  final root = Platform.script.resolve('../');
  Logger.root
    ..level = Level.SEVERE
    ..onRecord.listen((record) => stderr.writeln(record.message));
  await _generate(
    root,
    entryPoint: Uri.file(
      '$iosSdkPath/System/Library/Frameworks/UIKit.framework/Headers/UIKit.h',
    ),
    compilerOptions: _iOS(),
    bindings: 'lib/src/foundation/uikit.g.dart',
    objectiveCFile: 'src/ios/uikit.g.m',
    asset: _appleAsset,
    visitor: Visitor(
      objCInterface: (node) {
        node.includeCategories = false;
        if (_members.containsKey(node.name)) node.isIncluded = true;
      },
      objCCategory: (node) {
        final members = _members[node.interface.name];
        node.isIncluded =
            members != null &&
            node.methods.any((method) => members.contains(method.selector));
      },
      objCMethod: (node) {
        final members = _members[_classOf(node.parent)];
        if (members == null || !members.contains(node.selector)) {
          node.isIncluded = false;
        }
      },
      enumClass: (node) {
        node.style = EnumStyle.intConstants;
        node.silenceWarning = true;
      },
    ),
  );
  await generatePlatformBindings(root);
  final mingw = _mingwIncludeDirectory();
  final windows = [
    '-nostdinc',
    '-isystem',
    _clangIncludeDirectory(),
    '-isystem',
    mingw,
    '-target',
    'x86_64-w64-mingw32',
  ];
  for (final MapEntry(key: library, value: names) in _windows.entries) {
    await _generate(
      root,
      entryPoint: Uri.file('$mingw/windows.h'),
      compilerOptions: windows,
      bindings: 'lib/src/foundation/$library.g.dart',
      asset: '$library.dll',
      visitor: Visitor(
        func: (node) {
          if (names.contains(node.originalName)) node.isIncluded = true;
        },
        macroConstant: (node) {
          if (names.contains(node.originalName)) node.isIncluded = true;
        },
      ),
    );
  }
}

/// Writes the bindings of src/glass_platform.h under [root]: the package's
/// folder, or a folder that mirrors its src/ and lib/, where
/// test/platform_bindings_test.dart compares them.
Future<void> generatePlatformBindings(Uri root) => _generate(
  root,
  entryPoint: root.resolve('src/glass_platform.h'),
  compilerOptions: _iOS(),
  bindings: 'lib/src/foundation/platform.g.dart',
  objectiveCFile: 'src/platform.g.m',
  asset: _appleAsset,
  visitor: Visitor(
    func: (node) {
      if (node.originalName.startsWith('glass_')) node.isIncluded = true;
    },
    struct: (node) {
      if (node.originalName.startsWith('Glass')) node.isIncluded = true;
    },
    // NS_ENUM gives each enum its integer type, which ffigen's warning says
    // a C compiler may otherwise choose.
    enumClass: (node) {
      if (node.originalName.startsWith('GlassNative')) {
        node.isIncluded = true;
        node.silenceWarning = true;
      }
    },
  ),
);

List<String> _iOS() => [
  '-isysroot',
  iosSdkPath,
  '-isystem',
  _clangIncludeDirectory(),
  '-target',
  'arm64-apple-ios13.0',
];

// The libclang ffigen loads does not find its own headers, such as
// stdarg.h, without them named.
String _clangIncludeDirectory() {
  final resources =
      (Process.runSync('xcrun', ['clang', '-print-resource-dir']).stdout
              as String)
          .trim();
  return '$resources/include';
}

// The Windows headers are mingw-w64's (`brew install mingw-w64`). Its x86-64
// headers serve arm64 Windows too: the bindings keep the C types, which
// dart:ffi sizes for the ABI it runs on.
String _mingwIncludeDirectory() {
  final prefix =
      (Process.runSync('brew', ['--prefix', 'mingw-w64']).stdout as String)
          .trim();
  return '$prefix/toolchain-x86_64/x86_64-w64-mingw32/include';
}

Future<void> _generate(
  Uri root, {
  required Uri entryPoint,
  required List<String> compilerOptions,
  required String bindings,
  required String asset,
  required Visitor visitor,
  String? objectiveCFile,
}) async {
  await FfiGenerator(
    input: Input(
      entryPoints: [entryPoint],
      compilerOptions: compilerOptions,
    ),
    objectiveC: objectiveCFile == null ? null : const ObjectiveC(),
    visitors: [visitor],
    output: Output(
      dart: DartOutput(path: root.resolve(bindings)),
      objectiveCFile: objectiveCFile == null
          ? null
          : root.resolve(objectiveCFile),
      commentType: const CommentType.none(),
      style: NativeExternalBindings(
        assetId: 'package:apple_liquid_glass/$asset',
      ),
    ),
  ).generate(logger: Logger.root);
  // analysis_options.yaml excludes the bindings, so ffigen's line that turns
  // the lints off goes.
  final file = File.fromUri(root.resolve(bindings));
  final lines = file.readAsLinesSync().where(
    (line) => !line.startsWith('// ignore_for_file:'),
  );
  file.writeAsStringSync('${lines.join('\n')}\n');
}
