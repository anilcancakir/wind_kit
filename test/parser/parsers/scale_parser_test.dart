import 'package:flutter_test/flutter_test.dart';
import 'package:wind_kit/src/parser/parsers/scale_parser.dart';
import 'package:wind_kit/wind_kit.dart';

/// Helper to create a test WindContext
WindContext createTestContext({WindThemeData? theme}) {
  return WindContext(
    theme: theme ?? WindThemeData(),
    activeBreakpoint: 'base',
    screenWidth: 400,
    screenHeight: 800,
    platform: 'ios',
    isMobile: true,
  );
}

void main() {
  const ScaleParser parser = ScaleParser();

  double? scaleOf(List<String> classes, {WindThemeData? theme}) => parser
      .parse(const WindStyle(), classes, createTestContext(theme: theme))
      .scale;

  group('ScaleParser', () {
    test('claims the uniform scale and leaves the axes unknown', () {
      expect(parser.canParse('scale-95'), isTrue);
      expect(parser.canParse('scale-[0.97]'), isTrue);
      expect(parser.canParse('scale-x-95'), isFalse);
      expect(parser.canParse('scale-y-95'), isFalse);
      expect(parser.canParse('scaled'), isFalse);
    });

    test('parses every preset', () {
      const Map<String, double> presets = {
        '0': 0,
        '50': 0.5,
        '75': 0.75,
        '90': 0.9,
        '95': 0.95,
        '100': 1,
        '105': 1.05,
        '110': 1.1,
        '125': 1.25,
        '150': 1.5,
      };

      for (final MapEntry<String, double> preset in presets.entries) {
        expect(scaleOf(['scale-${preset.key}']), preset.value);
      }
    });

    test('parses an arbitrary factor', () {
      expect(scaleOf(['scale-[0.97]']), 0.97);
      expect(scaleOf(['scale-[.5]']), 0.5);
      expect(scaleOf(['scale-[2]']), 2);
    });

    test('lets the last valid class win', () {
      expect(scaleOf(['scale-95', 'scale-[1.2]', 'scale-50']), 0.5);
      expect(scaleOf(['scale-95', 'scale-42', 'scale-[-1]']), 0.95);
      expect(scaleOf(['scale-42']), isNull);
    });

    test('reads a preset the theme adds', () {
      final WindThemeData theme = WindThemeData(scales: {'press': 0.98});

      expect(scaleOf(['scale-press'], theme: theme), 0.98);
      expect(scaleOf(['scale-95'], theme: theme), 0.95);
    });

    test('keeps the style when no class is given', () {
      expect(
        parser.parse(const WindStyle(scale: 0.5), null, createTestContext()),
        const WindStyle(scale: 0.5),
      );
    });
  });
}
