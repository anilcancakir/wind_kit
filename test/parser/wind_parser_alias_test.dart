import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/parser/wind_parser.dart';
import 'package:wind_kit/src/parser/wind_style.dart';
import 'package:wind_kit/src/theme/wind_theme.dart';
import 'package:wind_kit/src/theme/wind_theme_data.dart';
import 'package:wind_kit/src/widgets/w_div.dart';

/// Wraps [child] in a [WindTheme] carrying the supplied [aliases] so
/// `WindParser.parse` resolves them through the real `parse()` path.
///
/// [brightness] forces the theme brightness (system sync is switched off so it
/// sticks); omitted, the theme keeps its defaults. [colors], [shadows] and
/// [ringWidths] extend the default palette, shadow presets and ring widths.
Widget wrapWithAliases(
  Map<String, String> aliases,
  Widget child, {
  Brightness? brightness,
  Map<String, MaterialColor>? colors,
  Map<String, List<BoxShadow>>? shadows,
  Map<String, double>? ringWidths,
}) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(
        screens: const {'sm': 640, 'md': 768, 'lg': 1024, 'xl': 1280},
        aliases: aliases,
        colors: colors,
        shadows: shadows,
        ringWidths: ringWidths,
        brightness: brightness ?? Brightness.light,
        syncWithSystem: brightness == null,
      ),
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  setUp(() {
    WindParser.clearCache();
  });

  group('WindParser alias expansion', () {
    testWidgets(
      'expands an alias before parsing so it yields a flex/row style',
      (tester) async {
        late WindStyle style;

        await tester.pumpWidget(
          wrapWithAliases(
            const {'row': 'flex flex-row'},
            Builder(
              builder: (context) {
                style = WindParser.parse('row', context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(style.displayType, WindDisplayType.flex);
        expect(style.flexDirection, Axis.horizontal);
      },
    );

    testWidgets('expands recursively before parsing', (tester) async {
      late WindStyle style;

      await tester.pumpWidget(
        wrapWithAliases(
          const {'row': 'flex flex-row', 'row-c': 'row items-center'},
          Builder(
            builder: (context) {
              style = WindParser.parse('row-c', context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(style.displayType, WindDisplayType.flex);
      expect(style.flexDirection, Axis.horizontal);
      expect(style.crossAxisAlignment, CrossAxisAlignment.center);
    });

    testWidgets(
      'two themes with different alias maps keep distinct cache entries',
      (tester) async {
        late WindStyle rowStyle;

        await tester.pumpWidget(
          wrapWithAliases(
            const {'box': 'flex flex-row'},
            Builder(
              builder: (context) {
                rowStyle = WindParser.parse('box', context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(rowStyle.flexDirection, Axis.horizontal);
        final sizeAfterRow = WindParser.cacheSize;

        late WindStyle colStyle;

        await tester.pumpWidget(
          wrapWithAliases(
            const {'box': 'flex flex-col'},
            Builder(
              builder: (context) {
                colStyle = WindParser.parse('box', context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        // Same raw className `box`, different alias values: the cache key is
        // computed from the expanded string, so the two produce distinct entries
        // and distinct results rather than a stale cache hit.
        expect(colStyle.flexDirection, Axis.vertical);
        expect(WindParser.cacheSize, greaterThan(sizeAfterRow));
      },
    );

    testWidgets('a WDiv with className:row renders a horizontal Flex', (
      tester,
    ) async {
      // The central-injection smoke: a real widget, not just a parse() call,
      // proves the alias resolves through the rendering path.
      await tester.pumpWidget(
        wrapWithAliases(const {
          'row': 'flex flex-row',
        }, const WDiv(className: 'row', children: [Text('a'), Text('b')])),
      );

      // A horizontal flex renders as a concrete Row (find.byType matches the
      // exact runtime type, not the Flex superclass).
      expect(find.byType(Row), findsOneWidget);
      expect(find.byType(Column), findsNothing);
    });
  });

  group('WindParser alias debug diagnostics', () {
    // These diagnostics are kDebugMode-gated; flutter test runs in debug mode,
    // so the branches execute. We capture debugPrint to assert they fire.
    testWidgets('warns once when an alias key shadows a built-in token', (
      tester,
    ) async {
      final logs = <String>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');

      try {
        await tester.pumpWidget(
          wrapWithAliases(
            const {'flex': 'flex-row'},
            Builder(
              builder: (context) {
                WindParser.parse('flex', context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );
      } finally {
        debugPrint = original;
      }

      expect(
        logs.where((l) => l.contains("alias 'flex' shadows a built-in")).length,
        1,
      );
    });

    /// The alias keys the shadow warning names for a theme of [aliases].
    Future<List<String>> shadowed(
      WidgetTester tester,
      Map<String, String> aliases, {
      Map<String, MaterialColor>? colors,
      Map<String, List<BoxShadow>>? shadows,
    }) async {
      final logs = <String>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');

      try {
        await tester.pumpWidget(
          wrapWithAliases(
            aliases,
            colors: colors,
            shadows: shadows,
            Builder(
              builder: (context) {
                WindParser.parse('p-4', context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );
      } finally {
        debugPrint = original;
      }

      return [
        for (final log in logs)
          if (log.contains('shadows a built-in token')) log.split("'")[1],
      ];
    }

    testWidgets('stays quiet for a semantic name that is no token', (
      tester,
    ) async {
      final names = await shadowed(tester, const {
        'bg-surface': 'bg-white dark:bg-gray-900',
        'bg-surface-container-high': 'bg-gray-100 dark:bg-gray-800',
        'text-fg': 'text-gray-900 dark:text-white',
        'text-fg-muted': 'text-gray-500 dark:text-gray-400',
        'text-title-lg': 'text-lg font-semibold',
        'border-color-border': 'border-gray-200 dark:border-gray-700',
        'ring-toast': 'ring-gray-200',
        'shadow-sheet': 'shadow-lg',
        'rounded-card': 'rounded-lg',
        'p-page': 'p-4',
        'w-sidebar': 'w-64',
        'gap-stack': 'gap-2',
        'font-heading': 'font-sans font-bold',
        'bordered': 'border border-gray-200',
        'bg-primary': 'bg-[#4F46E5] dark:bg-[#818CF8]',
        'text-primary': 'text-primary-600 dark:text-primary-400',
        'border-primary': 'dark:border-primary-400/50',
        'ring-primary': 'ring-primary-600\tdark:ring-primary-400',
        'fill-primary': 'fill-brand',
        'fill-brand': 'fill-primary-600 dark:fill-primary-400',
        'shadow-red-500': 'shadow-lg shadow-red-600',
        'border-[-1px]': 'border-0',
      });

      expect(names, isEmpty);
    });

    testWidgets('names every alias that hides a token of the theme', (
      tester,
    ) async {
      const aliases = {
        'flex': 'flex-row',
        'block': 'p-1',
        'hidden': 'p-1',
        'bg-red-500': 'bg-white',
        'text-lg': 'text-sm',
        'text-center': 'p-1',
        'border': 'p-1',
        'border-red-500': 'p-1',
        'rounded-lg': 'p-1',
        'shadow-lg': 'p-1',
        'ring-2': 'p-1',
        'p-4': 'p-2',
        'm-4': 'm-2',
        'gap-2': 'gap-4',
        'w-full': 'p-1',
        'opacity-50': 'p-1',
        'z-10': 'p-1',
        'truncate': 'p-1',
        'items-center': 'p-1',
        'flex-row': 'p-1',
        'absolute': 'p-1',
        'top-4': 'p-1',
        'overflow-hidden': 'p-1',
        'aspect-square': 'p-1',
        'duration-300': 'p-1',
        'ease-in': 'p-1',
        'animate-spin': 'p-1',
        'cursor-pointer': 'p-1',
        'fill-red-500': 'p-1',
        'scale-50': 'p-1',
        'grayscale': 'p-1',
        'order-2': 'p-1',
        'font-bold': 'p-1',
        'font-sans': 'p-1',
        'fixed': 'p-1',
        'underline': 'p-1',
        'bg-brand': 'p-1',
        'shadow-panel': 'p-1',
        'grow-0': 'p-1',
        'shrink-0': 'p-1',
        'flex-none': 'p-1',
        'border-none': 'p-1',
        'border-solid': 'p-1',
        'text-red': 'text-sm',
        'text-primary': 'text-lg dark:text-xl',
        'shadow-red': 'shadow-blue-500 shadow-red-600',
      };

      final names = await shadowed(
        tester,
        aliases,
        colors: const {'brand': Colors.teal},
        shadows: const {
          'panel': [BoxShadow(blurRadius: 4)],
          'red': [BoxShadow(blurRadius: 4)],
        },
      );

      expect(names, unorderedEquals(aliases.keys));
    });

    testWidgets('warns once a later theme defines the token', (tester) async {
      const aliases = {'bg-brand': 'p-1'};

      expect(await shadowed(tester, aliases), isEmpty);
      expect(
        await shadowed(tester, aliases, colors: const {'brand': Colors.teal}),
        ['bg-brand'],
      );
    });

    testWidgets('warns when a cyclic alias is expanded through parse', (
      tester,
    ) async {
      final logs = <String>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');

      try {
        await tester.pumpWidget(
          wrapWithAliases(
            const {'a': 'a'},
            Builder(
              builder: (context) {
                WindParser.parse('a', context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );
      } finally {
        debugPrint = original;
      }

      expect(logs.any((l) => l.contains("alias 'a' forms a cycle")), isTrue);
    });
  });

  group('WindParser.expandThemeAliases', () {
    test('expands an opacity-modified alias as parse does', () {
      final WindThemeData theme = WindThemeData(
        aliases: const {'card': 'bg-white p-[5%]'},
      );

      final String expanded = WindParser.expandThemeAliases(
        'p-4 md:card/50',
        theme,
      );

      expect(expanded, contains('md:p-[5%]'));
      expect(expanded, contains('md:bg-white/50'));
      expect(expanded, isNot(contains('card')));
    });

    test('returns the className untouched without aliases', () {
      expect(
        WindParser.expandThemeAliases('p-4 md:p-[5%]', WindThemeData()),
        'p-4 md:p-[5%]',
      );
    });
  });

  group('WindParser alias opacity modifier', () {
    /// Pumps a theme carrying [aliases] and parses each of [classNames] in
    /// order through the real `parse()` path, returning the styles.
    Future<List<WindStyle>> parseAll(
      WidgetTester tester,
      Map<String, String> aliases,
      List<String> classNames, {
      Brightness? brightness,
      Set<String>? states,
      Map<String, MaterialColor>? colors,
      Map<String, List<BoxShadow>>? shadows,
      Map<String, double>? ringWidths,
    }) async {
      final styles = <WindStyle>[];

      await tester.pumpWidget(
        wrapWithAliases(
          aliases,
          Builder(
            builder: (context) {
              for (final className in classNames) {
                styles.add(
                  WindParser.parse(className, context, states: states),
                );
              }
              return const SizedBox.shrink();
            },
          ),
          brightness: brightness,
          colors: colors,
          shadows: shadows,
          ringWidths: ringWidths,
        ),
      );

      return styles;
    }

    testWidgets('applies /N to the colour of a bg alias (#324)', (
      tester,
    ) async {
      final styles = await parseAll(
        tester,
        const {'bg-brand': 'bg-[#336699]'},
        const ['bg-brand/50'],
      );

      expect(styles.single.decoration?.color, const Color(0x80336699));
    });

    testWidgets('applies /N to the dark: peer in a dark theme (#324)', (
      tester,
    ) async {
      const aliases = {'bg-brand': 'bg-[#336699] dark:bg-[#99ccff]'};

      final dark = await parseAll(tester, aliases, const [
        'bg-brand/50',
      ], brightness: Brightness.dark);
      expect(dark.single.decoration?.color, const Color(0x8099ccff));

      WindParser.clearCache();

      final light = await parseAll(tester, aliases, const [
        'bg-brand/50',
      ], brightness: Brightness.light);
      expect(light.single.decoration?.color, const Color(0x80336699));
    });

    testWidgets('keeps a state prefix and applies /N to it (#324)', (
      tester,
    ) async {
      final styles = await parseAll(
        tester,
        const {'bg-brand': 'bg-[#336699] dark:bg-[#99ccff]'},
        const ['hover:bg-brand/50'],
        states: const {'hover'},
      );

      expect(styles.single.decoration?.color, const Color(0x80336699));
    });

    testWidgets('leaves non-colour classes of the alias untouched (#324)', (
      tester,
    ) async {
      final styles = await parseAll(
        tester,
        const {'label': 'text-lg text-blue-500'},
        const ['label/50'],
      );

      final style = styles.single;
      expect(style.fontSize, WindThemeData().fontSizes['lg']);
      expect(style.color, isNotNull);
      expect(style.color!.a, closeTo(0x80 / 255, 0.001));
      expect(style.heightLine, isNull);
    });

    testWidgets('caches each /N expansion under its own key (#324)', (
      tester,
    ) async {
      final styles = await parseAll(
        tester,
        const {'bg-brand': 'bg-[#336699]'},
        const ['bg-brand/50', 'bg-brand/20'],
      );

      expect(styles[0].decoration?.color, isNot(styles[1].decoration?.color));
      expect(WindParser.cacheSize, 2);

      final plain = await parseAll(
        tester,
        const {'bg-brand': 'bg-[#336699]'},
        const ['bg-brand'],
      );

      expect(plain.single.decoration?.color, const Color(0xFF336699));
    });

    testWidgets('applies /N to a ring colour on a theme shade of 1000 (#324)', (
      tester,
    ) async {
      final styles = await parseAll(
        tester,
        const {
          'focus-ring': 'ring-2 ring-brand-1000',
          'bad-ring': 'ring-2 ring-brand-1100',
        },
        const ['focus-ring/50', 'bad-ring/50'],
        colors: {
          'brand': const MaterialColor(0xFF111111, {
            500: Color(0xFF111111),
            1000: Color(0xFF222222),
          }),
        },
      );

      expect(styles[0].ringColor, const Color(0x80222222));
      // A shade the theme does not define stays unclassified, so it gains
      // nothing and the ring keeps the theme's own colour.
      expect(styles[1].ringColor, WindThemeData().ringColor);
    });

    testWidgets('keeps a shadow preset that shares a colour name under /N '
        '(#324)', (tester) async {
      const preset = [BoxShadow(color: Color(0x33000000), blurRadius: 4)];

      final styles = await parseAll(
        tester,
        const {'panel': 'shadow-red bg-white', 'glow': 'shadow-red-500'},
        const ['panel/50', 'glow/50'],
        shadows: const {'red': preset},
      );

      expect(styles[0].boxShadow, preset);
      expect(styles[0].decoration?.color, const Color(0x80FFFFFF));
      expect(styles[1].shadowColor?.a, closeTo(0x80 / 255, 0.001));
    });

    testWidgets(
      'keeps a ring width that shares a colour name under /N (#324)',
      (tester) async {
        final styles = await parseAll(
          tester,
          const {'halo': 'ring-red', 'plain': 'ring-2 ring-red-500'},
          const ['halo/50', 'plain/50'],
          ringWidths: const {'red': 6},
        );

        expect(styles[0].ringWidth, 6);
        expect(styles[1].ringColor?.a, closeTo(0x80 / 255, 0.001));
      },
    );

    testWidgets('keeps a ring width named like a four-digit shade under /N '
        '(#324)', (tester) async {
      final styles = await parseAll(
        tester,
        const {'halo': 'ring-brand-1000'},
        const ['halo/50'],
        colors: {
          'brand': const MaterialColor(0xFF111111, {
            500: Color(0xFF111111),
            1000: Color(0xFF222222),
          }),
        },
        ringWidths: const {'brand-1000': 6},
      );

      expect(styles.single.ringWidth, 6);
    });

    testWidgets('strips a bracketed inner opacity before applying /N (#324)', (
      tester,
    ) async {
      final styles = await parseAll(
        tester,
        const {'panel': 'bg-red-500/[-0.5]'},
        const ['panel/50'],
      );

      expect(styles.single.decoration?.color?.a, closeTo(0x80 / 255, 0.001));
    });

    testWidgets('applies /N to a decoration colour alias (#324)', (
      tester,
    ) async {
      final styles = await parseAll(
        tester,
        const {'link-brand': 'underline decoration-[#336699]'},
        const ['link-brand/50'],
      );

      expect(styles.single.textDecorationColor, const Color(0x80336699));
    });

    testWidgets('ignores /N on an alias with no colour class (#324)', (
      tester,
    ) async {
      final logs = <String>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');

      late final List<WindStyle> styles;
      try {
        styles = await parseAll(
          tester,
          const {'card': 'p-4 rounded-lg'},
          const ['card/50'],
        );
      } finally {
        debugPrint = original;
      }

      // The alias still expands (padding is set) and the `/50` is dropped
      // with a diagnostic instead of changing any class.
      expect(styles.single.padding, const EdgeInsets.all(16));
      expect(
        logs.where((l) => l.contains("alias 'card' has no colour class")),
        hasLength(1),
      );
    });
  });
}
