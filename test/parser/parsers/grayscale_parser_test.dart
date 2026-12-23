import 'package:flutter_test/flutter_test.dart';
import 'package:wind_kit/src/parser/parsers/grayscale_parser.dart';
import 'package:wind_kit/wind_kit.dart';

void main() {
  const GrayscaleParser parser = GrayscaleParser();
  final WindContext context = WindContext(
    theme: WindThemeData(),
    activeBreakpoint: 'base',
    screenWidth: 400,
    screenHeight: 800,
    platform: 'ios',
    isMobile: true,
  );

  double? amountOf(List<String> classes) =>
      parser.parse(const WindStyle(), classes, context).grayscale;

  group('GrayscaleParser', () {
    test('claims its own classes and leaves other steps unknown', () {
      for (final String own in [
        'grayscale',
        'grayscale-0',
        'grayscale-[0.5]',
        'grayscale-[2]',
      ]) {
        expect(parser.canParse(own), isTrue, reason: own);
      }
      for (final String other in [
        'grayscale-50',
        'grayscale-',
        'grayscaled',
        'backdrop-grayscale',
      ]) {
        expect(parser.canParse(other), isFalse, reason: other);
      }
    });

    test('parses the full, the empty and an arbitrary amount', () {
      expect(amountOf(['grayscale']), 1);
      expect(amountOf(['grayscale-0']), 0);
      expect(amountOf(['grayscale-[0.5]']), 0.5);
      expect(amountOf(['grayscale-[.25]']), 0.25);
      expect(amountOf(['grayscale-[0]']), 0);
      expect(amountOf(['grayscale-[1.0]']), 1);
    });

    test('drops a malformed or out of range amount', () {
      for (final String bad in [
        'grayscale-[1.01]',
        'grayscale-[-0.5]',
        'grayscale-[50%]',
        'grayscale-[1e0]',
        'grayscale-[]',
        'grayscale-[a]',
      ]) {
        expect(amountOf([bad]), isNull, reason: bad);
        expect(amountOf(['grayscale-[0.5]', bad]), 0.5, reason: bad);
      }
      expect(amountOf([]), isNull);
    });

    test('lets the last valid class win', () {
      expect(amountOf(['grayscale', 'grayscale-0']), 0);
      expect(amountOf(['grayscale-0', 'grayscale-[0.3]', 'grayscale']), 1);
    });
  });
}
