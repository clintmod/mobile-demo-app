import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_demo/build_info.dart';

void main() {
  test('the build number says when the build was made', () {
    const info = BuildInfo(number: 1790000000, commit: '');
    expect(info.builtAt, DateTime.utc(2026, 9, 21, 14, 13, 20));
  });

  test('the build number fits both stores', () {
    // Google Play's limit is 2,100,000,000. Timestamps reach it in 2036.
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    expect(now, lessThan(2100000000));
  });

  test('a long commit is shortened and a missing one is fine', () {
    expect(
      const BuildInfo(number: 1, commit: 'abcdef1234567').shortCommit,
      'abcdef1',
    );
    expect(const BuildInfo(number: 1, commit: '').shortCommit, '');
  });
}
