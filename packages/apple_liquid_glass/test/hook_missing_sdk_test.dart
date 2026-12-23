// Without Xcode, xcrun names no SDK, and a build that went on without one
// would stop at a compiler error about a missing header. Runs where the iOS SDK
// is missing: on Linux, where xcrun is too, and on a Mac with the Command Line
// Tools alone.
@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks/hooks.dart';

import '../hook/build.dart' as hook;
import 'support/host_tools.dart';

void main() {
  test(
    'a build for iOS with no iOS SDK says what to install',
    () async {
      await expectLater(
        hook.sdkPath('iphoneos'),
        throwsA(
          isA<InfraError>().having(
            (error) => error.message,
            'message',
            allOf(contains('iphoneos SDK'), contains('Install Xcode')),
          ),
        ),
      );
    },
    skip: hasIOSSdk ? 'the iOS SDK is installed' : false,
  );
}
