import 'package:flutter_test/flutter_test.dart';
import 'package:wind_kit/src/parser/parsers/backdrop_parser.dart';
import 'package:wind_kit/wind_kit.dart';

WindContext createTestContext({WindThemeData? theme}) => WindContext(
  theme: theme ?? WindThemeData(),
  activeBreakpoint: 'base',
  platform: 'web',
  isMobile: false,
  screenWidth: 1000,
  screenHeight: 800,
);

WindStyle parse(List<String> classes, {WindThemeData? theme}) =>
    const BackdropParser().parse(
      const WindStyle(),
      classes,
      createTestContext(theme: theme),
    );

void main() {
  group('BackdropParser', () {
    test('reads the Tailwind blur steps as Gaussian sigmas', () {
      const Map<String, double> steps = {
        'backdrop-blur-none': 0,
        'backdrop-blur-xs': 4,
        'backdrop-blur-sm': 8,
        'backdrop-blur': 8,
        'backdrop-blur-md': 12,
        'backdrop-blur-lg': 16,
        'backdrop-blur-xl': 24,
        'backdrop-blur-2xl': 40,
        'backdrop-blur-3xl': 64,
      };

      for (final MapEntry<String, double> step in steps.entries) {
        expect(parse([step.key]).backdropBlur, step.value, reason: step.key);
      }
    });

    test('reads an arbitrary blur with or without px', () {
      expect(parse(['backdrop-blur-[14px]']).backdropBlur, 14);
      expect(parse(['backdrop-blur-[2.5]']).backdropBlur, 2.5);
    });

    test('reads a blur step from the theme', () {
      final theme = WindThemeData(blurs: {'glass': 20, 'md': 9});

      expect(parse(['backdrop-blur-glass'], theme: theme).backdropBlur, 20);
      expect(parse(['backdrop-blur-md'], theme: theme).backdropBlur, 9);
    });

    test('drops an unknown step or a malformed value', () {
      expect(
        parse(['backdrop-blur-md', 'backdrop-blur-huge']).backdropBlur,
        12,
      );
      expect(parse(['backdrop-blur-[-4px]']).backdropBlur, isNull);
      expect(parse(['backdrop-blur-[4rem]']).backdropBlur, isNull);
    });

    test('lets the last class win', () {
      final WindStyle style = parse([
        'backdrop-blur-md',
        'backdrop-saturate-150',
        'backdrop-blur-none',
        'backdrop-saturate-200',
      ]);

      expect(style.backdropBlur, 0);
      expect(style.backdropSaturate, 2);
    });

    test('reads a saturation percentage and an arbitrary factor', () {
      expect(parse(['backdrop-saturate-150']).backdropSaturate, 1.5);
      expect(parse(['backdrop-saturate-0']).backdropSaturate, 0);
      expect(parse(['backdrop-saturate-[1.9]']).backdropSaturate, 1.9);
      expect(parse(['backdrop-saturate-[abc]']).backdropSaturate, isNull);
    });

    test('claims only the blur and saturate utilities', () {
      const BackdropParser parser = BackdropParser();

      expect(parser.canParse('backdrop-blur'), isTrue);
      expect(parser.canParse('backdrop-blur-[14px]'), isTrue);
      expect(parser.canParse('backdrop-saturate-180'), isTrue);
      expect(parser.canParse('backdrop-brightness-50'), isFalse);
      expect(parser.canParse('backdrop-saturate'), isFalse);
      expect(parser.canParse('blur-md'), isFalse);
    });

    test('finds a class under any prefix in a className', () {
      expect(BackdropParser.isNamedIn('dark:md:backdrop-blur-md'), isTrue);
      expect(BackdropParser.isNamedIn('hover:backdrop-saturate-150'), isTrue);
      expect(BackdropParser.isNamedIn('bg-backdrop-blur-500'), isFalse);
      expect(BackdropParser.isNamedIn('p-4'), isFalse);
    });
  });
}
