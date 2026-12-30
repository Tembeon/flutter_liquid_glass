/// The switch for Flutter GPU, in the file each platform reads it from.
library;

/// A platform whose folder in an app holds a switch for Flutter GPU.
///
/// Flutter leaves Flutter GPU off, and without it no glass is full glass: it
/// draws flat, or as the app's fallback does. The web has no switch, and no
/// full glass either.
enum GpuPlatform({
  /// The file that holds the switch, from the app's root.
  required final String file,

  /// The lines that turn Flutter GPU on, as a person adds them.
  required final String lines,

  /// Where [lines] go.
  required final String place,

  /// Matches the switch up to its value, which is the first group.
  required final String _setting,

  /// The value that is on.
  required final String _on,

  /// Matches what the switch goes after or, in XML, before.
  required final String _anchor,

  /// What to add at the anchor.
  required final String Function(Match anchor) _added,
}) {
  /// An iPhone or an iPad.
  ios(
    file: 'ios/Runner/Info.plist',
    lines: _plistLines,
    place: _plistPlace,
    setting: _plistSetting,
    on: 'true',
    anchor: _plistAnchor,
    added: _addedToPlist,
  ),

  /// A Mac.
  macos(
    file: 'macos/Runner/Info.plist',
    lines: _plistLines,
    place: _plistPlace,
    setting: _plistSetting,
    on: 'true',
    anchor: _plistAnchor,
    added: _addedToPlist,
  ),

  /// An Android device.
  android(
    file: 'android/app/src/main/AndroidManifest.xml',
    lines:
        '<meta-data\n'
        '    android:name="$_androidName"\n'
        '    android:value="true" />',
    place: 'inside <application>',
    setting:
        '<meta-data(?=[^>]*"$_androidName")[^>]*\\bandroid:value\\s*=\\s*'
        '"([^"]*)(?=")',
    on: 'true',
    anchor: r'([ \t]*)</application>',
    added: _addedToManifest,
  ),

  /// Windows.
  windows(
    file: 'windows/runner/main.cpp',
    lines: 'project.set_enable_flutter_gpu(true);',
    place: 'right after the flutter::DartProject is made',
    setting: r'\.set_enable_flutter_gpu\s*\(\s*(\w+)(?=\s*\))',
    on: 'true',
    anchor: r'([ \t]*)flutter::DartProject\s+(\w+)\s*\([^;]*\)\s*;',
    added: _addedToMain,
  ),

  /// Linux.
  linux(
    file: 'linux/runner/my_application.cc',
    lines: 'fl_dart_project_set_enable_flutter_gpu(project, TRUE);',
    place: 'right after fl_dart_project_new()',
    setting: r'_set_enable_flutter_gpu\s*\(\s*\w+\s*,\s*(\w+)(?=\s*\))',
    on: 'TRUE',
    anchor:
        r'([ \t]*)\S*FlDartProject\S*\s+(\w+)\s*=\s*fl_dart_project_new\(\);',
    added: _addedToApplication,
  );

  static const _androidName = 'io.flutter.embedding.android.EnableFlutterGPU';
  static const _androidImpeller = 'io.flutter.embedding.android.EnableImpeller';

  static const _plistLines = '<key>FLTEnableFlutterGPU</key>\n<true/>';
  static const _plistPlace = 'inside the outermost <dict>';
  static const _plistSetting =
      r'<key>FLTEnableFlutterGPU</key>\s*<(\w+)(?=\s*/>)';
  static const _plistAnchor = r'</dict>\s*</plist>';

  static String _addedToPlist(Match anchor) =>
      '\t<key>FLTEnableFlutterGPU</key>\n\t<true/>\n';

  static String _addedToManifest(Match anchor) {
    final indent = '${anchor[1]}    ';
    return '$indent<meta-data\n'
        '$indent    android:name="$_androidName"\n'
        '$indent    android:value="true" />\n';
  }

  static String _addedToMain(Match anchor) =>
      '\n${anchor[1]}${anchor[2]}.set_enable_flutter_gpu(true);';

  static String _addedToApplication(Match anchor) =>
      '\n${anchor[1]}fl_dart_project_set_enable_flutter_gpu('
      '${anchor[2]}, TRUE);';

  bool get _isXml => switch (this) {
    ios || macos || android => true,
    windows || linux => false,
  };

  /// The setting in [source], the text of [file], that turns Impeller off,
  /// which full glass draws with, or null for none.
  ///
  /// Only Android and macOS are asked: an iPhone has no other renderer.
  String? impellerOffIn(String source) {
    final setting = switch (this) {
      android =>
        '<meta-data(?=[^>]*"$_androidImpeller")'
            r'(?=[^>]*\bandroid:value\s*=\s*"false")',
      macos => r'<key>FLTEnableImpeller</key>\s*<false\s*/>',
      ios || windows || linux => null,
    };
    if (setting == null) return null;
    if (!RegExp(setting).hasMatch(_withoutComments(source))) return null;
    return this == android ? _androidImpeller : 'FLTEnableImpeller';
  }

  /// Whether [source], the text of [file], turns Flutter GPU on.
  bool isOnIn(String source) => _valueIn(_withoutComments(source))?[1] == _on;

  /// [source] with Flutter GPU turned on and nothing else changed, or null
  /// where it does not look like the [file] Flutter makes.
  String? turnedOnIn(String source) {
    final code = _withoutComments(source);
    if (_valueIn(code) case final value?) {
      return source.replaceRange(
        value.end - value[1]!.length,
        value.end,
        _on,
      );
    }
    final anchor = RegExp(_anchor).allMatches(code).lastOrNull;
    if (anchor == null) return null;
    final at = _isXml ? anchor.start : anchor.end;
    final newLine = source.contains('\r\n') ? '\r\n' : '\n';
    return source.replaceRange(
      at,
      at,
      _added(anchor).replaceAll('\n', newLine),
    );
  }

  Match? _valueIn(String code) => RegExp(_setting).firstMatch(code);

  /// [source] with spaces for its comments, so that every place in it stays
  /// where it was.
  String _withoutComments(String source) => source.replaceAllMapped(
    RegExp(_isXml ? '<!--.*?-->' : r'//[^\n]*|/\*.*?\*/', dotAll: true),
    (comment) => ' ' * comment[0]!.length,
  );
}
