import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/parser/parsers/text_parser.dart';
import 'package:wind_kit/wind_kit.dart';

WindContext createTestContext() {
  return WindContext(
    theme: WindThemeData(),
    activeBreakpoint: 'base',
    platform: 'macos',
    isMobile: false,
    screenWidth: 1024,
    screenHeight: 768,
  );
}

WindStyle parse(List<String> classes, {WindStyle base = const WindStyle()}) {
  return const TextParser().parse(base, classes, createTestContext());
}

void main() {
  group('TextParser font-variant-numeric tokens (#378)', () {
    test('claims every token', () {
      for (final token in [
        'normal-nums',
        'ordinal',
        'slashed-zero',
        'lining-nums',
        'oldstyle-nums',
        'proportional-nums',
        'tabular-nums',
        'diagonal-fractions',
        'stacked-fractions',
      ]) {
        expect(const TextParser().canParse(token), isTrue, reason: token);
      }
    });

    test('each token turns on its OpenType feature', () {
      const expected = <String, FontFeature>{
        'tabular-nums': FontFeature.tabularFigures(),
        'proportional-nums': FontFeature.proportionalFigures(),
        'lining-nums': FontFeature.liningFigures(),
        'oldstyle-nums': FontFeature.oldstyleFigures(),
        'slashed-zero': FontFeature.slashedZero(),
        'diagonal-fractions': FontFeature.fractions(),
        'stacked-fractions': FontFeature('afrc'),
        'ordinal': FontFeature.ordinalForms(),
      };

      expected.forEach((token, feature) {
        expect(parse([token]).fontFeatures, [feature], reason: token);
      });
    });

    test('leaves fontFeatures unset when no token is present', () {
      expect(parse(['text-lg', 'font-bold']).fontFeatures, isNull);
    });

    test('tokens of different groups combine', () {
      final features = parse(['tabular-nums', 'slashed-zero']).fontFeatures;

      expect(features, hasLength(2));
      expect(
        features,
        containsAll([
          const FontFeature.tabularFigures(),
          const FontFeature.slashedZero(),
        ]),
      );
    });

    test('the last token of a group wins', () {
      expect(parse(['tabular-nums', 'proportional-nums']).fontFeatures, [
        const FontFeature.proportionalFigures(),
      ]);
      expect(parse(['lining-nums', 'oldstyle-nums']).fontFeatures, [
        const FontFeature.oldstyleFigures(),
      ]);
      expect(parse(['diagonal-fractions', 'stacked-fractions']).fontFeatures, [
        const FontFeature('afrc'),
      ]);
    });

    test(
      'normal-nums clears the tokens before it and keeps the ones after',
      () {
        expect(parse(['tabular-nums', 'normal-nums']).fontFeatures, isEmpty);
        expect(
          parse(['tabular-nums', 'normal-nums', 'slashed-zero']).fontFeatures,
          [const FontFeature.slashedZero()],
        );
      },
    );

    test('features merge with the ones already on the base style', () {
      final base = WindStyle(fontFeatures: const [FontFeature('ss01')]);

      expect(parse(['tabular-nums'], base: base).fontFeatures, [
        const FontFeature('ss01'),
        const FontFeature.tabularFigures(),
      ]);
    });

    test('a token replaces the base feature of its own group', () {
      final base = WindStyle(
        fontFeatures: const [
          FontFeature.tabularFigures(),
          FontFeature.slashedZero(),
        ],
      );

      expect(parse(['proportional-nums'], base: base).fontFeatures, [
        const FontFeature.slashedZero(),
        const FontFeature.proportionalFigures(),
      ]);
    });

    test('normal-nums clears the numeric features of the base style only', () {
      final base = WindStyle(
        fontFeatures: const [FontFeature.tabularFigures(), FontFeature('ss01')],
      );

      expect(parse(['normal-nums'], base: base).fontFeatures, [
        const FontFeature('ss01'),
      ]);
    });

    test('the parsed list cannot be mutated', () {
      final features = parse(['tabular-nums']).fontFeatures!;

      expect(
        () => features.add(const FontFeature.slashedZero()),
        throwsUnsupportedError,
      );
      expect(features.clear, throwsUnsupportedError);
    });

    test('a token records the tags of its whole group to clear', () {
      expect(
        parse(['tabular-nums']).replacedFontFeatureTags,
        unorderedEquals(['tnum', 'pnum']),
      );
      expect(parse(['slashed-zero']).replacedFontFeatureTags, {'zero'});
      expect(parse(['text-lg']).replacedFontFeatureTags, isNull);
    });

    test('normal-nums records every numeric tag to clear', () {
      expect(
        parse(['normal-nums']).replacedFontFeatureTags,
        unorderedEquals([
          'tnum',
          'pnum',
          'lnum',
          'onum',
          'frac',
          'afrc',
          'ordn',
          'zero',
        ]),
      );
    });

    test('a token keeps the tags the base style already clears', () {
      final base = WindStyle(replacedFontFeatureTags: const {'ordn'});

      expect(
        parse(['slashed-zero'], base: base).replacedFontFeatureTags,
        unorderedEquals(['ordn', 'zero']),
      );
    });

    test('a base style survives a className without the tokens', () {
      final base = WindStyle(
        fontFeatures: const [FontFeature.tabularFigures()],
      );

      expect(parse(['text-lg'], base: base).fontFeatures, [
        const FontFeature.tabularFigures(),
      ]);
    });
  });
}
