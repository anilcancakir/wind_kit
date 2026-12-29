import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/parser/parsers/flexbox_grid_parser.dart';
import 'package:wind_kit/src/parser/wind_context.dart';
import 'package:wind_kit/src/parser/wind_parser.dart';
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
  group('FlexboxGridParser', () {
    late FlexboxGridParser parser;
    late WindContext context;

    setUp(() {
      parser = const FlexboxGridParser();
      context = createTestContext();
      FlexboxGridParser.resetWarnings();
    });

    group('parse', () {
      test('parses flex display class', () {
        final styles = parser.parse(WindStyle(), ['flex'], context);
        expect(styles.displayType, WindDisplayType.flex);
      });

      test('parses flex-wrap as an alias for wrap display', () {
        final styles = parser.parse(WindStyle(), ['flex-wrap'], context);
        expect(styles.displayType, WindDisplayType.wrap);
      });

      test('parses a negative space class as a negative gap', () {
        final styles = parser.parse(WindStyle(), [
          '-space-x-2',
          '-space-y-[6px]',
        ], context);

        expect(styles.gapX, -8);
        expect(styles.gapY, -6);
      });

      test('lets the last of a positive and a negative space class win', () {
        expect(
          parser.parse(WindStyle(), ['space-x-4', '-space-x-2'], context).gapX,
          -8,
        );
        expect(
          parser.parse(WindStyle(), ['-space-x-2', 'space-x-4'], context).gapX,
          16,
        );
      });

      test('leaves a negative gap class unknown', () {
        final styles = parser.parse(WindStyle(), [
          '-gap-2',
          '-gap-x-2',
        ], context);

        expect(parser.canParse('-gap-2'), isFalse);
        expect(styles.gapX, isNull);
      });

      test('drops a negative space class in a wrap or a grid with a hint', () {
        final List<String> log = [];
        final DebugPrintCallback print = debugPrint;
        debugPrint = (String? message, {int? wrapWidth}) => log.add(message!);
        addTearDown(() => debugPrint = print);

        for (final String display in ['wrap', 'grid']) {
          final styles = parser.parse(WindStyle(), [
            'space-x-4',
            display,
            '-space-x-2',
            '-space-y-2',
          ], context);

          expect(styles.gapX, 16, reason: display);
          expect(styles.gapY, isNull, reason: display);
        }
        debugPrint = print;

        expect(log, [
          contains("'-space-y-2' does nothing in a wrap or a grid"),
          contains("'-space-x-2' does nothing in a wrap or a grid"),
        ]);
      });

      test('parses grid-cols class', () {
        final styles = parser.parse(WindStyle(), ['grid-cols-3'], context);
        expect(styles.gridCols, 3);
      });

      test('parses col-span-N into gridColSpan (#328)', () {
        final styles = parser.parse(WindStyle(), ['col-span-2'], context);
        expect(styles.gridColSpan, 2);
      });

      test('parses col-span-full into the full-row sentinel (#328)', () {
        final styles = parser.parse(WindStyle(), ['col-span-full'], context);
        expect(styles.gridColSpan, WindStyle.gridColSpanFull);
      });

      test('the last col-span class wins (#328)', () {
        final styles = parser.parse(WindStyle(), [
          'col-span-2',
          'col-span-3',
        ], context);
        expect(styles.gridColSpan, 3);
      });

      test(
        'parses col-span-0 as 0 and leaves the clamp to the widget (#328)',
        () {
          final styles = parser.parse(WindStyle(), ['col-span-0'], context);
          expect(styles.gridColSpan, 0);
        },
      );

      test('leaves gridColSpan null without a col-span class (#328)', () {
        final styles = parser.parse(WindStyle(), ['grid-cols-3'], context);
        expect(styles.gridColSpan, isNull);
      });

      test('parses gap-x and gap-y classes', () {
        final styles = parser.parse(WindStyle(), [
          'gap-x-4',
          'gap-y-2',
        ], context);
        expect(styles.gapX, 16.0); // Assuming theme spacing of 4 = 16.0
        expect(styles.gapY, 8.0); // Assuming theme spacing of 2 = 8.0
      });

      test('applies last class wins rule', () {
        final styles = parser.parse(WindStyle(), [
          'flex',
          'grid',
          'flex',
        ], context);
        expect(styles.displayType, WindDisplayType.flex);
      });

      test('returns unchanged styles if no relevant classes', () {
        final initialStyles = WindStyle();
        final styles = parser.parse(initialStyles, [
          'text-center',
          'bg-red-500',
        ], context);
        expect(styles, initialStyles);
      });

      test('parses arbitrary gap class', () {
        final styles = parser.parse(WindStyle(), ['gap-[10px]'], context);
        expect(styles.gapX, 10.0);
        expect(styles.gapY, 10.0);
      });

      test('parses flex value class', () {
        final styles = parser.parse(WindStyle(), ['flex-3'], context);
        expect(styles.flex, 3);
      });

      test('parses multiple classes correctly', () {
        final styles = parser.parse(WindStyle(), [
          'flex',
          'flex-col',
          'justify-center',
          'items-end',
          'gap-2',
        ], context);
        expect(styles.displayType, WindDisplayType.flex);
        expect(styles.flexDirection, Axis.vertical);
        expect(styles.mainAxisAlignment, MainAxisAlignment.center);
        expect(styles.crossAxisAlignment, CrossAxisAlignment.end);
        expect(styles.gapX, 8.0); // Assuming theme spacing of 2 = 8.0
        expect(styles.gapY, 8.0);
      });

      test('parses mainAxisSize class', () {
        final styles = parser.parse(WindStyle(), ['axis-min'], context);
        expect(styles.mainAxisSize, MainAxisSize.min);
      });

      test('parses align-self class', () {
        final styles = parser.parse(WindStyle(), [
          'align-self-center',
        ], context);
        expect(styles.alignSelf, WindSelfPlacement.center);
      });

      test('parses container alignment classes', () {
        var styles = parser.parse(WindStyle(), ['align-top-left'], context);
        // Container alignment classes are removed/reverted.
        // If they map to nothing now, expect null.
        // Or if I removed the map entirely, they should be ignored.
        // I removed the logic. So they should be ignored.
        // Wait, if I removed `_containerAlignmentMap`, 'align-top-left' is unknown.
        // So it places nothing.
        expect(styles.alignSelf, isNull);
      });

      test('parses flexFit class', () {
        final styles = parser.parse(WindStyle(), ['flex-auto'], context);
        expect(styles.flexFit, FlexFit.loose);
      });

      test('parses shrink class', () {
        final styles = parser.parse(WindStyle(), ['shrink'], context);
        expect(styles.flexFit, FlexFit.loose);
      });

      test('shrink-0 sets no flexFit (no-shrink is a widget-level concern)', () {
        // shrink-0 must NOT set flexFit: a non-null flexFit self-wraps the
        // widget in Flexible(fit: ...) and forces a fill (the opposite of
        // shrink-0), and asserts outside a Flex. WDiv._hasShrinkZero reads the
        // className and skips the wrap to keep the child at intrinsic size.
        final styles = parser.parse(WindStyle(), ['shrink-0'], context);
        expect(styles.flexFit, isNull);
      });

      test('parses items-baseline class', () {
        final styles = parser.parse(WindStyle(), ['items-baseline'], context);
        expect(styles.crossAxisAlignment, CrossAxisAlignment.baseline);
        expect(styles.textBaseline, TextBaseline.alphabetic);
      });

      test('shrink-0 after shrink wins last-class-wins (flexFit null)', () {
        // `shrink-0` is a no-shrink reset: when it appears after `shrink` it
        // claims the flexFit slot with a null (intrinsic) value, so the later
        // token wins. shrink-0's no-shrink effect lives in the widget guard.
        final styles = parser.parse(WindStyle(), [
          'shrink',
          'shrink-0',
        ], context);
        expect(styles.flexFit, isNull);
      });

      test('returns unchanged styles when classes is null', () {
        final initialStyles = WindStyle();
        final styles = parser.parse(initialStyles, null, context);
        expect(styles, initialStyles);
      });
    });

    group('Flex Shrink & Baseline', () {
      test('flex-loose-N sets a loose fit of weight N', () {
        final styles = parser.parse(WindStyle(), ['flex-loose-5'], context);
        expect(styles.flexFit, FlexFit.loose);
        expect(styles.flexLooseWeight, 5);
        expect(styles.flex, isNull);
      });

      test('the last flex token decides the share', () {
        for (final (List<String> classes, int? flex, FlexFit? fit, int? weight)
            in [
              (['flex-loose-5', 'flex-loose-2'], null, FlexFit.loose, 2),
              (['flex-loose-5', 'shrink'], null, FlexFit.loose, 1),
              (['flex-loose-5', 'flex-auto'], null, FlexFit.loose, 1),
              (['flex-initial', 'flex-loose-5'], null, FlexFit.loose, 5),
              (['flex-1', 'flex-loose-5'], null, FlexFit.loose, 5),
              (['flex-loose-5', 'grow-0'], null, FlexFit.loose, 5),
              (['flex-loose-5', 'shrink-0'], null, null, null),
              (['flex-loose-5', 'flex-none'], null, null, null),
              (['shrink-0', 'flex-loose-5'], null, FlexFit.loose, 5),
              (['flex-loose-5', 'flex-2'], 2, FlexFit.loose, 5),
            ]) {
          final styles = parser.parse(WindStyle(), classes, context);
          expect(styles.flex, flex, reason: '$classes');
          expect(styles.flexFit, fit, reason: '$classes');
          expect(styles.flexLooseWeight, weight, reason: '$classes');
        }
      });

      test('a weight that is no whole number sets nothing', () {
        for (final String token in [
          'flex-loose',
          'flex-loose-x',
          'flex-loose-[5]',
        ]) {
          final styles = parser.parse(WindStyle(), [token], context);
          expect(styles, WindStyle(), reason: token);
        }
      });

      test('shrink-[N] stays unknown: CSS reads the number another way', () {
        expect(parser.canParse('shrink-[5]'), isFalse);
      });

      test('a plain class resets the weight of a base style', () {
        const base = WindStyle(flexFit: FlexFit.loose, flexLooseWeight: 5);
        expect(parser.parse(base, ['shrink'], context).flexLooseWeight, 1);
        expect(parser.parse(base, ['p-4'], context).flexLooseWeight, 5);
        expect(base, isNot(const WindStyle(flexFit: FlexFit.loose)));
      });

      test('shrink -> FlexFit.loose', () {
        final styles = parser.parse(WindStyle(), ['shrink'], context);
        expect(styles.flexFit, FlexFit.loose);
      });

      test('shrink-0 -> no flexFit (does not shrink via widget guard)', () {
        final styles = parser.parse(WindStyle(), ['shrink-0'], context);
        expect(styles.flexFit, isNull);
      });

      test('items-baseline -> CrossAxisAlignment.baseline and TextBaseline.alphabetic', () {
        final styles = parser.parse(WindStyle(), ['items-baseline'], context);
        expect(styles.crossAxisAlignment, CrossAxisAlignment.baseline);
        expect(styles.textBaseline, TextBaseline.alphabetic);
      });

      test('shrink / shrink-0 resolve flexFit by last-class-wins position', () {
        // `shrink` -> FlexFit.loose, `shrink-0` -> no flexFit (intrinsic). The
        // rightmost token wins: the no-shrink effect of shrink-0 is also
        // applied by WDiv._hasShrinkZero, but the parser slot must reflect the
        // last class so an earlier `shrink` cannot leak through.
        expect(
          parser.parse(WindStyle(), ['shrink', 'shrink-0'], context).flexFit,
          isNull,
        );
        expect(
          parser.parse(WindStyle(), ['shrink-0', 'shrink'], context).flexFit,
          FlexFit.loose,
        );

        // Baseline overrides
        final baselineStyles = parser.parse(WindStyle(), [
          'items-center',
          'items-baseline',
        ], context);
        expect(baselineStyles.crossAxisAlignment, CrossAxisAlignment.baseline);
        expect(baselineStyles.textBaseline, TextBaseline.alphabetic);

        final centerStyles = parser.parse(WindStyle(), [
          'items-baseline',
          'items-center',
        ], context);
        expect(centerStyles.crossAxisAlignment, CrossAxisAlignment.center);
        expect(centerStyles.textBaseline, isNull);
      });
    });

    group('self-* align-self alias', () {
      for (final MapEntry(key: value, value: placement)
          in <String, WindSelfPlacement>{
            'start': WindSelfPlacement.start,
            'center': WindSelfPlacement.center,
            'end': WindSelfPlacement.end,
            'stretch': WindSelfPlacement.stretch,
            'auto': WindSelfPlacement.auto,
          }.entries) {
        test('self-$value matches align-self-$value', () {
          final selfStyles = parser.parse(WindStyle(), [
            'self-$value',
          ], context);
          final aliasStyles = parser.parse(WindStyle(), [
            'align-self-$value',
          ], context);
          expect(selfStyles, aliasStyles);
          expect(selfStyles.alignSelf, placement);
          expect(selfStyles.justifySelf, isNull);
        });
      }

      test('a later self-auto resets an earlier self-*', () {
        final styles = parser.parse(WindStyle(), [
          'self-end',
          'self-auto',
        ], context);
        expect(styles.alignSelf, WindSelfPlacement.auto);
      });

      test('self-baseline matches align-self-baseline (both unmapped)', () {
        final selfStyles = parser.parse(WindStyle(), [
          'self-baseline',
        ], context);
        final aliasStyles = parser.parse(WindStyle(), [
          'align-self-baseline',
        ], context);
        expect(selfStyles, aliasStyles);
        expect(selfStyles.alignSelf, isNull);
      });
    });

    group('justify-self-* and place-self-*', () {
      test('justify-self-* sets the horizontal axis only', () {
        final styles = parser.parse(WindStyle(), ['justify-self-end'], context);
        expect(styles.justifySelf, WindSelfPlacement.end);
        expect(styles.alignSelf, isNull);
      });

      test('place-self-* sets both axes', () {
        final styles = parser.parse(WindStyle(), ['place-self-end'], context);
        expect(styles.alignSelf, WindSelfPlacement.end);
        expect(styles.justifySelf, WindSelfPlacement.end);
      });

      test('the last class wins per axis', () {
        final styles = parser.parse(WindStyle(), [
          'place-self-end',
          'justify-self-start',
        ], context);
        expect(styles.alignSelf, WindSelfPlacement.end);
        expect(styles.justifySelf, WindSelfPlacement.start);
      });

      test('justify-self-auto keeps its reset after place-self-*', () {
        // An explicit `auto` is kept, so the horizontal axis cannot fall back
        // to the `self-*` value when the box is placed.
        final end = parser.parse(WindStyle(), [
          'place-self-end',
          'justify-self-auto',
        ], context);
        expect(end.alignSelf, WindSelfPlacement.end);
        expect(end.justifySelf, WindSelfPlacement.auto);

        final stretch = parser.parse(WindStyle(), [
          'place-self-stretch',
          'justify-self-auto',
        ], context);
        expect(stretch.alignSelf, WindSelfPlacement.stretch);
        expect(stretch.justifySelf, WindSelfPlacement.auto);
      });

      test('self-auto keeps its reset after place-self-*', () {
        final styles = parser.parse(WindStyle(), [
          'place-self-end',
          'self-auto',
        ], context);
        expect(styles.alignSelf, WindSelfPlacement.auto);
        expect(styles.justifySelf, WindSelfPlacement.end);
      });

      test('an unknown value is not claimed', () {
        expect(parser.canParse('place-self-baseline'), isFalse);
        expect(parser.canParse('place-self-end-safe'), isFalse);
      });
    });

    group('place-items-*', () {
      test('maps to the content alignment', () {
        expect(
          parser.parse(WindStyle(), ['place-items-start'], context),
          WindStyle(contentAlignment: AlignmentDirectional.topStart),
        );
        expect(
          parser.parse(WindStyle(), ['place-items-center'], context),
          WindStyle(contentAlignment: AlignmentDirectional.center),
        );
        expect(
          parser.parse(WindStyle(), ['place-items-end'], context),
          WindStyle(contentAlignment: AlignmentDirectional.bottomEnd),
        );
      });

      test('the last class wins', () {
        final styles = parser.parse(WindStyle(), [
          'place-items-start',
          'place-items-end',
        ], context);
        expect(styles.contentAlignment, AlignmentDirectional.bottomEnd);
      });
    });

    test('every place-* class it claims is applied (#379)', () {
      // Tailwind v4's whole place-* vocabulary. A claimed class that changes
      // nothing is dropped silently, where an unclaimed one is reported by
      // the unknown-token warning.
      const values = [
        'start',
        'end',
        'center',
        'stretch',
        'auto',
        'baseline',
        'between',
        'around',
        'evenly',
        'end-safe',
        'center-safe',
        'baseline-last',
      ];
      final tokens = [
        for (final family in ['place-content', 'place-items', 'place-self'])
          for (final value in values) '$family-$value',
      ];

      final claimed = tokens.where(parser.canParse).toList();
      expect(claimed, isNotEmpty);

      for (final token in claimed) {
        // `auto` resets: it shows by cancelling an earlier class.
        final WindStyle styles = token.endsWith('-auto')
            ? parser.parse(WindStyle(), ['place-self-end', token], context)
            : parser.parse(WindStyle(), [token], context);
        final WindStyle untouched = token.endsWith('-auto')
            ? parser.parse(WindStyle(), ['place-self-end'], context)
            : WindStyle();
        expect(styles, isNot(untouched), reason: '$token is claimed');
      }
    });

    group('canParse', () {
      test('returns true for flex related classes', () {
        expect(parser.canParse('flex'), isTrue);
        expect(parser.canParse('flex-row'), isTrue);
        expect(parser.canParse('justify-center'), isTrue);
        expect(parser.canParse('items-start'), isTrue);
        expect(parser.canParse('items-baseline'), isTrue);
        expect(parser.canParse('shrink'), isTrue);
        expect(parser.canParse('shrink-0'), isTrue);
        expect(parser.canParse('gap-4'), isTrue);
        expect(parser.canParse('axis-min'), isTrue);
        expect(parser.canParse('self-center'), isTrue);
        expect(parser.canParse('self-start'), isTrue);
        expect(parser.canParse('align-self-center'), isTrue);
        expect(parser.canParse('flex-wrap'), isTrue);
      });

      test('returns true for grid related classes', () {
        expect(parser.canParse('grid'), isTrue);
        expect(parser.canParse('grid-cols-3'), isTrue);
      });

      test('claims col-span classes but not col-resize (#328)', () {
        expect(parser.canParse('col-span-2'), isTrue);
        expect(parser.canParse('col-span-full'), isTrue);
        expect(parser.canParse('col-resize'), isFalse);
      });

      test('returns false for unrelated classes', () {
        expect(parser.canParse('text-center'), isFalse);
        expect(parser.canParse('bg-red-500'), isFalse);
        expect(parser.canParse('p-4'), isFalse);
      });

      test('returns true for grow / grow-0 / basis classes', () {
        expect(parser.canParse('grow'), isTrue);
        expect(parser.canParse('grow-0'), isTrue);
        expect(parser.canParse('basis-1/2'), isTrue);
        expect(parser.canParse('basis-full'), isTrue);
        expect(parser.canParse('basis-[120px]'), isTrue);
      });
    });

    group('grow / grow-0 tokens', () {
      setUp(WindParser.clearCache);

      test('grow maps to flex: 1 (same as flex-grow)', () {
        final styles = parser.parse(WindStyle(), ['grow'], context);
        expect(styles.flex, 1);
      });

      test('grow-0 sets no flex (no grow)', () {
        final styles = parser.parse(WindStyle(), ['grow-0'], context);
        expect(styles.flex, isNull);
      });

      test('grow and flex-grow resolve identically', () {
        final growStyles = parser.parse(WindStyle(), ['grow'], context);
        final flexGrowStyles = parser.parse(WindStyle(), [
          'flex-grow',
        ], context);
        expect(growStyles.flex, flexGrowStyles.flex);
      });
    });

    group('flex-none means flex: 0 0 auto (no shrink)', () {
      setUp(WindParser.clearCache);

      test('flex-none sets no flexFit (must not shrink)', () {
        // CSS flex-none == flex: 0 0 auto: no grow AND no shrink. A shrinking
        // FlexFit.loose would let the child shrink, contradicting flex-none.
        final styles = parser.parse(WindStyle(), ['flex-none'], context);
        expect(styles.flexFit, isNull);
      });

      test('flex-none sets no flex (no grow)', () {
        final styles = parser.parse(WindStyle(), ['flex-none'], context);
        expect(styles.flex, isNull);
      });
    });

    group('basis-* maps to main-axis basis', () {
      setUp(WindParser.clearCache);

      test('basis-1/2 sets basisFactor 0.5', () {
        final styles = parser.parse(WindStyle(), ['basis-1/2'], context);
        expect(styles.basisFactor, 0.5);
        expect(styles.basisSize, isNull);
      });

      test('basis-1/3 sets basisFactor ~0.333', () {
        final styles = parser.parse(WindStyle(), ['basis-1/3'], context);
        expect(styles.basisFactor, closeTo(1 / 3, 1e-9));
      });

      test('basis-1/4 sets basisFactor 0.25', () {
        final styles = parser.parse(WindStyle(), ['basis-1/4'], context);
        expect(styles.basisFactor, 0.25);
      });

      test('basis-full sets basisFactor 1.0', () {
        final styles = parser.parse(WindStyle(), ['basis-full'], context);
        expect(styles.basisFactor, 1.0);
      });

      test('basis-[120px] sets basisSize 120', () {
        final styles = parser.parse(WindStyle(), ['basis-[120px]'], context);
        expect(styles.basisSize, 120.0);
        expect(styles.basisFactor, isNull);
      });
    });

    group('flex-wrap debug hint', () {
      test('warns exactly once per session when flex-wrap is parsed', () {
        final logs = <String>[];
        final original = debugPrint;
        debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');

        try {
          parser.parse(WindStyle(), ['flex-wrap'], context);
          parser.parse(WindStyle(), ['flex-wrap'], context);
        } finally {
          debugPrint = original;
        }

        expect(
          logs.where((l) => l.contains("'flex-wrap' is aliased to 'wrap'")),
          hasLength(1),
        );
      });
    });

    group('tight row', () {
      test('parses where the stacked child stands, the last class winning', () {
        WindTightStack? of(List<String> classes) =>
            parser.parse(WindStyle(), classes, context).tightStack;

        expect(of(['flex-stack-tight']), WindTightStack.end);
        expect(of(['flex-stack-tight-start']), WindTightStack.start);
        expect(
          of(['flex-stack-tight-start', 'flex-stack-tight']),
          WindTightStack.end,
        );
        expect(of(['flex']), isNull);
      });
    });

    group('unknown theme gap tokens', () {
      test('drops gap-<unknown-token> silently instead of throwing', () {
        final classes = ['gap-blue', 'gap-x-primary', 'gap-y-foo'];

        expect(
          () => parser.parse(WindStyle(), classes, context),
          returnsNormally,
        );
        final styles = parser.parse(WindStyle(), classes, context);
        expect(styles.gapX, isNull);
        expect(styles.gapY, isNull);
      });
    });
  });
}
