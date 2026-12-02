import 'dart:async';

/// The motion engine's tests run as they ran in their own package: without
/// the glass composer and the precache this package's other tests install.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await testMain();
}
