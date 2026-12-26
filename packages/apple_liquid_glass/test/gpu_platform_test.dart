import 'package:apple_liquid_glass/src/docs/gpu_platform.dart';
import 'package:flutter_test/flutter_test.dart';

/// What `flutter create` writes, down to the lines around the switch.
const _made = {
  GpuPlatform.ios: _plist,
  GpuPlatform.macos: _plist,
  GpuPlatform.android: '''
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <application
        android:label="garden">
        <activity android:name=".MainActivity">
            <meta-data
              android:name="io.flutter.embedding.android.NormalTheme"
              android:resource="@style/NormalTheme"
              />
        </activity>
        <meta-data
            android:name="flutterEmbedding"
            android:value="2" />
    </application>
</manifest>
''',
  GpuPlatform.windows: '''
  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();
''',
  GpuPlatform.linux: '''
  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);
''',
};

const _plist = '''
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>UIApplicationSceneManifest</key>
	<dict>
		<key>UIApplicationSupportsMultipleScenes</key>
		<false/>
	</dict>
</dict>
</plist>
''';

/// What the switch turned on adds to [_made].
const _added = {
  GpuPlatform.ios: _plistAdded,
  GpuPlatform.macos: _plistAdded,
  GpuPlatform.android: '''
        <meta-data
            android:name="io.flutter.embedding.android.EnableFlutterGPU"
            android:value="true" />
    </application>
''',
  GpuPlatform.windows: '''
  flutter::DartProject project(L"data");
  project.set_enable_flutter_gpu(true);
''',
  GpuPlatform.linux: '''
  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_enable_flutter_gpu(project, TRUE);
''',
};

const _plistAdded = '''
	</dict>
	<key>FLTEnableFlutterGPU</key>
	<true/>
</dict>
</plist>
''';

/// The switch, off.
const _off = {
  GpuPlatform.ios: '<key>FLTEnableFlutterGPU</key>\n<false/>',
  GpuPlatform.macos: '<key>FLTEnableFlutterGPU</key><false />',
  GpuPlatform.android:
      '<meta-data android:value="false" '
      'android:name="io.flutter.embedding.android.EnableFlutterGPU"/>',
  GpuPlatform.windows: 'project.set_enable_flutter_gpu(false);',
  GpuPlatform.linux: 'fl_dart_project_set_enable_flutter_gpu(project, FALSE);',
};

void main() {
  for (final platform in GpuPlatform.values) {
    group(platform.name, () {
      final made = _made[platform]!;

      test('gets the switch, once, and keeps the rest', () {
        final turnedOn = platform.turnedOnIn(made)!;
        expect(platform.isOnIn(made), isFalse);
        expect(platform.isOnIn(turnedOn), isTrue);
        expect(turnedOn, contains(_added[platform]));
        expect(
          made.split('\n').toSet().difference({...turnedOn.split('\n')}),
          isEmpty,
        );
        expect(platform.turnedOnIn(turnedOn), turnedOn);
      });

      test('turns a switch that is off', () {
        final off = _off[platform]!;
        expect(platform.isOnIn(off), isFalse);
        expect(
          platform.turnedOnIn(off),
          off.replaceFirst('false', 'true').replaceFirst('FALSE', 'TRUE'),
        );
      });

      test('the lines it gives a person are the switch, on', () {
        expect(platform.isOnIn(platform.lines), isTrue);
      });

      test('a comment is no switch', () {
        final comment = switch (platform) {
          GpuPlatform.windows || GpuPlatform.linux => '// ${platform.lines}\n',
          _ => '<!-- ${platform.lines} -->\n',
        };
        expect(platform.isOnIn(comment), isFalse);
        expect(platform.isOnIn(platform.turnedOnIn('$comment$made')!), isTrue);
      });

      test('keeps the line ends of Windows', () {
        final turnedOn = platform.turnedOnIn(made.replaceAll('\n', '\r\n'))!;
        expect(RegExp(r'(?<!\r)\n').hasMatch(turnedOn), isFalse);
      });

      test('leaves a file it does not know', () {
        expect(platform.turnedOnIn('something else'), isNull);
      });
    });
  }
}
