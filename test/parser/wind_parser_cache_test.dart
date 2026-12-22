import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/parser/wind_context.dart';
import 'package:wind_kit/src/parser/wind_parser.dart';
import 'package:wind_kit/src/parser/wind_style.dart';
import 'package:wind_kit/src/theme/wind_theme.dart';
import 'package:wind_kit/src/theme/wind_theme_data.dart';
import 'package:wind_kit/src/widgets/w_div.dart';

final testTheme = WindThemeData();

WindContext createTestContext({
  bool isHovering = false,
  bool isFocused = false,
  bool isDisabled = false,
  String activeBreakpoint = 'base',
  Brightness brightness = Brightness.light,
  String platform = 'unknown',
  bool isMobile = false,
}) => WindContext(
  theme: testTheme.copyWith(brightness: brightness),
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

void main() {
  setUp(WindParser.clearCache);
  tearDown(WindParser.clearCache);

  group('WindParser regression', () {
    test('findAndGroupClasses preserves duplicate tokens so last-class-wins still works on repeated overrides', () {
      // top-8 top-4 top-8: the trailing top-8 must override the intermediate
      // top-4. Set-based dedup loses the trailing occurrence and picks top-4.
      final result = WindParser.findAndGroupClasses(
        'top-8 top-4 top-8',
        createTestContext(),
      );

      expect(result['position'], ['top-8', 'top-4', 'top-8']);
    });

    test('findAndGroupClasses still routes duplicates the same way as unique tokens', () {
      final result = WindParser.findAndGroupClasses(
        'bg-red-500 text-lg md:bg-blue-500',
        createTestContext(),
      );

      expect(result, {
        'background': ['bg-red-500'],
        'text': ['text-lg'],
      });
    });

    testWidgets(
      'parse with non-null baseStyle bypasses the cache (no stale hit, no write-back pollution)',
      (tester) async {
        late BuildContext capturedContext;
        await tester.pumpWidget(
          MaterialApp(
            home: WindTheme(
              data: WindThemeData(),
              child: Builder(
                builder: (context) {
                  capturedContext = context;
                  return const SizedBox();
                },
              ),
            ),
          ),
        );

        // 1. Default-flag call populates the cache.
        final firstStyle = WindParser.parse('p-4', capturedContext);
        expect(WindParser.cacheSize, 1);
        expect(firstStyle.padding, isNotNull);

        // 2. baseStyle-call must NOT read from the cache (it would discard the
        //    baseStyle) and must NOT write into the cache (it would poison
        //    later default-flag hits).
        const baseStyle = WindStyle(opacity: 0.5);
        final scopedStyle = WindParser.parse(
          'p-4',
          capturedContext,
          baseStyle: baseStyle,
        );
        expect(scopedStyle.opacity, 0.5);
        expect(scopedStyle.padding, isNotNull);
        expect(WindParser.cacheSize, 1);

        // 3. The original cache slot is untouched: a later default-flag call
        //    returns the same instance as the first one.
        final repeatStyle = WindParser.parse('p-4', capturedContext);
        expect(identical(firstStyle, repeatStyle), isTrue);
      },
    );
  });

  group('WindParser cache and the screen size', () {
    Widget host(Widget child) => MaterialApp(
      home: WindTheme(
        data: WindThemeData(),
        child: Align(alignment: Alignment.topLeft, child: child),
      ),
    );

    for (final screenClass in <String>[
      'h-screen',
      'min-h-screen',
      'max-h-screen',
      'md:h-screen',
      'hover:h-screen',
      'min-h-full',
    ]) {
      testWidgets(
        '$screenClass is parsed again after a resize inside one breakpoint',
        (tester) async {
          addTearDown(tester.view.reset);
          tester.view.devicePixelRatio = 1.0;
          final heights = <double?>[];

          Widget probe() => host(
            Builder(
              builder: (context) {
                final style = WindParser.parse(
                  screenClass,
                  context,
                  states: {'hover'},
                );
                final constraints = style.constraints;
                heights.add(
                  style.height ??
                      (constraints == null
                          ? null
                          : constraints.hasBoundedHeight
                          ? constraints.maxHeight
                          : constraints.minHeight),
                );
                return const SizedBox();
              },
            ),
          );

          tester.view.physicalSize = const Size(800, 600);
          await tester.pumpWidget(probe());
          tester.view.physicalSize = const Size(800, 700);
          await tester.pumpWidget(probe());

          expect(heights.first, 600);
          expect(heights.last, 700);
        },
      );
    }

    for (final screenClass in <String>['w-screen', 'min-w-full']) {
      testWidgets(
        '$screenClass is parsed again after a width resize inside one breakpoint',
        (tester) async {
          addTearDown(tester.view.reset);
          tester.view.devicePixelRatio = 1.0;
          final widths = <double?>[];

          Widget probe() => host(
            Builder(
              builder: (context) {
                final style = WindParser.parse(screenClass, context);
                final constraints = style.constraints;
                widths.add(style.width ?? constraints?.minWidth);
                return const SizedBox();
              },
            ),
          );

          tester.view.physicalSize = const Size(800, 600);
          await tester.pumpWidget(probe());
          tester.view.physicalSize = const Size(900, 600);
          await tester.pumpWidget(probe());

          expect(widths.first, 800);
          expect(widths.last, 900);
        },
      );
    }

    testWidgets('a screen className keeps one cache entry across many sizes', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;

      Widget probe() => host(
        Builder(
          builder: (context) {
            WindParser.parse('h-screen', context);
            return const SizedBox();
          },
        ),
      );

      for (final height in <double>[600, 650, 700, 750, 800]) {
        tester.view.physicalSize = Size(800, height);
        await tester.pumpWidget(probe());
        expect(WindParser.cacheSize, 1);
      }
    });

    testWidgets('a WDiv with h-screen follows a resize inside one breakpoint', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      const div = WDiv(className: 'w-20 h-screen', child: SizedBox());

      tester.view.physicalSize = const Size(800, 600);
      await tester.pumpWidget(host(div));
      expect(tester.getSize(find.byType(WDiv)).height, 600);

      tester.view.physicalSize = const Size(800, 700);
      await tester.pumpWidget(host(div));
      expect(tester.getSize(find.byType(WDiv)).height, 700);
    });

    testWidgets(
      'a className without screen classes still hits the cache across a resize',
      (tester) async {
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = 1.0;
        final styles = <WindStyle>[];

        Widget probe() => host(
          Builder(
            builder: (context) {
              styles.add(
                WindParser.parse('p-4 w-full h-1/2 md:min-w-0', context),
              );
              return const SizedBox();
            },
          ),
        );

        tester.view.physicalSize = const Size(800, 600);
        await tester.pumpWidget(probe());
        tester.view.physicalSize = const Size(800, 700);
        await tester.pumpWidget(probe());

        expect(styles, hasLength(2));
        expect(identical(styles.first, styles.last), isTrue);
        expect(WindParser.cacheSize, 1);
      },
    );
  });

  group('WindParser cache and the theme', () {
    Widget host(WindThemeData theme) => MaterialApp(
      home: WindTheme(
        data: theme,
        child: const Center(
          child: WDiv(
            className: 'p-4 hover:p-4',
            child: SizedBox(width: 20, height: 20),
          ),
        ),
      ),
    );

    testWidgets('a changed theme restyles a className already parsed', (
      tester,
    ) async {
      await tester.pumpWidget(host(WindThemeData(baseSpacingUnit: 0)));
      expect(tester.getSize(find.byType(WDiv)), const Size(20, 20));

      await tester.pumpWidget(host(WindThemeData(baseSpacingUnit: 4)));
      expect(tester.getSize(find.byType(WDiv)), const Size(52, 52));

      await tester.pumpWidget(host(WindThemeData(baseSpacingUnit: 0)));
      expect(tester.getSize(find.byType(WDiv)), const Size(20, 20));
    });

    test('an equal theme built again shares the key, a different map does '
        'not', () {
      WindContext contextOf(WindThemeData theme) => WindContext(
        theme: theme,
        activeBreakpoint: 'base',
        platform: 'unknown',
        isMobile: false,
        screenWidth: 400,
        screenHeight: 800,
      );
      final String key = contextOf(WindThemeData()).cacheKey('rounded-lg');

      expect(contextOf(WindThemeData()).cacheKey('rounded-lg'), key);
      expect(
        contextOf(WindThemeData(borderRadius: {'lg': 99}))
            .cacheKey('rounded-lg'),
        isNot(key),
      );
    });

    testWidgets('a theme that keeps changing does not grow the cache without '
        'end', (tester) async {
      for (int unit = 0; unit < 60; unit++) {
        await tester.pumpWidget(
          host(WindThemeData(baseSpacingUnit: unit.toDouble())),
        );
      }

      expect(WindParser.cacheSize, lessThanOrEqualTo(WindContext.maxThemes));
      expect(
        tester.getSize(find.byType(WDiv)),
        const Size.square(20 + 2 * 4 * 59),
      );
    });
  });
}
