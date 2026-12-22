import 'package:flutter_test/flutter_test.dart';
import 'package:wind_kit/src/parser/class_tokens.dart';

void main() {
  List<String> bySplit(String className) => className
      .split(RegExp(r'\s+'))
      .where((String token) => token.isNotEmpty)
      .toList();

  test('splits where the whitespace class does, for every code unit', () {
    final List<int> differing = [
      for (int unit = 0; unit <= 0xFFFF; unit++)
        if (classTokens('a${String.fromCharCode(unit)}b').length !=
            bySplit('a${String.fromCharCode(unit)}b').length)
          unit,
    ];

    expect(differing, isEmpty);
  });

  test('keeps the order and the duplicates and drops the empty ends', () {
    for (final String className in [
      '',
      '   ',
      'p-4',
      ' p-4 ',
      'top-8 top-4 top-8',
      '\n  flex flex-row\n  gap-2\t\tp-4\r\n',
    ]) {
      expect(classTokens(className), bySplit(className), reason: className);
    }
  });
}
