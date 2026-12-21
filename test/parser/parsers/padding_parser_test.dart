import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/parser/parsers/padding_parser.dart';
import 'package:wind_kit/src/parser/wind_context.dart';
import 'package:wind_kit/src/parser/wind_style.dart';
import 'package:wind_kit/src/theme/wind_theme_data.dart';

// Helper function to create a WindContext for testing
WindContext createTestContext({
  bool isHovering = false,
  bool isFocused = false,
  bool isDisabled = false,
  String activeBreakpoint = 'base',
  Brightness brightness = Brightness.light,
  String platform = 'unknown',
  bool isMobile = false,
}) {
  return WindContext(
    theme: WindThemeData().copyWith(brightness: brightness),
    activeBreakpoint: activeBreakpoint,
    platform: platform,
    isMobile: isMobile,
    screenWidth: 400,
    screenHeight: 800,
    activeStates: {
      if (isHovering) 'hover',
      if (isFocused) 'focus',
      if (isDisabled) 'disabled',
    },
  );
}

void main() {
  group('PaddingParser', () {
    late PaddingParser parser;
    late WindContext context;

    setUp(() {
      parser = const PaddingParser();
      context = createTestContext();
    });

    group('parse', () {
      test('parses theme-based padding classes', () {
        final styles = WindStyle();
        final classes = ['p-4', 'pt-8', 'px-2'];
        final updatedStyles = parser.parse(styles, classes, context);

        expect(
          updatedStyles.padding,
          EdgeInsets.only(
            top: 32.0, // pt-8
            bottom: 16.0, // p-4
            left: 8.0, // px-2
            right: 8.0, // px-2
          ),
        );
      });

      test('parses arbitrary padding classes', () {
        final styles = WindStyle();
        final classes = ['p-[10px]', 'pt-[20px]', 'px-[5px]'];
        final updatedStyles = parser.parse(styles, classes, context);

        expect(
          updatedStyles.padding,
          EdgeInsets.only(
            top: 20.0, // pt-[20px]
            bottom: 10.0, // p-[10px]
            left: 5.0, // px-[5px]
            right: 5.0, // px-[5px]
          ),
        );
      });

      test('last class wins for conflicting padding classes', () {
        final styles = WindStyle();
        final classes = ['p-4', 'pt-8', 'p-2'];
        final updatedStyles = parser.parse(styles, classes, context);

        expect(
          updatedStyles.padding,
          EdgeInsets.only(
            top: 8.0, // p-2
            bottom: 8.0, // p-2
            left: 8.0, // p-2
            right: 8.0, // p-2
          ),
        );
      });

      test('a percentage side goes to paddingFraction, a length stays', () {
        final updatedStyles = parser.parse(WindStyle(), [
          'p-4',
          'pl-[5%]',
          'py-[2.5%]',
        ], context);

        expect(updatedStyles.padding, const EdgeInsets.only(right: 16.0));
        expect(
          updatedStyles.paddingFraction,
          const EdgeInsets.only(left: 0.05, top: 0.025, bottom: 0.025),
        );
      });

      test('p-[3.55%] sets every side as a fraction', () {
        final updatedStyles = parser.parse(WindStyle(), ['p-[3.55%]'], context);

        expect(updatedStyles.padding, EdgeInsets.zero);
        expect(updatedStyles.paddingFraction!.left, closeTo(0.0355, 1e-9));
        expect(updatedStyles.paddingFraction!.bottom, closeTo(0.0355, 1e-9));
      });

      test('a zero percentage is a zero length, not a fraction', () {
        final updatedStyles = parser.parse(WindStyle(), [
          'p-4',
          'pl-[0%]',
        ], context);

        expect(updatedStyles.padding, const EdgeInsets.fromLTRB(0, 16, 16, 16));
        expect(updatedStyles.paddingFraction, isNull);
      });

      test('hasPercentToken reads the raw text under any prefix', () {
        expect(PaddingParser.hasPercentToken('p-4 md:pl-[5%]'), isTrue);
        expect(PaddingParser.hasPercentToken('dark:hover:p-[3.55%]'), isTrue);
        expect(PaddingParser.hasPercentToken('p-[0%] md:px-[0.0%]'), isFalse);
        expect(PaddingParser.hasPercentToken('w-[50%] p-4'), isFalse);
        expect(PaddingParser.hasPercentToken(null), isFalse);
      });

      test('hasPercentToken skips a malformed number', () {
        expect(PaddingParser.hasPercentToken('md:safe'), isFalse);
        expect(PaddingParser.hasPercentToken('p-[1.2.3%]'), isFalse);
        expect(PaddingParser.hasPercentToken('p-[5.%]'), isFalse);
        expect(PaddingParser.hasPercentToken('p-[.5%]'), isTrue);
      });

      test('the parser reads a number the token check reads, no other', () {
        final WindStyle trailingDot = parser.parse(WindStyle(), [
          'p-4',
          'pl-[5.%]',
          'pr-[5.px]',
        ], context);
        final WindStyle leadingDot = parser.parse(WindStyle(), [
          'pl-[.5%]',
          'pr-[.5]',
        ], context);

        expect(trailingDot.padding, const EdgeInsets.all(16));
        expect(trailingDot.paddingFraction, isNull);
        expect(leadingDot.paddingFraction!.left, 0.005);
        expect(leadingDot.padding!.right, 0.5);
      });

      test('no percentage leaves paddingFraction null', () {
        final updatedStyles = parser.parse(WindStyle(), [
          'pl-[5%]',
          'p-4',
        ], context);

        expect(updatedStyles.padding, const EdgeInsets.all(16.0));
        expect(updatedStyles.paddingFraction, isNull);
      });

      test('returns original styles if no padding classes found', () {
        final styles = WindStyle();
        final classes = ['text-red-500', 'bg-blue-200'];
        final updatedStyles = parser.parse(styles, classes, context);

        expect(updatedStyles, styles);
      });

      test('handles null classes gracefully', () {
        final styles = WindStyle();
        final updatedStyles = parser.parse(styles, null, context);

        expect(updatedStyles, styles);
      });
    });

    group('canParse', () {
      test('returns true for padding-related classes', () {
        expect(parser.canParse('p-4'), isTrue);
        expect(parser.canParse('pt-2'), isTrue);
        expect(parser.canParse('pb-6'), isTrue);
        expect(parser.canParse('pl-3'), isTrue);
        expect(parser.canParse('pr-5'), isTrue);
        expect(parser.canParse('px-1/2'), isTrue);
        expect(parser.canParse('py-8'), isTrue);
        expect(parser.canParse('p-[10px]'), isTrue);
        expect(parser.canParse('pt-[5px]'), isTrue);
      });

      test('returns false for non-padding classes', () {
        expect(parser.canParse('m-4'), isFalse);
        expect(parser.canParse('bg-red-500'), isFalse);
        expect(parser.canParse('text-lg'), isFalse);
        expect(parser.canParse('flex'), isFalse);
      });

      test('returns false for empty string', () {
        expect(parser.canParse(''), isFalse);
      });
    });

    group('unknown theme tokens', () {
      test('drops p-<unknown-token> silently instead of throwing', () {
        final styles = WindStyle();
        final classes = ['p-primary', 'mx-foo', 'py-bar'];

        expect(() => parser.parse(styles, classes, context), returnsNormally);
        expect(parser.parse(styles, classes, context).padding, isNull);
      });
    });
  });
}
