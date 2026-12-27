import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/rendering/in_place.dart';

void main() {
  test('what microtasks alone take is there at once', () {
    expect(inPlace(() => Future.microtask(() => 1)), 1);
    expect(
      inPlace(() async {
        final one = await Future.microtask(() => 1);
        return one + await Future.value(1);
      }),
      2,
    );
  });

  test('what takes longer is a future, whose microtasks run on', () async {
    final value = inPlace(() async {
      await Future<void>.delayed(Duration.zero);
      return await Future.microtask(() => 1);
    });
    expect(value, isA<Future<int>>());
    expect(await value, 1);
  });

  test('what it throws is thrown at once, or by the future', () async {
    final error = StateError('No program.');
    expect(
      () => inPlace<int>(() => Future.microtask(() => throw error)),
      throwsA(error),
    );
    await expectLater(
      inPlace<int>(() async {
        await Future<void>.delayed(Duration.zero);
        throw error;
      }),
      throwsA(error),
    );
  });
}
